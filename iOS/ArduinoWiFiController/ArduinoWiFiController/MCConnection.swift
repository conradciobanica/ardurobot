//
//  MCConnection.swift
//  ArduinoWiFiController
//
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import Foundation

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
        self.configureSocket()
    }

    func connect() {
        guard let socket = self.socket, !socket.isConnected else { return }

        if let lastAddress = self.lastConnectedAddress {
            self.initializeConnection(toHost: lastAddress, port: Self.port)
        }

        self.initializeConnection(toHost: Self.mcMDNS, port: Self.port)
    }

    func disconnect() {
        guard let socket = self.socket, !socket.isDisconnected else { return }
        socket.disconnect()
    }

    func sendCommand(_ command: Data) {
        self.socket?.write(command, withTimeout: Self.timeoutInterval, tag: 0)
    }

    // MARK: - Private

    private func configureSocket() {
        self.socket = GCDAsyncSocket(delegate: self, delegateQueue: .main)
    }

    private func initializeConnection(toHost host: String, port: UInt16) {
        do {
            try self.socket?.connect(toHost: host, onPort: port, withTimeout: Self.timeoutInterval)
        } catch {
            self.delegate?.mcConnection(self, didDisconnectWithError: error)
        }
    }

    // MARK: - Ping Timer

    private func startPingTimer() {
        guard self.pingTimer == nil else { return }

        let timer = Timer(timeInterval: 5, target: self, selector: #selector(pingTimerFired(_:)), userInfo: nil, repeats: true)
        RunLoop.current.add(timer, forMode: .default)
        self.pingTimer = timer
    }

    private func stopPingTimer() {
        self.pingTimer?.invalidate()
        self.pingTimer = nil
    }

    @objc private func pingTimerFired(_ timer: Timer) {
        self.sendCommand(MCConnectionCommands.pingCommand())
    }

    // MARK: - GCDAsyncSocketDelegate

    func socket(_ sock: GCDAsyncSocket, didConnectToHost host: String, port: UInt16) {
        self.delegate?.mcConnectionDelegateDidConnect(self)
        self.lastConnectedAddress = sock.connectedHost ?? host
        self.startPingTimer()
    }

    func socketDidDisconnect(_ sock: GCDAsyncSocket, withError err: (any Error)?) {
        self.delegate?.mcConnection(self, didDisconnectWithError: err)
        self.stopPingTimer()

        // Try later to reconnect using GCD
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.reconnectTimeInterval) { [weak self] in
            self?.connect()
        }
    }
}
