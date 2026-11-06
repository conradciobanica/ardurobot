//
//  ArduinoWiFiController
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import Foundation
import UIKit


class MainViewController: UIViewController, PopoverViewDelegate, PowerSliderViewDelegate, MCConnectionDelegate, CameraConnectionDelegate {

    private var steeringAdjustmentPowerView: PowerSliderView?
    private var enginePowerView: PowerSliderView?
    private var logsView: LogsView?
    
    private var currentSteeringAdjustmentValue:Float?
    private var currentEnginePower: CUnsignedChar?
    
    private var logBuffer: String?
    
    private var mcConnection: MCConnection?
    private var cameraConnection: CameraConnection?
    
    @IBOutlet var cameraImageView: UIImageView?
    @IBOutlet var steeringAdjustmentButton: UIButton?
    @IBOutlet var enginePowerAdjustmentButton: UIButton?
    @IBOutlet var logsButton: UIButton?
    
    
    override func viewDidLoad() {
        
        super.viewDidLoad()
        
        self.loadSavedSettings()
        self.configureMCConnection()
        self.startMDNSScanning()
        
        self.logBuffer = String()
    }

    // Forward
    
    @IBAction func forwardButtonPressed(sender: UIButton) {
        let command = MCConnectionCommands.forwardCommandWithValue(self.currentEnginePower!)
        self.mcConnection?.sendCommand(command)
    }
    
    @IBAction func forwardButtonReleased(sender: UIButton) {
        let command = MCConnectionCommands.forwardCommandWithValue(0)
        self.mcConnection?.sendCommand(command)
    }
    
    // Backward
    
    @IBAction func backwardButtonPressed(sender: UIButton) {
        let command = MCConnectionCommands.backwardCommandWithValue(self.currentEnginePower!)
        self.mcConnection?.sendCommand(command)
    }
    
    @IBAction func backwardButtonReleased(sender: UIButton) {
        let command = MCConnectionCommands.backwardCommandWithValue(0)
        self.mcConnection?.sendCommand(command)
    }
    
    // Left

    @IBAction func leftButtonPressed(sender: UIButton) {
        let command = MCConnectionCommands.leftCommandWithValue(1)
        self.mcConnection?.sendCommand(command)
    }
    
    @IBAction func leftButtonReleased(sender: UIButton) {
        let command = MCConnectionCommands.leftCommandWithValue(0)
        self.mcConnection?.sendCommand(command)
    }

    // Right
    
    @IBAction func rightButtonPressed(sender: UIButton) {
        let command = MCConnectionCommands.rightCommandWithValue(1)
        self.mcConnection?.sendCommand(command)
    }
    
    @IBAction func rightButtonReleased(sender: UIButton) {
        let command = MCConnectionCommands.rightCommandWithValue(0)
        self.mcConnection?.sendCommand(command)
    }
    
    // Say Hi
    
    @IBAction func sayHiButtonPressed(sender: UIButton) {
        let command = MCConnectionCommands.soundCommand()
        self.mcConnection?.sendCommand(command)
    }
    
    // Bottom button actions
    
    @IBAction func steeringButtonPressed(sender: UIButton) {
        let x = self.steeringAdjustmentButton!.center.x
        let y = self.steeringAdjustmentButton!.frame.origin.y + self.steeringAdjustmentButton!.superview!.frame.origin.y
        let point = CGPoint(x:x, y:y)
        
        self.steeringAdjustmentPowerView = (NSBundle.mainBundle().loadNibNamed("PowerSliderView", owner: self, options:nil).last) as? PowerSliderView
        self.steeringAdjustmentPowerView!.delegate = self
        
        let fltSteeringAdjustment = Float(self.currentSteeringAdjustmentValue!)
        self.steeringAdjustmentPowerView!.slider.value = fltSteeringAdjustment
        
        PopoverView.showPopoverAtPoint(point, inView: self.view!, withContentView:self.steeringAdjustmentPowerView , delegate: self)
    }
    
    @IBAction func enginePowerButtonPressed(sender: UIButton) {

        let x = self.enginePowerAdjustmentButton!.center.x
        let y = self.enginePowerAdjustmentButton!.frame.origin.y + self.enginePowerAdjustmentButton!.superview!.frame.origin.y
        let point = CGPoint(x:x, y:y)
        
        self.enginePowerView = (NSBundle.mainBundle().loadNibNamed("PowerSliderView", owner: self, options:nil).last) as? PowerSliderView
        self.enginePowerView!.delegate = self
        
        if self.currentEnginePower != nil {
            let fltEnginePower = Float(self.currentEnginePower!)
            self.enginePowerView!.slider.value = fltEnginePower / 255.0
        }
        else {
            self.enginePowerView!.slider.value = 0.5
        }
        
        PopoverView.showPopoverAtPoint(point, inView: self.view!, withContentView:self.enginePowerView , delegate: self)
    }
    
    @IBAction func logsButtonPressed(sender: UIButton) {
     
        let x = self.logsButton!.center.x
        let y = self.logsButton!.frame.origin.y + self.logsButton!.superview!.frame.origin.y
        let point = CGPoint(x:x, y:y)
        
        self.logsView = (NSBundle.mainBundle().loadNibNamed("LogsView", owner: self, options:nil).last) as? LogsView
        self.logsView!.logsTextView.text = self.logBuffer
        
        PopoverView.showPopoverAtPoint(point, inView: self.view, withContentView:self.logsView, delegate: self)
    }

    // Logs
    
    private func logMessage(message: String) {
        // TODO: Optimise this
        self.logBuffer! += message
        self.logsView?.logsTextView!.text = self.logBuffer
    }
    
    // Connection handling

    private func configureMCConnection() {
        
        if (self.mcConnection != nil) {
            return
        }
        
        self.mcConnection = MCConnection()
        self.mcConnection!.delegate = self
        
        self.mcConnection!.connect()
    }
    
    private func disconnectMCConnection() {
        self.mcConnection!.disconnect()
    }
    
    // MCConnectionDelegate
    
    func mcConnection(sender: MCConnection!, didDisconnectWithError error: NSError!) {
        let errorMessage = "Controller error: " + error.localizedDescription
        self.logMessage(errorMessage)
    }
    
    func mcConnectionDelegateDidConnect(sender: MCConnection!) {
        self.logMessage("Controller connected!")
        self.powerSliderView(self.enginePowerView, didChangeValue: 0.5)
    }
    
    // Camera connection
    
    private func startMDNSScanning() {
        
        if (self.cameraConnection != nil) {
            return
        }
        
        self.cameraConnection = CameraConnection()
        self.cameraConnection!.delegate = self
        
        self.cameraConnection!.startScanningForCamera()
    }
    
    
    // CameraConnectionDelegate
    
    func cameraConnection(cameraConnection: CameraConnection!, didFailToConnectWithError error: NSError!) {
        self.logMessage(error.localizedDescription)
    }
    
    func cameraConnection(cameraConnection: CameraConnection!, didReceiveFrame frame: UIImage!) {
        if (self.cameraImageView!.image != nil) {
            self.logMessage("Connected to camera.")
        }
        self.cameraImageView!.image = frame
    }
    
    func cameraConnectionDidFindCamera(cameraConnection: CameraConnection!) {
        self.logMessage("Connecting to camera...")
    }
    
    
    // Popover view delegate
    
    func popoverView(popoverView: PopoverView!, didSelectItemAtIndex index: Int) {}
    func popoverViewDidDismiss(popoverView: PopoverView!) {}
    
    
    // PowerSliderViewDelegate
    
    func powerSliderView(view: PowerSliderView!, didChangeValue value: CGFloat) {
       
        let val: CUnsignedChar  = CUnsignedChar(value * 255)
        
        if view === self.steeringAdjustmentPowerView {
            self.savePowerAdjustment(Float(value))
            
            self.currentSteeringAdjustmentValue = Float(value)
            let command = MCConnectionCommands.powerCommandWithValue(val)
            self.mcConnection!.sendCommand(command)
        }
        else if view === self.enginePowerView {

            self.currentEnginePower = val
            let command = MCConnectionCommands.powerCommandWithValue(val)
            self.mcConnection!.sendCommand(command)
        }
    }

    // TODO: Move to a sepparate controller
    //  Settings persistency

    
    private func savePowerAdjustment(value: Float) {
        NSUserDefaults.standardUserDefaults().setObject(value, forKey: "SteeringAdjustment")
    }
    
    private func loadSavedPowerAdjustment() -> Float {
        
        let savedPowerAdjustment: Float? = NSUserDefaults.standardUserDefaults().objectForKey("SteeringAdjustment") as? Float
        
        if (savedPowerAdjustment != nil) {
            return savedPowerAdjustment!
        }
        return 0
    }
    
    private func loadSavedSettings() {
        var powerAdjustment = self.loadSavedPowerAdjustment()
        if powerAdjustment == 0 {
            powerAdjustment = 0.5
        }

        self.currentSteeringAdjustmentValue = Float(powerAdjustment)
    }
}

