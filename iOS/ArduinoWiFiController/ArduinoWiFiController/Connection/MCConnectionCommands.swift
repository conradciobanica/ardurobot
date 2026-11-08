//
//  MCConnectionCommands.swift
//  ArduinoWiFiController
//
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import Foundation

enum MCConnectionCommands {

  static let commandEnd = UInt8(ascii: "\n")

  case forward(UInt8)
  case backward(UInt8)
  case left(UInt8)
  case right(UInt8)
  case power(UInt8)
  case steering(UInt8)
  case sound
  case ping

  var commandValue: Data {
    switch self {
    case .forward(let value):
      Data([1, value, Self.commandEnd])
    case .backward(let value):
      Data([2, value, Self.commandEnd])
    case .left(let value):
      Data([3, value, Self.commandEnd])
    case .right(let value):
      Data([4, value, Self.commandEnd])
    case .power(let value):
      Data([5, value, Self.commandEnd])
    case .steering(let value):
      Data([6, value, Self.commandEnd])
    case .sound:
      Data([7, 0, Self.commandEnd])
    case .ping:
      Data([200, 0, Self.commandEnd])
    }
  }
}
