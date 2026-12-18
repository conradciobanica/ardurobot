// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import UIKit
import Mockable

protocol CameraVideoStreamDelegate: AnyObject {
  func cameraVideoStreamDidConnect(_ cameraVideo: CameraVideoStream)
  func cameraVideoStream(_ cameraVideo: CameraVideoStream, didReceiveFrame frame: UIImage)
  func cameraVideoStream(_ cameraVideo: CameraVideoStream, didFailWithError error: Error)
}

@Mockable
protocol CameraVideoStreamProtocol {
  var delegate: (any CameraVideoStreamDelegate)? { get set }
  func connect(to ipAddress: String)
}

final class CameraVideoStream: NSObject, CameraVideoStreamProtocol, @unchecked Sendable {

  // How much to wait for camera image data before giving up
  private static let cameraURLSessionTimout: TimeInterval = 10

  // JPEG SOI/EOI
  private static let startFrameMarker = Data([0xFF, 0xD8])
  private static let endFrameMarker = Data([0xFF, 0xD9])

  weak var delegate: (any CameraVideoStreamDelegate)?

  private var cameraImageData = Data()
  private lazy var cameraURLSession: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = Self.cameraURLSessionTimout
    return URLSession(
       configuration: configuration,
       delegate: self,
       delegateQueue: nil // internal serial
     )
  }()

  func connect(to ipAddress: String) {
    guard let request = URLRequest.cameraVideoStreamURL(ipAddress: ipAddress) else { return }

    cameraImageData = Data()
    cameraURLSession.dataTask(with: request).resume()

    delegate?.cameraVideoStreamDidConnect(self)
  }
}

// MARK: - URLSessionDataDelegate

extension CameraVideoStream: URLSessionDataDelegate {

  func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
    assert(!Thread.isMainThread, "The buffer updates and image decoding must run off the main thread.")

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
        delegate.cameraVideoStream(self, didReceiveFrame: frame)
      }
    }

    // Clean all the images up to and including the last decoded JPEG
    cameraImageData.removeSubrange(cameraImageData.startIndex..<endRange.upperBound)
  }

  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
    assert(!Thread.isMainThread, "The buffer resets and error checks must run off the main thread.")

    cameraImageData = Data()

    if let error {
      DispatchQueue.main.async { [weak self] in
        guard let self, let delegate else { return }
        delegate.cameraVideoStream(self, didFailWithError: error)
      }
    }
  }
}
