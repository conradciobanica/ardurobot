// This file is distributed under the MIT License <https://mit-license.org>

import Foundation

extension FPVRemoteControlPersistedConfiguration {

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

// MARK: FPVRemoteControlConfiguration

class FPVRemoteControlPersistedConfiguration {

  private let userDefaults: UserDefaults

  init(userDefaults: UserDefaults = .standard) {
    self.userDefaults = userDefaults
  }

  // MARK: Type Helpers

  private func getFloatValue(for key: String, defaultValue: Float = 0) -> Float {
    guard let val = userDefaults.object(forKey: key) else {
      return defaultValue
    }
    guard let typedVal = val as? Float else {
      assertionFailure("Stored value for \(key) is not of type Float.")
      return defaultValue
    }
    return typedVal
  }

  private func setFloat(_ value: Float, for key: String) {
    userDefaults.set(value, forKey: key)
  }
}
