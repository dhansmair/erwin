/// Why the overview couldn't be shown.
package enum OverviewFailure: Error, Equatable, CustomStringConvertible {
  /// erwind may not take pictures of the windows.
  case noScreenRecording

  package var description: String {
    switch self {
    case .noScreenRecording:
      """
      the overview needs the Screen Recording permission: allow the app that runs erwind \
      (Erwin.app, or your terminal) in System Settings > Privacy & Security > Screen & System \
      Audio Recording, then try again
      """
    }
  }
}
