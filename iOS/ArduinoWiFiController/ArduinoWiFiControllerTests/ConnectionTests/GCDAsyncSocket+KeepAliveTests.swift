// This file is distributed under the MIT License <https://mit-license.org>

import CocoaAsyncSocket
import Darwin
import Foundation
import Testing
@testable import Robot

struct GCDAsyncSocketKeepAliveTests {

  private final class DummyDelegate: NSObject, GCDAsyncSocketDelegate {}

  @Test func `when configureKeepAlive is called on a socket, keep-alive socket options are set`() throws {
    // Arrange
    let delegate = DummyDelegate()
    let socket = GCDAsyncSocket(delegate: delegate, delegateQueue: .main)
    try socket.accept(onInterface: "127.0.0.1", port: 0)
    defer { socket.disconnect() }

    // Act
    socket.configureKeepAlive()

    // Assert
    socket.perform {
      let socketFD = socket.socketFD()
      #expect(socketFD >= 0)

      var enable: Int32 = 0
      var idle: Int32 = 0
      var interval: Int32 = 0
      var count: Int32 = 0
      var rxtDropTime: Int32 = 0
      var optionSize = socklen_t(MemoryLayout<Int32>.size)

      #expect(getsockopt(socketFD, SOL_SOCKET, SO_KEEPALIVE, &enable, &optionSize) == 0)
      #expect(getsockopt(socketFD, IPPROTO_TCP, TCP_KEEPALIVE, &idle, &optionSize) == 0)
      #expect(getsockopt(socketFD, IPPROTO_TCP, TCP_KEEPINTVL, &interval, &optionSize) == 0)
      #expect(getsockopt(socketFD, IPPROTO_TCP, TCP_KEEPCNT, &count, &optionSize) == 0)
      #expect(getsockopt(socketFD, IPPROTO_TCP, TCP_RXT_CONNDROPTIME, &rxtDropTime, &optionSize) == 0)

      #expect(enable != 0)
      #expect(idle == 15)
      #expect(interval == 5)
      #expect(count == 3)
      #expect(rxtDropTime == 15)
    }
  }
}
