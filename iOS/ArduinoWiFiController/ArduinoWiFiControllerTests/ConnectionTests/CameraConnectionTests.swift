// This file is distributed under the MIT License <https://mit-license.org>

import Mockable
import Testing
import UIKit
@testable import Robot

@MainActor
struct CameraConnectionTests {

  private enum TestError: Error, Equatable {
    case sample
  }

  private let cameraDiscovery: MockCameraDiscoveryProtocol
  private let cameraVideoStream: MockCameraVideoStreamProtocol
  private let delegate: MockCameraConnectionDelegate
  private let cameraConnection: CameraConnection

  init() {
    cameraDiscovery = MockCameraDiscoveryProtocol(policy: .relaxedVoid)
    cameraVideoStream = MockCameraVideoStreamProtocol(policy: .relaxedVoid)
    delegate = MockCameraConnectionDelegate(policy: .relaxedVoid)
    cameraConnection = CameraConnection(
      cameraDiscovery: cameraDiscovery,
      cameraVideoStream: cameraVideoStream
    )
    cameraConnection.delegate = delegate
  }

  @Test func `when initialized with dependencies, delegates are set`() {
    // Assert
    verify(cameraDiscovery)
      .delegate(newValue: .matching { $0 === cameraConnection })
      .setCalled(.once)
    verify(cameraVideoStream)
      .delegate(newValue: .matching { $0 === cameraConnection })
      .setCalled(.once)
  }

  @Test func `when startSearchingForCamera is called, cameraDiscovery starts searching`() {
    // Act
    cameraConnection.startSearchingForCamera()

    // Assert
    verify(cameraDiscovery)
      .startSearchingForCamera()
      .called(.once)
  }

  // MARK: - CameraDiscoveryDelegate

  @Test func `when cameraDiscoveryDidStartSearchingForCamera is called, delegate is notified`() {
    // Act
    cameraConnection.cameraDiscoveryDidStartSearchingForCamera(CameraDiscovery())

    // Assert
    verify(delegate)
      .cameraConnectionDidStartSearchingForCamera(.matching { $0 === cameraConnection })
      .called(.once)
  }

  @Test func `when cameraDiscovery fails with error, delegate is notified and searching restarts`() {
    // Arrange
    let expectedError = TestError.sample

    // Act
    cameraConnection.cameraDiscovery(CameraDiscovery(), didFailWithError: expectedError)

    // Assert
    verify(delegate)
      .cameraConnection(
        .matching { $0 === cameraConnection },
        didFailToConnectWithError: .matching { ($0 as? TestError) == expectedError }
      )
      .called(.once)
    verify(cameraDiscovery)
      .startSearchingForCamera()
      .called(.once)
  }

  @Test func `when cameraDiscoveryDidFindCamera is called, delegate is notified`() {
    // Act
    cameraConnection.cameraDiscoveryDidFindCamera(CameraDiscovery())

    // Assert
    verify(delegate)
      .cameraConnectionDidFindCamera(.matching { $0 === cameraConnection })
      .called(.once)
  }

  @Test func `when cameraDiscovery resolves IP address, cameraVideoStream connects to IP address`() {
    // Arrange
    let expectedIPAddress = "192.168.1.100"

    // Act
    cameraConnection.cameraDiscovery(CameraDiscovery(), didResolveIPAddress: expectedIPAddress)

    // Assert
    verify(cameraVideoStream)
      .connect(to: .value(expectedIPAddress))
      .called(.once)
  }

  // MARK: - CameraVideoStreamDelegate

  @Test func `when cameraVideoStreamDidConnect is called, delegate is notified`() {
    // Act
    cameraConnection.cameraVideoStreamDidConnect(CameraVideoStream())

    // Assert
    verify(delegate)
      .cameraConnectionDidStartConnectionToCamera(.matching { $0 === cameraConnection })
      .called(.once)
  }

  @Test func `when cameraVideoStream receives frame, delegate receives same frame`() {
    // Arrange
    let expectedFrame = UIImage()

    // Act
    cameraConnection.cameraVideoStream(CameraVideoStream(), didReceiveFrame: expectedFrame)

    // Assert
    verify(delegate)
      .cameraConnection(
        .matching { $0 === cameraConnection },
        didReceiveFrame: .matching { $0 === expectedFrame }
      )
      .called(.once)
  }

  @Test func `when cameraVideoStream fails with error, delegate is notified and searching restarts`() {
    // Arrange
    let expectedError = TestError.sample

    // Act
    cameraConnection.cameraVideoStream(CameraVideoStream(), didFailWithError: expectedError)

    // Assert
    verify(delegate)
      .cameraConnection(
        .matching { $0 === cameraConnection },
        didFailToConnectWithError: .matching { ($0 as? TestError) == expectedError }
      )
      .called(.once)
    verify(cameraDiscovery)
      .startSearchingForCamera()
      .called(.once)
  }
}
