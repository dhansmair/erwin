/// Where `window focus next` or `prev` goes when it may reach past the focused workspace.
package enum WindowStep: Equatable, Sendable {
  /// Along the focused workspace's list, as without `--within`.
  case inWorkspace
  /// To `window`, on workspace `number`, which comes into view.
  case onWorkspace(number: Int, window: WindowID)
}
