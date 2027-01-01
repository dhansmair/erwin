/// What one window changed on its page by coming or leaving: the page without it, which has no
/// columns if the window was alone, and with it. As long as the page is still one of the two,
/// leaving and coming back undo each other.
struct PageChange: Codable, Equatable, Sendable {
  let without: Page
  let with: Page

  /// The names in state files, from when only opening a window was kept.
  private enum CodingKeys: String, CodingKey {
    case without = "before"
    case with = "after"
  }
}

extension PageChange {
  func replacing(_ old: WindowID, with new: WindowID) -> PageChange {
    var (without, with) = (without, with)
    without.replace(old, with: new)
    with.replace(old, with: new)
    return PageChange(without: without, with: with)
  }
}
