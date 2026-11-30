// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import UIKit

final class RemoteControlViewController:
  UIViewController,
  RemoteControlViewDelegate,
  PowerSliderViewControllerDelegate,
  MCConnectionDelegate,
  CameraConnectionDelegate {

  private var currentSteeringAdjustmentValue: Float = 0.5
  private var currentEnginePower: UInt8 = 51 // 20% Power

  private var logBuffer = ""

  private let mcConnection: MCConnection
  private let cameraConnection: CameraConnection
  private let persistedConfiguration: UserDefaultsPersistedConfiguration

  private var steeringAdjustmentPowerViewController: PowerSliderViewController?
  private var enginePowerViewController: PowerSliderViewController?
  private var logsViewController: LogsViewController?

  private var remoteControlView: RemoteControlView {
    guard let remoteControlView = view as? RemoteControlView else {
      fatalError("Expected view to be of type RemoteControlView")
    }
    return remoteControlView
  }

  init() {
    mcConnection = MCConnection()
    cameraConnection = CameraConnection()
    persistedConfiguration = UserDefaultsPersistedConfiguration()

    super.init(nibName: nil, bundle: nil)

    mcConnection.delegate = self
    mcConnection.connect()

    cameraConnection.delegate = self

    loadPersistedConfiguration()
  }

  override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
    fatalError("init(nibName:bundle:) has not been implemented")
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func loadView() {
    let remoteControlView = RemoteControlView()
    remoteControlView.delegate = self
    self.view = remoteControlView
  }

  // MARK: - RemoteControlViewDelegate

  func remoteControlViewDidPressForward(_ view: RemoteControlView) {
    let command = MCConnectionCommand.forward(currentEnginePower).commandValue
    mcConnection.sendCommand(command)
  }
  func remoteControlViewDidReleaseForward(_ view: RemoteControlView) {
    let command = MCConnectionCommand.forward(0).commandValue
    mcConnection.sendCommand(command)
  }

  func remoteControlViewDidPressBackward(_ view: RemoteControlView) {
    let command = MCConnectionCommand.backward(currentEnginePower).commandValue
    mcConnection.sendCommand(command)
  }
  func remoteControlViewDidReleaseBackward(_ view: RemoteControlView) {
    let command = MCConnectionCommand.backward(0).commandValue
    mcConnection.sendCommand(command)
  }

  func remoteControlViewDidPressLeft(_ view: RemoteControlView) {
    let command = MCConnectionCommand.left(1).commandValue
    mcConnection.sendCommand(command)
  }
  func remoteControlViewDidReleaseLeft(_ view: RemoteControlView) {
    let command = MCConnectionCommand.left(0).commandValue
    mcConnection.sendCommand(command)
  }

  func remoteControlViewDidPressRight(_ view: RemoteControlView) {
    let command = MCConnectionCommand.right(1).commandValue
    mcConnection.sendCommand(command)
  }
  func remoteControlViewDidReleaseRight(_ view: RemoteControlView) {
    let command = MCConnectionCommand.right(0).commandValue
    mcConnection.sendCommand(command)
  }

  // MARK: - Control Button Actions

  func remoteControlView(_ view: RemoteControlView, didPressSteeringAdjustment sender: UIButton) {
    let powerSliderViewController = PowerSliderViewController()
    powerSliderViewController.delegate = self
    powerSliderViewController.slider.value = currentSteeringAdjustmentValue
    steeringAdjustmentPowerViewController = powerSliderViewController

    if let popover = powerSliderViewController.popoverPresentationController {
      popover.sourceView = sender
      popover.sourceRect = sender.bounds
      popover.permittedArrowDirections = .down
      popover.delegate = powerSliderViewController
    }

    present(powerSliderViewController, animated: true)
  }

  func remoteControlView(_ view: RemoteControlView, didPressEnginePowerAdjustment sender: UIButton) {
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

  func remoteControlView(_ view: RemoteControlView, didPressLogs sender: UIButton) {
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
    sendStartupConfiguration()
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

  func powerSliderViewController(_ controller: PowerSliderViewController?, didChangeValue value: Float) {
    let val = UInt8(value * 255)

    if controller === steeringAdjustmentPowerViewController {
      persistedConfiguration.steeringdjustment = value
      currentSteeringAdjustmentValue = value
      let command = MCConnectionCommand.steering(val).commandValue
      mcConnection.sendCommand(command)
    } else if controller === enginePowerViewController {
      currentEnginePower = val
      let command = MCConnectionCommand.power(val).commandValue
      mcConnection.sendCommand(command)
    }
  }

  // MARK: - Settings Persistency

  private func loadPersistedConfiguration() {
    currentSteeringAdjustmentValue = persistedConfiguration.steeringdjustment
  }

  private func sendStartupConfiguration() {
    let steeringVal = UInt8(currentSteeringAdjustmentValue * 255)
    mcConnection.sendCommand(MCConnectionCommand.steering(steeringVal).commandValue)

    mcConnection.sendCommand(MCConnectionCommand.power(currentEnginePower).commandValue)
  }
}
