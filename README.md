# Arduino Wi-Fi FPV Robot & iOS Controller

An end-to-end robotic control project featuring an iOS FPV remote controller app and matching Arduino microcontroller firmware. The robot operates over Wi-Fi using an Adafruit CC3000 module and Motor Shield, utilizing Bonjour/mDNS for automatic network discovery and low-latency TCP communication. The iOS companion app provides retro-styled driving controls, real-time live video streaming, speed and trim calibration, and on-device logging.

---

## Architecture Overview

```mermaid
graph TD
    subgraph iOS ["iOS Device (ArduinoWiFiController)"]
        UI["FPVRemoteControlViewController\n(SNES Controls & FPV View)"]
        MCConn["MCConnection\n(CocoaAsyncSocket / GCDAsyncSocket)"]
        CamConn["CameraConnection\n(MJPEG Stream Parser)"]
        Bonjour["NetServiceBrowser\n(Bonjour Discovery)"]

        UI --> MCConn
        UI --> CamConn
        UI --> Bonjour
    end

    subgraph Network ["Wi-Fi LAN / WLAN"]
        mDNS["mDNS / Bonjour\n(_arduino._tcp. & _http._tcp.)"]
        TCPPort["TCP Port 23\n(Command Channel)"]
        HTTPPort["HTTP Port 80\n(/video.cgi Stream)"]
    end

    subgraph Robot ["Arduino Robot Platform"]
        MCU["Arduino Microcontroller\n(MotorControllerV1.ino)"]
        CC3000["Adafruit CC3000 Wi-Fi Shield\n(SPI & CC3000_MDNS)"]
        MotorShield["Adafruit Motor Shield v2\n(I2C / PCA9685 PWM Driver)"]
        Motors["DC Propulsion Motors & Steering Servo"]
        Sensors["Light Sensor & Headlight LED & Piezo Buzzer"]
        Camera["FPV IP Camera\n(MJPEG Server)"]

        CC3000 <--> MCU
        MCU --> MotorShield
        MotorShield --> Motors
        MCU --> Sensors
    end

    Bonjour <--> mDNS
    mDNS <--> CC3000
    mDNS <--> Camera
    MCConn <--> TCPPort
    TCPPort <--> CC3000
    CamConn <--> HTTPPort
    HTTPPort <--> Camera
```

---

## System Architecture

### 1. Arduino Firmware (`MotorController/`)
- **Microcontroller & Wireless Networking**:
  - Uses the **Adafruit CC3000** Wi-Fi module communicating over high-speed SPI.
  - Broadcasts its presence on the local network via **CC3000_MDNS** under the `_arduino._tcp.` service type as `arduino_robot`.
  - Runs a lightweight TCP socket server on port `23` listening for control commands.
- **Motor Control & Actuation**:
  - Leverages the **Adafruit Motor Shield v2** via I2C to control DC propulsion motors and a dedicated steering servo.
  - Implements software safety thresholds (`PROPULTION_MOTOR_MIN_SPEED_TO_SPIN` to `PROPULTION_MOTOR_MAX_SPEED_TO_SPIN`) to prevent stall currents and motor burnout.
- **Peripherals & Safety**:
  - **Front Headlight LED**: Automatically controlled or toggled based on ambient light sensor readings.
  - **Piezo Buzzer**: Audio feedback for connection status and remote sound triggers.
  - **Keepalive Watchdog**: Watches for incoming ping packets within a timeout window (`PING_THRESHOLD` of 10s); automatically stops motors if the connection drops.

### 2. Binary Communication Protocol
The iOS app and Arduino communicate over a simple, low-overhead 3-byte binary protocol terminated by a newline character (`0x0A`):

| Byte 0 (Command ID) | Byte 1 (Payload / Value) | Byte 2 (Delimiter) | Description |
| :---: | :---: | :---: | :--- |
| `0x01` | `0` – `255` (Speed) | `\n` (`0x0A`) | Move Forward |
| `0x02` | `0` – `255` (Speed) | `\n` (`0x0A`) | Move Backward |
| `0x03` | `0` – `255` (Angle) | `\n` (`0x0A`) | Steer Left |
| `0x04` | `0` – `255` (Angle) | `\n` (`0x0A`) | Steer Right |
| `0x05` | `0` – `255` (Power) | `\n` (`0x0A`) | Set Global Engine Power Limit |
| `0x06` | `0` – `255` (Trim)  | `\n` (`0x0A`) | Steering Trim Adjustment |
| `0x07` | `0`                 | `\n` (`0x0A`) | Play Piezo Horn / Sound |
| `0xC8` (`200`) | `0`         | `\n` (`0x0A`) | Heartbeat / Keepalive Ping |

### 3. iOS Companion App (`iOS/ArduinoWiFiController`)
- **Native Swift Architecture**: Modern Swift project utilizing auto layout, scene lifecycle, and Swift Package Manager (SPM).
- **Zero-Configuration Discovery**:
  - `NetServiceBrowser` monitors for `_arduino._tcp.` (robot) and `_http._tcp.` (camera) on the local subnet without requiring hardcoded IP addresses.
- **Low-Latency TCP Socket**:
  - Integrates `CocoaAsyncSocket` (`GCDAsyncSocket`) for responsive, non-blocking command transmission and connection state monitoring.
- **Real-Time FPV Stream Parser**:
  - `CameraConnection` opens an HTTP stream to `/video.cgi` and extracts JPEG frames in real time by scanning for Start-Of-Image (`0xFF 0xD8`) and End-Of-Image (`0xFF 0xD9`) markers.
- **Retro Controller HUD**:
  - Features physical Super Famicom / SNES color-matched directional controls (`snesBlue`, `snesRed`, `snesYellow`, `snesGreen`).
  - Translucent liquid-glass bottom bar with popover controllers for engine power tuning, steering trim calibration, and on-screen live terminal logging.

---

## Repository Structure

```
.
├── LICENSE.txt                  # MIT License
├── README.md                    # Project documentation & architecture overview
├── MotorController/             # Arduino firmware sketches
│   ├── MotorControllerV1/       # Main robot firmware sketch
│   ├── MotorControllerV1B1/     # Firmware prototype iteration
│   └── WiFiTest/                # CC3000 Wi-Fi module diagnostics
├── MDNS_Echo_Server/            # Standalone mDNS & TCP echo testing sketch
├── libraries/                   # Bundled Arduino hardware libraries
│   ├── Adafruit_CC3000/         # CC3000 driver & socket library
│   ├── Adafruit_Motor_Shield/   # Motor Shield v2 I2C library
│   └── CC3000_MDNS/             # Multicast DNS responder for CC3000
└── iOS/
    └── ArduinoWiFiController/   # iOS remote controller Xcode project
        ├── ArduinoWiFiController/
        │   ├── FPVRemoteControl/ # Main FPV view controller, power slider & logs
        │   ├── Connection/       # Network socket, camera stream & commands
        │   ├── Assets.xcassets   # App icon & image catalog
        │   ├── AppDelegate.swift # Application entry & scene configuration
        │   └── SceneDelegate.swift
        └── ArduinoWiFiController.xcodeproj
```

---

## Getting Started

### Hardware Requirements
1. **Arduino Board** (e.g. Arduino Uno or Mega 2560).
2. **Adafruit CC3000 Wi-Fi Shield** (or breakout board).
3. **Adafruit Motor Shield v2** (I2C interface).
4. **DC Drive Motors & Steering Servo**.
5. **Wi-Fi IP Camera** with MJPEG `/video.cgi` HTTP streaming support.
6. **Auxiliary Hardware**: 5V Piezo buzzer, light-dependent resistor (LDR), and high-output front LED.

### Pin Connections (Default CC3000 Shield)
- `IRQ`: Pin `3`
- `VBAT`: Pin `5`
- `CS`: Pin `10`
- `Front Light LED`: Pin `31`
- `Light Sensor (Analog)`: Pin `A8`
- `Piezo Speaker`: Pin `30`

### Firmware Installation
1. Copy the contents of `libraries/` into your local `Arduino/libraries` directory.
2. Open `MotorController/MotorControllerV1/MotorControllerV1.ino` in the Arduino IDE.
3. Configure your Wi-Fi SSID and password in the `WLAN_SSID` and `WLAN_PASS` definitions.
4. Compile and upload the sketch to your Arduino board.

### iOS App Setup
1. Open `iOS/ArduinoWiFiController/ArduinoWiFiController.xcodeproj` in Xcode 16+.
2. Ensure Swift Package Manager resolves `CocoaAsyncSocket`.
3. Build and run on an iOS device or simulator connected to the same Wi-Fi network as the robot.
4. The app will automatically discover and connect to the robot and camera stream.

---

## License

This project is licensed under the MIT License. See [LICENSE.txt](LICENSE.txt) for details.
