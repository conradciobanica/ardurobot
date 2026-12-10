// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import UIKit
import CocoaAsyncSocket

@MainActor
protocol CameraConnectionDelegate: AnyObject {
  func cameraConnectionDidStartSearchingForCamera(_ cameraConnection: CameraConnection)
  func cameraConnectionDidFindCamera(_ cameraConnection: CameraConnection)
  func cameraConnectionDidStartConnectionToCamera(_ cameraConnection: CameraConnection)

  func cameraConnection(_ cameraConnection: CameraConnection, didReceiveFrame frame: UIImage?)
  func cameraConnection(_ cameraConnection: CameraConnection, didFailToConnectWithError error: (any Error)?)
}

@MainActor
final class CameraConnection: NSObject, @MainActor CameraDiscoveryDelegate, @unchecked Sendable {

  private var cameraDiscovery: CameraDiscovery

  // How much to wait for camera image data before giving up
  private static let cameraURLSessionTimout: TimeInterval = 10

  // JPEG SOI/EOI
  private static let startFrameMarker = Data([0xFF, 0xD8])
  private static let endFrameMarker = Data([0xFF, 0xD9])

  weak var delegate: (any CameraConnectionDelegate)?

  lazy var cameraURLSession: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = Self.cameraURLSessionTimout
    return URLSession(
      configuration: configuration,
      delegate: self,
      delegateQueue: .main
    )
  }()

  private var cameraImageData = Data()

  override init() {
    cameraDiscovery = CameraDiscovery()
    super.init()
    cameraDiscovery.delegate = self
    cameraDiscovery.startSearchingForCamera()
  }

  func startCameraStream(ipAddress: String) {
    guard let request = URLRequest.cameraVideoStreamURL(ipAddress: ipAddress) else { return }

    cameraImageData = Data()
    cameraURLSession.dataTask(with: request).resume()

    delegate?.cameraConnectionDidStartConnectionToCamera(self)
  }

  // MARK: CameraDiscoveryDelegate

  func cameraDiscoveryDidStartSearchingForCamera(_ discovery: CameraDiscovery) {
    delegate?.cameraConnectionDidStartSearchingForCamera(self)
  }

  func cameraDiscovery(_ discovery: CameraDiscovery, didFailWithError error: any Error) {
    delegate?.cameraConnection(self, didFailToConnectWithError: error)
  }

  func cameraDiscoveryDidFindCamera(_ discovery: CameraDiscovery) {
    delegate?.cameraConnectionDidFindCamera(self)
  }

  func cameraDiscovery(_ discovery: CameraDiscovery, didResolveIPAddress ipAddress: String) {
    startCameraStream(ipAddress: ipAddress)
  }
}

// MARK: - URLSessionDataDelegate

extension CameraConnection: @preconcurrency URLSessionDataDelegate {

  @MainActor
  func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
    cameraImageData.append(data)

    // Extract the last JPEG from the data
    guard let endRange = cameraImageData.range(
      of: Self.endFrameMarker,
      options: .backwards
    ) else {
      return
    }
    guard let startRange = cameraImageData.range(
      of: Self.startFrameMarker,
      options: .backwards,
      in: cameraImageData.startIndex..<endRange.lowerBound
    ) else {
      return
    }

    // Decode and notify
    let frameRange = startRange.lowerBound..<endRange.upperBound
    let imageData = cameraImageData.subdata(in: frameRange)

    if let frame = UIImage(data: imageData) {
      delegate?.cameraConnection(self, didReceiveFrame: frame)
    }

    // Clean all the images up to and including the last decoded JPEG
    cameraImageData.removeSubrange(cameraImageData.startIndex..<endRange.upperBound)
  }

  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
    if let error {
      delegate?.cameraConnection(self, didFailToConnectWithError: error)
    }

    // Start search again for the camera
    cameraDiscovery.startSearchingForCamera()
  }
}
