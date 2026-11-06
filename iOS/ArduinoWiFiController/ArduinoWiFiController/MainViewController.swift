//
//  ArduinoWiFiController
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import Foundation
import UIKit


class MainViewController: UIViewController, @preconcurrency PopoverViewDelegate, @preconcurrency PowerSliderViewDelegate, @preconcurrency MCConnectionDelegate, @preconcurrency CameraConnectionDelegate {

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
    
    @IBAction func forwardButtonPressed(_ sender: UIButton) {
        let command = MCConnectionCommands.forwardCommand(withValue: self.currentEnginePower!)
        self.mcConnection?.sendCommand(command)
    }
    
    @IBAction func forwardButtonReleased(_ sender: UIButton) {
        let command = MCConnectionCommands.forwardCommand(withValue: 0)
        self.mcConnection?.sendCommand(command)
    }
    
    // Backward
    
    @IBAction func backwardButtonPressed(_ sender: UIButton) {
        let command = MCConnectionCommands.backwardCommand(withValue: self.currentEnginePower!)
        self.mcConnection?.sendCommand(command)
    }
    
    @IBAction func backwardButtonReleased(_ sender: UIButton) {
        let command = MCConnectionCommands.backwardCommand(withValue: 0)
        self.mcConnection?.sendCommand(command)
    }
    
    // Left

    @IBAction func leftButtonPressed(_ sender: UIButton) {
        let command = MCConnectionCommands.leftCommand(withValue: 1)
        self.mcConnection?.sendCommand(command)
    }
    
    @IBAction func leftButtonReleased(_ sender: UIButton) {
        let command = MCConnectionCommands.leftCommand(withValue: 0)
        self.mcConnection?.sendCommand(command)
    }

    // Right
    
    @IBAction func rightButtonPressed(_ sender: UIButton) {
        let command = MCConnectionCommands.rightCommand(withValue: 1)
        self.mcConnection?.sendCommand(command)
    }
    
    @IBAction func rightButtonReleased(_ sender: UIButton) {
        let command = MCConnectionCommands.rightCommand(withValue: 0)
        self.mcConnection?.sendCommand(command)
    }
    
    // Say Hi
    
    @IBAction func sayHiButtonPressed(_ sender: UIButton) {
        let command = MCConnectionCommands.soundCommand()
        self.mcConnection?.sendCommand(command)
    }
    
    // Bottom button actions
    
    @IBAction func steeringButtonPressed(_ sender: UIButton) {
        let x = self.steeringAdjustmentButton!.center.x
        let y = self.steeringAdjustmentButton!.frame.origin.y + self.steeringAdjustmentButton!.superview!.frame.origin.y
        let point = CGPoint(x:x, y:y)
        
        self.steeringAdjustmentPowerView = (Bundle.main.loadNibNamed("PowerSliderView", owner: self, options:nil)?.last) as? PowerSliderView
        self.steeringAdjustmentPowerView!.delegate = self
        
        let fltSteeringAdjustment = Float(self.currentSteeringAdjustmentValue!)
        self.steeringAdjustmentPowerView!.slider.value = fltSteeringAdjustment
        
        PopoverView.showPopover(at: point, in: self.view!, withContentView:self.steeringAdjustmentPowerView , delegate: self)
    }
    
    @IBAction func enginePowerButtonPressed(_ sender: UIButton) {

        let x = self.enginePowerAdjustmentButton!.center.x
        let y = self.enginePowerAdjustmentButton!.frame.origin.y + self.enginePowerAdjustmentButton!.superview!.frame.origin.y
        let point = CGPoint(x:x, y:y)
        
        self.enginePowerView = (Bundle.main.loadNibNamed("PowerSliderView", owner: self, options:nil)?.last) as? PowerSliderView
        self.enginePowerView!.delegate = self
        
        if self.currentEnginePower != nil {
            let fltEnginePower = Float(self.currentEnginePower!)
            self.enginePowerView!.slider.value = fltEnginePower / 255.0
        }
        else {
            self.enginePowerView!.slider.value = 0.5
        }
        
        PopoverView.showPopover(at: point, in: self.view!, withContentView:self.enginePowerView , delegate: self)
    }
    
    @IBAction func logsButtonPressed(_ sender: UIButton) {
     
        let x = self.logsButton!.center.x
        let y = self.logsButton!.frame.origin.y + self.logsButton!.superview!.frame.origin.y
        let point = CGPoint(x:x, y:y)
        
        self.logsView = (Bundle.main.loadNibNamed("LogsView", owner: self, options:nil)?.last) as? LogsView
        self.logsView!.logsTextView.text = self.logBuffer
        
        PopoverView.showPopover(at: point, in: self.view, withContentView:self.logsView, delegate: self)
    }

    // Logs
    
    private func logMessage(_ message: String) {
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
    
    func mcConnection(_ sender: MCConnection!, didDisconnectWithError error: Error!) {
        let errorMessage = "Controller error: " + error.localizedDescription
        self.logMessage(errorMessage)
    }
    
    func mcConnectionDelegateDidConnect(_ sender: MCConnection!) {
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
    
    func cameraConnection(_ cameraConnection: CameraConnection!, didFailToConnectWithError error: Error!) {
        self.logMessage(error.localizedDescription)
    }
    
    func cameraConnection(_ cameraConnection: CameraConnection!, didReceiveFrame frame: UIImage!) {
        if (self.cameraImageView!.image != nil) {
            self.logMessage("Connected to camera.")
        }
        self.cameraImageView!.image = frame
    }
    
    func cameraConnectionDidFindCamera(_ cameraConnection: CameraConnection!) {
        self.logMessage("Connecting to camera...")
    }
    
    
    // Popover view delegate
    
    func popoverView(_ popoverView: PopoverView!, didSelectItemAt index: Int) {}
    func popoverViewDidDismiss(_ popoverView: PopoverView!) {}
    
    
    // PowerSliderViewDelegate
    
    func powerSliderView(_ view: PowerSliderView!, didChangeValue value: CGFloat) {
       
        let val: CUnsignedChar  = CUnsignedChar(value * 255)
        
        if view === self.steeringAdjustmentPowerView {
            self.savePowerAdjustment(Float(value))
            
            self.currentSteeringAdjustmentValue = Float(value)
            let command = MCConnectionCommands.powerCommand(withValue: val)
            self.mcConnection!.sendCommand(command)
        }
        else if view === self.enginePowerView {

            self.currentEnginePower = val
            let command = MCConnectionCommands.powerCommand(withValue: val)
            self.mcConnection!.sendCommand(command)
        }
    }

    // TODO: Move to a sepparate controller
    //  Settings persistency

    
    private func savePowerAdjustment(_ value: Float) {
        UserDefaults.standard.set(value, forKey: "SteeringAdjustment")
    }
    
    private func loadSavedPowerAdjustment() -> Float {
        
        let savedPowerAdjustment: Float? = UserDefaults.standard.object(forKey: "SteeringAdjustment") as? Float
        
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
