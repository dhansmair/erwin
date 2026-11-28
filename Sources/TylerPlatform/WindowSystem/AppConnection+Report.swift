import TylerCore

extension AppConnection {
  /// What a connection tells the window system about its app's windows.
  enum Report {
    case created(WindowInfo)
    case updated(WindowInfo)
    case updatedTogether([WindowInfo])
    case destroyed(WindowID)
    /// The app's focused window is now this one.
    case focused(WindowID?)
    /// Another tab of a tab group is shown where the window was.
    case replaced(WindowID, WindowInfo)
    /// The window joined another's tab group.
    case tabbed(WindowID)
  }

  enum ForgetReason {
    case destroyed
    case appQuit
    case writeRefused
  }
}
