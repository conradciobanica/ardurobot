//
//  PowerSliderView.swift
//  ArduinoWiFiController
//
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import UIKit

@objc protocol PowerSliderViewDelegate: AnyObject {
  func powerSliderView(_ view: PowerSliderView?, didChangeValue value: CGFloat)
}

@objc(PowerSliderView)
class PowerSliderView: UIView {

  let slider: UISlider = {
    let slider = UISlider()
    slider.minimumValue = 0.0
    slider.maximumValue = 1.0
    slider.value = 0.5
    slider.translatesAutoresizingMaskIntoConstraints = false
    return slider
  }()

  weak var delegate: (any PowerSliderViewDelegate)?

  override init(frame: CGRect) {
    let defaultFrame = frame.isEmpty ? CGRect(x: 0, y: 0, width: 400, height: 60) : frame
    super.init(frame: defaultFrame)
    setupUI()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    setupUI()
  }

  private func setupUI() {
    backgroundColor = .clear

    slider.addTarget(self, action: #selector(sliderValueChanged(_:)), for: .valueChanged)

    addSubview(slider)

    NSLayoutConstraint.activate([
      slider.centerYAnchor.constraint(equalTo: centerYAnchor),
      slider.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
      slider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8)
    ])
  }

  @objc private func sliderValueChanged(_ sender: UISlider) {
    self.delegate?.powerSliderView(self, didChangeValue: CGFloat(self.slider.value))
  }
}
