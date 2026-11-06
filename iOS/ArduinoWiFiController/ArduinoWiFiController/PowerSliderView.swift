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

    @IBOutlet var slider: UISlider!
    @IBOutlet weak var delegate: (any PowerSliderViewDelegate)?

    @IBAction func sliderValueChanged(_ sender: Any) {
        self.delegate?.powerSliderView(self, didChangeValue: CGFloat(self.slider.value))
    }
}
