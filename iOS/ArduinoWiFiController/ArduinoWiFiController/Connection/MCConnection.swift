//
//  MCConnection.swift
//  ArduinoWiFiController
//
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import Foundation
import CocoaAsyncSocket

protocol MCConnectionDelegate: AnyObject {
  func mcConnectionDelegateDidConnect(_ sender: MCConnection)
  func mcConnection(_ sender: MCConnection, didDisconnectWithError error: (any Error)?)
}

final class MCConnection: NSObject, @unchecked Sendable, GCDAsyncSocketDelegate {

  private static let mcMDNS = "arduino_robot.local"
  private static let port: UInt16 = 23
  private static let reconnectTimeInterval: TimeInterval = 5
  private static let timeoutInterval: TimeInterval = 10

  weak var delegate: (any MCConnectionDelegate)?

  private var socket: GCDAsyncSocket?
  private var pingTimer: Timer?
  private var lastConnectedAddress: String?

  override init() {
    super.init()
    configureSocket()
  }

  func connect() {
    guard let socket, !socket.isConnected else { return }

    if let lastConnectedAddress {
      initializeConnection(toHost: lastConnectedAddress, port: Self.port)
    }

    initializeConnection(toHost: Self.mcMDNS, port: Self.port)
  }

  func disconnect() {
    guard let socket, !socket.isDisconnected else { return }
    socket.disconnect()
  }

  func sendCommand(_ command: Data) {
    guard let socket else { return }
    socket.write(command, withTimeout: Self.timeoutInterval, tag: 0)
  }

  // MARK: - Private

  private func configureSocket() {
    socket = GCDAsyncSocket(delegate: self, delegateQueue: .main)
  }

  private func initializeConnection(toHost host: String, port: UInt16) {
    do {
      try socket?.connect(toHost: host, onPort: port, withTimeout: Self.timeoutInterval)
    } catch {
      delegate?.mcConnection(self, didDisconnectWithError: error)
    }
  }

  // MARK: - Ping Timer

  private func startPingTimer() {
    guard pingTimer == nil else { return }

    let timer = Timer(timeInterval: 5, target: self, selector: #selector(pingTimerFired(_:)), userInfo: nil, repeats: true)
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
    delegate?.mcConnectionDelegateDidConnect(self)
    lastConnectedAddress = sock.connectedHost ?? host
    startPingTimer()
  }

  func socketDidDisconnect(_ sock: GCDAsyncSocket, withError err: (any Error)?) {
    delegate?.mcConnection(self, didDisconnectWithError: err)
    stopPingTimer()

    // Try later to reconnect using GCD
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.reconnectTimeInterval) { [weak self] in
      self?.connect()
    }
  }
}
