//
//  ArduinoWiFiController
//  Copyright (c) 2015 Conrad Ciobanica. All rights reserved.
//

#import <netinet/in.h>
#import <arpa/inet.h>

#import "ViewController.h"
#import "MCConnection.h"
#import "MCConnectionCommands.h"
#import "CameraConnection.h"
#import "PopoverView.h"
#import "PowerSliderView.h"
#import "LogsView.h"


@interface ViewController () <MCConnectionDelegate, CameraConnectionDelegate, PopoverViewDelegate, PowerSliderViewDelegate>

@property (nonatomic, strong) IBOutlet UIImageView  *cameraImageView;

@property (nonatomic, strong) PowerSliderView       *steeringAdjustmentPowerView;
@property (nonatomic, strong) IBOutlet UIButton     *steeringAdjustmentButton;
@property (nonatomic, assign) float                 currentSteeringAdjustmentValue;

@property (nonatomic, strong) PowerSliderView       *enginePowerView;
@property (nonatomic, strong) IBOutlet UIButton     *enginePowerAdjustmentButton;
@property (nonatomic, assign) float                 currentEnginePower;

@property (nonatomic, strong) LogsView              *logsView;
@property (nonatomic, strong) IBOutlet UIButton     *logsButton;
@property (nonatomic, strong) NSMutableString       *logBuffer;

@property (nonatomic, strong) MCConnection          *mcConnection;
@property (nonatomic, strong) CameraConnection      *cameraConnection;

@end


@implementation ViewController

#pragma mark - View lifecycle

- (void)viewDidLoad
{
    [super viewDidLoad];

    [self loadSavedSettings];
    
    [self configureMCConnection];
    [self startMDNSScanning];
    
    //TODO: Fix this
    self.logBuffer = [[NSMutableString alloc] init];
}

#pragma mark - Actions

- (IBAction)forwardButtonPressed:(id)sender
{
    unsigned char powerValue = self.currentEnginePower;

    NSData *command = [MCConnectionCommands forwardCommandWithValue:powerValue];
    [self.mcConnection sendCommand:command];
}

- (IBAction)forwardButtonReleased:(id)sender
{
    NSData *command = [MCConnectionCommands forwardCommandWithValue:0];
    [self.mcConnection sendCommand:command];
}

- (IBAction)backwardButtonPressed:(id)sender
{
    unsigned char powerValue = self.currentEnginePower;
    
    NSData *command = [MCConnectionCommands backwardCommandWithValue:powerValue];
    [self.mcConnection sendCommand:command];
}

- (IBAction)backwardButtonReleased:(id)sender
{
    NSData *command = [MCConnectionCommands backwardCommandWithValue:0];
    [self.mcConnection sendCommand:command];
}

- (IBAction)leftButtonPressed:(id)sender
{
    NSData *command = [MCConnectionCommands leftCommandWithValue:1];
    [self.mcConnection sendCommand:command];
}

- (IBAction)leftButtonReleased:(id)sender
{
    NSData *command = [MCConnectionCommands leftCommandWithValue:0];
    [self.mcConnection sendCommand:command];
}

- (IBAction)rightButtonPressed:(id)sender
{
    NSData *command = [MCConnectionCommands rightCommandWithValue:1];
    [self.mcConnection sendCommand:command];
}

- (IBAction)rightButtonReleased:(id)sender
{
    NSData *command = [MCConnectionCommands rightCommandWithValue:0];
    [self.mcConnection sendCommand:command];
}

- (IBAction)sayHiButtonPressed:(id)sender
{
    NSData *command = [MCConnectionCommands soundCommand];
    [self.mcConnection sendCommand:command];
}


#pragma mark - Bottom button actions

- (IBAction)steeringButtonPressed:(id)sender
{
    CGPoint point = CGPointMake(self.steeringAdjustmentButton.center.x, self.steeringAdjustmentButton.frame.origin.y + self.steeringAdjustmentButton.superview.frame.origin.y);
    
    self.steeringAdjustmentPowerView = [[[NSBundle mainBundle] loadNibNamed:@"PowerSliderView" owner:self options:nil]lastObject];
    self.steeringAdjustmentPowerView.delegate = self;
    
    [PopoverView showPopoverAtPoint:point inView:self.view withContentView:self.steeringAdjustmentPowerView delegate:self];
}

- (IBAction)enginePowerButtonPressed:(id)sender
{
    CGPoint point = CGPointMake(self.enginePowerAdjustmentButton.center.x, self.enginePowerAdjustmentButton.frame.origin.y + self.enginePowerAdjustmentButton.superview.frame.origin.y);
    
    self.enginePowerView = [[[NSBundle mainBundle] loadNibNamed:@"PowerSliderView" owner:self options:nil]lastObject];
    self.enginePowerView.delegate = self;
    self.enginePowerView.slider.value = self.currentEnginePower / 255.;
    
    [PopoverView showPopoverAtPoint:point inView:self.view withContentView:self.enginePowerView delegate:self];
}

- (IBAction)logsButtonPressed:(id)sender
{
    CGPoint point = CGPointMake(self.logsButton.center.x, self.logsButton.frame.origin.y + self.logsButton.superview.frame.origin.y);
    
    self.logsView = [[[NSBundle mainBundle] loadNibNamed:@"LogsView" owner:self options:nil]lastObject];
    self.logsView.logsTextView.text = self.logBuffer;
    
    [PopoverView showPopoverAtPoint:point inView:self.view withContentView:self.logsView delegate:self];
}


#pragma mark - Logging

- (void)logMessage:(NSString *)message
{
    // TODO: Optimise this
    [self.logBuffer appendFormat:@"%@\n", message];
    if (self.logsView) {
        self.logsView.logsTextView.text = self.logBuffer;
    }
}


#pragma mark - Connection handling

- (void)configureMCConnection
{
    if (!self.mcConnection) {
        self.mcConnection = [[MCConnection alloc] init];
        self.mcConnection.delegate = self;
    }
    
    [self.mcConnection connect];
}

- (void)disconnectMCConnection
{
    [self.mcConnection disconnect];
}


#pragma mark - MCConnectionDelegate

- (void)mcConnectionDelegateDidConnect:(MCConnection *)sender
{
    [self logMessage:@"Controller connected!"];
    [self powerSliderView:self.enginePowerView didChangeValue:0.5];
}

- (void)mcConnection:(MCConnection *)sender didDisconnectWithError:(NSError *)error
{
    if (error) {
        NSString *errorMessage = [NSString stringWithFormat:@"Controller error: %@", [error localizedDescription]];
        [self logMessage:errorMessage];
    }
}


#pragma mark - Camera connection

- (void)startMDNSScanning
{
    if (!self.cameraConnection) {
        self.cameraConnection = [[CameraConnection alloc] init];
        self.cameraConnection.delegate = self;
    }
    
    [self.cameraConnection startScanningForCamera];
}


#pragma mark - CameraConnectionDelegate

- (void)cameraConnectionDidFindCamera:(CameraConnection *)cameraConnection
{
    [self logMessage:@"Connecting to camera..."];
}

- (void)cameraConnection:(CameraConnection *)cameraConnection didReceiveFrame:(UIImage *)frame
{
    if (!self.cameraImageView.image) {
        [self logMessage:@"Connected to camera."];
    }
    
    self.cameraImageView.image = frame;
}

- (void)cameraConnection:(CameraConnection *)cameraConnection didFailToConnectWithError:(NSError *)error
{
    [self logMessage:error.localizedDescription];
}


#pragma mark - PowerSliderViewDelegate

- (void)powerSliderView:(PowerSliderView *)view didChangeValue:(CGFloat)value
{
    if (view == self.steeringAdjustmentPowerView) {
        
        [self savePowerAdjustment:value];
        
        unsigned char val = value * 255;
        
        NSData *command = [MCConnectionCommands steeringCommandWithValue:val];
        [self.mcConnection sendCommand:command];
    }
    else if (view == self.enginePowerView) {
        
        unsigned char val = value * 255;
        self.currentEnginePower = val;
        
        NSData *command = [MCConnectionCommands powerCommandWithValue:val];
        [self.mcConnection sendCommand:command];
    }
}


// TODO: Move to a sepparate controller

#pragma mark - Settings persistency

- (void)savePowerAdjustment:(float)value
{
    [[NSUserDefaults standardUserDefaults] setObject:@(value) forKey:@"SteeringAdjustment"];
}

- (float)loadSavedPowerAdjustment
{
    return [[[NSUserDefaults standardUserDefaults] objectForKey:@"SteeringAdjustment"] floatValue];
}

- (void)loadSavedSettings
{
    float powerAdjustment = [self loadSavedPowerAdjustment];
    if (!powerAdjustment) {
        powerAdjustment = 0.5;
    }
    
    self.currentEnginePower = 0.5 * 255;
    
    self.currentSteeringAdjustmentValue = powerAdjustment;
}

@end
