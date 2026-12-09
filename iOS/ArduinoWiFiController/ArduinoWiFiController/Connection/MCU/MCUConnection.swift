// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import CocoaAsyncSocket
import Darwin

@MainActor
protocol MCUConnectionDelegate: AnyObject {
  func mcuConnectionDelegateDidConnect(_ sender: MCUConnection)
  func mcuConnection(_ sender: MCUConnection, didDisconnectWithError error: (any Error)?)
}

@MainActor
final class MCUConnection: NSObject, @unchecked Sendable, @MainActor GCDAsyncSocketDelegate {

  private static let mcuMDNS = "arduino_robot.local"
  private static let port: UInt16 = 23

  private static let reconnectTimeInterval: TimeInterval = 3
  private static let connectTimeoutInterval: TimeInterval = 10
  private static let writeTimeoutInterval: TimeInterval = 2
  private static let pingInterval: TimeInterval = 2

  weak var delegate: (any MCUConnectionDelegate)?

  private let socket: GCDAsyncSocket
  private var pingTimer: Timer?
  private var lastConnectedAddress: String?

  override init() {
    socket = GCDAsyncSocket()
    super.init()
    socket.delegate = self
    socket.delegateQueue = .main // Maintain the promise to @MainActor
  }

  func connect() {
    guard !socket.isConnected else { return }

    if let lastConnectedAddress {
      initializeConnection(toHost: lastConnectedAddress, port: Self.port)
    } else {
      initializeConnection(toHost: Self.mcuMDNS, port: Self.port)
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

  private func initializeConnection(toHost host: String, port: UInt16) {
    do {
      try socket.connect(toHost: host, onPort: port, withTimeout: Self.connectTimeoutInterval)
    } catch {
      delegate?.mcuConnection(self, didDisconnectWithError: error)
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
    RunLoop.main.add(timer, forMode: .common)
    pingTimer = timer
  }

  private func stopPingTimer() {
    pingTimer?.invalidate()
    pingTimer = nil
  }

  @objc private func pingTimerFired(_ timer: Timer) {
    sendCommand(MCUConnectionCommand.ping.commandValue)
  }

  // MARK: - GCDAsyncSocketDelegate

  func socket(_ sock: GCDAsyncSocket, didConnectToHost host: String, port: UInt16) {
    sock.configureKeepAlive()

    delegate?.mcuConnectionDelegateDidConnect(self)
    startPingTimer()

    lastConnectedAddress = sock.connectedHost ?? host
  }

  func socketDidDisconnect(_ sock: GCDAsyncSocket, withError err: (any Error)?) {
    delegate?.mcuConnection(self, didDisconnectWithError: err)
    stopPingTimer()

    // Try to reconnect
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.reconnectTimeInterval) { [weak self] in
      self?.connect()
    }
  }
}

// MARK: - GCDAsyncSocket + KeepAlive

private extension GCDAsyncSocket {

  /// Configures TCP keep-alive socket options.
  ///
  /// The CC3000 does not handle TCP keep-alive packets, but they may still help
  /// prevent intermediary network devices from closing the TCP connection due to
  /// communication inactivity.
  ///
  func configureKeepAlive() {
    perform { [weak self] in
      guard let self else { return }

      let socketFD = self.socketFD()
      guard socketFD >= 0 else { return }

      var enable: Int32 = 1
      var idle: Int32 = 15
      var interval: Int32 = 5
      var count: Int32 = 3
      var rxtDropTime: Int32 = 15 // fast retry drop

      let optionSize = socklen_t(MemoryLayout<Int32>.size)

      setsockopt(socketFD, SOL_SOCKET, SO_KEEPALIVE, &enable, optionSize)
      setsockopt(socketFD, IPPROTO_TCP, TCP_KEEPALIVE, &idle, optionSize)
      setsockopt(socketFD, IPPROTO_TCP, TCP_KEEPINTVL, &interval, optionSize)
      setsockopt(socketFD, IPPROTO_TCP, TCP_KEEPCNT, &count, optionSize)
      setsockopt(socketFD, IPPROTO_TCP, TCP_RXT_CONNDROPTIME, &rxtDropTime, optionSize)
    }
  }
}
