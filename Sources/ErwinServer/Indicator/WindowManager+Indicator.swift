import CoreGraphics
import ErwinCore
import ErwinProtocol

/// Keeping the menu bar indicators in step with the workspaces.
extension WindowManager {
  /// Tells the indicator about the workspaces, if the snapshot has changed. Cheap enough to run
  /// on every change to the workspaces, and on every move of a floating window on the workspace
  /// in view, which is when it runs. Each indicator redraws only when what it draws changed.
  func updateIndicator() {
    guard let indicator else { return }
    var current = IndicatorSnapshot(
      row: workspaces, tiling: tilingStatus,
      settings: config.indicators, apps: workspaceApps, layoutCycle: config.layouts.cycle)
    if let display = focusedDisplay {
      current.displayArea = display.visibleFrame
      current.floatingFrames = floatingFrames(on: display)
    }
    guard current != shownSnapshot else { return }
    shownSnapshot = current
    indicator.show(current)
  }

  /// A window moved: the map shows where a floating window on the workspace in view is now.
  func updateIndicator(afterMoving windowID: WindowID) {
    guard workspaces.current.isFloating(windowID) else { return }
    updateIndicator()
  }

  /// The app of every window on a workspace. A window's app never changes, and a window is in
  /// the registry before it joins a workspace, so this is complete whenever the workspaces
  /// change.
  private var workspaceApps: [WindowID: IndicatorSnapshot.App] {
    var apps: [WindowID: IndicatorSnapshot.App] = [:]
    for workspace in workspaces.workspaces {
      for windowID in workspace.members {
        guard let window = registry.window(withID: windowID) else { continue }
        apps[windowID] = IndicatorSnapshot.App(
          processID: window.processID, name: window.appName, bundleID: window.bundleID,
          icon: config.icon(bundleID: window.bundleID, appName: window.appName))
      }
    }
    return apps
  }

  private func floatingFrames(on display: DisplayInfo) -> [WindowID: CGRect] {
    var frames: [WindowID: CGRect] = [:]
    let row = workspaces
    let displays = connectedDisplays
    for index in row.indices {
      let placements = row[index].shownFloatingPlacements(
        isInView: index == row.currentIndex, on: display, among: displays,
        current: restingFrame(of:))
      for placement in placements { frames[placement.id] = placement.frame }
    }
    return frames
  }

  /// Where a window rests, never a step of erwind's own motion: where the running slide leaves
  /// it, none for a window a swipe moves (it comes back to where its workspace remembered it as
  /// the swipe began), or else where it is.
  private func restingFrame(of windowID: WindowID) -> CGRect? {
    if let final = slide?.finals.first(where: { $0.id == windowID }) { return final.frame }
    if swipingWindows.contains(windowID) { return nil }
    return registry.window(withID: windowID)?.frame
  }
}
