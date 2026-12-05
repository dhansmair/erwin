/// What `erwin overview` does: show the overview, hide it, or switch between the two.
package enum OverviewMode: String, Codable, CaseIterable, Sendable {
  case show
  case hide
  case toggle
}
