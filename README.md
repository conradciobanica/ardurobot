# Arduino Wi-Fi FPV Robot & iOS Controller

An end-to-end robotic control project featuring an iOS FPV remote controller app and matching Arduino microcontroller firmware. The robot operates over Wi-Fi using the Arduino Mega 2560, an Adafruit CC3000 module for communication and an Adafruit Motor Shield v2 for driving the motors. The robot is discoverable via mDNS, and Bonjour is used to discover the IP camera. The control app provides a remote control inspired by the SNES controller, including real-time video streaming using a D-Link IP camera. Other functions include persistent motor power and steering trim calibration, as well as on-device logging.

## Architecture Overview

```mermaid
graph TD
    subgraph iOS ["iOS Device (ArduinoWiFiController / Robot)"]
        UI["RemoteControlViewController & RemoteControlView\n(SNES Controls & FPV View)"]
        MCUConn["MCUConnection\n(CocoaAsyncSocket / GCDAsyncSocket)"]
        CamConn["CameraConnection\n(CameraDiscovery & CameraVideoStream)"]

        UI --> MCUConn
        UI --> CamConn
    end

    subgraph Network ["Wi-Fi LAN / WLAN"]
        mDNS["mDNS / Bonjour\n(arduino_robot.local & _http._tcp.)"]
        TCPPort["TCP Port 23\n(Command Channel)"]
        HTTPPort["HTTP Port 80\n(/video.cgi MJPEG Stream)"]
    end

    subgraph Robot ["Arduino Robot Platform"]
        MCU["Arduino Microcontroller\n(MotorControllerV1.ino)"]
        CC3000["Adafruit CC3000 Wi-Fi Shield\n(SPI & CC3000_MDNS)"]
        MotorShield["Adafruit Motor Shield v2\n(I2C / PCA9685 PWM Driver)"]
        Motors["Differential-Drive DC Motors\n(Left M3 & Right M4)"]
        Sensors["Light Sensor, Headlight LED & Piezo Buzzer"]
        Camera["FPV IP Camera\n(D-Link DCS-930L MJPEG Server)"]

        CC3000 <--> MCU
        MCU --> MotorShield
        MotorShield --> Motors
        MCU --> Sensors
    end

    MCUConn <--> mDNS
    CamConn <--> mDNS
    mDNS <--> CC3000
    mDNS <--> Camera
    MCUConn <--> TCPPort
    TCPPort <--> CC3000
    CamConn <--> HTTPPort
    HTTPPort <--> Camera
```

## System Architecture

### 1. Arduino Firmware (`Arduino/MotorController/`)
- **Microcontroller & Wireless Networking**:
  - Uses the **Arduino Mega 2560 Rev. 3** as the control unit for the robot (referred to as the control unit—or sometimes, more loosely, the MCU—further down in this document and in the source code).
  - To communicate over Wi-Fi with the control app, the board uses the **Adafruit CC3000** Wi-Fi module. This module is referred to in the Arduino ecosystem as a _shield_, similar to what a _HAT_ means in the Raspberry Pi world. This shield adds the hardware capability for the control unit to communicate over Wi-Fi. The module also features a uFL connector (a small coaxial connector) for an external antenna to boost Wi-Fi communication.
  - For easy discoverability, the control unit responds to mDNS queries via the **CC3000_MDNS** library as `arduino_robot.local`. This allows the control app to find and connect to the robot without knowing the exact IP address assigned to it by the router or other network devices.
  - To receive control commands from the control app, the control unit runs a lightweight TCP socket server listening on a designated port (`23`).
  - Due to potential drops in the Wi-Fi signal during navigation, the control unit includes **Automatic Wi-Fi Recovery**: it polls the CC3000 status in a gentle, non-blocking way to prevent SPI overloads and, if disconnected beyond a certain threshold, stops the motors, plays a disconnect tone, and reboots the CC3000 module to reconnect to Wi-Fi. Afterward, it restarts the TCP server and mDNS responder. This allows the control unit to come back online in case of a Wi-Fi connection failure, allowing control of the robot to resume without a physical reset.
  - **Secrets Management**: The Wi-Fi credentials are stored in a gitignored `secrets.h` file (copied from `secrets.example.h`) and enforced at compile time via `#if __has_include("secrets.h")`. This prevents the leakage of SSIDs and associated passwords in the Git repository. For instructions on configuring the credentials, see the [Firmware Installation](#firmware-installation) section below.
- **Differential-Drive Motor Control**:
  - Uses the **Adafruit Motor Shield v2** to drive two independent DC propulsion motors (designated in code as `M3` for left and `M4` for right).
  - Supports forward/backward driving, curved steering while moving (scaling the inner wheel by a small adjustment), and spinning in place when stationary.
  - As a safety measure, it clamps the requested speeds to a predefined interval and applies left/right trim ratios to correct the power asymmetry between the motors.
- **Peripherals & Safety**:
  - **Front Headlight LED**: The robot has an automatically toggled LED at the front of the chassis, which is activated based on ambient light sensor readings from a photoresistor. The front light activates in low light when the robot navigates a dark environment so the camera, which is less adaptive than the human eye, can still see and transmit a usable stream of images to the control app for navigation.
  - **Non-Blocking Piezo Buzzer**: A piezo buzzer is a rudimentary sort of _speaker_ that can generate sounds at one frequency at a time. In practice, a buzzer can generate various _beep_-like sounds. The robot integrates such a buzzer to play ready, disconnect, and connection/command melodies to provide feedback on the connection status and readiness of the robot. This is accomplished with a custom player that does not block the main control loop, so the MCU can handle incoming commands while feedback sounds are being played.
  - **Keepalive Watchdog & Stream Resynchronization**: Monitors incoming commands and control pings against a ping timeout threshold. On timeout, it immediately stops the motors to prevent the robot from navigating without control. To recover from a communication drop, it closes the TCP client socket and plays the disconnect feedback sound. To recover from lost bytes during communication or malformed commands, it uses a sliding-window command parser delimited by a command frame delimiter, with an additional compile-time guard ensuring that the frame delimiter can never be assigned as a command ID.

### 2. Binary Communication Protocol
The control app and Arduino communicate over a simple 3-byte binary protocol, `[cmdID, opValue, frmDel]`, where `frmDel` is the frame delimiter `0x0A` / `'\n'`:

| Byte 0 (Command ID) | Byte 1 (Payload / Value) | Byte 2 (Delimiter) | Description |
| :---: | :---: | :---: | :--- |
| `0x01` | `0` (Stop) or `1` – `255` (Speed) | `\n` (`0x0A`) | Move Forward (clamped to `50`–`255` on Arduino) |
| `0x02` | `0` (Stop) or `1` – `255` (Speed) | `\n` (`0x0A`) | Move Backward (clamped to `50`–`255` on Arduino) |
| `0x03` | `1` (Press) / `0` (Release) | `\n` (`0x0A`) | Steer Left (curve while moving, or spin in place when stopped) |
| `0x04` | `1` (Press) / `0` (Release) | `\n` (`0x0A`) | Steer Right (curve while moving, or spin in place when stopped) |
| `0x05` | `0` – `255` (Power) | `\n` (`0x0A`) | Update Global Motor Power Limit (`0` stops motors) |
| `0x06` | `0` – `255` (Trim) | `\n` (`0x0A`) | Left/Right Steering Balance Trim |
| `0x07` | `0` | `\n` (`0x0A`) | Play Piezo Sound / Horn |
| `0xC8` (`200`) | `0` | `\n` (`0x0A`) | Heartbeat / Keepalive Ping (sent every `2` seconds by the control app) |

### 3. iOS Companion App (`iOS/ArduinoWiFiController`)
- **Swift 6 & Modern Xcode Setup**:
  - Written in Swift 6 with strict concurrency checking, programmatic Auto Layout (with shared spacing constants in `Utils/Spacing.swift`), custom `.xcconfig` build configurations, modern project format, and SPM for managing dependencies (`CocoaAsyncSocket` for networking and `Mockable` for unit test mocking).
  - The asynchronous socket communication is managed using the `CocoaAsyncSocket` library, a stable and mature third-party library that simplifies interaction with the underlying OS socket APIs.
  - The application targets the latest iOS version at the time of writing (i.e. iOS 27) to allow experimentation with the latest APIs.
- **Zero-Configuration Networking (`Connection/`)**:
  - **MCU Control (`Connection/MCU/`)**: `MCUConnection` connects via `CocoaAsyncSocket` (abstracted behind `GCDAsyncSocketProtocol` for testability) using the mDNS domain `arduino_robot.local` on a predefined port (`23`), sending commands encoded by `MCUConnectionCommand`. When reconnecting, it reuses the last resolved IP address to speed up communication recovery. The application enforces an AO/AC (always-on, always-connected) policy to provide a stable control connection for the robot. This is done by configuring the TCP keep-alive socket options (`SO_KEEPALIVE`, `TCP_KEEPALIVE`, `TCP_KEEPINTVL`, `TCP_KEEPCNT`, `TCP_RXT_CONNDROPTIME`) in `GCDAsyncSocket+KeepAlive.swift` to prevent intermediary network devices from closing the connection. On top of this, application-level logic sends `2s` keepalive pings and automatically reconnects after `3s` on disconnect. The application ping logic compensates for the simpler CC3000 network stack, which does not respond to TCP keep-alive packets, unlike more complex intermediary network devices that may handle them. This also gives the MCU application-level visibility into when the connection is lost, allowing the board to close the socket and restart the mDNS broadcast so the control app can reconnect (see the previously discussed ping logic on the control unit).
  - **Camera Discovery & Streaming (`Connection/Camera/`)**: `CameraConnection` coordinates `CameraDiscovery` and `CameraVideoStream`. `CameraDiscovery` uses the `Network` framework (`NWBrowser` browsing `_http._tcp.` in `local.`, declared via `NSBonjourServices` and `NSLocalNetworkUsageDescription`) to locate services matching the `DCS-930L` prefix and resolves the camera's IPv4/IPv6 address (formatted via `IPAddress+String.swift`) over `NWConnection`. `CameraVideoStream` constructs an HTTP Basic Auth request (`URLRequest+CameraConnection.swift`), opens an ephemeral `URLSession` stream to `/video.cgi`, and scans backward for JPEG `SOI` (`0xFF 0xD8`) and `EOI` (`0xFF 0xD9`) markers to decode the latest frame in real time.
- **Controller HUD & Popovers (`RemoteControl/`)**:
  - `RemoteControlViewController` and `RemoteControlView` present SNES-inspired directional controls around a `4:3` live camera feed received from the robot.
  - **UIKit over SwiftUI**: The interface is built with programmatic UIKit rather than SwiftUI as a deliberate performance trade-off. Although the controller layout is straightforward, the live MJPEG stream pushes frequent frame updates. In such a scenario SwiftUI would re-evaluate and recreate view structs on each incoming frame, whereas UIKit allows the image view to update its image directly in place. UIKit is therefore better suited to a high-frequency real-time controller HUD, while SwiftUI would be the stronger choice for complex, scrollable layouts with fewer asynchronous updates.
  - A toolbar is available as part of the control app to configure the movement of the robot, including steering trim and motor power sliders, as well as live on-device terminal logs for diagnosing the connection status.
- **Persistent Settings & Secrets Injection**:
  - `PersistentConfiguration` (`UserDefaults`-backed) persists the last configured motor power and steering trim, automatically syncing both to the robot upon connection (executing an initial setup as soon as the control app connects to the robot).
  - Similar to secrets management on the MCU side, the iOS app has its own mechanism: `Secrets/inject_secrets.py` runs as an Xcode build phase (`Run Script (Generate Secrets)`) to generate the gitignored `Secrets.swift` file from `Secrets.swift.template.source` and the local gitignored `Secrets.env` file.
  - An optional `SwiftLint` build phase runs `swiftlint` if installed locally.
- **Unit Testing (`ArduinoWiFiControllerTests/`)**:
  - Uses the **Swift Testing** framework alongside **Mockable** (`@Mockable` protocols for `GCDAsyncSocketProtocol`, `MCUConnectionDelegate`, `CameraConnectionDelegate`, `CameraDiscoveryProtocol`, and `CameraVideoStreamProtocol`).
  - Covers networking and protocol serialization (`ConnectionTests/`: `MCUConnectionTests`, `MCUConnectionCommandTests`, `GCDAsyncSocket+KeepAliveTests`, `CameraConnectionTests`, `IPAddress+StringTests`, `URLRequest+CameraConnectionTests`), utilities (`Utils/`: `DebouncerTests`, `PersistentConfigurationTests`), and secret injection (`Secrets/`: `SecretsTests`).


## Hardware Overview

The robot chassis is arranged across two decks to separate control electronics from battery and power distribution.

### Upper Deck

The upper deck houses the Arduino Mega 2560 Rev. 3 stacked with the Adafruit CC3000 Wi-Fi Shield (with an external uFL antenna) and the Adafruit Motor Shield v2.3, along with the D-Link `DCS-930L` IP camera, front headlight LED, and two **XL4015 DC-DC Buck Converters**:
  - **XL4015 DC-DC Buck Converter (9V)**: Steps down the battery voltage to `9V` to power the Arduino Mega 2560 via `VIN`.
  - **XL4015 DC-DC Buck Converter (5V)**: Steps down the battery voltage to `5V` (USB-compatible) to power the D-Link IP camera.

| Upper Deck (MCU, Camera, Converters) | Lower Deck Disassembly (Power Distribution) |
| -- | -- |
| ![Overview](docassets/overview.jpeg) | ![Power](docassets/power.jpeg) |

#### Notes

- Stacking the Adafruit Wi-Fi and Motor shields is possible, but it proved quite challenging due to the misalignment of the stackable headers on the Wi-Fi Shield. The Wi-Fi Shield connects via the ICSP header, so it needs to be mounted first, unlike the Motor Shield, which uses I2C (Inter-Integrated Circuit). However, the Wi-Fi Shield's top headers are shifted inward by one position, making it impossible to stack the Motor Shield directly without some form of adapter. The initial solution was not to stack them, but instead to mount them separately and connect the boards with DuPont jumper wires. This works well as long as the robot's chassis has enough space to accommodate the footprint. Given the compact chassis used in this first iteration, that was difficult, so I opted for another solution: creating a set of custom header pins with bent leads to compensate for the offset. This approach saves space on the upper deck and leaves room for the buck converters.

- Another issue is the presence of two separate systems for the camera and robot control. This is because, while the Mega has a capable MCU for control, it lacks the processing power and memory needed for video processing. An alternative is the Arduino GIGA, which uses a more powerful dual-core ARM CPU. The GIGA can theoretically replace the IP camera—at least for MJPEG, since it has a hardware JPEG encoder—though it cannot handle MPEG because it lacks hardware encoders for it. The main advantage of this change would be eliminating the two separate power lines and avoiding two Wi-Fi transceivers operating in close proximity, which can cause interference. For this reason, the Wi-Fi Shield's external antenna is mounted as far back as possible on the chassis to reduce interference with the camera's internal Wi-Fi antenna. The GIGA can theoretically solve these issues, but it comes with other challenges—mainly synchronizing work across two different cores and handling communication between two separate subsystems, which complicates the firmware significantly, shifting hardware complexity into software, so to speak.

### Lower Deck

The lower deck houses the [Keeppower 4S1P 3500mAh 14.8V Li-Ion Battery Pack with BMS Protection](https://www.akkuteile.de/en/keeppower-4s1p-3500mah-14-8v-li-ion-battery-pack-with-bms-protection_12031_1035), a `5.5 × 2.1 mm` DC barrel jack charging port, an On-Off-On power switch, Mini JST-ZH connectors, and a modified breadboard power rail with DuPont wires distributing the `+` and `-` power rails.

| Power Distribution |
| -- |
| ![Power Distribution](docassets/power_diag.jpeg) |

#### Notes

- The Keeppower battery pack is a [4S1P](https://www.gmcelltech.com/blog/4s1p-battery-configuration/) assembly of 4 standard 3.7V Li-Ion cells. An important feature of this specific pack is its built-in Seiko BMS (Battery Management System). For Li-Ion batteries, the BMS provides two major safety functions: it prevents over-discharge of the Li-Ion cells, which can cause permanent damage, and prevents excessive current draws that could cause overheating and an explosion. Another advantage of the Seiko BMS in this pack is that it allows charging the battery without an additional charging circuit, using the same terminals for both charging and discharging (the BMS detects the charger when plugged in). The BMS power cutoff occurs at around 12V for this pack.

- Relying solely on the BMS to protect the battery from over-discharge is not ideal, since repeated discharges down to its lower limit can still cause permanent damage once subsequent passive self-discharge is taken into account. This can push the cells below their safe cutoff level (typically around 2.5V–3.0V per cell). In this hardware iteration, there is no MCU-level voltage monitoring to cut power before reaching the BMS safety limit, so make sure to check the battery voltage with a multimeter during testing. Simple voltage monitoring could be added by stepping down the battery voltage below the 5V input threshold via a voltage divider and feeding it into an analog input pin on the MCU. That reading translates into an integer value that can be correlated to the charge level of the cells. Ideally, the MCU should refuse to run if the battery drops to around 13V (at least 1V above the BMS cutoff). This solution is not implemented in this iteration because a better alternative to the Arduino Mega 2560 is the Arduino GIGA, which is more powerful but operates at 3.3V, meaning its analog input thresholds differ. Additionally, the IP camera has no voltage monitoring of its own, so MCU-only monitoring would be insufficient with the Mega; with the GIGA, however, this approach could work if the standalone IP camera is replaced by the GIGA's ability to capture and encode MJPEG streams directly.

- During testing, the Keeppower battery pack proved reliable and of good quality, but it has a limiting hidden spec that is not visible on the website or in the datasheet. The specifications state that the pack can deliver up to 7A of current (per the BMS spec), which would be excellent even for a larger robot, but in reality the pack uses thin wires. I believe this is the only drawback I have found with it so far. When soldering the wires to the JST connectors, I noticed that I had to go down to 24 AWG on the wire stripper. I was expecting 22 AWG copper wires, which would have been the ideal match for the 7A output of the battery. The 24 AWG wires can deliver up to 3.5A, which is fine for this iteration of the hardware, but they cannot support larger motors that may draw too much power for such thin wires. If you intend to reuse this battery pack for a larger chassis, it will not be sufficient.

- Finding a complete battery system with genuine parts is difficult because the internet is full of scams. As a tip, you can ask an AI agent to verify the specs. In several cases, it was able to catch unrealistic claims.

### Headlight and Buzzer Assembly

For the front headlight LED and piezo buzzer assembly, the robot uses standard Arduino circuits and schematics that can be found with ease on [Arduino Project Hub](https://projecthub.arduino.cc). This hub is an excellent place to find ideas for further development, if desired. Below are a breadboard example and a standard electronic schematic showing how it is implemented for the robot.

| Front Headlight LED and Piezo Buzzer – Breadboard Example | Front Headlight LED and Piezo Buzzer – Electronic Schematic |
| -- | -- |
| ![Front Headlight LED and Piezo Buzzer Breadboard](docassets/light_and_buzzer.jpeg) | ![Front Headlight LED and Piezo Buzzer Schematic](docassets/light_and_buzzer_schematic.jpeg) |

## Repository Structure

```
.
├── LICENSE.txt                                    # MIT License
├── README.md                                      # Project documentation & architecture overview
├── docassets/                                     # Hardware photos & schematics referenced in README.md
│   ├── light_and_buzzer.jpeg                      # Breadboard example for front headlight LED & piezo buzzer
│   ├── light_and_buzzer_schematic.jpeg            # Electronic schematic for front headlight LED & piezo buzzer
│   ├── overview.jpeg                              # Upper deck layout (MCU, camera, buck converters)
│   ├── power.jpeg                                 # Lower deck layout (battery pack & power distribution)
│   └── power_diag.jpeg                            # Power distribution wiring diagram
├── Arduino/
│   ├── MotorController/
│   │   └── MotorControllerV1/                     # Main Arduino robot firmware sketch
│   │       ├── MotorControllerV1.ino              # Wi-Fi, mDNS, command parser & motor control
│   │       ├── secrets.example.h                  # Template for Wi-Fi credentials (copy to secrets.h)
│   │       ├── sound.h                            # Non-blocking piezo melody player interface
│   │       └── sound.cpp                          # Non-blocking piezo melody player implementation
│   └── libraries/                                 # Bundled Arduino hardware libraries
│       ├── Adafruit_CC3000/                       # CC3000 driver & socket library
│       ├── Adafruit_Motor_Shield/                 # Motor Shield v2 I2C library
│       └── CC3000_MDNS/                           # Multicast DNS responder (includes MDNS_Echo_Server example)
└── iOS/
    └── ArduinoWiFiController/                     # iOS remote controller Xcode project
        ├── Configuration/                         # Debug & Release .xcconfig build settings
        ├── ArduinoWiFiController/
        │   ├── AppDelegate.swift                  # App entry, idle timer & scene config
        │   ├── SceneDelegate.swift                # Window & root view controller setup
        │   ├── Info.plist                         # Bonjour service declarations (_http._tcp)
        │   ├── AppIcon.icon                       # Vector app icon
        │   ├── Assets.xcassets                    # SNES-inspired color sets
        │   ├── Connection/
        │   │   ├── Camera/                        # CameraConnection, CameraDiscovery, CameraVideoStream & helpers
        │   │   └── MCU/                           # MCUConnection, MCUConnectionCommand & GCDAsyncSocket+KeepAlive
        │   ├── RemoteControl/                     # RemoteControlViewController/View, ConfigSlider, Logs & UIButton
        │   ├── Secrets/                           # inject_secrets.py & Secrets.swift.template.source
        │   └── Utils/                             # Debouncer, PersistentConfiguration & Spacing
        ├── ArduinoWiFiControllerTests/            # Swift Testing & Mockable unit test suite
        │   ├── ConnectionTests/                   # Camera & MCU connection, command, keep-alive & URL/IP tests
        │   ├── Secrets/                           # SecretsTests
        │   └── Utils/                             # DebouncerTests & PersistentConfigurationTests
        └── ArduinoWiFiController.xcodeproj
```


## Getting Started

### Hardware Requirements
1. **Arduino Board** (Arduino Mega 2560 Rev. 3 — pins `30`, `31`, and `A8` are used for peripherals).
2. **Adafruit CC3000 Wi-Fi Shield** (or breakout board).
3. **Adafruit Motor Shield v2** (I2C interface).
4. **Two DC Propulsion Motors** (wired for differential drive on Motor Shield ports `M3` and `M4`).
5. **Wi-Fi IP Camera** (D-Link `DCS-930L` or compatible camera advertising `_http._tcp.` with MJPEG `/video.cgi` HTTP streaming).
6. **Auxiliary Hardware**: 5V piezo buzzer, light-dependent resistor (LDR), and front headlight LED.

### Pin Connections
- `CC3000 IRQ`: Pin `3`
- `CC3000 VBAT`: Pin `5`
- `CC3000 CS`: Pin `10`
- `Piezo Buzzer`: Pin `30`
- `Front Light LED`: Pin `31`
- `Light Sensor (Analog)`: Pin `A8`
- `Motor Shield M3 / M4`: Left / Right DC propulsion motors (via I2C)

### Firmware Installation
1. Copy the contents of `Arduino/libraries/` into your local `Arduino/libraries` directory.
2. Copy `Arduino/MotorController/MotorControllerV1/secrets.example.h` to `Arduino/MotorController/MotorControllerV1/secrets.h` and configure `WLAN_SSID`, `WLAN_PASS`, and `WLAN_SECURITY`.
3. Open `Arduino/MotorController/MotorControllerV1/MotorControllerV1.ino` in the Arduino IDE.
4. Compile and upload the sketch to your Arduino board.

### iOS App Setup
1. Open `iOS/ArduinoWiFiController/ArduinoWiFiController.xcodeproj` in Xcode.
2. *(Optional)* Create `iOS/ArduinoWiFiController/Configuration/ArduinoWiFiControllerLocal-Universal.xcconfig` (gitignored) to set your local `DEVELOPMENT_TEAM` or signing overrides.
3. *(Optional)* Create `iOS/ArduinoWiFiController/ArduinoWiFiController/Secrets/Secrets.env` (gitignored) with your camera credentials:
   ```env
   __CAMERA_USER__=admin
   __CAMERA_PASSWORD__=your-camera-password
   ```
4. Ensure Swift Package Manager resolves the package dependencies (`CocoaAsyncSocket` and `Mockable`).
5. Build and run on an iPhone connected to the same Wi-Fi network as the robot.
   - *First-build note*: On a fresh clone before `Secrets.swift` exists, build a second time (`Cmd + B`) if the first pass reports `Cannot find 'Secrets' in scope` before the `Generate Secrets` build phase writes the file.
6. The control app automatically connects to `arduino_robot.local:23` and discovers the camera stream via Bonjour (`_http._tcp.`).
7. *(Optional)* Run the unit test suite (`Cmd + U`) in Xcode to execute `ArduinoWiFiControllerTests` (note that `SecretsTests` expects `Secrets.env` to replace the default placeholder credentials).


## License

This project is licensed under the MIT License. See [LICENSE.txt](LICENSE.txt) for details.
