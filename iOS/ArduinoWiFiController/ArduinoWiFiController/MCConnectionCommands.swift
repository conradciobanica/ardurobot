//
//  MCConnectionCommands.swift
//  ArduinoWiFiController
//
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import Foundation

enum MCConnectionCommands {

    static func forwardCommand(withValue value: UInt8) -> Data {
        Data([1, value, 10])
    }

    static func backwardCommand(withValue value: UInt8) -> Data {
        Data([2, value, 10])
    }

    static func leftCommand(withValue value: UInt8) -> Data {
        Data([3, value, 10])
    }

    static func rightCommand(withValue value: UInt8) -> Data {
        Data([4, value, 10])
    }

    static func powerCommand(withValue value: UInt8) -> Data {
        Data([5, value, 10])
    }

    static func steeringCommand(withValue value: UInt8) -> Data {
        Data([6, value, 10])
    }

    static func soundCommand() -> Data {
        Data([7, 0, 10])
    }

    static func pingCommand() -> Data {
        Data([200, 0, 10])
    }
}
