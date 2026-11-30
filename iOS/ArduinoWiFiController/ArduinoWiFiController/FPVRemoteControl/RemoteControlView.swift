// This file is distributed under the MIT License <https://mit-license.org>

import UIKit

@MainActor
protocol RemoteControlViewDelegate: AnyObject {
  func remoteControlViewDidPressLeft(_ view: RemoteControlView)
  func remoteControlViewDidReleaseLeft(_ view: RemoteControlView)
  func remoteControlViewDidPressRight(_ view: RemoteControlView)
  func remoteControlViewDidReleaseRight(_ view: RemoteControlView)
  func remoteControlViewDidPressForward(_ view: RemoteControlView)
  func remoteControlViewDidReleaseForward(_ view: RemoteControlView)
  func remoteControlViewDidPressBackward(_ view: RemoteControlView)
  func remoteControlViewDidReleaseBackward(_ view: RemoteControlView)
  func remoteControlView(_ view: RemoteControlView, didPressSteeringAdjustment sender: UIButton)
  func remoteControlView(_ view: RemoteControlView, didPressEnginePowerAdjustment sender: UIButton)
  func remoteControlView(_ view: RemoteControlView, didPressLogs sender: UIButton)
}

final class RemoteControlView: UIView {

  weak var delegate: (any RemoteControlViewDelegate)?

  let cameraContainerView: UIView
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
    cameraContainerView = UIView()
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
      leftControlsContainer.heightAnchor.constraint(greaterThanOrEqualToConstant: 140),

      leftButton.leadingAnchor.constraint(equalTo: leftControlsContainer.leadingAnchor),
      leftButton.topAnchor.constraint(equalTo: leftControlsContainer.topAnchor, constant: 32),
      leftButton.widthAnchor.constraint(equalToConstant: 76),
      leftButton.heightAnchor.constraint(equalToConstant: 76),

      rightButton.leadingAnchor.constraint(equalTo: leftButton.trailingAnchor, constant: -12),
      rightButton.topAnchor.constraint(equalTo: leftButton.bottomAnchor, constant: -12),
      rightButton.widthAnchor.constraint(equalToConstant: 76),
      rightButton.heightAnchor.constraint(equalToConstant: 76)
    ])
  }

  private func setupCameraImageView() {
    cameraContainerView.translatesAutoresizingMaskIntoConstraints = false
    cameraContainerView.setContentHuggingPriority(.defaultLow, for: .vertical)
    cameraContainerView.setContentHuggingPriority(.defaultLow, for: .horizontal)

    cameraImageView.backgroundColor = .lightGray
    cameraImageView.layer.borderWidth = 2
    cameraImageView.layer.borderColor = UIColor.black.cgColor
    cameraImageView.translatesAutoresizingMaskIntoConstraints = false
    cameraImageView.contentMode = .scaleAspectFill

    cameraContainerView.addSubview(cameraImageView)

    let ratioConstraint = cameraImageView.widthAnchor.constraint(
      equalTo: cameraImageView.heightAnchor,
      multiplier: 4.0 / 3.0
    )
    ratioConstraint.priority = .defaultHigh
    ratioConstraint.isActive = true

    NSLayoutConstraint.activate([
      cameraImageView.centerXAnchor.constraint(equalTo: cameraContainerView.centerXAnchor),
      cameraImageView.centerYAnchor.constraint(equalTo: cameraContainerView.centerYAnchor),

      cameraImageView.topAnchor.constraint(equalTo: cameraContainerView.topAnchor),
      cameraImageView.bottomAnchor.constraint(equalTo: cameraContainerView.bottomAnchor),
      cameraImageView.leadingAnchor.constraint(equalTo: cameraContainerView.leadingAnchor),
      cameraImageView.trailingAnchor.constraint(equalTo: cameraContainerView.trailingAnchor)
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
      rightControlsContainer.heightAnchor.constraint(greaterThanOrEqualToConstant: 140),

      forwardButton.trailingAnchor.constraint(equalTo: rightControlsContainer.trailingAnchor),
      forwardButton.topAnchor.constraint(equalTo: rightControlsContainer.topAnchor, constant: 32),
      forwardButton.widthAnchor.constraint(equalToConstant: 76),
      forwardButton.heightAnchor.constraint(equalToConstant: 76),

      backwardButton.trailingAnchor.constraint(equalTo: forwardButton.leadingAnchor, constant: 12),
      backwardButton.topAnchor.constraint(equalTo: forwardButton.bottomAnchor, constant: -12),
      backwardButton.widthAnchor.constraint(equalToConstant: 76),
      backwardButton.heightAnchor.constraint(equalToConstant: 76)
    ])
  }

  private func setupContentStacks() {
    let topControlsStackView = UIStackView(
      arrangedSubviews: [leftControlsContainer, cameraContainerView, rightControlsContainer]
    )
    topControlsStackView.translatesAutoresizingMaskIntoConstraints = false
    topControlsStackView.axis = .horizontal
    topControlsStackView.alignment = .fill
    topControlsStackView.distribution = .fill
    topControlsStackView.spacing = 16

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
      topControlsStackView.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 16),
      topControlsStackView.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 16),
      topControlsStackView.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -16),
      topControlsStackView.bottomAnchor.constraint(equalTo: bottomControlsStackView.topAnchor, constant: -16),

      bottomControlsStackView.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor),
      bottomControlsStackView.centerXAnchor.constraint(equalTo: centerXAnchor),
      bottomControlsStackView.heightAnchor.constraint(equalToConstant: 44)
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
    delegate?.remoteControlViewDidPressForward(self)
  }

  @objc private func forwardButtonReleased(_ sender: UIButton) {
    delegate?.remoteControlViewDidReleaseForward(self)
  }

  @objc private func backwardButtonPressed(_ sender: UIButton) {
    delegate?.remoteControlViewDidPressBackward(self)
  }

  @objc private func backwardButtonReleased(_ sender: UIButton) {
    delegate?.remoteControlViewDidReleaseBackward(self)
  }

  @objc private func leftButtonPressed(_ sender: UIButton) {
    delegate?.remoteControlViewDidPressLeft(self)
  }

  @objc private func leftButtonReleased(_ sender: UIButton) {
    delegate?.remoteControlViewDidReleaseLeft(self)
  }

  @objc private func rightButtonPressed(_ sender: UIButton) {
    delegate?.remoteControlViewDidPressRight(self)
  }

  @objc private func rightButtonReleased(_ sender: UIButton) {
    delegate?.remoteControlViewDidReleaseRight(self)
  }

  @objc private func steeringButtonPressed(_ sender: UIButton) {
    delegate?.remoteControlView(self, didPressSteeringAdjustment: sender)
  }

  @objc private func enginePowerButtonPressed(_ sender: UIButton) {
    delegate?.remoteControlView(self, didPressEnginePowerAdjustment: sender)
  }

  @objc private func logsButtonPressed(_ sender: UIButton) {
    delegate?.remoteControlView(self, didPressLogs: sender)
  }
}
