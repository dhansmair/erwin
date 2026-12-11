import CoreGraphics
import ErwinCore

/// Restarting without losing the arrangement: a stopping erwind hands its workspaces over as a
/// `SavedState` and leaves the windows where they are, and the next one starts from it.
extension WindowManager {
  /// Stops observing without moving any window, and keeps and returns what the next erwind needs
  /// to carry on: a slide in progress is finished first, so the windows are where the state says.
  /// Before permission it passes on the state it was itself handed, if any.
  ///
  /// With `puttingWindowsBack`, every window first goes back where it was before erwind moved it,
  /// as at `stop`, and the workspaces are still handed over: for a next erwind under another
  /// grant, which may not have it yet and couldn't move parked windows until then.
  package func handOver(puttingWindowsBack: Bool = false) -> SavedState? {
    let saved = arrangement()
    if let saved { stateSaving.save(saved) }
    if state == .running && puttingWindowsBack {
      restoreOriginalFrames(of: registry.windows.map(\.id))
    }
    tearDown()
    return saved
  }

  /// The workspaces as they are, for the next erwind to carry on from, with a slide in progress
  /// finished first; before permission, the state this erwind was handed, if any, unless it is
  /// from another boot.
  func arrangement() -> SavedState? {
    guard state == .running else {
      // Another boot's file stays as it is: the store would stamp it as this boot's.
      guard let pendingRestore, pendingRestore.isFromThisBoot else { return nil }
      return pendingRestore.state
    }
    endSlideOrSwipe()
    return snapshot()
  }

  /// The workspaces as they are, with the floating windows' frames as they are on screen.
  func snapshot() -> SavedState {
    SavedState(
      rows: context.rowsRememberingFloatingFrames(rows), floated: bookkeeping.floated,
      tilingEnabled: tilingEnabled,
      originalFrames: mover.originalFrames, seen: bookkeeping.seen,
      apps: registry.windows.map {
        SavedState.WindowApp(id: $0.id, processID: $0.processID, bundleID: $0.bundleID)
      })
  }

  /// The last start died while it applied the state file, which erwind's start then dropped: the
  /// user is told why the workspaces didn't come back.
  package func restoreWasInterrupted() {
    log.warning("state dropped - the last start stopped while restoring it; starting afresh")
    notify(.restoreInterrupted)
  }

  /// How long after a restore its late windows may still crash erwind: an app's windows that
  /// answer late come within the attach retries (3 s).
  static let restoreSettlingTime: Duration = .seconds(5)

  /// Forgets every window and goes back to waiting for permission, leaving windows alone.
  func tearDown() {
    stateSaving.cancel()
    if restoreSettling.isPending {
      restoreSettling.cancel()
      restoreGuard?.restoreFinished()
    }
    pump?.cancel()
    pump = nil
    pointerPump?.cancel()
    pointerPump = nil
    hideOverview(into: nil)
    overviewPump?.cancel()
    overviewPump = nil
    pointerRest.cancel()
    parkedFocus.cancel()
    closeFocusMemory.cancel()
    focusRequest.cancel()
    gapHover?.show(over: nil)
    pointer?.stop()
    stopDisplays()
    endDrag()
    windowSystem.stop()
    registry = WindowRegistry()
    rows = freshRows()
    bookkeeping = WindowBookkeeping()
    model.lateHandOver = LateHandOver()
    mover.reset()
    interpreter = WindowEventInterpreter()
    pendingRestore = nil
    state = .waitingForPermission
  }

  /// Parks the windows of every parked workspace that are in view: all of them after a hand-over
  /// that put the windows back, none after one that left them parked (where each keeps the size
  /// it had, so it isn't exactly at the spot a fresh parking would give it).
  func parkHandedOverWindows() {
    let displays = context.displays
    let inView = rows.windowsOnParkedWorkspaces.compactMap { registry.window(withID: $0) }
      .filter { window in !displays.contains { Parking.isParked(window.frame, on: $0) } }
    place(
      inView.compactMap { tiling.parkingPlacement(of: $0.id, from: $0.frame) })
  }

  /// Takes over the workspaces a previous erwind handed over; windows not there yet get their
  /// place back when they appear (`LateHandOver`). Runs once the registry holds the windows and
  /// before the first reconcile, which then finds the current workspace's windows already in
  /// their slots and moves nothing. Returns whether there was anything to take over.
  func restorePending() -> Bool {
    guard let pending = pendingRestore else { return false }
    var saved = pending.state
    pendingRestore = nil
    if !pending.isFromThisBoot {
      let matches = WindowMatch.byApp(saved: saved, current: registry.windows)
      log.info(
        "state matching - \(saved.placedWindows.count) windows saved in another boot, "
          + "\(matches.count) matched by app")
      saved = saved.carriedOver(by: matches)
    }
    let known = Set(registry.windows.map(\.id))
    rows = saved.rows(count: config.workspaces.count) { known.contains($0) }
    rows.newLayout = config.layouts.initial
    rows.setConfigured(configuredNumbers(config))
    bookkeeping = WindowBookkeeping(restoring: saved, known: known)
    model.lateHandOver = LateHandOver(saved, taken: known)
    mover.adopt(saved, known: known)
    tilingEnabled = saved.tilingEnabled
    log.info(
      "state restoring - \(rows.allWindows.count) windows taken over, "
        + "\(model.lateHandOver.count) waited for")
    return true
  }
}
