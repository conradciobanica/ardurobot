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
        let defaultFrame = frame.isEmpty ? CGRect(x: 0, y: 0, width: 390, height: 58) : frame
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

        let horizontalStackView = UIStackView(arrangedSubviews: [slider])
        horizontalStackView.axis = .horizontal
        horizontalStackView.alignment = .center
        horizontalStackView.distribution = .fill
        horizontalStackView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(horizontalStackView)

        NSLayoutConstraint.activate([
            horizontalStackView.topAnchor.constraint(equalTo: topAnchor),
            horizontalStackView.bottomAnchor.constraint(equalTo: bottomAnchor),
            horizontalStackView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            horizontalStackView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8)
        ])
    }

    @objc private func sliderValueChanged(_ sender: UISlider) {
        self.delegate?.powerSliderView(self, didChangeValue: CGFloat(self.slider.value))
    }
}
