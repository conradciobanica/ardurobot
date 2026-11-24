// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import UIKit
import CocoaAsyncSocket

@MainActor
protocol CameraConnectionDelegate: AnyObject {
  func cameraConnectionDidFindCamera(_ cameraConnection: CameraConnection)
  func cameraConnection(_ cameraConnection: CameraConnection, didReceiveFrame frame: UIImage?)
  func cameraConnection(_ cameraConnection: CameraConnection, didFailToConnectWithError error: (any Error)?)
}

final class CameraConnection: NSObject, @unchecked Sendable {

  enum NetServiceError: Error {
    case didNotSearch
    case didNotResolve
  }

  private static let searchedCameraDeviceName = "DCS-930L"
  private static let searchedCameraDeviceServiceType = "_http._tcp."
  private static let searchedCameraDeviceDomain = "local."
  private static let resolveCameraServiceTimeout: TimeInterval = 20

  // JPEG SOI/EOI
  private static let startFrameMarker = Data([0xFF, 0xD8])
  private static let endFrameMarker = Data([0xFF, 0xD9])

  weak var delegate: (any CameraConnectionDelegate)?

  lazy var netServiceBrowser: NetServiceBrowser = {
    let browser = NetServiceBrowser()
    browser.delegate = self
    return browser
  }()

  private var cameraNetService: NetService?

  lazy var cameraURLSession: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = 20
    return  URLSession(configuration: configuration,
      delegate: self,
      delegateQueue: nil // internal serial
    )
  }()

  private var cameraImageData = Data()

  override init() {
    super.init()
    startSearchingForCamera()
  }

  private func startSearchingForCamera() {
    netServiceBrowser.searchForServices(
      ofType: Self.searchedCameraDeviceServiceType,
      inDomain: Self.searchedCameraDeviceDomain
    )
  }
}

// MARK: - NetServiceBrowserDelegate

extension CameraConnection: NetServiceBrowserDelegate {

  func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
    DispatchQueue.main.async { [weak self] in
      guard let self, let delegate else { return }
      delegate.cameraConnection(self, didFailToConnectWithError: NetServiceError.didNotSearch)
    }
  }

  func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
    guard service.name.contains(Self.searchedCameraDeviceName) else { return }

    DispatchQueue.main.async { [weak self] in
      guard let self, let delegate else { return }
      delegate.cameraConnectionDidFindCamera(self)
    }

    browser.stop()
    cameraNetService = service
    service.delegate = self
    service.resolve(withTimeout: Self.resolveCameraServiceTimeout)
  }
}

// MARK: - NetServiceDelegate

extension CameraConnection: NetServiceDelegate {

  func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
    DispatchQueue.main.async { [weak self] in
      guard let self, let delegate else { return }
      delegate.cameraConnection(self, didFailToConnectWithError: NetServiceError.didNotResolve)
    }
    cameraNetService = nil
    startSearchingForCamera()
  }

  func netServiceDidResolveAddress(_ sender: NetService) {
    guard let addresses = sender.addresses,
          let firstAddress = addresses.first,
          let ipAddress = GCDAsyncSocket.host(
            fromAddress: firstAddress
          ),
          let videoStreamURL = URL(
            string: "http://\(ipAddress):80/video.cgi"
          )
          else { return }

    cameraNetService = nil

    var request = URLRequest(url: videoStreamURL)

    let authStr = "\(Secrets.cameraUser):\(Secrets.cameraPassword)"
    if let authData = authStr.data(using: .utf8) {
      let authValue = "Basic " + authData.base64EncodedString()
      request.setValue(authValue, forHTTPHeaderField: "Authorization")
    }

    cameraImageData = Data()
    cameraURLSession.dataTask(with: request).resume()
  }
}

// MARK: - URLSessionDataDelegate

extension CameraConnection: URLSessionDataDelegate {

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
      DispatchQueue.main.async { [weak self] in
        guard let self, let delegate else { return }
        delegate.cameraConnection(self, didReceiveFrame: frame)
      }
    }

    // Clean all the images up to and including the last decoded JPEG
    cameraImageData.removeSubrange(cameraImageData.startIndex..<endRange.upperBound)
  }

  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
    if let error {
      DispatchQueue.main.async { [weak self] in
        guard let self, let delegate else { return }
        delegate.cameraConnection(self, didFailToConnectWithError: error)
      }
    }
    // Start search again for the camera
    startSearchingForCamera()
  }
}
