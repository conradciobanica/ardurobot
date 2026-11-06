//
//  MainViewController.swift
//  ArduinoWiFiController
//
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import Foundation
import UIKit

final class MainViewController: UIViewController, @preconcurrency PopoverViewDelegate, @preconcurrency PowerSliderViewDelegate, @preconcurrency MCConnectionDelegate, @preconcurrency CameraConnectionDelegate {

    private var steeringAdjustmentPowerView: PowerSliderView?
    private var enginePowerView: PowerSliderView?
    private var logsView: LogsView?
    
    private var currentSteeringAdjustmentValue: Float?
    private var currentEnginePower: CUnsignedChar?
    
    private var logBuffer: String?
    
    private var mcConnection: MCConnection?
    private var cameraConnection: CameraConnection?
    
    var cameraImageView: UIImageView?
    var steeringAdjustmentButton: UIButton?
    var enginePowerAdjustmentButton: UIButton?
    var logsButton: UIButton?
    
    var leftButton: UIButton?
    var rightButton: UIButton?
    var forwardButton: UIButton?
    var backwardButton: UIButton?

    override func viewDidLoad() {
        super.viewDidLoad()
        
        self.setupUI()
        self.loadSavedSettings()
        self.configureMCConnection()
        self.startMDNSScanning()
        
        self.logBuffer = String()
    }

    // MARK: - UI Setup in Code (Auto Layout & StackViews)

    private func setupUI() {
        view.backgroundColor = .white

        // 1. Left/Right Directional Controls (140x140)
        let leftControlsContainer = UIView()
        leftControlsContainer.translatesAutoresizingMaskIntoConstraints = false
        leftControlsContainer.backgroundColor = .clear

        let leftBtn = UIButton(type: .custom)
        leftBtn.translatesAutoresizingMaskIntoConstraints = false
        leftBtn.setImage(UIImage(named: "Left"), for: .normal)
        leftBtn.addTarget(self, action: #selector(leftButtonPressed(_:)), for: .touchDown)
        leftBtn.addTarget(self, action: #selector(leftButtonReleased(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        self.leftButton = leftBtn

        let rightBtn = UIButton(type: .custom)
        rightBtn.translatesAutoresizingMaskIntoConstraints = false
        rightBtn.setImage(UIImage(named: "Right"), for: .normal)
        rightBtn.addTarget(self, action: #selector(rightButtonPressed(_:)), for: .touchDown)
        rightBtn.addTarget(self, action: #selector(rightButtonReleased(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        self.rightButton = rightBtn

        leftControlsContainer.addSubview(leftBtn)
        leftControlsContainer.addSubview(rightBtn)

        NSLayoutConstraint.activate([
            leftControlsContainer.widthAnchor.constraint(equalToConstant: 140),
            leftControlsContainer.heightAnchor.constraint(equalToConstant: 140),

            leftBtn.leadingAnchor.constraint(equalTo: leftControlsContainer.leadingAnchor),
            leftBtn.topAnchor.constraint(equalTo: leftControlsContainer.topAnchor),
            leftBtn.widthAnchor.constraint(equalToConstant: 76),
            leftBtn.heightAnchor.constraint(equalToConstant: 76),

            rightBtn.trailingAnchor.constraint(equalTo: leftControlsContainer.trailingAnchor),
            rightBtn.bottomAnchor.constraint(equalTo: leftControlsContainer.bottomAnchor),
            rightBtn.widthAnchor.constraint(equalToConstant: 76),
            rightBtn.heightAnchor.constraint(equalToConstant: 76)
        ])

        // 2. Camera View (4:3 aspect ratio)
        let cameraContainerView = UIView()
        cameraContainerView.translatesAutoresizingMaskIntoConstraints = false
        cameraContainerView.backgroundColor = .clear

        let borderImageView = UIImageView()
        borderImageView.translatesAutoresizingMaskIntoConstraints = false
        if let borderImage = UIImage(named: "Border") {
            let capInsets = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
            borderImageView.image = borderImage.resizableImage(withCapInsets: capInsets, resizingMode: .stretch)
        }
        borderImageView.contentMode = .scaleToFill
        cameraContainerView.addSubview(borderImageView)

        let camImageView = UIImageView()
        camImageView.translatesAutoresizingMaskIntoConstraints = false
        camImageView.backgroundColor = UIColor(red: 38.0 / 255.0, green: 49.0 / 255.0, blue: 65.0 / 255.0, alpha: 1.0)
        camImageView.contentMode = .scaleAspectFit
        cameraContainerView.addSubview(camImageView)
        self.cameraImageView = camImageView

        NSLayoutConstraint.activate([
            borderImageView.topAnchor.constraint(equalTo: cameraContainerView.topAnchor),
            borderImageView.bottomAnchor.constraint(equalTo: cameraContainerView.bottomAnchor),
            borderImageView.leadingAnchor.constraint(equalTo: cameraContainerView.leadingAnchor),
            borderImageView.trailingAnchor.constraint(equalTo: cameraContainerView.trailingAnchor),

            camImageView.topAnchor.constraint(equalTo: cameraContainerView.topAnchor, constant: 3),
            camImageView.bottomAnchor.constraint(equalTo: cameraContainerView.bottomAnchor, constant: -3),
            camImageView.leadingAnchor.constraint(equalTo: cameraContainerView.leadingAnchor, constant: 3),
            camImageView.trailingAnchor.constraint(equalTo: cameraContainerView.trailingAnchor, constant: -3),

            cameraContainerView.widthAnchor.constraint(equalTo: cameraContainerView.heightAnchor, multiplier: 4.0 / 3.0)
        ])

        // 3. Up/Back Directional Controls (140x140)
        let rightControlsContainer = UIView()
        rightControlsContainer.translatesAutoresizingMaskIntoConstraints = false
        rightControlsContainer.backgroundColor = .clear

        let fwdBtn = UIButton(type: .custom)
        fwdBtn.translatesAutoresizingMaskIntoConstraints = false
        fwdBtn.setImage(UIImage(named: "Up"), for: .normal)
        fwdBtn.addTarget(self, action: #selector(forwardButtonPressed(_:)), for: .touchDown)
        fwdBtn.addTarget(self, action: #selector(forwardButtonReleased(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        self.forwardButton = fwdBtn

        let backBtn = UIButton(type: .custom)
        backBtn.translatesAutoresizingMaskIntoConstraints = false
        backBtn.setImage(UIImage(named: "Back"), for: .normal)
        backBtn.addTarget(self, action: #selector(backwardButtonPressed(_:)), for: .touchDown)
        backBtn.addTarget(self, action: #selector(backwardButtonReleased(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        self.backwardButton = backBtn

        rightControlsContainer.addSubview(fwdBtn)
        rightControlsContainer.addSubview(backBtn)

        NSLayoutConstraint.activate([
            rightControlsContainer.widthAnchor.constraint(equalToConstant: 140),
            rightControlsContainer.heightAnchor.constraint(equalToConstant: 140),

            fwdBtn.trailingAnchor.constraint(equalTo: rightControlsContainer.trailingAnchor),
            fwdBtn.topAnchor.constraint(equalTo: rightControlsContainer.topAnchor),
            fwdBtn.widthAnchor.constraint(equalToConstant: 76),
            fwdBtn.heightAnchor.constraint(equalToConstant: 76),

            backBtn.leadingAnchor.constraint(equalTo: rightControlsContainer.leadingAnchor),
            backBtn.bottomAnchor.constraint(equalTo: rightControlsContainer.bottomAnchor),
            backBtn.widthAnchor.constraint(equalToConstant: 76),
            backBtn.heightAnchor.constraint(equalToConstant: 76)
        ])

        // 4. Horizontal StackView for Top/Middle Controls
        let topControlsStackView = UIStackView(arrangedSubviews: [leftControlsContainer, cameraContainerView, rightControlsContainer])
        topControlsStackView.translatesAutoresizingMaskIntoConstraints = false
        topControlsStackView.axis = .horizontal
        topControlsStackView.alignment = .top
        topControlsStackView.distribution = .fill
        topControlsStackView.spacing = 10

        leftControlsContainer.setContentHuggingPriority(.required, for: .horizontal)
        leftControlsContainer.setContentCompressionResistancePriority(.required, for: .horizontal)
        rightControlsContainer.setContentHuggingPriority(.required, for: .horizontal)
        rightControlsContainer.setContentCompressionResistancePriority(.required, for: .horizontal)

        view.addSubview(topControlsStackView)

        // 5. Bottom Controls Bar with Horizontal StackView
        let bottomControlsView = UIView()
        bottomControlsView.translatesAutoresizingMaskIntoConstraints = false
        bottomControlsView.backgroundColor = .white

        let steerBtn = UIButton(type: .custom)
        steerBtn.translatesAutoresizingMaskIntoConstraints = false
        steerBtn.setImage(UIImage(named: "Steering"), for: .normal)
        steerBtn.addTarget(self, action: #selector(steeringButtonPressed(_:)), for: .touchUpInside)
        self.steeringAdjustmentButton = steerBtn

        let pwrBtn = UIButton(type: .custom)
        pwrBtn.translatesAutoresizingMaskIntoConstraints = false
        pwrBtn.setImage(UIImage(named: "Power"), for: .normal)
        pwrBtn.addTarget(self, action: #selector(enginePowerButtonPressed(_:)), for: .touchUpInside)
        self.enginePowerAdjustmentButton = pwrBtn

        let lgsBtn = UIButton(type: .custom)
        lgsBtn.translatesAutoresizingMaskIntoConstraints = false
        lgsBtn.setImage(UIImage(named: "Console"), for: .normal)
        lgsBtn.addTarget(self, action: #selector(logsButtonPressed(_:)), for: .touchUpInside)
        self.logsButton = lgsBtn

        NSLayoutConstraint.activate([
            steerBtn.widthAnchor.constraint(equalToConstant: 40),
            steerBtn.heightAnchor.constraint(equalToConstant: 40),
            pwrBtn.widthAnchor.constraint(equalToConstant: 40),
            pwrBtn.heightAnchor.constraint(equalToConstant: 40),
            lgsBtn.widthAnchor.constraint(equalToConstant: 40),
            lgsBtn.heightAnchor.constraint(equalToConstant: 40)
        ])

        let bottomControlsStackView = UIStackView(arrangedSubviews: [steerBtn, pwrBtn, lgsBtn])
        bottomControlsStackView.translatesAutoresizingMaskIntoConstraints = false
        bottomControlsStackView.axis = .horizontal
        bottomControlsStackView.alignment = .center
        bottomControlsStackView.distribution = .fill
        bottomControlsStackView.spacing = 12

        bottomControlsView.addSubview(bottomControlsStackView)
        view.addSubview(bottomControlsView)

        NSLayoutConstraint.activate([
            bottomControlsStackView.centerXAnchor.constraint(equalTo: bottomControlsView.centerXAnchor),
            bottomControlsStackView.centerYAnchor.constraint(equalTo: bottomControlsView.centerYAnchor),

            // Top stack constraints
            topControlsStackView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 30),
            topControlsStackView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            topControlsStackView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            topControlsStackView.bottomAnchor.constraint(lessThanOrEqualTo: bottomControlsView.topAnchor, constant: -10),

            // Bottom bar constraints
            bottomControlsView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomControlsView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomControlsView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            bottomControlsView.heightAnchor.constraint(equalToConstant: 50)
        ])
    }

    // Forward
    
    @objc private func forwardButtonPressed(_ sender: UIButton) {
        let command = MCConnectionCommands.forwardCommand(withValue: self.currentEnginePower!)
        self.mcConnection?.sendCommand(command)
    }
    
    @objc private func forwardButtonReleased(_ sender: UIButton) {
        let command = MCConnectionCommands.forwardCommand(withValue: 0)
        self.mcConnection?.sendCommand(command)
    }
    
    // Backward
    
    @objc private func backwardButtonPressed(_ sender: UIButton) {
        let command = MCConnectionCommands.backwardCommand(withValue: self.currentEnginePower!)
        self.mcConnection?.sendCommand(command)
    }
    
    @objc private func backwardButtonReleased(_ sender: UIButton) {
        let command = MCConnectionCommands.backwardCommand(withValue: 0)
        self.mcConnection?.sendCommand(command)
    }
    
    // Left

    @objc private func leftButtonPressed(_ sender: UIButton) {
        let command = MCConnectionCommands.leftCommand(withValue: 1)
        self.mcConnection?.sendCommand(command)
    }
    
    @objc private func leftButtonReleased(_ sender: UIButton) {
        let command = MCConnectionCommands.leftCommand(withValue: 0)
        self.mcConnection?.sendCommand(command)
    }

    // Right
    
    @objc private func rightButtonPressed(_ sender: UIButton) {
        let command = MCConnectionCommands.rightCommand(withValue: 1)
        self.mcConnection?.sendCommand(command)
    }
    
    @objc private func rightButtonReleased(_ sender: UIButton) {
        let command = MCConnectionCommands.rightCommand(withValue: 0)
        self.mcConnection?.sendCommand(command)
    }
    
    // Say Hi
    
    @objc private func sayHiButtonPressed(_ sender: UIButton) {
        let command = MCConnectionCommands.soundCommand()
        self.mcConnection?.sendCommand(command)
    }
    
    // Bottom button actions
    
    @objc private func steeringButtonPressed(_ sender: UIButton) {
        let point = sender.convert(CGPoint(x: sender.bounds.midX, y: 0), to: self.view)
        
        self.steeringAdjustmentPowerView = PowerSliderView()
        self.steeringAdjustmentPowerView!.delegate = self
        
        let fltSteeringAdjustment = Float(self.currentSteeringAdjustmentValue!)
        self.steeringAdjustmentPowerView!.slider.value = fltSteeringAdjustment
        
        PopoverView.showPopover(at: point, in: self.view!, withContentView:self.steeringAdjustmentPowerView , delegate: self)
    }
    
    @objc private func enginePowerButtonPressed(_ sender: UIButton) {
        let point = sender.convert(CGPoint(x: sender.bounds.midX, y: 0), to: self.view)
        
        self.enginePowerView = PowerSliderView()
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
    
    @objc private func logsButtonPressed(_ sender: UIButton) {
        let point = sender.convert(CGPoint(x: sender.bounds.midX, y: 0), to: self.view)
        
        self.logsView = LogsView()
        self.logsView!.logsTextView.text = self.logBuffer
        
        PopoverView.showPopover(at: point, in: self.view, withContentView:self.logsView, delegate: self)
    }

    // Logs
    
    private func logMessage(_ message: String) {
        // TODO: Optimise this
        self.logBuffer! += message
        self.logsView?.logsTextView.text = self.logBuffer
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
    
    func mcConnection(_ sender: MCConnection, didDisconnectWithError error: (any Error)?) {
        let errorMessage = "Controller error: " + (error?.localizedDescription ?? "Unknown error")
        self.logMessage(errorMessage)
    }
    
    func mcConnectionDelegateDidConnect(_ sender: MCConnection) {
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
    
    func cameraConnection(_ cameraConnection: CameraConnection, didFailToConnectWithError error: (any Error)?) {
        self.logMessage(error?.localizedDescription ?? "Unknown error")
    }
    
    func cameraConnection(_ cameraConnection: CameraConnection, didReceiveFrame frame: UIImage?) {
        if (self.cameraImageView!.image != nil) {
            self.logMessage("Connected to camera.")
        }
        self.cameraImageView!.image = frame
    }
    
    func cameraConnectionDidFindCamera(_ cameraConnection: CameraConnection) {
        self.logMessage("Connecting to camera...")
    }
    
    
    // Popover view delegate
    
    func popoverView(_ popoverView: PopoverView!, didSelectItemAt index: Int) {}
    func popoverViewDidDismiss(_ popoverView: PopoverView!) {}
    
    
    // PowerSliderViewDelegate
    
    func powerSliderView(_ view: PowerSliderView?, didChangeValue value: CGFloat) {
       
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
