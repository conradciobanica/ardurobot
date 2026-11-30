// This file is distributed under the MIT License <https://mit-license.org>

import Foundation

extension UserDefaultsPersistedConfiguration {

  static let defaultSteeringAdjustment: Float = 0.5
  static let defaultMotorPower: UInt8 = UInt8.max / 5 // ~20%

  private enum ConfigurationKey: String {
    case steeringAdjustment = "SteeringAdjustment"
    case motorPower = "MotorPower"
  }

  var steeringAdjustment: Float {
    get {
      getTypedValue(
        for: ConfigurationKey.steeringAdjustment.rawValue,
        defaultValue: Self.defaultSteeringAdjustment
      )
    }
    set {
      setTypedValue(newValue, for: ConfigurationKey.steeringAdjustment.rawValue)
    }
  }

  var motorPower: UInt8 {
    get {
      getTypedValue(
        for: ConfigurationKey.motorPower.rawValue,
        defaultValue: Self.defaultMotorPower
      )
    }
    set {
      setTypedValue(newValue, for: ConfigurationKey.motorPower.rawValue)
    }
  }
}
