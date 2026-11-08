//
//  MainViewController.swift
//  ArduinoWiFiController
//
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import Foundation
import UIKit

final class FPVRemoteControlViewController: UIViewController, @preconcurrency PowerSliderViewControllerDelegate, @preconcurrency MCConnectionDelegate, @preconcurrency CameraConnectionDelegate {

  private var currentSteeringAdjustmentValue: Float = 0.5
  private var currentEnginePower: CUnsignedChar = 128

  private var logBuffer = ""

  private let mcConnection: MCConnection
  private let cameraConnection: CameraConnection

  private var steeringAdjustmentPowerViewController: PowerSliderViewController?
  private var enginePowerViewController: PowerSliderViewController?
  private var logsViewController: LogsViewController?

  private let cameraImageView: UIImageView
  private let steeringAdjustmentButton: UIButton
  private let enginePowerAdjustmentButton: UIButton
  private let logsButton: UIButton

  private let leftButton: UIButton
  private let rightButton: UIButton
  private let forwardButton: UIButton
  private let backwardButton: UIButton

  // MARK: - SNES Palette Constants

  private static let snesBodyGray = UIColor(red: 216 / 255.0, green: 217 / 255.0, blue: 222 / 255.0, alpha: 1.0)
  private static let snesBottomBarGray = UIColor(red: 198 / 255.0, green: 200 / 255.0, blue: 206 / 255.0, alpha: 1.0)

  // PAL SNES Action Button Colors:
  // Top (X) = Blue, Right (A) = Red, Bottom (B) = Yellow, Left (Y) = Green
  private static let snesBlue = UIColor(red: 0 / 255.0, green: 85 / 255.0, blue: 212 / 255.0, alpha: 1.0)
  private static let snesRed = UIColor(red: 224 / 255.0, green: 30 / 255.0, blue: 38 / 255.0, alpha: 1.0)
  private static let snesYellow = UIColor(red: 245 / 255.0, green: 184 / 255.0, blue: 0 / 255.0, alpha: 1.0)
  private static let snesGreen = UIColor(red: 0 / 255.0, green: 168 / 255.0, blue: 89 / 255.0, alpha: 1.0)

  init() {
    cameraImageView = UIImageView()
    cameraImageView.translatesAutoresizingMaskIntoConstraints = false
    cameraImageView.contentMode = .scaleAspectFit

    steeringAdjustmentButton = Self.makeBottomButton(
      symbolName: "steeringwheel.arrow.trianglehead.counterclockwise.and.clockwise",
      pointSize: 22
    )

    enginePowerAdjustmentButton = Self.makeBottomButton(
      symbolName: "gauge.with.needle",
      pointSize: 22
    )

    logsButton = Self.makeBottomButton(
      symbolName: "apple.terminal",
      pointSize: 22
    )

    leftButton = Self.makeDirectionalButton(
      symbolName: "arrowshape.backward.fill",
      tintColor: Self.snesGreen
    )

    rightButton = Self.makeDirectionalButton(
      symbolName: "arrowshape.forward.fill",
      tintColor: Self.snesRed
    )

    forwardButton = Self.makeDirectionalButton(
      symbolName: "arrowshape.up.fill",
      tintColor: Self.snesBlue
    )

    backwardButton = Self.makeDirectionalButton(
      symbolName: "arrowshape.down.fill",
      tintColor: Self.snesYellow
    )

    mcConnection = MCConnection()
    cameraConnection = CameraConnection()

    super.init(nibName: nil, bundle: nil)

    mcConnection.delegate = self
    mcConnection.connect()

    cameraConnection.delegate = self
    cameraConnection.startScanningForCamera()
  }

  private static func makeDirectionalButton(
    symbolName: String,
    tintColor: UIColor
  ) -> UIButton {
    var config = UIButton.Configuration.filled()
    config.cornerStyle = .capsule
    config.baseBackgroundColor = tintColor
    config.baseForegroundColor = (tintColor == snesYellow) ? .black : .white

    let symbolConfig = UIImage.SymbolConfiguration(pointSize: 34, weight: .bold)
    config.image = UIImage(systemName: symbolName, withConfiguration: symbolConfig)
    config.contentInsets = .zero

    let button = UIButton(configuration: config)
    button.translatesAutoresizingMaskIntoConstraints = false
    button.layer.shadowColor = UIColor.black.cgColor
    button.layer.shadowOpacity = 0.25
    button.layer.shadowOffset = CGSize(width: 0, height: 3)
    button.layer.shadowRadius = 4
    button.layer.masksToBounds = false
    return button
  }

  private static func makeBottomButton(
    symbolName: String,
    pointSize: CGFloat
  ) -> UIButton {
    var config = UIButton.Configuration.glass()
    config.cornerStyle = .medium
    let symbolConfig = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
    config.image = UIImage(systemName: symbolName, withConfiguration: symbolConfig)
    config.baseForegroundColor = .black
    config.contentInsets = .zero

    let button = UIButton(configuration: config)
    button.translatesAutoresizingMaskIntoConstraints = false
    return button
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
    view.backgroundColor = Self.snesBodyGray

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
    cameraImageView.backgroundColor = .lightGray
    cameraImageView.layer.borderWidth = 2
    cameraImageView.layer.borderColor = UIColor.black.cgColor

    NSLayoutConstraint.activate([
      cameraImageView.widthAnchor.constraint(equalTo: cameraImageView.heightAnchor, multiplier: 4.0 / 3.0)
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
    let topControlsStackView = UIStackView(arrangedSubviews: [leftControlsContainer, cameraImageView, rightControlsContainer])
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
    bottomControlsView.backgroundColor = Self.snesBottomBarGray

    steeringAdjustmentButton.addTarget(self, action: #selector(steeringButtonPressed(_:)), for: .touchUpInside)
    enginePowerAdjustmentButton.addTarget(self, action: #selector(enginePowerButtonPressed(_:)), for: .touchUpInside)
    logsButton.addTarget(self, action: #selector(logsButtonPressed(_:)), for: .touchUpInside)

    NSLayoutConstraint.activate([
      steeringAdjustmentButton.widthAnchor.constraint(equalToConstant: 54),
      steeringAdjustmentButton.heightAnchor.constraint(equalToConstant: 44),
      enginePowerAdjustmentButton.widthAnchor.constraint(equalToConstant: 54),
      enginePowerAdjustmentButton.heightAnchor.constraint(equalToConstant: 44),
      logsButton.widthAnchor.constraint(equalToConstant: 54),
      logsButton.heightAnchor.constraint(equalToConstant: 44)
    ])

    let bottomControlsStackView = UIStackView(arrangedSubviews: [steeringAdjustmentButton, enginePowerAdjustmentButton, logsButton])
    bottomControlsStackView.translatesAutoresizingMaskIntoConstraints = false
    bottomControlsStackView.axis = .horizontal
    bottomControlsStackView.alignment = .center
    bottomControlsStackView.distribution = .fill
    bottomControlsStackView.spacing = 16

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
      bottomControlsView.heightAnchor.constraint(equalToConstant: 60)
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
    let powerSliderViewController = PowerSliderViewController()
    powerSliderViewController.delegate = self
    powerSliderViewController.slider.value = Float(currentSteeringAdjustmentValue)
    steeringAdjustmentPowerViewController = powerSliderViewController

    if let popover = powerSliderViewController.popoverPresentationController {
      popover.sourceView = sender
      popover.sourceRect = sender.bounds
      popover.permittedArrowDirections = .down
      popover.delegate = powerSliderViewController
    }

    present(powerSliderViewController, animated: true)
  }

  @objc private func enginePowerButtonPressed(_ sender: UIButton) {
    let powerSliderViewController = PowerSliderViewController()
    powerSliderViewController.delegate = self
    powerSliderViewController.slider.value = Float(currentEnginePower) / 255.0
    enginePowerViewController = powerSliderViewController

    if let popover = powerSliderViewController.popoverPresentationController {
      popover.sourceView = sender
      popover.sourceRect = sender.bounds
      popover.permittedArrowDirections = .down
      popover.delegate = powerSliderViewController
    }

    present(powerSliderViewController, animated: true)
  }

  @objc private func logsButtonPressed(_ sender: UIButton) {
    let controller = LogsViewController()
    controller.logsTextView.text = logBuffer
    logsViewController = controller

    if let popover = controller.popoverPresentationController {
      popover.sourceView = sender
      popover.sourceRect = sender.bounds
      popover.permittedArrowDirections = .down
      popover.delegate = controller
    }

    present(controller, animated: true)
  }

  // Logs

  private func logMessage(_ message: String) {
    // TODO: Optimise this
    logBuffer += message
    logsViewController?.logsTextView.text = logBuffer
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
    powerSliderViewController(enginePowerViewController, didChangeValue: 0.5)
  }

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

  // PowerSliderViewControllerDelegate

  func powerSliderViewController(_ controller: PowerSliderViewController?, didChangeValue value: CGFloat) {

    let val: CUnsignedChar  = CUnsignedChar(value * 255)

    if controller === steeringAdjustmentPowerViewController {
      savePowerAdjustment(Float(value))

      currentSteeringAdjustmentValue = Float(value)
      let command = MCConnectionCommands.power(val).commandValue
      mcConnection.sendCommand(command)
    }
    else if controller === enginePowerViewController {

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
