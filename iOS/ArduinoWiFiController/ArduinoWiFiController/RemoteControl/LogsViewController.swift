// This file is distributed under the MIT License <https://mit-license.org>

import UIKit

final class LogsViewController:
  UIViewController,
  UIPopoverPresentationControllerDelegate,
  LogsSourceDelegate {

  private static let popoverContentSize = CGSize(width: 400, height: 200)

  let logsTextView: UITextView = {
    let textView = UITextView()
    textView.isEditable = false
    textView.isSelectable = false
    textView.backgroundColor = .clear
    textView.font = UIFont.preferredFont(forTextStyle: .body)
    textView.translatesAutoresizingMaskIntoConstraints = false
    return textView
  }()

  let source: LogsSource

  init(with source: LogsSource) {
    self.source = source

    super.init(nibName: nil, bundle: nil)

    source.delegate = self
    logsTextView.text = source.logBuffer

    modalPresentationStyle = .popover
    preferredContentSize = Self.popoverContentSize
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

    view.addSubview(logsTextView)

    NSLayoutConstraint.activate([
      logsTextView.topAnchor.constraint(equalTo: view.topAnchor, constant: .spacingDouble),
      logsTextView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -.spacingDouble),
      logsTextView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: .spacingDouble),
      logsTextView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -.spacingDouble)
    ])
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

  // MARK: LogsSourceDelegate

  func logsSourceDidUpdateLogs(_ source: LogsSource) {
    logsTextView.text = source.logBuffer
  }
}

// MARK: - LogsSource

@MainActor
protocol LogsSourceDelegate: AnyObject {
  func logsSourceDidUpdateLogs(_ source: LogsSource)
}

@MainActor
final class LogsSource {
  private(set) var logBuffer = ""

  weak var delegate: (any LogsSourceDelegate)?

  func logMessage(_ message: String) {
    logBuffer += message + "\n"
    delegate?.logsSourceDidUpdateLogs(self)
  }
}
