// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import CocoaAsyncSocket

@MainActor
protocol MCConnectionDelegate: AnyObject {
  func mcConnectionDelegateDidConnect(_ sender: MCConnection)
  func mcConnection(_ sender: MCConnection, didDisconnectWithError error: (any Error)?)
}

final class MCConnection: NSObject, @unchecked Sendable, GCDAsyncSocketDelegate {

  private static let mcMDNS = "arduino_robot.local"
  private static let port: UInt16 = 23

  private static let reconnectTimeInterval: TimeInterval = 5
  private static let connectTimeoutInterval: TimeInterval = 10
  private static let writeTimeoutInterval: TimeInterval = 2
  private static let pingInterval: TimeInterval = 3

  weak var delegate: (any MCConnectionDelegate)?

  private var socket: GCDAsyncSocket
  private var pingTimer: Timer?
  private var lastConnectedAddress: String?

  override init() {
    socket = GCDAsyncSocket()
    super.init()
    socket.delegate = self
    socket.delegateQueue = .main
  }

  func connect() {
    guard !socket.isConnected else { return }

    if let lastConnectedAddress {
      initializeConnection(toHost: lastConnectedAddress, port: Self.port)
    } else {
      initializeConnection(toHost: Self.mcMDNS, port: Self.port)
    }
  }

  func disconnect() {
    guard !socket.isDisconnected else { return }
    socket.disconnect()
  }

  func sendCommand(_ command: Data) {
    guard socket.isConnected else { return }
    socket.write(command, withTimeout: Self.writeTimeoutInterval, tag: 0)
  }

  // MARK: - Private

  private func initializeConnection(toHost host: String, port: UInt16) {
    do {
      try socket.connect(toHost: host, onPort: port, withTimeout: Self.connectTimeoutInterval)
    } catch {
      DispatchQueue.main.async { [weak self] in
        guard let self, let delegate else { return }
        delegate.mcConnection(self, didDisconnectWithError: error)
      }
    }
  }

  // MARK: - Ping Timer

  private func startPingTimer() {
    guard pingTimer == nil else { return }
    let timer = Timer(
      timeInterval: Self.pingInterval,
      target: self,
      selector: #selector(pingTimerFired(_:)),
      userInfo: nil,
      repeats: true
    )
    RunLoop.current.add(timer, forMode: .default)
    pingTimer = timer
  }

  private func stopPingTimer() {
    pingTimer?.invalidate()
    pingTimer = nil
  }

  @objc private func pingTimerFired(_ timer: Timer) {
    sendCommand(MCConnectionCommands.ping.commandValue)
  }

  // MARK: - GCDAsyncSocketDelegate

  func socket(_ sock: GCDAsyncSocket, didConnectToHost host: String, port: UInt16) {
    DispatchQueue.main.async { [weak self] in
      guard let self, let delegate else { return }
      delegate.mcConnectionDelegateDidConnect(self)
    }
    lastConnectedAddress = sock.connectedHost ?? host
    startPingTimer()
  }

  func socketDidDisconnect(_ sock: GCDAsyncSocket, withError err: (any Error)?) {
    DispatchQueue.main.async { [weak self] in
      guard let self, let delegate else { return }
      delegate.mcConnection(self, didDisconnectWithError: err)
    }
    stopPingTimer()

    // Try to reconnect
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.reconnectTimeInterval) { [weak self] in
      self?.connect()
    }
  }
}
