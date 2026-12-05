import CoreImage
import ErwinCore
import ErwinRuntime
import ScreenCaptureKit

/// Pictures of the overview's windows and of each display's wallpaper, taken with ScreenCaptureKit
/// (`devdocs/macos-behaviour.md`, Window pictures). Every call is asynchronous: nothing here
/// waits on the main thread.
@MainActor
enum WindowCapture {
  struct Pictures {
    var windows: [WindowID: CGImage] = [:]
    /// By display id.
    var wallpapers: [UInt32: CGImage] = [:]
    /// The wallpaper blurred and dimmed for behind the cards, by display id.
    var backgrounds: [UInt32: CGImage] = [:]
  }

  private static let log = ErwinLog(category: "indicator")

  /// Whether erwind has the Screen Recording permission.
  static var isPermitted: Bool { CGPreflightScreenCaptureAccess() }

  /// Opens macOS's prompt for the permission; it shows only while the permission was never
  /// decided, and lists erwind in System Settings either way.
  static func askForPermission() {
    _ = CGRequestScreenCaptureAccess()
  }

  static func pictures(for scene: OverviewScene) async -> Pictures {
    let content: SCShareableContent
    do {
      content = try await SCShareableContent.excludingDesktopWindows(
        false, onScreenWindowsOnly: false)
    } catch {
      log.warning("overview pictures failed - \(error.localizedDescription)")
      return Pictures()
    }
    var pictures = Pictures()
    let started = ContinuousClock.now
    let windows = Dictionary(
      content.windows.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
    for window in scene.windows {
      guard let shareable = windows[window.id.rawValue] else {
        log.debug("overview picture skipped - #\(window.id.rawValue) - not shareable")
        continue
      }
      // erwind's size, not ScreenCaptureKit's: its frame can be out of date.
      let size = window.frame.size
      pictures.windows[window.id] = await capture(
        SCContentFilter(desktopIndependentWindow: shareable), size: size,
        sourceRect: CGRect(origin: .zero, size: size))
    }
    for row in scene.rows {
      let wallpaper = await wallpaper(of: row.display, in: content)
      pictures.wallpapers[row.display.id] = wallpaper
      pictures.backgrounds[row.display.id] = wallpaper.flatMap { background(from: $0, scene.style) }
    }
    log.debug(
      "overview pictures taken - \(pictures.windows.count) windows in \(ContinuousClock.now - started)"
    )
    return pictures
  }

  /// The desktop of `display`: the windows below layer 0, its picture and icons.
  private static func wallpaper(of display: DisplayInfo, in content: SCShareableContent) async
    -> CGImage?
  {
    guard let shareable = content.displays.first(where: { $0.displayID == display.id }) else {
      log.debug("overview wallpaper skipped - display \(display.id) - not shareable")
      return nil
    }
    let desktop = content.windows.filter {
      $0.windowLayer < 0 && $0.frame.intersects(display.frame)
    }
    return await capture(
      SCContentFilter(display: shareable, including: desktop), size: display.frame.size)
  }

  private static func capture(
    _ filter: SCContentFilter, size: CGSize, sourceRect: CGRect? = nil
  ) async -> CGImage? {
    let configuration = SCStreamConfiguration()
    let scale = CGFloat(filter.pointPixelScale)
    configuration.width = Int(size.width * scale)
    configuration.height = Int(size.height * scale)
    if let sourceRect { configuration.sourceRect = sourceRect }
    configuration.showsCursor = false
    configuration.ignoreShadowsSingleWindow = true
    return await withCheckedContinuation { continuation in
      SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration) {
        image, error in
        if let error { log.debug("overview picture failed - \(error.localizedDescription)") }
        continuation.resume(returning: image)
      }
    }
  }

  /// The wallpaper at half size, blurred and dimmed as the style says.
  private static func background(from wallpaper: CGImage, _ style: OverviewStyle) -> CGImage? {
    let half = CIImage(cgImage: wallpaper).transformed(by: CGAffineTransform(scaleX: 0.5, y: 0.5))
    let output = half.clampedToExtent().applyingGaussianBlur(sigma: style.blur)
      .applyingFilter("CIColorControls", parameters: ["inputBrightness": -style.dim])
      .cropped(to: half.extent)
    return CIContext().createCGImage(output, from: half.extent)
  }
}
