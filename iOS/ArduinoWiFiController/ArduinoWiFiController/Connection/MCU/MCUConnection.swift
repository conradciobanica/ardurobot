// This file is distributed under the MIT License <https://mit-license.org>

import CocoaAsyncSocket
import Foundation
import Mockable

@MainActor @Mockable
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

  private let socket: any GCDAsyncSocketProtocol
  private var pingTimer: Timer?
  private var lastConnectedAddress: String?

  init(socket: any GCDAsyncSocketProtocol = GCDAsyncSocket()) {
    self.socket = socket
    super.init()
    self.socket.delegate = self
    self.socket.delegateQueue = .main // Maintain the promise to @MainActor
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

  // MARK: Ping Timer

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

  // MARK: GCDAsyncSocketDelegate

  func socket(_ sock: GCDAsyncSocket, didConnectToHost host: String, port: UInt16) {
    // The CC3000 does not handle TCP keep-alive packets, but they may still help
    // prevent intermediary network devices from closing the TCP connection due to
    // communication inactivity.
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

// MARK: - Testability

@Mockable
protocol GCDAsyncSocketProtocol: AnyObject {
  var delegate: (any GCDAsyncSocketDelegate)? { get set }
  var delegateQueue: DispatchQueue? { get set }
  var isConnected: Bool { get }
  var isDisconnected: Bool { get }

  func connect(toHost host: String, onPort port: UInt16, withTimeout timeout: TimeInterval) throws
  func disconnect()
  func write(_ data: Data?, withTimeout timeout: TimeInterval, tag: Int)
}

extension GCDAsyncSocket: GCDAsyncSocketProtocol {}
