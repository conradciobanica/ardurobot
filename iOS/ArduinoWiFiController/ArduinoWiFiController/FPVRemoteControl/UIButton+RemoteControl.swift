// This file is distributed under the MIT License <https://mit-license.org>

import UIKit

enum RemoteControlIcon: String {
  case left = "arrowshape.backward.fill"
  case right = "arrowshape.forward.fill"
  case forward = "arrowshape.up.fill"
  case backward = "arrowshape.down.fill"
  case steeringAdjustment = "steeringwheel.arrow.trianglehead.counterclockwise.and.clockwise"
  case enginePowerAdjustment = "gauge.with.needle"
  case logs = "apple.terminal"
}

extension UIButton {

  convenience init(icon: RemoteControlIcon, tintColor: UIColor?) {
    var config = UIButton.Configuration.filled()
    config.cornerStyle = .capsule
    config.baseBackgroundColor = tintColor
    config.baseForegroundColor = (tintColor == .directionalBackward) ? .black : .white
    config.image = UIImage(
      systemName: icon.rawValue,
      withConfiguration: UIImage.SymbolConfiguration(
        pointSize: 34,
        weight: .bold
      )
    )
    config.contentInsets = .zero

    self.init(configuration: config)

    translatesAutoresizingMaskIntoConstraints = false

    layer.shadowColor = UIColor.black.cgColor
    layer.shadowOpacity = 0.25
    layer.shadowOffset = CGSize(width: 0, height: 3)
    layer.shadowRadius = 4
    layer.masksToBounds = false
  }

  convenience init(icon: RemoteControlIcon, pointSize: CGFloat = 22) {
    var config = UIButton.Configuration.glass()
    config.cornerStyle = .medium
    let symbolConfig = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
    config.image = UIImage(systemName: icon.rawValue, withConfiguration: symbolConfig)
    config.baseForegroundColor = .black
    config.contentInsets = .zero

    self.init(configuration: config)

    translatesAutoresizingMaskIntoConstraints = false
  }
}
