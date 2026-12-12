import AppKit
import ErwinCore
import ErwinRuntime
import ErwinServer
import ScreenCaptureKit

/// The pictures a slide's panel shows, taken with ScreenCaptureKit (`WindowPictureTaker`): the
/// windows', side by side, and the desktop's, kept for the next slide (`KeptDesktops`).
@MainActor
final class SlidePictureTaker {
  private static let log = ErwinLog(category: "indicator")

  private let isOnePixelPerPoint: Bool
  private let taker = WindowPictureTaker()
  private let desktops = KeptDesktops()

  /// Pictures at one pixel per point instead of the display's own scale, for measuring.
  init(isOnePixelPerPoint: Bool) {
    self.isOnePixelPerPoint = isOnePixelPerPoint
  }

  var isPermitted: Bool { taker.isPermitted }

  func askForPermission() {
    taker.askForPermission()
  }

  /// The kept list of windows if it holds `windows` and `displays`, a new one otherwise.
  func list(
    holding windows: [WindowID], displays: [UInt32]
  ) async -> (list: SCShareableContent, isKept: Bool)? {
    await taker.list(holding: windows, displays: displays)
  }

  func renewList() {
    taker.renewList()
  }

  /// What the panel shows before the slide starts. Each list is front first.
  struct Taken {
    var leaving: [(Placement, WindowPicture)] = []
    /// The windows that don't move, at their frames.
    var staying: [(Placement, WindowPicture)] = []
    var stayingCount = 0
    var desktop: (picture: CGImage, isKept: Bool)?

    func summary(of slide: PictureSlide) -> String {
      let desktop = desktop == nil ? "missing" : desktop?.isKept == true ? "kept" : "taken"
      return "\(leaving.count) of \(slide.leaving.count) leaving windows, "
        + "\(staying.count) of \(stayingCount) untracked windows, desktop \(desktop)"
    }
  }

  /// Takes the leaving windows', the `staying` windows' and the desktop's pictures side by side.
  func take(
    _ slide: PictureSlide, _ staying: [Placement], in list: SCShareableContent
  ) async -> Taken {
    var taken = Taken(stayingCount: staying.count)
    let windows = slide.leaving + staying
    let pictures = await pictures(of: windows, in: list) {
      await self.desktops.desktop(of: slide.display) {
        await WindowPictureTaker.desktop(of: slide.display, in: list)
      }
    }
    taken.desktop = pictures.desktop
    for (index, image) in pictures.windows {
      if index < slide.leaving.count {
        taken.leaving.append((windows[index], image))
      } else {
        taken.staying.append((windows[index], image))
      }
    }
    return taken
  }

  /// The pictures of `windows`, each at its frame's size with its shadow, as on screen, by index
  /// in `windows`, in that order, leaving out those not taken; and, taken beside them, what
  /// `desktop` gives. Every window is on screen when taken: a parked window captures blank.
  ///
  /// One task each, awaited here, as `WindowCapture` takes the overview's: ScreenCaptureKit's
  /// values aren't `Sendable`, so a task group's children can't take them, while these tasks
  /// stay on the main actor; the capturing itself runs off it.
  func pictures(
    of windows: [Placement], in list: SCShareableContent,
    desktop: @escaping @MainActor () async -> (picture: CGImage, isKept: Bool)? = { nil }
  ) async -> (windows: [(Int, WindowPicture)], desktop: (picture: CGImage, isKept: Bool)?) {
    let pixelsPerPoint: CGFloat? = isOnePixelPerPoint ? 1 : nil
    let tasks = Self.shareable(windows, in: list).map { index, window in
      (
        index,
        Task {
          await WindowPictureTaker.picture(
            of: window, size: windows[index].frame.size, shadow: true,
            pixelsPerPoint: pixelsPerPoint)
        }
      )
    }
    let desktopTask = Task { await desktop() }
    var taken: [(Int, WindowPicture)] = []
    for (index, task) in tasks {
      if let image = await task.value { taken.append((index, image)) }
    }
    return (taken, await desktopTask.value)
  }

  /// The ScreenCaptureKit window of each of `windows` that has one, by its index in `windows`.
  private static func shareable(
    _ windows: [Placement], in list: SCShareableContent
  ) -> [(Int, SCWindow)] {
    let byID = Dictionary(
      list.windows.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
    return windows.enumerated().compactMap { index, placement in
      guard let window = byID[placement.id.rawValue] else {
        log.debug("slide picture skipped - #\(placement.id.rawValue) - not shareable")
        return nil
      }
      return (index, window)
    }
  }

  /// The windows on screen on the slide's display that erwind doesn't track, at the normal layer,
  /// front first, where the window server has them now: they don't move with the windows
  /// sliding, so their pictures don't either. They are drawn behind both groups, as a window
  /// erwind doesn't move most often is behind the ones it tiles.
  static func untracked(by slide: PictureSlide) -> [Placement] {
    MacWindowStacking.onScreen().filter { listed in
      !listed.isOwn && listed.window.layer == PointerFocus.normalLayer
        && !slide.tracked.contains(listed.window.id)
        && listed.frame.width > 1 && listed.frame.height > 1
        && listed.frame.intersects(slide.display.visibleFrame)
    }.map { Placement(id: $0.window.id, frame: $0.frame) }
  }
}
