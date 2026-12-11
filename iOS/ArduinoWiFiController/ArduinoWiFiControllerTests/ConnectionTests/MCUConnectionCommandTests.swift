// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import Testing
@testable import Robot

struct MCUConnectionCommandTests {

  @Test func `when MCU connection command is encoded, commandValue formats expected bytes`() {
    // Arrange
    let commandEnd = UInt8(ascii: "\n")

    // Assert
    #expect(MCUConnectionCommand.forward(128).commandValue == Data([1, 128, commandEnd]))
    #expect(MCUConnectionCommand.backward(64).commandValue == Data([2, 64, commandEnd]))
    #expect(MCUConnectionCommand.left(32).commandValue == Data([3, 32, commandEnd]))
    #expect(MCUConnectionCommand.right(255).commandValue == Data([4, 255, commandEnd]))
    #expect(MCUConnectionCommand.power(100).commandValue == Data([5, 100, commandEnd]))
    #expect(MCUConnectionCommand.steering(90).commandValue == Data([6, 90, commandEnd]))
    #expect(MCUConnectionCommand.sound.commandValue == Data([7, 0, commandEnd]))
    #expect(MCUConnectionCommand.ping.commandValue == Data([200, 0, commandEnd]))
  }
}
