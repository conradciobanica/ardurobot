// This file is distributed under the MIT License <https://mit-license.org>

import UIKit

@MainActor
protocol FPVRemoteControlViewDelegate: AnyObject {
  func fpvRemoteControlViewDidPressLeft(_ view: FPVRemoteControlView)
  func fpvRemoteControlViewDidReleaseLeft(_ view: FPVRemoteControlView)
  func fpvRemoteControlViewDidPressRight(_ view: FPVRemoteControlView)
  func fpvRemoteControlViewDidReleaseRight(_ view: FPVRemoteControlView)
  func fpvRemoteControlViewDidPressForward(_ view: FPVRemoteControlView)
  func fpvRemoteControlViewDidReleaseForward(_ view: FPVRemoteControlView)
  func fpvRemoteControlViewDidPressBackward(_ view: FPVRemoteControlView)
  func fpvRemoteControlViewDidReleaseBackward(_ view: FPVRemoteControlView)
  func fpvRemoteControlView(_ view: FPVRemoteControlView, didPressSteeringAdjustment sender: UIButton)
  func fpvRemoteControlView(_ view: FPVRemoteControlView, didPressEnginePowerAdjustment sender: UIButton)
  func fpvRemoteControlView(_ view: FPVRemoteControlView, didPressLogs sender: UIButton)
}

final class FPVRemoteControlView: UIView {

  weak var delegate: (any FPVRemoteControlViewDelegate)?

  let cameraImageView: UIImageView

  let steeringAdjustmentButton: UIButton
  let enginePowerAdjustmentButton: UIButton
  let logsButton: UIButton

  let leftControlsContainer: UIView
  let leftButton: UIButton
  let rightButton: UIButton

  let rightControlsContainer: UIView
  let forwardButton: UIButton
  let backwardButton: UIButton

  init() {
    cameraImageView = UIImageView()

    steeringAdjustmentButton = UIButton(icon: .steeringAdjustment)
    enginePowerAdjustmentButton = UIButton(icon: .enginePowerAdjustment)
    logsButton = UIButton(icon: .logs)

    leftControlsContainer = UIView()
    leftButton = UIButton(icon: .left, tintColor: .directionalLeft)
    rightButton = UIButton(icon: .right, tintColor: .directionalRight)

    rightControlsContainer = UIView()
    forwardButton = UIButton(icon: .forward, tintColor: .directionalForward)
    backwardButton = UIButton(icon: .backward, tintColor: .directionalBackward)

    super.init(frame: .zero)

    translatesAutoresizingMaskIntoConstraints = false
    backgroundColor = .controllerBackground

    setupLeftControlsContainer()
    setupRightControlsContainer()
    setupCameraImageView()
    setupContentStacks()

    setupButtonActions()
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  private func setupLeftControlsContainer() {
    leftControlsContainer.translatesAutoresizingMaskIntoConstraints = false
    leftControlsContainer.backgroundColor = .clear

    leftControlsContainer.setContentHuggingPriority(.required, for: .horizontal)
    leftControlsContainer.setContentCompressionResistancePriority(.required, for: .horizontal)

    leftControlsContainer.addSubview(leftButton)
    leftControlsContainer.addSubview(rightButton)

    NSLayoutConstraint.activate([
      leftControlsContainer.widthAnchor.constraint(equalToConstant: 140),
      leftControlsContainer.heightAnchor.constraint(equalToConstant: 140),

      leftButton.leadingAnchor.constraint(equalTo: leftControlsContainer.leadingAnchor),
      leftButton.topAnchor.constraint(equalTo: leftControlsContainer.topAnchor),
      leftButton.widthAnchor.constraint(equalToConstant: 76),
      leftButton.heightAnchor.constraint(equalToConstant: 76),

      rightButton.trailingAnchor.constraint(equalTo: leftControlsContainer.trailingAnchor),
      rightButton.bottomAnchor.constraint(equalTo: leftControlsContainer.bottomAnchor),
      rightButton.widthAnchor.constraint(equalToConstant: 76),
      rightButton.heightAnchor.constraint(equalToConstant: 76)
    ])
  }

  private func setupCameraImageView() {
    cameraImageView.backgroundColor = .lightGray
    cameraImageView.layer.borderWidth = 2
    cameraImageView.layer.borderColor = UIColor.black.cgColor
    cameraImageView.translatesAutoresizingMaskIntoConstraints = false
    cameraImageView.contentMode = .scaleAspectFit

    NSLayoutConstraint.activate([
      cameraImageView.widthAnchor.constraint(equalTo: cameraImageView.heightAnchor, multiplier: 4.0 / 3.0)
    ])
  }

  private func setupRightControlsContainer() {
    rightControlsContainer.translatesAutoresizingMaskIntoConstraints = false
    rightControlsContainer.backgroundColor = .clear

    rightControlsContainer.setContentHuggingPriority(.required, for: .horizontal)
    rightControlsContainer.setContentCompressionResistancePriority(.required, for: .horizontal)

    rightControlsContainer.addSubview(forwardButton)
    rightControlsContainer.addSubview(backwardButton)

    NSLayoutConstraint.activate([
      rightControlsContainer.widthAnchor.constraint(equalToConstant: 140),
      rightControlsContainer.heightAnchor.constraint(equalToConstant: 140),

      forwardButton.trailingAnchor.constraint(equalTo: rightControlsContainer.trailingAnchor),
      forwardButton.topAnchor.constraint(equalTo: rightControlsContainer.topAnchor),
      forwardButton.widthAnchor.constraint(equalToConstant: 76),
      forwardButton.heightAnchor.constraint(equalToConstant: 76),

      backwardButton.leadingAnchor.constraint(equalTo: rightControlsContainer.leadingAnchor),
      backwardButton.bottomAnchor.constraint(equalTo: rightControlsContainer.bottomAnchor),
      backwardButton.widthAnchor.constraint(equalToConstant: 76),
      backwardButton.heightAnchor.constraint(equalToConstant: 76)
    ])
  }

  private func setupContentStacks() {
    let topControlsStackView = UIStackView(
      arrangedSubviews: [leftControlsContainer, cameraImageView, rightControlsContainer]
    )
    topControlsStackView.translatesAutoresizingMaskIntoConstraints = false
    topControlsStackView.axis = .horizontal
    topControlsStackView.alignment = .top
    topControlsStackView.distribution = .equalSpacing
    topControlsStackView.spacing = 10

    addSubview(topControlsStackView)

    NSLayoutConstraint.activate([
      steeringAdjustmentButton.widthAnchor.constraint(equalToConstant: 54),
      steeringAdjustmentButton.heightAnchor.constraint(equalToConstant: 44),
      enginePowerAdjustmentButton.widthAnchor.constraint(equalToConstant: 54),
      enginePowerAdjustmentButton.heightAnchor.constraint(equalToConstant: 44),
      logsButton.widthAnchor.constraint(equalToConstant: 54),
      logsButton.heightAnchor.constraint(equalToConstant: 44)
    ])

    let bottomControlsStackView = UIStackView(arrangedSubviews: [
      steeringAdjustmentButton,
      enginePowerAdjustmentButton,
      logsButton
    ])
    bottomControlsStackView.translatesAutoresizingMaskIntoConstraints = false
    bottomControlsStackView.axis = .horizontal
    bottomControlsStackView.alignment = .center
    bottomControlsStackView.distribution = .equalCentering
    bottomControlsStackView.spacing = 16

    addSubview(bottomControlsStackView)

    NSLayoutConstraint.activate([
      topControlsStackView.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 30),
      topControlsStackView.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 16),
      topControlsStackView.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -16),
      topControlsStackView.bottomAnchor.constraint(lessThanOrEqualTo: bottomControlsStackView.topAnchor, constant: -10),

      bottomControlsStackView.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor),
      bottomControlsStackView.centerXAnchor.constraint(equalTo: centerXAnchor),
      bottomControlsStackView.heightAnchor.constraint(equalToConstant: 60)
    ])
  }

  // MARK: - Actions

  private func setupButtonActions() {
    let buttonPressedEvent: UIControl.Event = .touchDown
    let buttonReleaseEvent: UIControl.Event = [.touchUpInside, .touchUpOutside, .touchCancel]

    leftButton.addTarget(self, action: #selector(leftButtonPressed(_:)), for: buttonPressedEvent)
    leftButton.addTarget(self, action: #selector(leftButtonReleased(_:)), for: buttonReleaseEvent)

    rightButton.addTarget(self, action: #selector(rightButtonPressed(_:)), for: buttonPressedEvent)
    rightButton.addTarget(self, action: #selector(rightButtonReleased(_:)), for: buttonReleaseEvent)

    forwardButton.addTarget(self, action: #selector(forwardButtonPressed(_:)), for: buttonPressedEvent)
    forwardButton.addTarget(self, action: #selector(forwardButtonReleased(_:)), for: buttonReleaseEvent)

    backwardButton.addTarget(self, action: #selector(backwardButtonPressed(_:)), for: buttonPressedEvent)
    backwardButton.addTarget(self, action: #selector(backwardButtonReleased(_:)), for: buttonReleaseEvent)

    steeringAdjustmentButton.addTarget(self, action: #selector(steeringButtonPressed(_:)), for: .touchUpInside)
    enginePowerAdjustmentButton.addTarget(self, action: #selector(enginePowerButtonPressed(_:)), for: .touchUpInside)
    logsButton.addTarget(self, action: #selector(logsButtonPressed(_:)), for: .touchUpInside)
  }

  @objc private func forwardButtonPressed(_ sender: UIButton) {
    delegate?.fpvRemoteControlViewDidPressForward(self)
  }

  @objc private func forwardButtonReleased(_ sender: UIButton) {
    delegate?.fpvRemoteControlViewDidReleaseForward(self)
  }

  @objc private func backwardButtonPressed(_ sender: UIButton) {
    delegate?.fpvRemoteControlViewDidPressBackward(self)
  }

  @objc private func backwardButtonReleased(_ sender: UIButton) {
    delegate?.fpvRemoteControlViewDidReleaseBackward(self)
  }

  @objc private func leftButtonPressed(_ sender: UIButton) {
    delegate?.fpvRemoteControlViewDidPressLeft(self)
  }

  @objc private func leftButtonReleased(_ sender: UIButton) {
    delegate?.fpvRemoteControlViewDidReleaseLeft(self)
  }

  @objc private func rightButtonPressed(_ sender: UIButton) {
    delegate?.fpvRemoteControlViewDidPressRight(self)
  }

  @objc private func rightButtonReleased(_ sender: UIButton) {
    delegate?.fpvRemoteControlViewDidReleaseRight(self)
  }

  @objc private func steeringButtonPressed(_ sender: UIButton) {
    delegate?.fpvRemoteControlView(self, didPressSteeringAdjustment: sender)
  }

  @objc private func enginePowerButtonPressed(_ sender: UIButton) {
    delegate?.fpvRemoteControlView(self, didPressEnginePowerAdjustment: sender)
  }

  @objc private func logsButtonPressed(_ sender: UIButton) {
    delegate?.fpvRemoteControlView(self, didPressLogs: sender)
  }
}
