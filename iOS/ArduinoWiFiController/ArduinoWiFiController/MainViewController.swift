//
//  MainViewController.swift
//  ArduinoWiFiController
//
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import Foundation
import UIKit

final class MainViewController: UIViewController, @preconcurrency PopoverViewDelegate, @preconcurrency PowerSliderViewDelegate, @preconcurrency MCConnectionDelegate, @preconcurrency CameraConnectionDelegate {

  private var currentSteeringAdjustmentValue: Float = 0.5
  private var currentEnginePower: CUnsignedChar = 128

  private var logBuffer = ""

  private let mcConnection: MCConnection
  private let cameraConnection: CameraConnection

  private var steeringAdjustmentPowerView: PowerSliderView?
  private var enginePowerView: PowerSliderView?
  private var logsView: LogsView?

  private let cameraImageView: UIImageView
  private let steeringAdjustmentButton: UIButton
  private let enginePowerAdjustmentButton: UIButton
  private let logsButton: UIButton

  private let leftButton: UIButton
  private let rightButton: UIButton
  private let forwardButton: UIButton
  private let backwardButton: UIButton

  init() {
    cameraImageView = UIImageView()
    cameraImageView.translatesAutoresizingMaskIntoConstraints = false
    cameraImageView.backgroundColor = UIColor(red: 38.0 / 255.0, green: 49.0 / 255.0, blue: 65.0 / 255.0, alpha: 1.0)
    cameraImageView.contentMode = .scaleAspectFit

    steeringAdjustmentButton = UIButton(type: .custom)
    steeringAdjustmentButton.translatesAutoresizingMaskIntoConstraints = false
    steeringAdjustmentButton.setImage(UIImage(named: "Steering"), for: .normal)

    enginePowerAdjustmentButton = UIButton(type: .custom)
    enginePowerAdjustmentButton.translatesAutoresizingMaskIntoConstraints = false
    enginePowerAdjustmentButton.setImage(UIImage(named: "Power"), for: .normal)

    logsButton = UIButton(type: .custom)
    logsButton.translatesAutoresizingMaskIntoConstraints = false
    logsButton.setImage(UIImage(named: "Console"), for: .normal)

    leftButton = UIButton(type: .custom)
    leftButton.translatesAutoresizingMaskIntoConstraints = false
    leftButton.setImage(UIImage(named: "Left"), for: .normal)

    rightButton = UIButton(type: .custom)
    rightButton.translatesAutoresizingMaskIntoConstraints = false
    rightButton.setImage(UIImage(named: "Right"), for: .normal)

    forwardButton = UIButton(type: .custom)
    forwardButton.translatesAutoresizingMaskIntoConstraints = false
    forwardButton.setImage(UIImage(named: "Up"), for: .normal)

    backwardButton = UIButton(type: .custom)
    backwardButton.translatesAutoresizingMaskIntoConstraints = false
    backwardButton.setImage(UIImage(named: "Back"), for: .normal)

    mcConnection = MCConnection()
    cameraConnection = CameraConnection()

    super.init(nibName: nil, bundle: nil)

    mcConnection.delegate = self
    mcConnection.connect()

    cameraConnection.delegate = self
    cameraConnection.startScanningForCamera()
  }

  override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
    fatalError("init(nibName:bundle:) has not been implemented")
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()

    setupUI()
    loadSavedSettings()
  }

  // MARK: - UI Setup in Code (Auto Layout & StackViews)

  private func setupUI() {
    view.backgroundColor = .systemBackground

    // 1. Left/Right Directional Controls (140x140)
    let leftControlsContainer = UIView()
    leftControlsContainer.translatesAutoresizingMaskIntoConstraints = false
    leftControlsContainer.backgroundColor = .clear

    leftButton.addTarget(self, action: #selector(leftButtonPressed(_:)), for: .touchDown)
    leftButton.addTarget(self, action: #selector(leftButtonReleased(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])

    rightButton.addTarget(self, action: #selector(rightButtonPressed(_:)), for: .touchDown)
    rightButton.addTarget(self, action: #selector(rightButtonReleased(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])

    leftControlsContainer.addSubview(leftButton)
    leftControlsContainer.addSubview(rightButton)

    NSLayoutConstraint.activate([
      leftControlsContainer.widthAnchor.constraint(equalToConstant: 140),
      leftControlsContainer.heightAnchor.constraint(equalToConstant: 140),

      leftButton.leadingAnchor.constraint(equalTo: leftControlsContainer.leadingAnchor),
      leftButton.topAnchor.constraint(equalTo: leftControlsContainer.topAnchor),
      leftButton.widthAnchor.constraint(equalToConstant: 76),
      leftButton.heightAnchor.constraint(equalToConstant: 76),

      rightButton.trailingAnchor.constraint(equalTo: leftControlsContainer.trailingAnchor),
      rightButton.bottomAnchor.constraint(equalTo: leftControlsContainer.bottomAnchor),
      rightButton.widthAnchor.constraint(equalToConstant: 76),
      rightButton.heightAnchor.constraint(equalToConstant: 76)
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

    cameraContainerView.addSubview(cameraImageView)

    NSLayoutConstraint.activate([
      borderImageView.topAnchor.constraint(equalTo: cameraContainerView.topAnchor),
      borderImageView.bottomAnchor.constraint(equalTo: cameraContainerView.bottomAnchor),
      borderImageView.leadingAnchor.constraint(equalTo: cameraContainerView.leadingAnchor),
      borderImageView.trailingAnchor.constraint(equalTo: cameraContainerView.trailingAnchor),

      cameraImageView.topAnchor.constraint(equalTo: cameraContainerView.topAnchor, constant: 3),
      cameraImageView.bottomAnchor.constraint(equalTo: cameraContainerView.bottomAnchor, constant: -3),
      cameraImageView.leadingAnchor.constraint(equalTo: cameraContainerView.leadingAnchor, constant: 3),
      cameraImageView.trailingAnchor.constraint(equalTo: cameraContainerView.trailingAnchor, constant: -3),

      cameraContainerView.widthAnchor.constraint(equalTo: cameraContainerView.heightAnchor, multiplier: 4.0 / 3.0)
    ])

    // 3. Up/Back Directional Controls (140x140)
    let rightControlsContainer = UIView()
    rightControlsContainer.translatesAutoresizingMaskIntoConstraints = false
    rightControlsContainer.backgroundColor = .clear

    forwardButton.addTarget(self, action: #selector(forwardButtonPressed(_:)), for: .touchDown)
    forwardButton.addTarget(self, action: #selector(forwardButtonReleased(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])

    backwardButton.addTarget(self, action: #selector(backwardButtonPressed(_:)), for: .touchDown)
    backwardButton.addTarget(self, action: #selector(backwardButtonReleased(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])

    rightControlsContainer.addSubview(forwardButton)
    rightControlsContainer.addSubview(backwardButton)

    NSLayoutConstraint.activate([
      rightControlsContainer.widthAnchor.constraint(equalToConstant: 140),
      rightControlsContainer.heightAnchor.constraint(equalToConstant: 140),

      forwardButton.trailingAnchor.constraint(equalTo: rightControlsContainer.trailingAnchor),
      forwardButton.topAnchor.constraint(equalTo: rightControlsContainer.topAnchor),
      forwardButton.widthAnchor.constraint(equalToConstant: 76),
      forwardButton.heightAnchor.constraint(equalToConstant: 76),

      backwardButton.leadingAnchor.constraint(equalTo: rightControlsContainer.leadingAnchor),
      backwardButton.bottomAnchor.constraint(equalTo: rightControlsContainer.bottomAnchor),
      backwardButton.widthAnchor.constraint(equalToConstant: 76),
      backwardButton.heightAnchor.constraint(equalToConstant: 76)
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

    steeringAdjustmentButton.addTarget(self, action: #selector(steeringButtonPressed(_:)), for: .touchUpInside)
    enginePowerAdjustmentButton.addTarget(self, action: #selector(enginePowerButtonPressed(_:)), for: .touchUpInside)
    logsButton.addTarget(self, action: #selector(logsButtonPressed(_:)), for: .touchUpInside)

    NSLayoutConstraint.activate([
      steeringAdjustmentButton.widthAnchor.constraint(equalToConstant: 40),
      steeringAdjustmentButton.heightAnchor.constraint(equalToConstant: 40),
      enginePowerAdjustmentButton.widthAnchor.constraint(equalToConstant: 40),
      enginePowerAdjustmentButton.heightAnchor.constraint(equalToConstant: 40),
      logsButton.widthAnchor.constraint(equalToConstant: 40),
      logsButton.heightAnchor.constraint(equalToConstant: 40)
    ])

    let bottomControlsStackView = UIStackView(arrangedSubviews: [steeringAdjustmentButton, enginePowerAdjustmentButton, logsButton])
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
    let command = MCConnectionCommands.forward(currentEnginePower).commandValue
    mcConnection.sendCommand(command)
  }

  @objc private func forwardButtonReleased(_ sender: UIButton) {
    let command = MCConnectionCommands.forward(0).commandValue
    mcConnection.sendCommand(command)
  }

  // Backward

  @objc private func backwardButtonPressed(_ sender: UIButton) {
    let command = MCConnectionCommands.backward(currentEnginePower).commandValue
    mcConnection.sendCommand(command)
  }

  @objc private func backwardButtonReleased(_ sender: UIButton) {
    let command = MCConnectionCommands.backward(0).commandValue
    mcConnection.sendCommand(command)
  }

  // Left

  @objc private func leftButtonPressed(_ sender: UIButton) {
    let command = MCConnectionCommands.left(1).commandValue
    mcConnection.sendCommand(command)
  }

  @objc private func leftButtonReleased(_ sender: UIButton) {
    let command = MCConnectionCommands.left(0).commandValue
    mcConnection.sendCommand(command)
  }

  // Right

  @objc private func rightButtonPressed(_ sender: UIButton) {
    let command = MCConnectionCommands.right(1).commandValue
    mcConnection.sendCommand(command)
  }

  @objc private func rightButtonReleased(_ sender: UIButton) {
    let command = MCConnectionCommands.right(0).commandValue
    mcConnection.sendCommand(command)
  }

  // Say Hi

  @objc private func sayHiButtonPressed(_ sender: UIButton) {
    let command = MCConnectionCommands.sound.commandValue
    mcConnection.sendCommand(command)
  }

  // Bottom button actions

  @objc private func steeringButtonPressed(_ sender: UIButton) {
    let point = sender.convert(CGPoint(x: sender.bounds.midX, y: 0), to: view)

    steeringAdjustmentPowerView = PowerSliderView()
    steeringAdjustmentPowerView!.delegate = self

    let fltSteeringAdjustment = Float(currentSteeringAdjustmentValue)
    steeringAdjustmentPowerView!.slider.value = fltSteeringAdjustment

    PopoverView.showPopover(at: point, in: view!, withContentView: steeringAdjustmentPowerView, delegate: self)
  }

  @objc private func enginePowerButtonPressed(_ sender: UIButton) {
    let point = sender.convert(CGPoint(x: sender.bounds.midX, y: 0), to: view)

    enginePowerView = PowerSliderView()
    enginePowerView!.delegate = self

    let fltEnginePower = Float(currentEnginePower)
    enginePowerView!.slider.value = fltEnginePower / 255.0

    PopoverView.showPopover(at: point, in: view!, withContentView: enginePowerView, delegate: self)
  }

  @objc private func logsButtonPressed(_ sender: UIButton) {
    let point = sender.convert(CGPoint(x: sender.bounds.midX, y: 0), to: view)

    logsView = LogsView()
    logsView!.logsTextView.text = logBuffer

    PopoverView.showPopover(at: point, in: view, withContentView: logsView, delegate: self)
  }

  // Logs

  private func logMessage(_ message: String) {
    // TODO: Optimise this
    logBuffer += message
    logsView?.logsTextView.text = logBuffer
  }

  // Connection handling

  private func disconnectMCConnection() {
    mcConnection.disconnect()
  }

  // MCConnectionDelegate

  func mcConnection(_ sender: MCConnection, didDisconnectWithError error: (any Error)?) {
    let errorMessage = "Controller error: " + (error?.localizedDescription ?? "Unknown error")
    logMessage(errorMessage)
  }

  func mcConnectionDelegateDidConnect(_ sender: MCConnection) {
    logMessage("Controller connected!")
    powerSliderView(enginePowerView, didChangeValue: 0.5)
  }

  // Camera connection

  // CameraConnectionDelegate

  func cameraConnection(_ cameraConnection: CameraConnection, didFailToConnectWithError error: (any Error)?) {
    logMessage(error?.localizedDescription ?? "Unknown error")
  }

  func cameraConnection(_ cameraConnection: CameraConnection, didReceiveFrame frame: UIImage?) {
    if cameraImageView.image != nil {
      logMessage("Connected to camera.")
    }
    cameraImageView.image = frame
  }

  func cameraConnectionDidFindCamera(_ cameraConnection: CameraConnection) {
    logMessage("Connecting to camera...")
  }


  // Popover view delegate

  func popoverView(_ popoverView: PopoverView!, didSelectItemAt index: Int) {}
  func popoverViewDidDismiss(_ popoverView: PopoverView!) {}


  // PowerSliderViewDelegate

  func powerSliderView(_ view: PowerSliderView?, didChangeValue value: CGFloat) {

    let val: CUnsignedChar  = CUnsignedChar(value * 255)

    if view === steeringAdjustmentPowerView {
      savePowerAdjustment(Float(value))

      currentSteeringAdjustmentValue = Float(value)
      let command = MCConnectionCommands.power(val).commandValue
      mcConnection.sendCommand(command)
    }
    else if view === enginePowerView {

      currentEnginePower = val
      let command = MCConnectionCommands.power(val).commandValue
      mcConnection.sendCommand(command)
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
    var powerAdjustment = loadSavedPowerAdjustment()
    if powerAdjustment == 0 {
      powerAdjustment = 0.5
    }
    currentSteeringAdjustmentValue = Float(powerAdjustment)
  }
}
