/// A command that rearranges the windows around the one in use, one step at a time.
package enum LayoutStep: Equatable, Sendable {
  case grow, shrink
  case move(Side)
  /// With the window next to it in the list, the one before it for `.left`.
  case swap(Side)

  var opposite: LayoutStep {
    switch self {
    case .grow: .shrink
    case .shrink: .grow
    case .move(let side): .move(side.opposite)
    case .swap(let side): .swap(side.opposite)
    }
  }
}
