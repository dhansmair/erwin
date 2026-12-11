import CoreGraphics

@testable import ErwinServer

/// A `ScreenNotice` that remembers what it showed.
@MainActor
package final class FakeScreenNotice: ScreenNotice {
  package private(set) var shown: [(text: String, area: CGRect)] = []

  package init() {}

  package func show(_ text: String, in area: CGRect) {
    shown.append((text, area))
  }
}
