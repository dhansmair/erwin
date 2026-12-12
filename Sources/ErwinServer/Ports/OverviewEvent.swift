/// What the user did in the overview.
package enum OverviewEvent: Equatable, Sendable {
  /// Clicked a workspace's card, or typed its number.
  case picked(Int)
  /// Pressed Esc, or clicked beside the cards.
  case dismissed
  /// Pressed Return: as `overview hide`, into the workspace the border is on.
  case confirmed
}
