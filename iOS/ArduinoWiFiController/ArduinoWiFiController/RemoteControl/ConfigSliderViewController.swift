// This file is distributed under the MIT License <https://mit-license.org>

import UIKit

@MainActor
protocol ConfigSliderViewControllerDelegate: AnyObject {
  func configSliderViewController(_ controller: ConfigSliderViewController?, didChangeValue value: Float)
}

final class ConfigSliderViewController: UIViewController, UIPopoverPresentationControllerDelegate {

  private static let popoverContentSize = CGSize(width: 300, height: 60)

  let slider: UISlider

  weak var delegate: (any ConfigSliderViewControllerDelegate)?

  private let valueUpdateNotificationDebouncer = Debouncer()

  init() {
    slider = UISlider()

    super.init(nibName: nil, bundle: nil)

    view.backgroundColor = .clear
    modalPresentationStyle = .popover
    preferredContentSize = Self.popoverContentSize
    popoverPresentationController?.delegate = self

    slider.minimumValue = 0.0
    slider.maximumValue = 1.0
    slider.translatesAutoresizingMaskIntoConstraints = false
    slider.addGestureRecognizer(UITapGestureRecognizer(
      target: self,
      action: #selector(handleSliderTap(_:))
    ))
    slider.addTarget(
      self,
      action: #selector(sliderValueChanged(_:)),
      for: .valueChanged
    )
    view.addSubview(slider)

    NSLayoutConstraint.activate([
      slider.centerYAnchor.constraint(equalTo: view.centerYAnchor),
      slider.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: .spacingDouble),
      slider.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -.spacingDouble)
    ])
  }

  override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
    fatalError("init(nibName:bundle:) has not been implemented")
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  // MARK: Events

  @objc private func sliderValueChanged(_ sender: UISlider) {
    valueUpdateNotificationDebouncer.call { [weak self] in
      guard let self, let delegate else { return }
      delegate.configSliderViewController(self, didChangeValue: slider.value)
    }
  }

  @objc private func handleSliderTap(_ gesture: UITapGestureRecognizer) {
    guard !slider.isHighlighted else { return }

    let point = gesture.location(in: slider)
    let clampedX = min(max(point.x, 0), slider.bounds.width)
    let fraction = Float(clampedX / slider.bounds.width)
    let newValue = slider.minimumValue + fraction * (slider.maximumValue - slider.minimumValue)

    slider.setValue(newValue, animated: true)
    slider.sendActions(for: .valueChanged)
  }

  // MARK: UIPopoverPresentationControllerDelegate

  func adaptivePresentationStyle(for controller: UIPresentationController) -> UIModalPresentationStyle {
    return .none
  }

  func adaptivePresentationStyle(
    for controller: UIPresentationController,
    traitCollection: UITraitCollection
  ) -> UIModalPresentationStyle {
    return .none
  }
}
