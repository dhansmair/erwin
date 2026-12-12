import AppKit
import ErwinCore
import ErwinRuntime
import ErwinServer
import ScreenCaptureKit

/// The real `SlidePresenter`: pictures taken with ScreenCaptureKit (`WindowPictureTaker`), on a
/// `SlidePanel` over the display's visible frame, slid with Core Animation. The slide starts as
/// soon as the leaving windows' pictures are up; the entering ones join their group as each is
/// taken, which needs the windows in their slots, under the panel (a parked window's picture is
/// blank, `devdocs/macos-behaviour.md`, Slides as pictures). Nothing here waits on the main
/// thread, and a timer lifts the panel whatever else happens.
@MainActor
package final class MacSlidePresenter: SlidePresenter {
  /// How the pictures are taken, for measuring.
  package struct Options: Sendable {
    /// Pictures at one pixel per point instead of the display's own scale: a quarter of the
    /// pixels on a Retina display.
    package var isOnePixelPerPoint = false

    package init(isOnePixelPerPoint: Bool = false) {
      self.isOnePixelPerPoint = isOnePixelPerPoint
    }
  }

  /// The slide on screen: from a cover until the lift.
  private struct Shown {
    let slide: PictureSlide
    let seconds: Double
    let list: SCShareableContent
    let panel: SlidePanel
    let leaving: PictureGroup
    let safety: Timer
    let started: ContinuousClock.Instant
  }

  private static let log = ErwinLog(category: "indicator")
  /// How long the panel may stay past the slide's own duration before the timer lifts it.
  private static let safetyMargin = 2.0

  package let canTakePictures: Bool
  private let options: Options
  private let taker = WindowPictureTaker()
  private let desktops = KeptDesktops()
  private var hasAsked = false
  private var shown: Shown?
  /// Counts the lifts, so a cover or a picture that comes in after one is dropped.
  private var generation = 0
  private var finishing: CheckedContinuation<Void, Never>?

  package init(options: Options = Options()) {
    self.options = options
    canTakePictures = taker.isPermitted
  }

  package func askForScreenRecording() -> Bool {
    guard !hasAsked else { return false }
    hasAsked = true
    taker.askForPermission()
    return true
  }

  package func cover(_ slide: PictureSlide, lasting duration: Duration) async -> Bool {
    lift()
    let generation = generation
    let started = ContinuousClock.now
    let windows = (slide.leaving + slide.entering).map(\.id)
    guard let (list, isKept) = await taker.list(holding: windows, displays: [slide.display.id])
    else { return false }
    let listed = isKept ? "list kept" : "listed in \(ContinuousClock.now - started)"
    let pictures = slide.leaving.map { placement in
      (
        placement,
        Task { await self.picture(of: placement.id, size: placement.frame.size, in: list) }
      )
    }
    let desktop = await desktops.desktop(of: slide.display) {
      await WindowPictureTaker.desktop(of: slide.display, in: list)
    }
    var taken: [(Placement, CGImage)] = []
    for (placement, task) in pictures {
      if let image = await task.value { taken.append((placement, image)) }
    }
    if isKept { taker.renewList() }
    guard generation == self.generation else {
      Self.log.debug("slide pictures dropped - lifted while they were taken")
      return false
    }
    guard !taken.isEmpty || slide.leaving.isEmpty else {
      Self.log.info("slide pictures failed - none of \(slide.leaving.count) leaving windows taken")
      return false
    }
    Self.log.debug(
      "slide pictures taken - \(taken.count) of \(slide.leaving.count) leaving windows, desktop "
        + "\(desktop == nil ? "missing" : desktop?.isKept == true ? "kept" : "taken"), in "
        + "\(ContinuousClock.now - started) (\(listed))")
    let panel = SlidePanel(frame: Self.appKitFrame(of: slide.display.visibleFrame))
    guard let leaving = lay(slide, taken, desktop: desktop?.picture, on: panel) else {
      return false
    }
    panel.orderFrontRegardless()
    CATransaction.flush()
    shown = Shown(
      slide: slide, seconds: duration.seconds, list: list, panel: panel, leaving: leaving,
      safety: safetyTimer(after: duration.seconds + Self.safetyMargin), started: started)
    Self.log.debug("slide pictures covered - panel up after \(ContinuousClock.now - started)")
    return true
  }

  package func slide() async {
    guard let shown, let root = shown.panel.contentView?.layer else { return }
    let generation = generation
    let entering = PictureGroup(on: root, motion: shown.slide.enteringMotion)
    await withCheckedContinuation { continuation in
      finishing = continuation
      CATransaction.begin()
      CATransaction.setCompletionBlock { [weak self] in
        MainActor.assumeIsolated { self?.finish(generation) }
      }
      shown.leaving.start(over: shown.seconds)
      entering.start(over: shown.seconds)
      CATransaction.commit()
      Self.log.debug(
        "slide pictures sliding - first frame after \(ContinuousClock.now - shown.started)")
      bring(shown.slide.entering, into: entering, of: shown, generation)
    }
  }

  package func lift() {
    generation += 1
    if let shown {
      shown.safety.invalidate()
      shown.panel.orderOut(nil)
      Self.log.info(
        "workspace slide with pictures finished - in \(ContinuousClock.now - shown.started)")
    }
    shown = nil
    finishing?.resume()
    finishing = nil
  }

  /// Lays the desktop and the leaving pictures on `panel`; the leaving group.
  private func lay(
    _ slide: PictureSlide, _ taken: [(Placement, CGImage)], desktop: CGImage?,
    on panel: SlidePanel
  ) -> PictureGroup? {
    guard let root = panel.contentView?.layer else { return nil }
    let visible = slide.display.visibleFrame
    if let desktop {
      let layer = CALayer()
      layer.contents = desktop
      layer.frame = Self.local(slide.display.frame, in: visible)
      root.addSublayer(layer)
    }
    let leaving = PictureGroup(on: root, motion: slide.leavingMotion)
    // Front first in the slide, so the last added is the frontmost.
    for (placement, image) in taken.reversed() {
      leaving.add(image, at: Self.local(placement.frame, in: visible))
    }
    return leaving
  }

  /// Lifts the panel after `seconds`, unless it was lifted before.
  private func safetyTimer(after seconds: Double) -> Timer {
    let generation = generation
    return Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self, self.generation == generation else { return }
        Self.log.warning("slide pictures lifted - by the safety timer")
        self.lift()
      }
    }
  }

  /// Takes the entering windows' pictures side by side, and adds them to `group` back to front,
  /// each as soon as it and those behind it are in.
  private func bring(
    _ entering: [Placement], into group: PictureGroup, of shown: Shown, _ generation: Int
  ) {
    let visible = shown.slide.display.visibleFrame
    Task {
      let pictures = entering.reversed().map { placement in
        (
          placement,
          Task { await self.picture(of: placement.id, size: placement.frame.size, in: shown.list) }
        )
      }
      var taken = 0
      // Back first, so each one added is in front of those before it.
      for (placement, task) in pictures {
        let image = await task.value
        guard generation == self.generation else { return }
        guard let image else { continue }
        group.add(image, at: Self.local(placement.frame, in: visible))
        taken += 1
      }
      Self.log.debug(
        "slide pictures arrived - \(taken) of \(entering.count) entering windows, after "
          + "\(ContinuousClock.now - shown.started)")
    }
  }

  private func finish(_ generation: Int) {
    guard generation == self.generation else { return }
    finishing?.resume()
    finishing = nil
  }

  private func picture(
    of windowID: WindowID, size: CGSize, in list: SCShareableContent
  ) async -> CGImage? {
    guard let window = list.windows.first(where: { $0.windowID == windowID.rawValue }) else {
      Self.log.debug("slide picture skipped - #\(windowID.rawValue) - not shareable")
      return nil
    }
    return await WindowPictureTaker.plainPicture(
      of: window, size: size, pixelsPerPoint: options.isOnePixelPerPoint ? 1 : nil)
  }

  /// `rect` in Accessibility's points as AppKit's, whose y grows upwards from the primary display's
  /// bottom.
  private static func appKitFrame(of rect: CGRect) -> CGRect {
    let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
    return CGRect(
      x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
  }

  /// `rect` in Accessibility's points in the layer coordinates of a panel over `visible`, whose y
  /// grows upwards from its bottom.
  private static func local(_ rect: CGRect, in visible: CGRect) -> CGRect {
    CGRect(
      x: rect.minX - visible.minX, y: visible.maxY - rect.maxY, width: rect.width,
      height: rect.height)
  }
}

extension Duration {
  fileprivate var seconds: Double {
    Double(components.seconds) + Double(components.attoseconds) / 1e18
  }
}
