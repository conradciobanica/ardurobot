// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import CocoaAsyncSocket
import Darwin

@MainActor
protocol MCConnectionDelegate: AnyObject {
  func mcConnectionDelegateDidConnect(_ sender: MCConnection)
  func mcConnection(_ sender: MCConnection, didDisconnectWithError error: (any Error)?)
}

final class MCConnection: NSObject, @unchecked Sendable, GCDAsyncSocketDelegate {

  private static let mcMDNS = "arduino_robot.local"
  private static let port: UInt16 = 23

  private static let reconnectTimeInterval: TimeInterval = 3
  private static let connectTimeoutInterval: TimeInterval = 10
  private static let writeTimeoutInterval: TimeInterval = 2
  private static let pingInterval: TimeInterval = 2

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
    assert(Thread.isMainThread)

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
    assert(Thread.isMainThread)

    pingTimer?.invalidate()
    pingTimer = nil
  }

  @objc private func pingTimerFired(_ timer: Timer) {
    sendCommand(MCConnectionCommand.ping.commandValue)
  }

  private func configureKeepAlive(on sock: GCDAsyncSocket) {
    sock.perform {
      let socketFD = sock.socketFD()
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

  // MARK: - GCDAsyncSocketDelegate

  func socket(_ sock: GCDAsyncSocket, didConnectToHost host: String, port: UInt16) {
    configureKeepAlive(on: sock)

    DispatchQueue.main.async { [weak self] in
      guard let self, let delegate else { return }
      delegate.mcConnectionDelegateDidConnect(self)
      startPingTimer()
    }

    lastConnectedAddress = sock.connectedHost ?? host
  }

  func socketDidDisconnect(_ sock: GCDAsyncSocket, withError err: (any Error)?) {
    DispatchQueue.main.async { [weak self] in
      guard let self, let delegate else { return }
      delegate.mcConnection(self, didDisconnectWithError: err)
      stopPingTimer()
    }

    // Try to reconnect
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.reconnectTimeInterval) { [weak self] in
      self?.connect()
    }
  }
}
