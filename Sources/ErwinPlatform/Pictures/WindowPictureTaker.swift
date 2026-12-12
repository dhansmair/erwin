import ErwinCore
import ErwinRuntime
import ScreenCaptureKit

/// Pictures of windows and desktops, taken with ScreenCaptureKit (`devdocs/macos-behaviour.md`,
/// Window pictures), whatever shows them. Every call is asynchronous: nothing here waits on the
/// main thread.
@MainActor
final class WindowPictureTaker {
  /// Room for a window's shadow on each side of it, in points: measured at up to 111 on the
  /// right and 74 below for the focused window (`devdocs/macos-behaviour.md`).
  private static let shadowRoom: CGFloat = 140
  nonisolated private static let log = ErwinLog(category: "indicator")

  /// ScreenCaptureKit's list of windows and displays, kept from one use to the next: fetching it
  /// took about 50 ms.
  private var keptList: SCShareableContent?
  private var listing: Task<Void, Never>?

  var isPermitted: Bool { CGPreflightScreenCaptureAccess() }

  /// Opens macOS's prompt for the permission; it shows only while the permission was never
  /// decided, and lists erwind in System Settings either way.
  func askForPermission() {
    _ = CGRequestScreenCaptureAccess()
  }

  /// A list with every one of `windows` and `displays` in it: the kept one if it has them all,
  /// else one fetched now. A window opened since the kept list was fetched isn't in it; one
  /// closed since is, which does no harm. Nil if none could be fetched.
  func list(
    holding windows: [WindowID], displays: [UInt32]
  ) async -> (list: SCShareableContent, isKept: Bool)? {
    if let keptList, holds(keptList, windows, displays) { return (keptList, true) }
    return await fetchList().map { ($0, false) }
  }

  /// Fetches a new list in the background, for the next use after one that used the kept list.
  func renewList() {
    guard listing == nil else { return }
    listing = Task {
      _ = await fetchList()
      listing = nil
    }
  }

  private func holds(
    _ list: SCShareableContent, _ windows: [WindowID], _ displays: [UInt32]
  ) -> Bool {
    let listedWindows = Set(list.windows.map(\.windowID))
    let listedDisplays = Set(list.displays.map(\.displayID))
    return windows.allSatisfy { listedWindows.contains($0.rawValue) }
      && displays.allSatisfy { listedDisplays.contains($0) }
  }

  private func fetchList() async -> SCShareableContent? {
    do {
      let fetched = try await SCShareableContent.excludingDesktopWindows(
        false, onScreenWindowsOnly: false)
      keptList = fetched
      return fetched
    } catch {
      Self.log.warning("window listing failed - \(error.localizedDescription)")
      return nil
    }
  }

  /// The desktop of `display`: the windows below layer 0, its picture and icons.
  static func desktop(of display: DisplayInfo, in list: SCShareableContent) async -> CGImage? {
    guard let shareable = list.displays.first(where: { $0.displayID == display.id }) else {
      log.debug("desktop picture skipped - display \(display.id) - not shareable")
      return nil
    }
    let desktop = list.windows.filter {
      $0.windowLayer < 0 && $0.frame.intersects(display.frame)
    }
    return await capture(
      SCContentFilter(display: shareable, including: desktop), size: display.frame.size)
  }

  /// A window `size` points large; erwind's size, not ScreenCaptureKit's, whose frame can be out
  /// of date. With `shadow`, for a window on screen, so the picture is the window as it is on the
  /// display: ScreenCaptureKit shrinks a window and its shadow to fit the size asked for and
  /// doesn't say where the window is, so the picture has room around it and the window is found
  /// in it. Without, or where it can't be found, the window is taken without its shadow, filling
  /// its picture.
  static func picture(of window: SCWindow, size: CGSize, shadow: Bool) async -> WindowPicture? {
    let filter = SCContentFilter(desktopIndependentWindow: window)
    let pixels = CGFloat(filter.pointPixelScale)
    let room = CGSize(width: size.width + 2 * shadowRoom, height: size.height + 2 * shadowRoom)
    if shadow, let shadowed = await capture(filter, size: room, shadow: true),
      let picture = WindowPicture(
        shadowed: shadowed,
        windowSize: CGSize(width: size.width * pixels, height: size.height * pixels))
    {
      return picture
    }
    log.debug("window picture without its shadow - #\(window.windowID)")
    return await capture(filter, size: size, sourceRect: CGRect(origin: .zero, size: size))
      .map(WindowPicture.init(filling:))
  }

  /// A window `size` points large without its shadow, filling its picture, at `pixelsPerPoint`
  /// or the display's own scale.
  static func plainPicture(
    of window: SCWindow, size: CGSize, pixelsPerPoint: CGFloat? = nil
  ) async -> CGImage? {
    await capture(
      SCContentFilter(desktopIndependentWindow: window), size: size,
      sourceRect: CGRect(origin: .zero, size: size), pixelsPerPoint: pixelsPerPoint)
  }

  /// `size` in points, taken at `pixelsPerPoint` or the display's own scale.
  private static func capture(
    _ filter: SCContentFilter, size: CGSize, sourceRect: CGRect? = nil,
    shadow: Bool = false, pixelsPerPoint: CGFloat? = nil
  ) async -> CGImage? {
    let configuration = SCStreamConfiguration()
    let pixels = pixelsPerPoint ?? CGFloat(filter.pointPixelScale)
    configuration.width = max(1, Int(size.width * pixels))
    configuration.height = max(1, Int(size.height * pixels))
    if let sourceRect { configuration.sourceRect = sourceRect }
    configuration.showsCursor = false
    configuration.ignoreShadowsSingleWindow = !shadow
    return await withCheckedContinuation { continuation in
      SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration) {
        image, error in
        if let error { log.debug("window picture failed - \(error.localizedDescription)") }
        continuation.resume(returning: image)
      }
    }
  }
}
