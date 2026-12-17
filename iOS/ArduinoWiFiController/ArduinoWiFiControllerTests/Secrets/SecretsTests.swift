// This file is distributed under the MIT License <https://mit-license.org>

import Testing
@testable import Robot

struct SecretsTests {

  @Test func `when secrets are configured, cameraUser and cameraPassword are not the default placeholders`() {
    // Assert
    #expect(Secrets.cameraUser != "__CAMERA_USER__")
    #expect(Secrets.cameraPassword != "__CAMERA_PASSWORD__")
  }
}
