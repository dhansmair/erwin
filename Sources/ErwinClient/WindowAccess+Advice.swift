import ErwinCore

/// What `erwin start`, `restart` and `status` say about erwind's access to the windows.
extension WindowAccess {
  private static let settings = "System Settings > Privacy & Security > Accessibility"

  /// The fix for a stale entry of `app`, the app erwind runs as; `nil` for the terminal.
  private static func staleFix(app: String?) -> String {
    guard let app else {
      return "Run `erwin stop`, remove the terminal app you ran erwin in with − under "
        + "\(settings), add it again with +, and run `erwin start` "
        + "(see Troubleshooting in erwin's documentation)."
    }
    return "Run `erwin stop`, remove \(app) with − under \(settings), and run `erwin start`, "
      + "which asks for the permission again "
      + "(see Troubleshooting in erwin's documentation)."
  }

  /// For the `access` line of `erwin status`.
  var summary: String {
    switch self {
    case .ok: "sees the windows"
    case .notTrusted: "no Accessibility permission"
    case .refused: "Accessibility calls refused although the permission is on"
    case .screenLocked: "waiting for the screen to be unlocked"
    case .checking: "some apps haven't answered yet"
    case .blind: "sees none of the windows on screen"
    }
  }

  /// What is wrong and how to fix it; `nil` when nothing needs fixing. `app` is the app erwind
  /// runs as (`ServerStatus.appName`), `nil` when the terminal holds its grant.
  func problem(app: String?) -> String? {
    switch self {
    case .ok, .screenLocked, .checking: nil
    case .notTrusted:
      if let app {
        "erwind has no Accessibility permission yet. Turn on \(app) under \(Self.settings); "
          + "erwind starts by itself once it is on (if it doesn't within a few seconds, run "
          + "`erwin restart`). If it is on already, it belongs to an earlier build: remove it "
          + "with −, and run `erwin restart`."
      } else {
        "erwind has no Accessibility permission yet. Turn on the terminal app you ran erwin in "
          + "under \(Self.settings) (add it with + if it isn't listed); erwind starts by itself "
          + "once it is on."
      }
    case .refused:
      "macOS refuses erwind's Accessibility calls although the permission is on, so its entry "
        + "is probably stale. " + Self.staleFix(app: app)
    case .blind:
      "erwind sees none of the windows on screen, so its Accessibility entry is probably stale. "
        + Self.staleFix(app: app)
    }
  }

  /// A note for a verdict that needs no fix but explains why nothing is tiled yet.
  var note: String? {
    switch self {
    case .screenLocked: "the screen is locked; erwind tracks windows once it is unlocked"
    case .checking: "some apps haven't answered yet; `erwin status` says once they have"
    case .ok, .notTrusted, .refused, .blind: nil
    }
  }
}
