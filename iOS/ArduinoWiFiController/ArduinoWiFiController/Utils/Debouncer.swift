// This file is distributed under the MIT License <https://mit-license.org>

import Foundation

final class Debouncer {
  private let delay: TimeInterval
  private let queue: DispatchQueue
  private var workItem: DispatchWorkItem?

  init(delay: TimeInterval = 0.5, queue: DispatchQueue = .main) {
    self.delay = delay
    self.queue = queue
  }

  func call(_ action: @escaping () -> Void) {
    workItem?.cancel()
    let item = DispatchWorkItem(block: action)
    workItem = item
    queue.asyncAfter(deadline: .now() + delay, execute: item)
  }

  func cancel() {
    workItem?.cancel()
    workItem = nil
  }
}
