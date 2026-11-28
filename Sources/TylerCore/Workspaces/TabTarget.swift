/// A tab of the focused window's tab group, next to the one it shows.
package enum TabTarget: String, Codable, CaseIterable, Sendable {
  case next = "next-tab"
  case prev = "prev-tab"

  /// The tab `window focus next` or `prev` stands for when it walks tabs; `master` doesn't.
  package init?(walking target: ListTarget) {
    switch target {
    case .next: self = .next
    case .prev: self = .prev
    case .main: return nil
    }
  }

  /// Where the focus goes past the group's last or first tab.
  package var listTarget: ListTarget {
    switch self {
    case .next: .next
    case .prev: .prev
    }
  }
}
