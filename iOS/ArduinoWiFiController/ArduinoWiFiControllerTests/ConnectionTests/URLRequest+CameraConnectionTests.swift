// This file is distributed under the MIT License <https://mit-license.org>

import Foundation
import Testing
@testable import Robot

struct URLRequestCameraConnectionTests {

  @Test func `when created with IP address and default port, request URL uses port 80 and video path`() throws {
    // Arrange
    let ipAddress = "192.168.1.100"

    // Act
    let request = try #require(URLRequest.cameraVideoStreamURL(ipAddress: ipAddress))

    // Assert
    #expect(request.url?.absoluteString == "http://192.168.1.100:80/video.cgi")
  }

  @Test func `when created with IP address and custom port, request URL uses custom port`() throws {
    // Arrange
    let ipAddress = "192.168.1.100"
    let port = 8080

    // Act
    let request = try #require(URLRequest.cameraVideoStreamURL(ipAddress: ipAddress, port: port))

    // Assert
    #expect(request.url?.absoluteString == "http://192.168.1.100:8080/video.cgi")
  }

  @Test func `when created with invalid IP address, returns nil`() {
    // Arrange
    let invalidIPAddress = "invalid host name"

    // Act
    let request = URLRequest.cameraVideoStreamURL(ipAddress: invalidIPAddress)

    // Assert
    #expect(request == nil)
  }

  @Test func `when created with valid IP address, authorization header contains base64 encoded credentials`() throws {
    // Arrange
    let ipAddress = "192.168.1.100"
    let credentials = "\(Secrets.cameraUser):\(Secrets.cameraPassword)"
    let expectedAuthHeader = "Basic \(Data(credentials.utf8).base64EncodedString())"

    // Act
    let request = try #require(URLRequest.cameraVideoStreamURL(ipAddress: ipAddress))

    // Assert
    #expect(request.value(forHTTPHeaderField: "Authorization") == expectedAuthHeader)
  }
}
