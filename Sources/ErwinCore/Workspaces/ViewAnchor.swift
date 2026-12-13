/// Where a scrolling layout's view rests: its left edge at the start of a window's column, or its
/// right edge at the end of it. A workspace names the window by its ID, a layout by its index.
package enum ViewAnchor<Window: Hashable & Sendable>: Hashable, Sendable {
  case start(Window)
  case end(Window)

  package var window: Window {
    switch self {
    case .start(let window), .end(let window): window
    }
  }

  /// The same edge at the window `transform` gives.
  package func map<Other>(_ transform: (Window) -> Other) -> ViewAnchor<Other> {
    switch self {
    case .start(let window): .start(transform(window))
    case .end(let window): .end(transform(window))
    }
  }

  /// The same edge at the window `transform` gives, `nil` if it gives none.
  package func flatMap<Other>(_ transform: (Window) -> Other?) -> ViewAnchor<Other>? {
    transform(window).map { other in map { _ in other } }
  }
}
