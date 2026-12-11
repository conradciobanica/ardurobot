// This file is distributed under the MIT License <https://mit-license.org>

import Network
import Mockable

protocol CameraDiscoveryDelegate: AnyObject {
  func cameraDiscoveryDidStartSearchingForCamera(_ discovery: CameraDiscovery)
  func cameraDiscovery(_ discovery: CameraDiscovery, didFailWithError error: Error)

  func cameraDiscoveryDidFindCamera(_ discovery: CameraDiscovery)
  func cameraDiscovery(_ discovery: CameraDiscovery, didResolveIPAddress ipAddress: String)
}

@Mockable
protocol CameraDiscoveryProtocol {
  var delegate: (any CameraDiscoveryDelegate)? { get set}
  func startSearchingForCamera()
}

final class CameraDiscovery: CameraDiscoveryProtocol, @unchecked Sendable {

  enum CameraDiscoveryError: Error {
    case unknownTypeOfHost
    case unknownTypeOfEndpoint
  }

  private static let searchedCameraDeviceName = "DCS-930L"
  private static let searchedCameraDeviceServiceType = "_http._tcp."
  private static let searchedCameraDeviceDomain = "local."

  weak var delegate: (any CameraDiscoveryDelegate)?

  private let nwBrowser: NWBrowser
  private var nwConnection: NWConnection?

  init() {
    nwBrowser = NWBrowser(
      for: .bonjour(
        type: Self.searchedCameraDeviceServiceType,
        domain: Self.searchedCameraDeviceDomain
      ),
      using: .init()
    )

    nwBrowser.stateUpdateHandler = { [weak self] newState in
      guard let self else { return }

      switch newState {
      case .failed(let error):
        delegate?.cameraDiscovery(self, didFailWithError: error)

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
          guard case let .service(name, _, _, _) = result.endpoint,
                name.hasPrefix(Self.searchedCameraDeviceName) else {
            // Filter to select the right device if more are present
            continue
          }
          self.resolveIPAddress(for: result.endpoint)
          delegate?.cameraDiscoveryDidFindCamera(self)
          nwBrowser.cancel()

        default:
          // The other changes are not relevant for the IP address resolution
          break
        }
      }
    }
  }

  private func resolveIPAddress(for endpoint: NWEndpoint) {
    nwConnection = NWConnection(to: endpoint, using: .tcp) // Use .tcp since the service is _http._tcp

    let handleFailure: @Sendable (Error) -> Void = { [weak self] error in
      guard let self else { return }
      delegate?.cameraDiscovery(self, didFailWithError: error)
    }

    nwConnection?.stateUpdateHandler = { [weak self] state in
      guard let self, let nwConnection else { return }

      switch state {
      case .ready:
        if let remoteEndpoint = nwConnection.currentPath?.remoteEndpoint,
           case .hostPort(let host, _) = remoteEndpoint {
          switch host {
          case .ipv4(let ipv4):
            delegate?.cameraDiscovery(self, didResolveIPAddress: ipv4.stringValue)
          case .ipv6(let ipv6):
            delegate?.cameraDiscovery(self, didResolveIPAddress: ipv6.stringValue)
          default:
            handleFailure(CameraDiscoveryError.unknownTypeOfHost)
          }
        } else {
          handleFailure(CameraDiscoveryError.unknownTypeOfEndpoint)
        }
        nwConnection.cancel() // After resolving the IP the connection is no longer necessary

      case .failed(let error):
        nwConnection.cancel()
        handleFailure(error)

      default:
        // The other states are not relevant for the IP address resolution
        break
      }
    }

    nwConnection?.start(queue: .main)
  }

  func startSearchingForCamera() {
    nwBrowser.start(queue: .main)
    delegate?.cameraDiscoveryDidStartSearchingForCamera(self)
  }
}
