// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import Testing
@testable import Robot

final class PersistentConfigurationTests {

  private let suiteName: String
  private let userDefaults: UserDefaults
  private let configuration: PersistentConfiguration

  init() throws {
    suiteName = UUID().uuidString
    userDefaults = try #require(UserDefaults(suiteName: suiteName))
    configuration = PersistentConfiguration(userDefaults: userDefaults)
  }

  deinit {
    userDefaults.removePersistentDomain(forName: suiteName)
  }

  @Test func `when key is not set, getTypedValue returns defaultValue`() {
    // Assert
    #expect(configuration.getTypedValue(for: "missing_string", defaultValue: "fallback") == "fallback")
    #expect(configuration.getTypedValue(for: "missing_int", defaultValue: 42) == 42)
    #expect(configuration.getTypedValue(for: "missing_float", defaultValue: Float(0.5)) == 0.5)
    #expect(configuration.getTypedValue(for: "missing_bool", defaultValue: true) == true)
    #expect(configuration.getTypedValue(for: "missing_uint8", defaultValue: UInt8(51)) == 51)
  }

  @Test func `when value is set, getTypedValue returns stored value`() {
    // Arrange
    let stringValue = "robot"
    let intValue = 123
    let floatValue: Float = 0.75
    let doubleValue = 3.14
    let boolValue = true
    let uint8Value: UInt8 = 200
    let dataValue = Data([0x01, 0x02, 0x03])
    let arrayValue = ["a", "b"]

    // Act
    configuration.setTypedValue(stringValue, for: "string_key")
    configuration.setTypedValue(intValue, for: "int_key")
    configuration.setTypedValue(floatValue, for: "float_key")
    configuration.setTypedValue(doubleValue, for: "double_key")
    configuration.setTypedValue(boolValue, for: "bool_key")
    configuration.setTypedValue(uint8Value, for: "uint8_key")
    configuration.setTypedValue(dataValue, for: "data_key")
    configuration.setTypedValue(arrayValue, for: "array_key")

    // Assert
    #expect(configuration.getTypedValue(for: "string_key", defaultValue: "") == stringValue)
    #expect(configuration.getTypedValue(for: "int_key", defaultValue: 0) == intValue)
    #expect(configuration.getTypedValue(for: "float_key", defaultValue: Float(0)) == floatValue)
    #expect(configuration.getTypedValue(for: "double_key", defaultValue: 0.0) == doubleValue)
    #expect(configuration.getTypedValue(for: "bool_key", defaultValue: false) == boolValue)
    #expect(configuration.getTypedValue(for: "uint8_key", defaultValue: UInt8(0)) == uint8Value)
    #expect(configuration.getTypedValue(for: "data_key", defaultValue: Data()) == dataValue)
    #expect(configuration.getTypedValue(for: "array_key", defaultValue: [String]()) == arrayValue)
  }

  @Test func `when value is set, it is stored in injected userDefaults`() {
    // Arrange
    let key = "injected_defaults_key"
    let expectedValue = "persisted"

    // Act
    configuration.setTypedValue(expectedValue, for: key)

    // Assert
    #expect(userDefaults.string(forKey: key) == expectedValue)
  }

  @Test func `when existing value is overwritten, getTypedValue returns updated value`() {
    // Arrange
    let key = "overwrite_key"
    configuration.setTypedValue(10, for: key)

    // Act
    configuration.setTypedValue(99, for: key)

    // Assert
    #expect(configuration.getTypedValue(for: key, defaultValue: 0) == 99)
  }

  @Test func `when values are set for distinct keys, each key retains its own value`() {
    // Act
    configuration.setTypedValue("first", for: "key_1")
    configuration.setTypedValue("second", for: "key_2")

    // Assert
    #expect(configuration.getTypedValue(for: "key_1", defaultValue: "") == "first")
    #expect(configuration.getTypedValue(for: "key_2", defaultValue: "") == "second")
  }

  @Test func `when another configuration uses the same userDefaults, stored value is shared`() {
    // Arrange
    let key = "shared_key"
    let expectedValue: Float = 0.25
    configuration.setTypedValue(expectedValue, for: key)
    let secondConfiguration = PersistentConfiguration(userDefaults: userDefaults)

    // Act
    let retrievedValue = secondConfiguration.getTypedValue(for: key, defaultValue: Float(0.5))

    // Assert
    #expect(retrievedValue == expectedValue)
  }
}
