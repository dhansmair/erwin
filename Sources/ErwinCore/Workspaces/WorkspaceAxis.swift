/// The way a display's workspaces lie: side by side like pages, or one above the other. Only
/// where a switch or a swipe goes depends on it; the workspaces are the same ordered list either
/// way, and `next` and `prev` mean the same.
package enum WorkspaceAxis: String, CaseIterable, Sendable {
  case horizontal
  case vertical
}
