// This file is distributed under the MIT License <https://mit-license.org>

import Foundation

class UserDefaultsPersistedConfiguration {

  private let userDefaults: UserDefaults

  init(userDefaults: UserDefaults = .standard) {
    self.userDefaults = userDefaults
  }

  func getTypedValue<T>(for key: String, defaultValue: T) -> T {
    guard let val = userDefaults.object(forKey: key) else {
      return defaultValue
    }
    guard let typedVal = val as? T else {
      assertionFailure("Stored value for \(key) is not of type \(T.self).")
      return defaultValue
    }
    return typedVal
  }

  func setTypedValue<T>(_ value: T, for key: String) {
    userDefaults.set(value, forKey: key)
  }
}
