// This file is distributed under the MIT License <https://mit-license.org>

import Foundation

extension URLRequest {
  private static let defaultCameraHttpPort: Int = 80
  private static let videoURLTemplate = "http://%@:%ld/video.cgi"

  private static let authHeaderField = "Authorization"
  private static let authValueTemplate = "Basic %@"

  static func cameraVideoStreamURL(
    ipAddress: String,
    port: Int = Self.defaultCameraHttpPort
  ) -> Self? {
    let videoURL = String(format: Self.videoURLTemplate, ipAddress, port)
    guard let videoStreamURL = URL(string: videoURL) else { return nil }

    var request = URLRequest(url: videoStreamURL)

    let authStr = "\(Secrets.cameraUser):\(Secrets.cameraPassword)"
    if let authData = authStr.data(using: .utf8) {
      let authValue = String(format: Self.authValueTemplate, authData.base64EncodedString())
      request.setValue(authValue, forHTTPHeaderField: Self.authHeaderField)
    }

    return request
  }
}
