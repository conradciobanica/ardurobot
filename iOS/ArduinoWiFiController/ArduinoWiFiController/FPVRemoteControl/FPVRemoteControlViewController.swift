// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import UIKit

final class FPVRemoteControlViewController:
  UIViewController,
  @preconcurrency FPVRemoteControlViewDelegate,
  @preconcurrency PowerSliderViewControllerDelegate,
  @preconcurrency MCConnectionDelegate,
  @preconcurrency CameraConnectionDelegate {

  private var currentSteeringAdjustmentValue: Float = 0.5
  private var currentEnginePower: CUnsignedChar = 128

  private var logBuffer = ""

  private let mcConnection: MCConnection
  private let cameraConnection: CameraConnection

  private var steeringAdjustmentPowerViewController: PowerSliderViewController?
  private var enginePowerViewController: PowerSliderViewController?
  private var logsViewController: LogsViewController?

  private var remoteControlView: FPVRemoteControlView {
    guard let remoteControlView = view as? FPVRemoteControlView else {
      fatalError("Expected view to be of type FPVRemoteControlView")
    }
    return remoteControlView
  }

  init() {
    mcConnection = MCConnection()
    cameraConnection = CameraConnection()

    super.init(nibName: nil, bundle: nil)

    mcConnection.delegate = self
    mcConnection.connect()

    cameraConnection.delegate = self
    cameraConnection.startScanningForCamera()

    loadSavedSettings()
  }

  override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
    fatalError("init(nibName:bundle:) has not been implemented")
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func loadView() {
    let fpvRemoteControlView = FPVRemoteControlView()
    fpvRemoteControlView.delegate = self
    self.view = fpvRemoteControlView
  }

  // MARK: - FPVRemoteControlViewDelegate

  func fpvRemoteControlViewDidPressForward(_ view: FPVRemoteControlView) {
    let command = MCConnectionCommands.forward(currentEnginePower).commandValue
    mcConnection.sendCommand(command)
  }
  func fpvRemoteControlViewDidReleaseForward(_ view: FPVRemoteControlView) {
    let command = MCConnectionCommands.forward(0).commandValue
    mcConnection.sendCommand(command)
  }

  func fpvRemoteControlViewDidPressBackward(_ view: FPVRemoteControlView) {
    let command = MCConnectionCommands.backward(currentEnginePower).commandValue
    mcConnection.sendCommand(command)
  }
  func fpvRemoteControlViewDidReleaseBackward(_ view: FPVRemoteControlView) {
    let command = MCConnectionCommands.backward(0).commandValue
    mcConnection.sendCommand(command)
  }

  func fpvRemoteControlViewDidPressLeft(_ view: FPVRemoteControlView) {
    let command = MCConnectionCommands.left(1).commandValue
    mcConnection.sendCommand(command)
  }
  func fpvRemoteControlViewDidReleaseLeft(_ view: FPVRemoteControlView) {
    let command = MCConnectionCommands.left(0).commandValue
    mcConnection.sendCommand(command)
  }

  func fpvRemoteControlViewDidPressRight(_ view: FPVRemoteControlView) {
    let command = MCConnectionCommands.right(1).commandValue
    mcConnection.sendCommand(command)
  }
  func fpvRemoteControlViewDidReleaseRight(_ view: FPVRemoteControlView) {
    let command = MCConnectionCommands.right(0).commandValue
    mcConnection.sendCommand(command)
  }

  // MARK: - Control Button Actions

  func fpvRemoteControlView(_ view: FPVRemoteControlView, didPressSteeringAdjustment sender: UIButton) {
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

  func fpvRemoteControlView(_ view: FPVRemoteControlView, didPressEnginePowerAdjustment sender: UIButton) {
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

  func fpvRemoteControlView(_ view: FPVRemoteControlView, didPressLogs sender: UIButton) {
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

  // MARK: - Logs

  private func logMessage(_ message: String) {
    logBuffer += message + "\n"
    logsViewController?.logsTextView.text = logBuffer
  }

  // MARK: - MCConnectionDelegate

  func mcConnection(_ sender: MCConnection, didDisconnectWithError error: (any Error)?) {
    let errorMessage = "Controller error: " + (error?.localizedDescription ?? "Unknown error")
    logMessage(errorMessage)
  }

  func mcConnectionDelegateDidConnect(_ sender: MCConnection) {
    logMessage("Controller connected!")
    powerSliderViewController(enginePowerViewController, didChangeValue: 0.5)
  }

  // MARK: - CameraConnectionDelegate

  func cameraConnection(_ cameraConnection: CameraConnection, didFailToConnectWithError error: (any Error)?) {
    logMessage(error?.localizedDescription ?? "Unknown error")
  }

  func cameraConnection(_ cameraConnection: CameraConnection, didReceiveFrame frame: UIImage?) {
    if remoteControlView.cameraImageView.image == nil {
      logMessage("Connected to camera.")
    }
    remoteControlView.cameraImageView.image = frame
  }

  func cameraConnectionDidFindCamera(_ cameraConnection: CameraConnection) {
    logMessage("Connecting to camera...")
  }

  // MARK: - PowerSliderViewControllerDelegate

  func powerSliderViewController(_ controller: PowerSliderViewController?, didChangeValue value: CGFloat) {

    let val: CUnsignedChar  = CUnsignedChar(value * 255)

    if controller === steeringAdjustmentPowerViewController {
      savePowerAdjustment(Float(value))

      currentSteeringAdjustmentValue = Float(value)
      let command = MCConnectionCommands.power(val).commandValue
      mcConnection.sendCommand(command)
    } else if controller === enginePowerViewController {
      currentEnginePower = val
      let command = MCConnectionCommands.power(val).commandValue
      mcConnection.sendCommand(command)
    }
  }

  // MARK: - Settings Persistency

  private func savePowerAdjustment(_ value: Float) {
    UserDefaults.standard.set(value, forKey: "SteeringAdjustment")
  }

  private func loadSavedPowerAdjustment() -> Float {

    let savedPowerAdjustment: Float? = UserDefaults.standard.object(forKey: "SteeringAdjustment") as? Float

    if savedPowerAdjustment != nil {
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
