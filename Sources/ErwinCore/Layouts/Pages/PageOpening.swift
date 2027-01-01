/// A page before and after a window opened on it, to put it back when the window closes.
struct PageOpening: Codable, Equatable, Sendable {
  let before: Page
  let after: Page
}

extension PageOpening {
  func replacing(_ old: WindowID, with new: WindowID) -> PageOpening {
    var (before, after) = (before, after)
    before.replace(old, with: new)
    after.replace(old, with: new)
    return PageOpening(before: before, after: after)
  }
}
