// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import Network
import Testing
@testable import Robot

struct IPAddressStringTests {

  @Test func `when IPv4 address is formatted, stringValue returns dotted octets`() throws {
    // Arrange
    let local = try #require(IPv4Address("192.168.1.1"))
    let custom = try #require(IPv4Address(Data([10, 0, 2, 15])))

    // Assert
    #expect(local.stringValue == "192.168.1.1")
    #expect(custom.stringValue == "10.0.2.15")
    #expect(IPv4Address.loopback.stringValue == "127.0.0.1")
    #expect(IPv4Address.any.stringValue == "0.0.0.0")
    #expect(IPv4Address.broadcast.stringValue == "255.255.255.255")
  }

  @Test func `when IPv6 address is formatted, stringValue returns uncompressed lowercase hextets`() throws {
    // Arrange
    let full = try #require(IPv6Address("2001:0db8:85a3:0000:0000:8a2e:0370:7334"))
    let linkLocal = try #require(IPv6Address("fe80::1ff:fe23:4567:890a"))
    let maxAddress = try #require(IPv6Address("ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff"))

    // Assert
    #expect(full.stringValue == "2001:db8:85a3:0:0:8a2e:370:7334")
    #expect(linkLocal.stringValue == "fe80:0:0:0:1ff:fe23:4567:890a")
    #expect(maxAddress.stringValue == "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff")
    #expect(IPv6Address.loopback.stringValue == "0:0:0:0:0:0:0:1")
    #expect(IPv6Address.any.stringValue == "0:0:0:0:0:0:0:0")
  }

  @Test func `when IPv6 address is created from raw bytes, stringValue combines bytes in big-endian order`() throws {
    // Arrange
    let rawBytes = Data([
      0x12, 0x34,
      0x00, 0x01,
      0x01, 0x00,
      0xab, 0xcd,
      0x00, 0x00,
      0x00, 0x00,
      0x00, 0x00,
      0x00, 0xff
    ])
    let address = try #require(IPv6Address(rawBytes))

    // Assert
    #expect(address.stringValue == "1234:1:100:abcd:0:0:0:ff")
  }
}
