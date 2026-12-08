/// Which workspace a `workspace` or `move-to-workspace` command goes to.
package enum WorkspaceTarget: Codable, Equatable, Sendable {
  /// The previous workspace (the one to the left), wrapping from the first to the last.
  case prev
  /// The next workspace (the one to the right), wrapping from the last to the first.
  case next
  /// A workspace by its 1-based number.
  case number(Int)
}

extension WorkspaceTarget {
  /// The way `window focus next` or `prev` goes on to another workspace; none for `master`.
  package init?(stepping target: ListTarget) {
    switch target {
    case .next: self = .next
    case .prev: self = .prev
    case .main: return nil
    }
  }

  package var isStep: Bool { self == .prev || self == .next }
}
