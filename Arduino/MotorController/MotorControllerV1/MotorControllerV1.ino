// This file is distributed under the MIT License <https://mit-license.org>

// Wi-Fi includes

#include <Adafruit_CC3000.h>
#include <SPI.h>
#include "utility/debug.h"
#include "utility/socket.h"

// MDNS includes

#include <CC3000_MDNS.h>

// Motor includes

#include <Wire.h>
#include <Adafruit_MotorShield.h>
#include "utility/Adafruit_PWMServoDriver.h"

// Local includes

#include "sound.h"

#if __has_include("secrets.h")
#include "secrets.h"
#else
#error "Missing secrets.h — copy secrets.example.h to secrets.h and add your Wi-Fi credentials."
#endif

//---------------------------------------------------------------------------
// Wi-Fi Configuration
//---------------------------------------------------------------------------

constexpr uint8_t ADAFRUIT_CC3000_IRQ = 3;
constexpr uint8_t ADAFRUIT_CC3000_VBAT = 5;
constexpr uint8_t ADAFRUIT_CC3000_CS = 10;

constexpr uint16_t TCP_LISTEN_PORT = 23;
constexpr unsigned long TIME_BETWEEN_MDNS_UPDATES = 50; // ms

constexpr unsigned long WIFI_STATUS_CHECK_INTERVAL = 1000; // ms
constexpr unsigned long WIFI_REBOOT_GRACE_PERIOD = 3000; // ms

constexpr char MDNS_NAME[] = "arduino_robot";

//---------------------------------------------------------------------------
// Propultion Motor Limits
//---------------------------------------------------------------------------

constexpr uint8_t PROPULTION_MOTOR_MIN_SPEED_TO_SPIN = 50;
constexpr uint8_t PROPULTION_MOTOR_MAX_SPEED_TO_SPIN = 255;

//---------------------------------------------------------------------------
// Control commands
//---------------------------------------------------------------------------

constexpr uint8_t COMMAND_FRAME_DELIMITER = '\n'; // 0x0A (10), end-of-command marker
constexpr unsigned long PING_THRESHOLD = 6000; // ms

enum ControllerCommands : uint8_t {
  FORWARD_COMMAND = 1,
  BACKWARD_COMMAND = 2,
  LEFT_COMMAND = 3,
  RIGHT_COMMAND = 4,

  POWER_COMMAND = 5,
  STEERING_ADJUSTMENT_COMMAND = 6,

  SOUND_COMMAND = 7,

  FUNCTIONAL_COMMAND_END_MARKER = 8, // End marker to check for valid commands

  PING_COMMAND = 200 // Controller ping to know if the controller is still connected
};

static_assert(FUNCTIONAL_COMMAND_END_MARKER < PING_COMMAND, "FUNCTIONAL_COMMAND_END_MARKER must stay below PING_COMMAND");

//---------------------------------------------------------------------------
// PIN Defines
//---------------------------------------------------------------------------

constexpr uint8_t SOUND_PIN = 30; // The pin the Piezo is connected to
constexpr uint8_t LIGHT_SENSOR_INPUT_PIN = A8; // The analog input pin for the light sensor
constexpr uint8_t FRONT_LIGHT_OUTPUT_PIN = 31; // The pin which lights the front led

void setupPins() {
  pinMode(FRONT_LIGHT_OUTPUT_PIN, OUTPUT);
}

//---------------------------------------------------------------------------
// Wi-Fi Setup
//---------------------------------------------------------------------------

Adafruit_CC3000 *cc3000;
Adafruit_CC3000_Server *communicationServer;
Adafruit_CC3000_ClientRef clientConnection = nullptr;

MDNSResponder *mdns;

bool clientWasDisconnected = true;
unsigned long lastWiFiCheckMillis = 0;
unsigned long wifiDisconnectedSince = 0;

void setupWiFi(bool reboot) {
  // Reebot does not seem to properly restart the device.
  if (reboot) {
    if (Serial) {
      Serial.println("Prepare to reboot Wi-Fi");
    }

    cc3000->reboot();
    if (!cc3000->connectToAP(WLAN_SSID, WLAN_PASS, WLAN_SECURITY)) {
      while (1)
        ;
    }
    while (!cc3000->checkDHCP()) {
      delay(500);
    }

    if (Serial) {
      Serial.println("Wi-Fi reboot done.");
    }

    communicationServer->begin();
    return;
  }

  // Create the handler on demand.
  if (!cc3000) {
    cc3000 = new Adafruit_CC3000(ADAFRUIT_CC3000_CS, ADAFRUIT_CC3000_IRQ, ADAFRUIT_CC3000_VBAT, SPI_CLOCK_DIVIDER);
    communicationServer = new Adafruit_CC3000_Server(TCP_LISTEN_PORT);
  }

  if (!cc3000->begin()) {
    while (1)
      ;
  }

  if (!cc3000->connectToAP(WLAN_SSID, WLAN_PASS, WLAN_SECURITY)) {
    while (1)
      ;
  }

  while (!cc3000->checkDHCP()) {
    delay(500);
  }

  communicationServer->begin();
}

void enableMDNS() {
  if (!mdns) {
    mdns = new MDNSResponder();
  }

  if (!mdns->begin(MDNS_NAME, *cc3000)) {
    if (Serial) {
      Serial.println("Error in starting MDNS");
    }
  }
}

bool shouldRebootWiFi() {
  unsigned long now = millis();

  if (now - lastWiFiCheckMillis < WIFI_STATUS_CHECK_INTERVAL)
    return false; // Prevent the frequent pooling of cc3000->getStatus()

  lastWiFiCheckMillis = now;

  if (cc3000->getStatus() == STATUS_CONNECTED) {
    wifiDisconnectedSince = 0;
    return false;
  }

  if (wifiDisconnectedSince == 0) {
    wifiDisconnectedSince = now;
    return false;
  }

  if (now - wifiDisconnectedSince < WIFI_REBOOT_GRACE_PERIOD)
    return false; // Give a chance to the cc3000 to reconnect on it's own

  wifiDisconnectedSince = 0;
  return true;
}

//---------------------------------------------------------------------------
// Motor helpers processing
//---------------------------------------------------------------------------

float leftMotorPowerAndjustment = 0;
float rightMotorPowerAndjustment = 0;

float steeringSpeedAdjustment = 0.7f;

uint8_t normalizeSpeed(uint8_t inSpeed) {
  return constrain(inSpeed, PROPULTION_MOTOR_MIN_SPEED_TO_SPIN, PROPULTION_MOTOR_MAX_SPEED_TO_SPIN);
}

uint8_t leftMotorSpeedForRequestedSpeed(uint8_t requestedSpeed) {
  if (!leftMotorPowerAndjustment) {
    return requestedSpeed;
  }

  return requestedSpeed * leftMotorPowerAndjustment;
}

uint8_t rightMotorSpeedForRequestedSpeed(uint8_t requestedSpeed) {
  if (!rightMotorPowerAndjustment) {
    return requestedSpeed;
  }

  return requestedSpeed * rightMotorPowerAndjustment;
}

//---------------------------------------------------------------------------
// Light
//---------------------------------------------------------------------------

bool frontLightOn = false;

void turnOnLightIfNecessary() {
  int photocellReading = analogRead(LIGHT_SENSOR_INPUT_PIN);
  if (photocellReading < 384) {
    if (!frontLightOn) {
      digitalWrite(FRONT_LIGHT_OUTPUT_PIN, HIGH);
      frontLightOn = true;
    }
  } else {
    if (frontLightOn) {
      digitalWrite(FRONT_LIGHT_OUTPUT_PIN, LOW);
      frontLightOn = false;
    }
  }
}

//---------------------------------------------------------------------------
// Sound
//---------------------------------------------------------------------------

const Note READY_MELODY[] = {
  { 440, 200 },
  { 494, 500 },
  { 523, 500 }
};

const Note DISCONNECTED_MELODY[] = {
  { 440, 1000 }
};

const Note COMMAND_MELODY[] = {
  { 523, 200 },
  { 494, 200 },
  { 523, 200 }
};

SoundPlayer soundPlayer(SOUND_PIN);

void playControllerReadySound() {
  soundPlayer.play(READY_MELODY, 3);
}

void playControllerDisconnectedSound() {
  soundPlayer.play(DISCONNECTED_MELODY, 1);
}

void playSoundCommand() {
  soundPlayer.play(COMMAND_MELODY, 3);
}

//---------------------------------------------------------------------------
// Commands handling
//---------------------------------------------------------------------------

Adafruit_MotorShield AFMS = Adafruit_MotorShield();

Adafruit_DCMotor *leftMotor = AFMS.getMotor(3);
Adafruit_DCMotor *rightMotor = AFMS.getMotor(4);

uint8_t controllerMotorSpeed = 0;
bool isSpinningInPlace = false;
unsigned long lastPingMiliseconds = 0;

void stopPropultionMotor() {
  if ((controllerMotorSpeed == 0) && (isSpinningInPlace == false)) return;
  
  controllerMotorSpeed = 0;

  isSpinningInPlace = false;

  leftMotor->setSpeed(0);
  rightMotor->setSpeed(0);
}

void goForward(int motorSpeed) {
  if (motorSpeed == 0) {
    stopPropultionMotor();
  } else {
    isSpinningInPlace = false;
    controllerMotorSpeed = normalizeSpeed(motorSpeed);

    leftMotor->setSpeed(leftMotorSpeedForRequestedSpeed(controllerMotorSpeed));
    rightMotor->setSpeed(rightMotorSpeedForRequestedSpeed(controllerMotorSpeed));

    leftMotor->run(BACKWARD);
    rightMotor->run(BACKWARD);
  }
}

void goBackward(int motorSpeed) {
  if (motorSpeed == 0) {
    stopPropultionMotor();
  } else {
    isSpinningInPlace = false;
    controllerMotorSpeed = normalizeSpeed(motorSpeed);

    leftMotor->setSpeed(leftMotorSpeedForRequestedSpeed(controllerMotorSpeed));
    rightMotor->setSpeed(rightMotorSpeedForRequestedSpeed(controllerMotorSpeed));

    leftMotor->run(FORWARD);
    rightMotor->run(FORWARD);
  }
}

void goLeft() {
  if (controllerMotorSpeed > 0) {
    uint8_t leftSpeed = leftMotorSpeedForRequestedSpeed(controllerMotorSpeed);
    uint8_t rightSpeed = rightMotorSpeedForRequestedSpeed(controllerMotorSpeed);

    leftMotor->setSpeed((uint8_t)(leftSpeed * steeringSpeedAdjustment));
    rightMotor->setSpeed(rightSpeed);
  } else {
    isSpinningInPlace = true;
    leftMotor->setSpeed(PROPULTION_MOTOR_MIN_SPEED_TO_SPIN);
    rightMotor->setSpeed(PROPULTION_MOTOR_MIN_SPEED_TO_SPIN);

    leftMotor->run(FORWARD);
    rightMotor->run(BACKWARD);
  }
}

void goRight() {
  if (controllerMotorSpeed > 0) {
    uint8_t leftSpeed = leftMotorSpeedForRequestedSpeed(controllerMotorSpeed);
    uint8_t rightSpeed = rightMotorSpeedForRequestedSpeed(controllerMotorSpeed);

    leftMotor->setSpeed(leftSpeed);
    rightMotor->setSpeed((uint8_t)(rightSpeed * steeringSpeedAdjustment));
  } else {
    isSpinningInPlace = true;
    leftMotor->setSpeed(PROPULTION_MOTOR_MIN_SPEED_TO_SPIN);
    rightMotor->setSpeed(PROPULTION_MOTOR_MIN_SPEED_TO_SPIN);

    leftMotor->run(BACKWARD);
    rightMotor->run(FORWARD);
  }
}

void updateSpeed(int motorSpeed) {
  if (motorSpeed == 0) {
    stopPropultionMotor();
  } else {
    if (controllerMotorSpeed == 0) return;

    controllerMotorSpeed = normalizeSpeed(motorSpeed);

    leftMotor->setSpeed(leftMotorSpeedForRequestedSpeed(controllerMotorSpeed));
    rightMotor->setSpeed(rightMotorSpeedForRequestedSpeed(controllerMotorSpeed));    
  }
}

void resetSteering() {
  if (controllerMotorSpeed == 0) {
    stopPropultionMotor();
  } else {
    leftMotor->setSpeed(leftMotorSpeedForRequestedSpeed(controllerMotorSpeed));
    rightMotor->setSpeed(rightMotorSpeedForRequestedSpeed(controllerMotorSpeed));
  }
}

void updateSteeringBallance(uint8_t value) {
  float leftRatio = value / 255.0f;
  float rightRatio = (255 - value) / 255.0f;

  leftMotorPowerAndjustment = min(1.0f, leftRatio + 0.5f); // Add 0.5 to get close to 1 which is full power.
  rightMotorPowerAndjustment = min(1.0f, rightRatio + 0.5f);
}

void updateLastCommandTime() {
  lastPingMiliseconds = millis();
}

//---------------------------------------------------------------------------
// Command processing
//---------------------------------------------------------------------------

constexpr uint8_t COMMAND_BUFFER_SIZE = 2;
uint8_t commandBuffer[COMMAND_BUFFER_SIZE];
uint8_t commandByteIndex = 0;

void processCommand(uint8_t cmd, uint8_t value) {
  switch (cmd) {
    case COMMAND_FRAME_DELIMITER:
      // Compile-time guard to fail to build with "duplicate case value" if any command is ever assigned COMMAND_FRAME_DELIMITER (10).
      // COMMAND_FRAME_DELIMITER is reserved and cannot be used for a new command ID, to prevent command missinterpretations.
      break;

    case FORWARD_COMMAND:
      goForward(value);
      break;

    case BACKWARD_COMMAND:
      goBackward(value);
      break;

    case LEFT_COMMAND:
      if (value) {
        goLeft();
      } else {
        resetSteering();
      }
      break;

    case RIGHT_COMMAND:
      if (value) {
        goRight();
      } else {
        resetSteering();
      }
      break;

    case POWER_COMMAND:
      updateSpeed(value);
      break;

    case STEERING_ADJUSTMENT_COMMAND:
      updateSteeringBallance(value);
      break;

    case SOUND_COMMAND:
      playSoundCommand();
      break;

    case PING_COMMAND:
      updateLastCommandTime();
  }
}

bool isValidCommandId(uint8_t cmd) {
  if (cmd >= FORWARD_COMMAND && cmd < FUNCTIONAL_COMMAND_END_MARKER) 
    return true;
  if (cmd == PING_COMMAND)
    return true;

  if (cmd == COMMAND_FRAME_DELIMITER)
    return false;
  return false;
}

void resetCommandBuffer() {
  commandByteIndex = 0;
  memset(commandBuffer, 0, COMMAND_BUFFER_SIZE);      
}

void processIncomingCommand() {
  while (clientConnection && clientConnection.available()) {
    uint8_t ch = clientConnection.read();

    if (ch == COMMAND_FRAME_DELIMITER && commandByteIndex != 1) { // avoid reading a value (idx 1) as COMMAND_FRAME_DELIMITER
      if (commandByteIndex == COMMAND_BUFFER_SIZE && isValidCommandId(commandBuffer[0])) {
        processCommand(commandBuffer[0], commandBuffer[1]);
        updateLastCommandTime();
      }
      // Reset on every COMMAND_FRAME_DELIMITER so any short/corrupted fragment realigns immediately
      resetCommandBuffer();
    } else if (commandByteIndex < COMMAND_BUFFER_SIZE) {
      commandBuffer[commandByteIndex++] = ch;
    } else {
      // Received a 3rd non-newline byte (extra stray byte in stream):
      // slide the window left so the following [cmd, val, COMMAND_FRAME_DELIMITER] may still align
      commandBuffer[0] = commandBuffer[1];
      commandBuffer[1] = ch;
    }
  }
}

bool lastCommandExceededThreshold() {
  unsigned long crtMillis = millis();
  return ((crtMillis - lastPingMiliseconds) > PING_THRESHOLD);
}

//---------------------------------------------------------------------------
// Run loop
//---------------------------------------------------------------------------

void setup() {
  // Uncomment to enable serial
  Serial.begin(9600);

  // Pin setup
  setupPins();

  // Wi-Fi setup - initial without reboot
  setupWiFi(false);

  // MDNS setup
  enableMDNS();

  // Motor setup
  AFMS.begin();

  leftMotor->run(RELEASE);
  rightMotor->run(RELEASE);

  // Ready!
  playControllerReadySound();
}

void loop() {
  // Using this internal loop to allow the use of "continue"
  while (true) {
    // Advance any ongoing sound
    soundPlayer.update();

    // Light
    turnOnLightIfNecessary();

    // Check if the Wi-Fi module is still connected
    if (shouldRebootWiFi()) {
      stopPropultionMotor();
      playControllerDisconnectedSound();

      clientConnection = nullptr;
      clientWasDisconnected = true;

      setupWiFi(true);  // Force reboot of the device to properly reconnect
      enableMDNS();      

      playControllerReadySound();
    }

    // Wait for a client to connect
    if (!clientConnection) {

      mdns->update();

      clientConnection = communicationServer->available();

      // Client disconected -> stop the motors
      stopPropultionMotor();

      if (!clientWasDisconnected) {
        clientWasDisconnected = true;
        playControllerDisconnectedSound();
      }

      delay(TIME_BETWEEN_MDNS_UPDATES);
      continue;
    } else if (clientWasDisconnected) {
      clientWasDisconnected = false;
      resetCommandBuffer();      

      // Set start point for the time when the client connects.
      updateLastCommandTime();

      // Client is connected -> say hi!
      playSoundCommand();
    }

    // Client not responding -> stop the motors
    if (lastCommandExceededThreshold()) {

      stopPropultionMotor();

      clientConnection.close();
      clientConnection = nullptr;  // Nullifying this should not cause a leak because the owner is the server.
      clientWasDisconnected = true;

      playControllerDisconnectedSound();
      continue;
    }

    // Read the available commands
    if (clientConnection.available()) {
      processIncomingCommand();
    }
  }
}
