// This file is distributed under the MIT License <https://mit-license.org>

import UIKit

@MainActor
protocol ConfigSliderViewControllerDelegate: AnyObject {
  func configSliderViewController(_ controller: ConfigSliderViewController?, didChangeValue value: Float)
}

final class ConfigSliderViewController: UIViewController, UIPopoverPresentationControllerDelegate {

  let slider: UISlider = {
    let slider = UISlider()
    slider.minimumValue = 0.0
    slider.maximumValue = 1.0
    slider.value = 0.5
    slider.translatesAutoresizingMaskIntoConstraints = false
    return slider
  }()

  private let valueUpdateNotificationDebouncer = Debouncer()

  weak var delegate: (any ConfigSliderViewControllerDelegate)?

  init() {
    super.init(nibName: nil, bundle: nil)

    modalPresentationStyle = .popover
    preferredContentSize = CGSize(width: 300, height: 60)
    popoverPresentationController?.delegate = self
  }

  override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
    fatalError("init(nibName:bundle:) has not been implemented")
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    setupUI()
  }

  private func setupUI() {
    view.backgroundColor = .clear

    slider.addTarget(self, action: #selector(sliderValueChanged(_:)), for: .valueChanged)

    view.addSubview(slider)

    NSLayoutConstraint.activate([
      slider.centerYAnchor.constraint(equalTo: view.centerYAnchor),
      slider.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
      slider.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
    ])
  }

  @objc private func sliderValueChanged(_ sender: UISlider) {
    valueUpdateNotificationDebouncer.call { [weak self] in
      guard let self, let delegate else { return }
      delegate.configSliderViewController(self, didChangeValue: slider.value)
    }
  }

  // MARK: - UIPopoverPresentationControllerDelegate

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
