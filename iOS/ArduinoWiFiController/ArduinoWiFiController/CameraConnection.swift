//
//  CameraConnection.swift
//  ArduinoWiFiController
//
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import Foundation
import UIKit
import CocoaAsyncSocket

protocol CameraConnectionDelegate: AnyObject {
  func cameraConnectionDidFindCamera(_ cameraConnection: CameraConnection)
  func cameraConnection(_ cameraConnection: CameraConnection, didReceiveFrame frame: UIImage?)
  func cameraConnection(_ cameraConnection: CameraConnection, didFailToConnectWithError error: (any Error)?)
}

final class CameraConnection: NSObject, NetServiceBrowserDelegate, NetServiceDelegate, URLSessionDataDelegate {

  private static let searchedCameraDeviceName = "DCS-930L"
  private static let searchedCameraDeviceServiceType = "_http._tcp."
  private static let searchedCameraDeviceDomain = "local."
  private static let resolveCameraServiceTimeout: TimeInterval = 20
  private static let errorDomain = "CameraConnectionErrorDomain"
  private static let endFrameMarker = Data([0xFF, 0xD9])

  weak var delegate: (any CameraConnectionDelegate)?

  private var netServiceBrowser: NetServiceBrowser?
  private var cameraNetService: NetService?
  private var cameraURLSession: URLSession?

  private var cameraImageData = Data()

  func startScanningForCamera() {
    if netServiceBrowser == nil {
      let browser = NetServiceBrowser()
      browser.delegate = self
      netServiceBrowser = browser
    }

    netServiceBrowser?.searchForServices(
      ofType: Self.searchedCameraDeviceServiceType,
      inDomain: Self.searchedCameraDeviceDomain
    )
  }

  // MARK: - NetServiceBrowserDelegate

  func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
    let error = connectionError(withMessage: "Search for camera did not happen.")
    delegate?.cameraConnection(self, didFailToConnectWithError: error)
  }

  func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
    if service.name.contains(Self.searchedCameraDeviceName) {
      delegate?.cameraConnectionDidFindCamera(self)

      browser.stop()
      cameraNetService = service
      service.delegate = self
      service.resolve(withTimeout: Self.resolveCameraServiceTimeout)
    }
  }

  func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
    // Nothing to do
  }

  func netServiceBrowserDidStopSearch(_ browser: NetServiceBrowser) {
    // Nothing to do
  }

  // MARK: - NetServiceDelegate

  func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
    let error = connectionError(withMessage: "Unable to resolve service for camera.")
    delegate?.cameraConnection(self, didFailToConnectWithError: error)
    startScanningForCamera()
  }

  func netServiceDidResolveAddress(_ sender: NetService) {
    guard let addresses = sender.addresses, let firstAddress = addresses.first else { return }
    guard let ipAddress = GCDAsyncSocket.host(fromAddress: firstAddress) else { return }

    let videoStreamAddressString = "http://\(ipAddress):80/video.cgi"
    guard let videoStreamURL = URL(string: videoStreamAddressString) else { return }

    var request = URLRequest(url: videoStreamURL)
    let authStr = "admin:ConradDlink89"
    if let authData = authStr.data(using: .utf8) {
      let authValue = "Basic " + authData.base64EncodedString()
      request.setValue(authValue, forHTTPHeaderField: "Authorization")
    }

    cameraImageData = Data()

    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = 20
    cameraURLSession = URLSession(configuration: configuration, delegate: self, delegateQueue: .main)

    let task = cameraURLSession?.dataTask(with: request)
    task?.resume()
  }

  // MARK: - URLSessionDataDelegate

  func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
    cameraImageData.append(data)

    if let range = cameraImageData.range(of: Self.endFrameMarker) {
      let endLocation = range.upperBound
      let imageData = cameraImageData.subdata(in: 0..<endLocation)

      if let frame = UIImage(data: imageData) {
        delegate?.cameraConnection(self, didReceiveFrame: frame)
      }

      cameraImageData = cameraImageData.subdata(in: endLocation..<cameraImageData.count)
    }
  }

  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
    if let error {
      delegate?.cameraConnection(self, didFailToConnectWithError: error)
    }

    // Restart scanning for camera
    startScanningForCamera()
  }

  // MARK: - Error Helper

  private func connectionError(withMessage message: String) -> NSError {
    return NSError(domain: Self.errorDomain, code: 0, userInfo: [NSLocalizedDescriptionKey: message])
  }
}
