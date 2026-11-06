//
//  LogsView.swift
//  ArduinoWiFiController
//
//  Copyright © 2015 Conrad Ciobanica. All rights reserved.
//

import UIKit

final class LogsView: UIView {

  let logsTextView: UITextView = {
    let textView = UITextView()
    textView.isEditable = false
    textView.isSelectable = false
    textView.backgroundColor = .systemBackground
    textView.font = UIFont.preferredFont(forTextStyle: .body)
    textView.translatesAutoresizingMaskIntoConstraints = false
    return textView
  }()

  override init(frame: CGRect) {
    let defaultFrame = frame.isEmpty ? CGRect(x: 0, y: 0, width: 200, height: 200) : frame
    super.init(frame: defaultFrame)
    setupUI()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    setupUI()
  }

  private func setupUI() {
    backgroundColor = .systemBackground

    addSubview(logsTextView)

    NSLayoutConstraint.activate([
      logsTextView.topAnchor.constraint(equalTo: topAnchor),
      logsTextView.bottomAnchor.constraint(equalTo: bottomAnchor),
      logsTextView.leadingAnchor.constraint(equalTo: leadingAnchor),
      logsTextView.trailingAnchor.constraint(equalTo: trailingAnchor)
    ])
  }
}
