/// Whether `window focus next` and `prev` walk the tabs of a native tab group (`focus.tabs`).
package enum FocusTabs: String, CaseIterable, Sendable {
  case skip
  case within
}
