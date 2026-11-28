/// A tab of the focused window's tab group, next to the one it shows.
package enum TabTarget: String, Codable, CaseIterable, Sendable {
  case next = "next-tab"
  case prev = "prev-tab"

  /// Where the focus goes past the group's last or first tab.
  package var listTarget: ListTarget {
    switch self {
    case .next: .next
    case .prev: .prev
    }
  }
}
