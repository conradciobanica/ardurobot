// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import Testing
@testable import Robot

@MainActor
struct DebouncerTests {

  @Test func `when call is invoked, value is not set immediately and is set after delay`() async throws {
    // Arrange
    let debouncer = Debouncer(delay: 1)
    var value: Int?

    // Act
    debouncer.call {
      value = 42
    }

    // Assert
    #expect(value == nil)

    try await Task.sleep(for: .seconds(2))
    #expect(value == 42)
  }

  @Test func `when call is invoked repeatedly before delay, only last closure sets value`() async throws {
    // Arrange
    let debouncer = Debouncer(delay: 1)
    var value: Int?
    var executionCount = 0

    // Act
    debouncer.call {
      executionCount += 1
      value = 1
    }
    debouncer.call {
      executionCount += 1
      value = 2
    }

    // Assert
    #expect(value == nil)
    #expect(executionCount == 0)

    try await Task.sleep(for: .seconds(2))
    #expect(value == 2)
    #expect(executionCount == 1)
  }

  @Test func `when cancel is invoked before delay, value is not set`() async throws {
    // Arrange
    let debouncer = Debouncer(delay: 1)
    var value: Int?

    // Act
    debouncer.call {
      value = 42
    }
    debouncer.cancel()

    // Assert
    #expect(value == nil)

    try await Task.sleep(for: .seconds(2))
    #expect(value == nil)
  }
}
