// This file is distributed under the MIT License <https://mit-license.org>

import Foundation

class UserDefaultsPersistedConfiguration {

  private let userDefaults: UserDefaults

  init(userDefaults: UserDefaults = .standard) {
    self.userDefaults = userDefaults
  }

  // MARK: Type Helpers

  func getFloatValue(for key: String, defaultValue: Float = 0) -> Float {
    guard let val = userDefaults.object(forKey: key) else {
      return defaultValue
    }
    guard let typedVal = val as? Float else {
      assertionFailure("Stored value for \(key) is not of type Float.")
      return defaultValue
    }
    return typedVal
  }

  func setFloat(_ value: Float, for key: String) {
    userDefaults.set(value, forKey: key)
  }
}
