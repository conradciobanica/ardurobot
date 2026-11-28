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

// Secrets
#if __has_include("secrets.h")
  #include "secrets.h"
#else
  #error "Missing secrets.h — copy secrets.example.h to secrets.h and add your Wi-Fi credentials."
#endif

//---------------------------------------------------------------------------
// Wi-Fi Configuration
//---------------------------------------------------------------------------

#define ADAFRUIT_CC3000_IRQ   3
#define ADAFRUIT_CC3000_VBAT  5
#define ADAFRUIT_CC3000_CS    10

#define TCP_LISTEN_PORT            23
#define TIME_BETWEEN_READ_POOLS    200  // ms
#define TIME_BETWEEN_MDNS_UPDATES  50   // ms

#define MDNS_NAME             "arduino_robot"


//---------------------------------------------------------------------------
// Propultion Motor Limits
//---------------------------------------------------------------------------

#define PROPULTION_MOTOR_MIN_SPEED_TO_SPIN 50
#define PROPULTION_MOTOR_MAX_SPEED_TO_SPIN 255

//---------------------------------------------------------------------------
// Control commands
//---------------------------------------------------------------------------

typedef enum ControllerCommands {
  FORWARD_COMMAND             = 1,
  BACKWARD_COMMAND            = 2,
  LEFT_COMMAND                = 3,
  RIGHT_COMMAND               = 4,
  
  POWER_COMMAND               = 5,
  STEERING_ADJUSTMENT_COMMAND = 6,    
  
  SOUND_COMMAND               = 7,   // Play a predefined sound      
  
  PING_COMMAND                = 200  // Controller ping to know if the controller is still connected
};


#define PING_THRESHOLD 6000 // 6 seconds

//---------------------------------------------------------------------------
// PIN Defines
//---------------------------------------------------------------------------

#define SOUND_PIN               30 // The pin the Piezo is connected to
#define LIGHT_SENSOR_INPUT_PIN  A8 // The analog input pin for the light sensor
#define FRONT_LIGHT_OUTPUT_PIN  31 // The pin which lights the front led

void setupPins()
{
  pinMode(FRONT_LIGHT_OUTPUT_PIN, OUTPUT);
}

//---------------------------------------------------------------------------
// Wi-Fi Setup
//---------------------------------------------------------------------------

Adafruit_CC3000 *cc3000;
Adafruit_CC3000_Server *communicationServer;
Adafruit_CC3000_ClientRef clientConnection = NULL;

MDNSResponder *mdns;

void setupWiFi(bool reboot)
{     
  // Reebot does not seem to properly restart the device.
  if (reboot) {    
    if (Serial) {
      Serial.println("Prepare to reboot Wi-Fi");
    }
      
     cc3000 -> reboot();
   
     if (!cc3000 -> connectToAP(WLAN_SSID, WLAN_PASS, WLAN_SECURITY)) {
       while(1);
     }
      
     while (!cc3000 -> checkDHCP()) {                    
        delay(500);
     }  
      
    if (Serial) {      
      Serial.println("Wi-Fi reboot done.");                
    }
    return;
  }
    
  // Create the handler on demand.  
  if (!cc3000) {
    cc3000 = new Adafruit_CC3000(ADAFRUIT_CC3000_CS, ADAFRUIT_CC3000_IRQ, ADAFRUIT_CC3000_VBAT, SPI_CLOCK_DIVIDER);
    communicationServer = new Adafruit_CC3000_Server(TCP_LISTEN_PORT);           
  }
  
  if (!cc3000 -> begin()) {
    while(1);
  }  
  
  if (!cc3000 -> connectToAP(WLAN_SSID, WLAN_PASS, WLAN_SECURITY)) {
    while(1);
  }
     
  while (!cc3000 -> checkDHCP()) {
    delay(500);
  }  
  
  communicationServer -> begin();  
}

void enableMDNS()
{  
  if (!mdns) {
    mdns = new MDNSResponder();
  }
  
  if (!mdns -> begin(MDNS_NAME, *cc3000)) {
    if (Serial) {
      Serial.println("Error in starting MDNS");
    }
  }  
}

//---------------------------------------------------------------------------
// Motor helpers processing
//---------------------------------------------------------------------------

float leftEnginePowerAndjustment = 0;
float rightEnginePowerAndjustment = 0;

float steeringSpeedAdjustment = 0.7f;

uint8_t normalizeSpeed(uint8_t inSpeed)
{
  inSpeed = min(255, inSpeed);
  inSpeed = max(PROPULTION_MOTOR_MIN_SPEED_TO_SPIN, inSpeed);  
  
  return inSpeed;
}

uint8_t leftMotorSpeedForRequestedSpeed(uint8_t requestedSpeed)
{
  if (!leftEnginePowerAndjustment) {
    return requestedSpeed;
  }
  
  return requestedSpeed * leftEnginePowerAndjustment;
}

uint8_t rightMotorSpeedForRequestedSpeed(uint8_t requestedSpeed)
{
  if (!rightEnginePowerAndjustment) {
    return requestedSpeed;
  }
  
  return requestedSpeed * rightEnginePowerAndjustment;
}

//---------------------------------------------------------------------------
// Light
//---------------------------------------------------------------------------

bool frontLightOn = false;

void turnOnLightIfNecessary()
{
  int photocellReading = analogRead(LIGHT_SENSOR_INPUT_PIN);  
  if (photocellReading < 384) {    
     if (!frontLightOn) {
      digitalWrite(FRONT_LIGHT_OUTPUT_PIN, HIGH);
      frontLightOn = true;    
     }
  } 
  else {
    if (frontLightOn) {
      digitalWrite(FRONT_LIGHT_OUTPUT_PIN, LOW);    
      frontLightOn = false;
    }
  }
}

//---------------------------------------------------------------------------
// Sound
//---------------------------------------------------------------------------

void playControllerReadySound()
{
  tone(SOUND_PIN, 440, 200);
  delay(200);

  tone(SOUND_PIN, 494, 500);
  delay(500);

  tone(SOUND_PIN, 523, 500);
  delay(500);

  noTone(SOUND_PIN);
}

void playControllerDisconnectedSound()
{
  tone(SOUND_PIN, 440, 1000);
  delay(1000);

  noTone(SOUND_PIN);
}

void playSoundCommand()
{
  tone(SOUND_PIN, 523, 200);
  delay(200);

  tone(SOUND_PIN, 494, 200);
  delay(200);

  tone(SOUND_PIN, 523, 200);
  delay(200);

  noTone(SOUND_PIN);  
}

//---------------------------------------------------------------------------
// Commands handling
//---------------------------------------------------------------------------

Adafruit_MotorShield AFMS = Adafruit_MotorShield(); 

Adafruit_DCMotor *leftMotor = AFMS.getMotor(3);
Adafruit_DCMotor *rightMotor = AFMS.getMotor(4);

uint8_t controllerMotorSpeed;

bool isSpinningInPlace = false;

unsigned long lastPingMiliseconds = 0;

void stopPropultionMotor()
{   
  if (!controllerMotorSpeed && !isSpinningInPlace) return;  
  controllerMotorSpeed = 0;

  isSpinningInPlace = false;

  leftMotor->setSpeed(0);
  rightMotor->setSpeed(0);     
}

void goForward(int motorSpeed)
{          
  if (motorSpeed == 0) {
    stopPropultionMotor();
  }
  else {    
    isSpinningInPlace = false;
    controllerMotorSpeed = normalizeSpeed(motorSpeed);
            
    leftMotor->setSpeed(leftMotorSpeedForRequestedSpeed(controllerMotorSpeed));
    rightMotor->setSpeed(rightMotorSpeedForRequestedSpeed(controllerMotorSpeed));  
  
    leftMotor->run(BACKWARD);
    rightMotor->run(BACKWARD);    
  }      
}

void goBackward(int motorSpeed)
{  
  if (motorSpeed == 0) {
    stopPropultionMotor();
  }
  else {    
    isSpinningInPlace = false;
    controllerMotorSpeed = normalizeSpeed(motorSpeed);
            
    leftMotor->setSpeed(leftMotorSpeedForRequestedSpeed(controllerMotorSpeed));
    rightMotor->setSpeed(rightMotorSpeedForRequestedSpeed(controllerMotorSpeed));  
  
    leftMotor->run(FORWARD);
    rightMotor->run(FORWARD);    
  }      
}

void goLeft()
{
  if (controllerMotorSpeed) {    
    uint8_t leftSpeed = leftMotorSpeedForRequestedSpeed(controllerMotorSpeed);
    uint8_t rightSpeed = rightMotorSpeedForRequestedSpeed(controllerMotorSpeed);  
        
    leftMotor->setSpeed((uint8_t)(leftSpeed * steeringSpeedAdjustment));        
    rightMotor->setSpeed(rightSpeed);                        
  }
  else {            
    isSpinningInPlace = true;
    leftMotor->setSpeed(PROPULTION_MOTOR_MIN_SPEED_TO_SPIN);        
    rightMotor->setSpeed(PROPULTION_MOTOR_MIN_SPEED_TO_SPIN);                        
            
    leftMotor->run(FORWARD);
    rightMotor->run(BACKWARD);          
  }  
}

void goRight()
{  
  if (controllerMotorSpeed) {
    uint8_t leftSpeed = leftMotorSpeedForRequestedSpeed(controllerMotorSpeed);
    uint8_t rightSpeed = rightMotorSpeedForRequestedSpeed(controllerMotorSpeed);  
        
    leftMotor->setSpeed(leftSpeed);                                
    rightMotor->setSpeed((uint8_t)(rightSpeed * steeringSpeedAdjustment));        
  }
  else {            
    isSpinningInPlace = true;
    leftMotor->setSpeed(PROPULTION_MOTOR_MIN_SPEED_TO_SPIN);        
    rightMotor->setSpeed(PROPULTION_MOTOR_MIN_SPEED_TO_SPIN);                        
            
    leftMotor->run(BACKWARD);
    rightMotor->run(FORWARD);          
  }  
}

void updateSpeed(int motorSpeed)
{
  if (motorSpeed == 0) {
    stopPropultionMotor();
  }  
  else {      
    if (!controllerMotorSpeed) return;
    
    controllerMotorSpeed = motorSpeed;    
                
    leftMotor->setSpeed(controllerMotorSpeed);
    rightMotor->setSpeed(controllerMotorSpeed);      
  }
}

void resetSteering()
{
  if (!controllerMotorSpeed) {
    stopPropultionMotor();
  }
  else {
    leftMotor->setSpeed(leftMotorSpeedForRequestedSpeed(controllerMotorSpeed));
    rightMotor->setSpeed(rightMotorSpeedForRequestedSpeed(controllerMotorSpeed));  
  }
}

void updateSteeringBallance(uint8_t value)
{
  value = normalizeSpeed(value);
  
  int leftEnginePower = value;
  int rightRigthPower = 255 - value;

  leftEnginePowerAndjustment = leftEnginePower / 255. + 0.5; // to get close to 1 which is full power.
  rightEnginePowerAndjustment = rightRigthPower / 255. + 0.5; // to get close to 1 which is full power.  
}

void updateLastCommandTime()
{
  lastPingMiliseconds = millis();
}

//---------------------------------------------------------------------------
// Command processing
//---------------------------------------------------------------------------

#define COMMAND_BUFFER_SIZE 3
uint8_t commandBuffer[COMMAND_BUFFER_SIZE];

void processCommand(uint8_t cmd, uint8_t value)
{      
  switch(cmd) {
    
    case FORWARD_COMMAND:
      goForward(value);
      break;
    
    case BACKWARD_COMMAND:
      goBackward(value);    
      break;
    
    case LEFT_COMMAND:
      if (value) {
        goLeft();
      }
      else {
        resetSteering();
      }
      break;
    
    case RIGHT_COMMAND:
      if (value) {
        goRight();
      }
      else {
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

void resetCommandBuffer()
{
  memset(commandBuffer, 0, COMMAND_BUFFER_SIZE);
}

void readCommandBuffer()
{
  int crtByte = 0;            
  while (crtByte < 3) {                  
    if(clientConnection.available()) {
      uint8_t ch = clientConnection.read();
      commandBuffer[crtByte] = ch;          
      ++crtByte;
    }
  }    
}

bool commandBufferHasValidCommand()
{
  return  commandBuffer[2] == '\n' &&  commandBuffer[0] >= FORWARD_COMMAND && commandBuffer[0] <= PING_COMMAND;  
}

bool lastCommandExceededThreshold()
{
  unsigned long crtMillis = millis();
  return ((crtMillis - lastPingMiliseconds) > PING_THRESHOLD);
}
 
//---------------------------------------------------------------------------
// Run loop
//---------------------------------------------------------------------------

void setup() 
{      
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


bool clientWasDisconnected = true;

void loop() 
{       
  // Using this internal loop to allow the use of "continue"
  while (true) {    
    
    // Light
    turnOnLightIfNecessary();
                
    // Check if the Wi-Fi module is still connected
    if (cc3000 -> getStatus() != STATUS_CONNECTED) {
      
      playControllerDisconnectedSound();              
      
      clientConnection = NULL;
      clientWasDisconnected = true;      
      
      setupWiFi(true); // Force reboot of the device to properly reconnect
      
      playControllerReadySound();     
    }
        
    // Wait for a client to connect
    if (!clientConnection) {          
      
      mdns -> update();        
      
      clientConnection = communicationServer -> available();
    
      // Client disconected -> stop the engines                
      stopPropultionMotor();
        
      if (!clientWasDisconnected) {
        clientWasDisconnected = true;
        playControllerDisconnectedSound();        
      }
        
      delay(TIME_BETWEEN_MDNS_UPDATES);    
      continue;
    }    
    else if (clientWasDisconnected) {
        
        clientWasDisconnected = false;
        
        // Set start point for the time when the client connects.    
        updateLastCommandTime();
    
        // Client is connected -> say hi!
        playSoundCommand();        
    }

    // Client not responding -> stop the engines          
    if (lastCommandExceededThreshold()) {
      
        stopPropultionMotor();
        
        clientConnection = NULL; // Nullifying this should not cause a leak because the owner is the server.                       
        clientWasDisconnected = true;   
        
        playControllerDisconnectedSound();        
        continue;
    }
                                        
    // Check for available data                                                    
    if (!clientConnection.available()) {                   
       delay(TIME_BETWEEN_READ_POOLS);
       continue;      
    } 
        
    // Read command
    readCommandBuffer();            
    if (commandBufferHasValidCommand()) {
      processCommand(commandBuffer[0], commandBuffer[1]);       
      updateLastCommandTime();
    }
    resetCommandBuffer();                                           
  }  
}
