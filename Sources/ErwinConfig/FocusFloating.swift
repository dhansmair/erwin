/// Whether `window focus next` and `prev` walk the floating windows along with the tiled ones
/// (`focus.floating`).
package enum FocusFloating: String, CaseIterable, Sendable {
  case skip
  case within
}
