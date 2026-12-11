// This file is distributed under the MIT License <https://mit-license.org>

import CocoaAsyncSocket
import Dispatch
import Mockable
import Testing
@testable import Robot

@MainActor
struct MCUConnectionTests {

  private enum TestError: Error, Equatable {
    case sample
  }

  private let socket: MockGCDAsyncSocketProtocol
  private let delegate: MockMCUConnectionDelegate
  private let mcuConnection: MCUConnection

  init() {
    socket = MockGCDAsyncSocketProtocol(policy: .relaxedVoid)
    delegate = MockMCUConnectionDelegate(policy: .relaxedVoid)
    mcuConnection = MCUConnection(socket: socket)
    mcuConnection.delegate = delegate
  }

  @Test func `when initialized with socket, delegate and delegateQueue are set`() {
    // Assert
    verify(socket)
      .delegate(newValue: .matching { $0 === mcuConnection })
      .setCalled(.once)
    verify(socket)
      .delegateQueue(newValue: .matching { $0 === DispatchQueue.main })
      .setCalled(.once)
  }

  // MARK: Connect

  @Test func `when connect is called while disconnected, socket connects to mDNS host and port`() {
    // Arrange
    given(socket).isConnected.willReturn(false)

    // Act
    mcuConnection.connect()

    // Assert
    verify(socket)
      .connect(toHost: .value("arduino_robot.local"), onPort: .value(23), withTimeout: .value(10))
      .called(.once)
  }

  @Test func `when connect is called while already connected, socket connect is not called`() {
    // Arrange
    given(socket).isConnected.willReturn(true)

    // Act
    mcuConnection.connect()

    // Assert
    verify(socket)
      .connect(toHost: .any, onPort: .any, withTimeout: .any)
      .called(.never)
  }

  @Test func `when connect throws an error, delegate is notified with error`() {
    // Arrange
    let expectedError = TestError.sample
    given(socket)
      .isConnected.willReturn(false)
      .connect(toHost: .any, onPort: .any, withTimeout: .any)
      .willThrow(expectedError)

    // Act
    mcuConnection.connect()

    // Assert
    verify(delegate)
      .mcuConnection(
        .matching { $0 === mcuConnection },
        didDisconnectWithError: .matching { ($0 as? TestError) == expectedError }
      )
      .called(.once)
  }

  // MARK: Disconnect

  @Test func `when disconnect is called while connected, socket disconnects`() {
    // Arrange
    given(socket).isDisconnected.willReturn(false)

    // Act
    mcuConnection.disconnect()

    // Assert
    verify(socket)
      .disconnect()
      .called(.once)
  }

  @Test func `when disconnect is called while already disconnected, socket disconnect is not called`() {
    // Arrange
    given(socket).isDisconnected.willReturn(true)

    // Act
    mcuConnection.disconnect()

    // Assert
    verify(socket)
      .disconnect()
      .called(.never)
  }

  // MARK: Send Command

  @Test func `when sendCommand is called while connected, command is written to socket`() {
    // Arrange
    let command = MCUConnectionCommand.forward(128).commandValue
    given(socket).isConnected.willReturn(true)

    // Act
    mcuConnection.sendCommand(command)

    // Assert
    verify(socket)
      .write(.value(command), withTimeout: .value(2), tag: .value(0))
      .called(.once)
  }

  @Test func `when sendCommand is called while disconnected, socket write is not called`() {
    // Arrange
    let command = MCUConnectionCommand.forward(128).commandValue
    given(socket).isConnected.willReturn(false)

    // Act
    mcuConnection.sendCommand(command)

    // Assert
    verify(socket)
      .write(.any, withTimeout: .any, tag: .any)
      .called(.never)
  }

  // MARK: Ping Timer

  @Test func `when socket didConnect succeeds, ping command is sent after ping interval`() async {
    // Arrange
    given(socket).isConnected.willReturn(true)
    defer { mcuConnection.socketDidDisconnect(GCDAsyncSocket(), withError: nil) }

    // Act
    mcuConnection.socket(GCDAsyncSocket(), didConnectToHost: "arduino_robot.local", port: 23)

    // Assert
    await verify(socket)
      .write(.value(MCUConnectionCommand.ping.commandValue), withTimeout: .value(2), tag: .value(0))
      .calledEventually(.atLeastOnce, before: .seconds(4))
  }

  // MARK: GCDAsyncSocketDelegate

  @Test func `when socketDidDisconnect is called with error, delegate is notified with error`() {
    // Arrange
    let expectedError = TestError.sample

    // Act
    mcuConnection.socketDidDisconnect(GCDAsyncSocket(), withError: expectedError)

    // Assert
    verify(delegate)
      .mcuConnection(
        .matching { $0 === mcuConnection },
        didDisconnectWithError: .matching { ($0 as? TestError) == expectedError }
      )
      .called(.once)
  }

  @Test func `when socketDidDisconnect is called with error, reconnect is attempted after reconnect interval`() async {
    // Arrange
    given(socket).isConnected.willReturn(false)

    // Act
    mcuConnection.socketDidDisconnect(GCDAsyncSocket(), withError: TestError.sample)

    // Assert
    await verify(socket)
      .connect(toHost: .value("arduino_robot.local"), onPort: .value(23), withTimeout: .value(10))
      .calledEventually(.once, before: .seconds(5))
  }
}
