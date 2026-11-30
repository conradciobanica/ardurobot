// This file is distributed under the MIT License <https://mit-license.org>

import Foundation

extension UserDefaultsPersistedConfiguration {

  private static let defaultSteeringAdjustment: Float = 0.5

  private enum ConfigurationKey: String {
    case steeringAdjustment = "SteeringAdjustment"
  }

  var steeringdjustment: Float {
    get {
      getFloatValue(
        for: ConfigurationKey.steeringAdjustment.rawValue,
        defaultValue: Self.defaultSteeringAdjustment
      )
    }
    set {
      setFloat(newValue, for: ConfigurationKey.steeringAdjustment.rawValue)
    }
  }
}
