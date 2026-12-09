// This file is distributed under the MIT License <https://mit-license.org>

import CocoaAsyncSocket
import Darwin

extension GCDAsyncSocket {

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
