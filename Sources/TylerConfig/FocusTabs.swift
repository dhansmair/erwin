/// Whether `window focus next` and `prev` walk the tabs of a native tab group (`focus.tabs`).
package enum FocusTabs: String, CaseIterable, Sendable {
  /// From window to window; `next-tab` and `prev-tab` walk the tabs.
  case skip
  /// Through each group's tabs, as `next-tab` and `prev-tab` do.
  case within
}
