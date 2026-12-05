import CoreGraphics
import ErwinConfig
import ErwinCore

/// Everything an indicator (a menu bar item) may show: the workspaces, whether tiling runs, and
/// which items the config file turns on. Raw state, with no
/// titles or symbols: each indicator derives what it draws, and redraws only when that changed.
package struct IndicatorSnapshot: Equatable, Sendable {
  /// The app a tiled window belongs to.
  package struct App: Equatable, Sendable {
    package var processID: Int32
    package var name: String
    package var bundleID: String?
    /// What the config file shows on the app's windows instead of its icon (`apps.<app>.icon`).
    package var icon: IndicatorIcon?

    package init(
      processID: Int32, name: String, bundleID: String? = nil, icon: IndicatorIcon? = nil
    ) {
      self.processID = processID
      self.name = name
      self.bundleID = bundleID
      self.icon = icon
    }
  }

  package var row: WorkspaceRow
  package var tiling: ServerStatus.Tiling
  package var settings: Config.Indicators
  /// The app of each window on a workspace, so an indicator can show its icon.
  package var apps: [WindowID: App]
  /// The layouts `layout next` goes through, so the menu can say which comes next.
  package var layoutCycle: [LayoutKind]
  /// The visible frame of the row's display; `nil` while it isn't connected.
  package var displayArea: CGRect?
  /// Where each floating window that can be seen is when its workspace is in view, on the
  /// display (see `Workspace.shownFloatingPlacements`).
  package var floatingFrames: [WindowID: CGRect] = [:]
  /// The row's windows front to back, as the window server stacks them, where it matters: while a
  /// floating window can be seen on one of its workspaces. Empty otherwise.
  package var stackingOrder: [WindowID] = []

  package init(
    row: WorkspaceRow, tiling: ServerStatus.Tiling,
    settings: Config.Indicators = Config.Indicators(), apps: [WindowID: App] = [:],
    layoutCycle: [LayoutKind] = LayoutKind.defaultCycle
  ) {
    self.row = row
    self.tiling = tiling
    self.settings = settings
    self.apps = apps
    self.layoutCycle = layoutCycle
  }
}
