/// Why a controller decided to do nothing. A refusal has no effects.
enum Refusal: Error, Equatable {
  /// Nothing needed doing, as in "already floating".
  case message(String)
  /// There was nothing for the command to act on, as in "no window to focus": it failed, but
  /// nothing is wrong, so a command from a hotkey doesn't post a notice for it.
  case declined(String)
  case error(String)

  static let permissionText = """
    Accessibility permission has not been granted. Open System Settings > Privacy & Security > \
    Accessibility and enable the app that runs erwind (for example your terminal), then try again.
    """
  static let tilingOffText = "tiling is off (use `erwin tiling on`)"
}
