// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import UIKit
import CocoaAsyncSocket
import Mockable

@MainActor @Mockable
protocol CameraConnectionDelegate: AnyObject {
  func cameraConnectionDidStartSearchingForCamera(_ cameraConnection: CameraConnection)
  func cameraConnectionDidFindCamera(_ cameraConnection: CameraConnection)
  func cameraConnectionDidStartConnectionToCamera(_ cameraConnection: CameraConnection)

  func cameraConnection(_ cameraConnection: CameraConnection, didReceiveFrame frame: UIImage)
  func cameraConnection(_ cameraConnection: CameraConnection, didFailToConnectWithError error: (any Error)?)
}

@MainActor
final class CameraConnection:
  NSObject,
  @MainActor CameraDiscoveryDelegate,
  @MainActor CameraVideoStreamDelegate,
  @unchecked Sendable {

  private var cameraDiscovery: CameraDiscoveryProtocol
  private var cameraVideoStream: CameraVideoStreamProtocol

  weak var delegate: (any CameraConnectionDelegate)?

  init(
    cameraDiscovery: CameraDiscoveryProtocol = CameraDiscovery(),
    cameraVideoStream: CameraVideoStreamProtocol = CameraVideoStream()
  ) {
    self.cameraDiscovery = cameraDiscovery
    self.cameraVideoStream = cameraVideoStream

    super.init()

    self.cameraDiscovery.delegate = self
    self.cameraVideoStream.delegate = self
  }

  func startSearchingForCamera() {
    cameraDiscovery.startSearchingForCamera()
  }

  // MARK: CameraDiscoveryDelegate

  func cameraDiscoveryDidStartSearchingForCamera(_ discovery: CameraDiscovery) {
    delegate?.cameraConnectionDidStartSearchingForCamera(self)
  }

  func cameraDiscovery(_ discovery: CameraDiscovery, didFailWithError error: any Error) {
    delegate?.cameraConnection(self, didFailToConnectWithError: error)
    cameraDiscovery.startSearchingForCamera()
  }

  func cameraDiscoveryDidFindCamera(_ discovery: CameraDiscovery) {
    delegate?.cameraConnectionDidFindCamera(self)
  }

  func cameraDiscovery(_ discovery: CameraDiscovery, didResolveIPAddress ipAddress: String) {
    cameraVideoStream.connect(to: ipAddress)
  }

  // MARK: CameraVideoStreamDelegate

  func cameraVideoStreamDidConnect(_ cameraVideo: CameraVideoStream) {
    delegate?.cameraConnectionDidStartConnectionToCamera(self)
  }

  func cameraVideoStream(_ cameraVideo: CameraVideoStream, didReceiveFrame frame: UIImage) {
    delegate?.cameraConnection(self, didReceiveFrame: frame)
  }

  func cameraVideoStream(_ cameraVideo: CameraVideoStream, didFailWithError error: any Error) {
    delegate?.cameraConnection(self, didFailToConnectWithError: error)
    cameraDiscovery.startSearchingForCamera()
  }
}
