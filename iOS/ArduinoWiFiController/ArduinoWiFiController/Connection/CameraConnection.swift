// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import UIKit
import CocoaAsyncSocket
import Network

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

  private var nwBrowser: NWBrowser
  private var nwConnection: NWConnection?

  lazy var cameraURLSession: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = 20
    return URLSession(
      configuration: configuration,
      delegate: self,
      delegateQueue: nil // internal serial
    )
  }()

  private var cameraImageData = Data()

  override init() {
    nwBrowser = NWBrowser(
      for: .bonjour(
        type: Self.searchedCameraDeviceServiceType,
        domain: Self.searchedCameraDeviceDomain
      ),
      using: .init()
    )

    super.init()

    nwBrowser.stateUpdateHandler = { [weak self] newState in
      guard let self else { return }

      switch newState {
      case .failed(let error):
        MainActor.assumeIsolated {
          delegate?.cameraConnection(self, didFailToConnectWithError: error)
        }

      default:
        // The other states are transient and not relevant to the app
        break
      }
    }

    nwBrowser.browseResultsChangedHandler = { [weak self] _, changes in
      guard let self else { return }

      for change in changes {
        switch change {
        case .added(let result):
          self.resolveIPAddress(for: result.endpoint)
          MainActor.assumeIsolated {
            delegate?.cameraConnectionDidFindCamera(self)
          }
          nwBrowser.cancel()

        default:
          // The other changes are not relevant for the IP address resolution
          break
        }
      }
    }

    startSearchingForCamera()
  }

  private func startSearchingForCamera() {
    nwBrowser.start(queue: .main)
  }

  func resolveIPAddress(for endpoint: NWEndpoint) {
    nwConnection = NWConnection(to: endpoint, using: .tcp) // Use .tcp since the service is _http._tcp

    let handleFailure: @Sendable () -> Void = { [weak self] in
      guard let self else { return }
      MainActor.assumeIsolated {
        delegate?.cameraConnection(self, didFailToConnectWithError: NetServiceError.didNotResolve)
      }
      startSearchingForCamera()
    }

    nwConnection?.stateUpdateHandler = { [weak self] state in
      guard let self, let nwConnection else { return }

      switch state {
      case .ready:
        if let remoteEndpoint = nwConnection.currentPath?.remoteEndpoint,
           case .hostPort(let host, _) = remoteEndpoint {
          switch host {
          case .ipv4(let ipv4):
            startCameraStream(ipAddress: ipv4.cleanString)
          case .ipv6(let ipv6):
            startCameraStream(ipAddress: ipv6.cleanString)
          default:
            handleFailure()
          }
        } else {
          handleFailure()
        }
        nwConnection.cancel() // After resolving the IP the connection is no longer necessary

      case .failed:
        nwConnection.cancel()
        handleFailure()

      default:
        // The other states are not relevant for the IP address resolution
        break
      }
    }

    nwConnection?.start(queue: .main)
  }

  func startCameraStream(ipAddress: String) {
    guard let videoStreamURL = URL(
      string: "http://\(ipAddress):80/video.cgi"
    ) else { return }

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
