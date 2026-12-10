// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import UIKit

final class RemoteControlViewController:
  UIViewController,
  RemoteControlViewDelegate,
  ConfigSliderViewControllerDelegate,
  MCUConnectionDelegate,
  CameraConnectionDelegate {

  private let mcuConnection: MCUConnection
  private let cameraConnection: CameraConnection
  private let persistentConfiguration: PersistentConfiguration

  private var steeringAdjustmentPowerViewController: ConfigSliderViewController?
  private var motorPowerViewController: ConfigSliderViewController?

  private var logsViewController: LogsViewController?
  private let logsSource: LogsSource

  private var remoteControlView: RemoteControlView {
    guard let remoteControlView = view as? RemoteControlView else {
      fatalError("Expected view to be of type RemoteControlView")
    }
    return remoteControlView
  }

  init() {
    mcuConnection = MCUConnection()
    cameraConnection = CameraConnection()
    persistentConfiguration = PersistentConfiguration()
    logsSource = LogsSource()

    super.init(nibName: nil, bundle: nil)

    mcuConnection.delegate = self
    mcuConnection.connect()

    cameraConnection.delegate = self
    cameraConnection.startSearchingForCamera()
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

  // MARK: RemoteControlViewDelegate

  func remoteControlViewDidPressForward(_ view: RemoteControlView) {
    let command = MCUConnectionCommand.forward(persistentConfiguration.motorPower).commandValue
    mcuConnection.sendCommand(command)
  }
  func remoteControlViewDidReleaseForward(_ view: RemoteControlView) {
    let command = MCUConnectionCommand.forward(0).commandValue
    mcuConnection.sendCommand(command)
  }

  func remoteControlViewDidPressBackward(_ view: RemoteControlView) {
    let command = MCUConnectionCommand.backward(persistentConfiguration.motorPower).commandValue
    mcuConnection.sendCommand(command)
  }
  func remoteControlViewDidReleaseBackward(_ view: RemoteControlView) {
    let command = MCUConnectionCommand.backward(0).commandValue
    mcuConnection.sendCommand(command)
  }

  func remoteControlViewDidPressLeft(_ view: RemoteControlView) {
    let command = MCUConnectionCommand.left(1).commandValue
    mcuConnection.sendCommand(command)
  }
  func remoteControlViewDidReleaseLeft(_ view: RemoteControlView) {
    let command = MCUConnectionCommand.left(0).commandValue
    mcuConnection.sendCommand(command)
  }

  func remoteControlViewDidPressRight(_ view: RemoteControlView) {
    let command = MCUConnectionCommand.right(1).commandValue
    mcuConnection.sendCommand(command)
  }
  func remoteControlViewDidReleaseRight(_ view: RemoteControlView) {
    let command = MCUConnectionCommand.right(0).commandValue
    mcuConnection.sendCommand(command)
  }

  // MARK: Control Button Actions

  func presentInPopover(
    controller: UIViewController & UIPopoverPresentationControllerDelegate,
    sender: UIView
  ) {
    if let popover = controller.popoverPresentationController {
      popover.sourceView = sender
      popover.sourceRect = sender.bounds
      popover.permittedArrowDirections = .down
      popover.delegate = controller
    }
    present(controller, animated: true)
  }

  func remoteControlView(_ view: RemoteControlView, didPressSteeringAdjustment sender: UIButton) {
    let configSliderViewController = ConfigSliderViewController()
    configSliderViewController.delegate = self
    configSliderViewController.slider.value = persistentConfiguration.steeringAdjustment

    steeringAdjustmentPowerViewController = configSliderViewController
    presentInPopover(controller: configSliderViewController, sender: sender)
  }

  func remoteControlView(_ view: RemoteControlView, didPressMotorPowerAdjustment sender: UIButton) {
    let configSliderViewController = ConfigSliderViewController()
    configSliderViewController.delegate = self
    configSliderViewController.slider.value = Float(persistentConfiguration.motorPower) / 255.0

    motorPowerViewController = configSliderViewController
    presentInPopover(controller: configSliderViewController, sender: sender)
  }

  func remoteControlView(_ view: RemoteControlView, didPressLogs sender: UIButton) {
    let controller = LogsViewController(with: logsSource)
    logsViewController = controller
    presentInPopover(controller: controller, sender: sender)
  }

  // MARK: MCUConnectionDelegate

  func mcuConnection(_ sender: MCUConnection, didDisconnectWithError error: (any Error)?) {
    let errorMessage = "Controller: error " + (error?.localizedDescription ?? "Unknown error")
    logsSource.logMessage(errorMessage)
  }

  func mcuConnectionDelegateDidConnect(_ sender: MCUConnection) {
    logsSource.logMessage("Controller: connected")
    sendStartupConfiguration()
  }

  // MARK: CameraConnectionDelegate

  func cameraConnectionDidStartSearchingForCamera(_ cameraConnection: CameraConnection) {
    logsSource.logMessage("Camera: Searching...")
  }

  func cameraConnectionDidFindCamera(_ cameraConnection: CameraConnection) {
    logsSource.logMessage("Camera: Connecting...")
  }

  func cameraConnectionDidStartConnectionToCamera(_ cameraConnection: CameraConnection) {
    logsSource.logMessage("Camera: Did start connection")
  }

  func cameraConnection(_ cameraConnection: CameraConnection, didFailToConnectWithError error: (any Error)?) {
    logsSource.logMessage("Camera: error \(error?.localizedDescription ?? "Unknown error")")
  }

  func cameraConnection(_ cameraConnection: CameraConnection, didReceiveFrame frame: UIImage) {
    remoteControlView.cameraImageView.image = frame
  }

  // MARK: PowerSliderViewControllerDelegate

  func configSliderViewController(_ controller: ConfigSliderViewController?, didChangeValue value: Float) {
    let val = UInt8(value * 255)

    if controller === steeringAdjustmentPowerViewController {
      persistentConfiguration.steeringAdjustment = value
      let command = MCUConnectionCommand.steering(val).commandValue
      mcuConnection.sendCommand(command)
    } else if controller === motorPowerViewController {
      persistentConfiguration.motorPower = val
      let command = MCUConnectionCommand.power(val).commandValue
      mcuConnection.sendCommand(command)
    }
  }

  // MARK: Configuration

  private func sendStartupConfiguration() {
    let steeringVal = UInt8(persistentConfiguration.steeringAdjustment * 255)
    mcuConnection.sendCommand(MCUConnectionCommand.steering(steeringVal).commandValue)

    mcuConnection.sendCommand(MCUConnectionCommand.power(persistentConfiguration.motorPower).commandValue)
  }
}
