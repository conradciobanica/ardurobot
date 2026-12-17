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
  func remoteControlView(_ view: RemoteControlView, didPressMotorPowerAdjustment sender: UIButton)
  func remoteControlView(_ view: RemoteControlView, didPressLogs sender: UIButton)
}

final class RemoteControlView: UIView {

  private static let controlsContainerSize: CGFloat = 140
  private static let directionalButtonSize: CGFloat = 76
  private static let directionalButtonTopOffset: CGFloat = 32
  private static let directionalButtonOverlap: CGFloat = 12

  private static let configurationButtonWidth: CGFloat = 54
  private static let configurationButtonHeight: CGFloat = 44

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
      leftControlsContainer.widthAnchor.constraint(equalToConstant: Self.controlsContainerSize),
      leftControlsContainer.heightAnchor.constraint(greaterThanOrEqualToConstant: Self.controlsContainerSize),

      leftButton.leadingAnchor.constraint(equalTo: leftControlsContainer.leadingAnchor),
      leftButton.topAnchor.constraint(
        equalTo: leftControlsContainer.topAnchor,
        constant: Self.directionalButtonTopOffset
      ),
      leftButton.widthAnchor.constraint(equalToConstant: Self.directionalButtonSize),
      leftButton.heightAnchor.constraint(equalToConstant: Self.directionalButtonSize),

      rightButton.leadingAnchor.constraint(
        equalTo: leftButton.trailingAnchor,
        constant: -Self.directionalButtonOverlap
      ),
      rightButton.topAnchor.constraint(equalTo: leftButton.bottomAnchor, constant: -Self.directionalButtonOverlap),
      rightButton.widthAnchor.constraint(equalToConstant: Self.directionalButtonSize),
      rightButton.heightAnchor.constraint(equalToConstant: Self.directionalButtonSize)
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
      rightControlsContainer.widthAnchor.constraint(equalToConstant: Self.controlsContainerSize),
      rightControlsContainer.heightAnchor.constraint(greaterThanOrEqualToConstant: Self.controlsContainerSize),

      forwardButton.trailingAnchor.constraint(equalTo: rightControlsContainer.trailingAnchor),
      forwardButton.topAnchor.constraint(
        equalTo: rightControlsContainer.topAnchor,
        constant: Self.directionalButtonTopOffset
      ),
      forwardButton.widthAnchor.constraint(equalToConstant: Self.directionalButtonSize),
      forwardButton.heightAnchor.constraint(equalToConstant: Self.directionalButtonSize),

      backwardButton.trailingAnchor.constraint(
        equalTo: forwardButton.leadingAnchor,
        constant: Self.directionalButtonOverlap
      ),
      backwardButton.topAnchor.constraint(
        equalTo: forwardButton.bottomAnchor,
        constant: -Self.directionalButtonOverlap
      ),
      backwardButton.widthAnchor.constraint(equalToConstant: Self.directionalButtonSize),
      backwardButton.heightAnchor.constraint(equalToConstant: Self.directionalButtonSize)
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
    topControlsStackView.spacing = .spacingDouble

    addSubview(topControlsStackView)

    NSLayoutConstraint.activate([
      steeringAdjustmentButton.widthAnchor.constraint(equalToConstant: Self.configurationButtonWidth),
      steeringAdjustmentButton.heightAnchor.constraint(equalToConstant: Self.configurationButtonHeight),
      enginePowerAdjustmentButton.widthAnchor.constraint(equalToConstant: Self.configurationButtonWidth),
      enginePowerAdjustmentButton.heightAnchor.constraint(equalToConstant: Self.configurationButtonHeight),
      logsButton.widthAnchor.constraint(equalToConstant: Self.configurationButtonWidth),
      logsButton.heightAnchor.constraint(equalToConstant: Self.configurationButtonHeight)
    ])

    let configurationControlsStackView = UIStackView(arrangedSubviews: [
      steeringAdjustmentButton,
      enginePowerAdjustmentButton,
      logsButton
    ])
    configurationControlsStackView.translatesAutoresizingMaskIntoConstraints = false
    configurationControlsStackView.axis = .horizontal
    configurationControlsStackView.alignment = .center
    configurationControlsStackView.distribution = .equalCentering
    configurationControlsStackView.spacing = .spacingDouble

    addSubview(configurationControlsStackView)

    NSLayoutConstraint.activate([
      topControlsStackView.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: .spacingDouble),
      topControlsStackView.leadingAnchor.constraint(
        equalTo: safeAreaLayoutGuide.leadingAnchor,
        constant: .spacingDouble
      ),
      topControlsStackView.trailingAnchor.constraint(
        equalTo: safeAreaLayoutGuide.trailingAnchor,
        constant: -.spacingDouble
      ),
      topControlsStackView.bottomAnchor.constraint(
        equalTo: configurationControlsStackView.topAnchor,
        constant: -.spacingDouble
      ),

      configurationControlsStackView.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor),
      configurationControlsStackView.centerXAnchor.constraint(equalTo: centerXAnchor),
      configurationControlsStackView.heightAnchor.constraint(equalToConstant: Self.configurationButtonHeight)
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
    delegate?.remoteControlView(self, didPressMotorPowerAdjustment: sender)
  }

  @objc private func logsButtonPressed(_ sender: UIButton) {
    delegate?.remoteControlView(self, didPressLogs: sender)
  }
}
