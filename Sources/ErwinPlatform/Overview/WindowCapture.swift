import ErwinCore
import ErwinRuntime
import ScreenCaptureKit

/// Pictures of the overview's windows and of each display's wallpaper, taken by
/// `WindowPictureTaker`. The windows are taken all at once and at full size, since the overview
/// may close into any card: the current workspaces' first, with their shadows, the others handed
/// over late. None is taken again while it is shown: a window that has just come into view behind
/// it may not have drawn yet (Ghostty's came out grey). The wallpapers are kept.
@MainActor
final class WindowCapture: WindowCapturing {
  private static let log = ErwinLog(category: "indicator")

  private let taker = WindowPictureTaker()
  private let wallpapers = Wallpapers()

  var isPermitted: Bool { taker.isPermitted }

  func askForPermission() {
    taker.askForPermission()
  }

  /// What the overview needs to open: the current workspaces' windows, which the zoom starts
  /// from, and the wallpapers. The other cards' windows are handed to `late` as each comes in,
  /// nil for one not taken.
  func pictures(
    for scene: OverviewScene, late: @escaping @MainActor (WindowID, WindowPicture?) -> Void
  ) async -> CapturedPictures {
    let started = ContinuousClock.now
    guard
      let (content, isKept) = await taker.list(
        holding: scene.windows.map(\.id), displays: scene.rows.map(\.display.id))
    else {
      for card in scene.rows.flatMap(\.cards) where !card.isCurrent {
        for window in card.windows { late(window.id, nil) }
      }
      return CapturedPictures()
    }
    let listed = isKept ? "list kept" : "listed in \(ContinuousClock.now - started)"
    let windowTasks = startWindows(of: scene, in: content)
    let wallpaperTasks = startWallpapers(of: scene, in: content)
    var pictures = CapturedPictures()
    for capture in windowTasks where capture.isCurrent {
      pictures.windows[capture.id] = await capture.task.value
    }
    if isKept { taker.renewList() }
    var kept = 0
    for (display, task) in wallpaperTasks {
      guard let (wallpaper, isKept) = await task.value else { continue }
      if isKept { kept += 1 }
      pictures.wallpapers[display] = wallpaper
    }
    Self.log.debug(
      "overview pictures taken - \(pictures.windows.count) current windows and "
        + "\(kept) of \(wallpaperTasks.count) wallpapers kept, in "
        + "\(ContinuousClock.now - started) (windows \(listed))")
    let others = windowTasks.filter { !$0.isCurrent }
    Task {
      var taken = 0
      for capture in others {
        let picture = await capture.task.value
        if picture != nil { taken += 1 }
        late(capture.id, picture)
      }
      Self.log.debug(
        "overview pictures taken - \(taken) of \(others.count) more windows, in "
          + "\(ContinuousClock.now - started)")
    }
    return pictures
  }

  /// One window's picture being taken.
  private struct WindowTask {
    let id: WindowID
    /// On a current workspace: needed before the overview opens.
    let isCurrent: Bool
    let task: Task<WindowPicture?, Never>
  }

  /// Starts a capture of every window in the scene, so they run side by side.
  private func startWindows(
    of scene: OverviewScene, in content: SCShareableContent
  ) -> [WindowTask] {
    let shareable = Dictionary(
      content.windows.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
    return scene.rows.flatMap { row in
      row.cards.flatMap { card in
        card.windows.map { window -> WindowTask in
          guard let found = shareable[window.id.rawValue] else {
            Self.log.debug("overview picture skipped - #\(window.id.rawValue) - not shareable")
            return WindowTask(id: window.id, isCurrent: card.isCurrent, task: Task { nil })
          }
          let size = window.frame.size
          return WindowTask(
            id: window.id, isCurrent: card.isCurrent,
            task: Task {
              await WindowPictureTaker.picture(of: found, size: size, shadow: card.isCurrent)
            })
        }
      }
    }
  }

  /// Starts taking the wallpaper of each display, or finding the kept one.
  private func startWallpapers(
    of scene: OverviewScene, in content: SCShareableContent
  ) -> [(UInt32, Task<(wallpaper: Wallpaper, isKept: Bool)?, Never>)] {
    scene.rows.map(\.display).map { display in
      let task = Task {
        await wallpapers.wallpaper(of: display, style: scene.style) {
          await WindowPictureTaker.desktop(of: display, in: content)
        }
      }
      return (display.id, task)
    }
  }
}
