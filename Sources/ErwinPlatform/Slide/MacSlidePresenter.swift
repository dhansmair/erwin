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
    /// A swipe's changes with the side it reveals.
    var slide: PictureSlide
    let seconds: Double
    let panel: SlidePanel
    let leaving: PictureGroup
    var entering: PictureGroup?
    /// A swipe's entering groups by their windows: crossing back to a side shows its pictures
    /// again rather than taking them anew.
    var sides: [[WindowID]: PictureGroup] = [:]
    let safety: Timer
    let started: ContinuousClock.Instant
  }

  private static let log = ErwinLog(category: "indicator")
  /// How long the panel may stay past the slide's own duration before the timer lifts it.
  private static let safetyMargin = 2.0
  /// How long a swipe's panel may stay with the fingers holding still before the timer lifts it.
  private static let swipeHoldMargin = 10.0

  package let canTakePictures: Bool
  private let pictures: SlidePictureTaker
  private var hasAsked = false
  private var shown: Shown?
  /// Counts the lifts, so a cover or a picture that comes in after one is dropped.
  private var generation = 0
  private var finishing: CheckedContinuation<Void, Never>?
  /// Counts the runs, so the end of one another took over doesn't end that one.
  private var runs = 0
  /// Taking the entering windows' pictures, while the slide runs: one for each side a swipe has
  /// shown, which may still be coming in when it shows the other.
  private var arriving: [Task<Void, Never>] = []

  package init(options: Options = Options()) {
    pictures = SlidePictureTaker(isOnePixelPerPoint: options.isOnePixelPerPoint)
    canTakePictures = pictures.isPermitted
  }

  package func askForScreenRecording() -> Bool {
    guard !hasAsked else { return false }
    hasAsked = true
    pictures.askForPermission()
    return true
  }

  package func cover(_ slide: PictureSlide, lasting duration: Duration) async -> Bool {
    lift()
    let generation = generation
    let started = ContinuousClock.now
    let staying = SlidePictureTaker.untracked(by: slide)
    let windows = (slide.leaving + slide.entering + staying).map(\.id)
    guard let (list, isKept) = await pictures.list(holding: windows, displays: [slide.display.id])
    else { return false }
    let listed = isKept ? "list kept" : "listed in \(ContinuousClock.now - started)"
    let taken = await pictures.take(slide, staying, in: list)
    if isKept { pictures.renewList() }
    guard generation == self.generation else {
      Self.log.debug("slide pictures dropped - lifted while they were taken")
      return false
    }
    guard !taken.leaving.isEmpty || slide.leaving.isEmpty else {
      Self.log.info("slide pictures failed - none of \(slide.leaving.count) leaving windows taken")
      return false
    }
    Self.log.debug(
      "slide pictures taken - \(taken.summary(of: slide)), in \(ContinuousClock.now - started) "
        + "(\(listed))")
    let panel = SlidePanel(frame: Self.appKitFrame(of: slide.display.visibleFrame))
    guard let leaving = lay(slide, taken, on: panel) else { return false }
    panel.orderFrontRegardless()
    CATransaction.flush()
    shown = Shown(
      slide: slide, seconds: duration.seconds, panel: panel, leaving: leaving,
      safety: safetyTimer(after: duration.seconds + Self.safetyMargin), started: started)
    Self.log.debug("slide pictures covered - panel up after \(ContinuousClock.now - started)")
    return true
  }

  package func slide() async {
    guard let shown, let entering = bringIn(shown.slide) else {
      Self.log.debug("slide pictures sliding skipped - the panel isn't up")
      return
    }
    await run {
      shown.leaving.start(over: shown.seconds)
      entering.start(over: shown.seconds)
      Self.log.debug(
        "slide pictures sliding - first frame after \(ContinuousClock.now - shown.started)")
    }
  }

  package func reveal(_ slide: PictureSlide) {
    guard let current = shown else {
      Self.log.debug("slide pictures revealing skipped - the panel isn't up")
      return
    }
    current.entering?.isHidden = true
    current.leaving.follow(slide.leavingMotion)
    shown?.slide = slide
    rearmSafety(after: Self.swipeHoldMargin)
    let side = slide.entering.map(\.id)
    if let kept = current.sides[side] {
      kept.follow(slide.enteringMotion)
      kept.isHidden = false
      shown?.entering = kept
      Self.log.debug("slide pictures revealed again - \(slide.entering.count) entering windows")
      return
    }
    // Apart: `bringIn` sets `shown` too, and both in one statement is an overlapping access.
    let entering = bringIn(slide)
    shown?.sides[side] = entering
    Self.log.debug(
      "slide pictures revealed - \(slide.entering.count) entering windows, after "
        + "\(ContinuousClock.now - current.started)")
  }

  package func show(progress: Double) -> Bool {
    guard let shown else {
      Self.log.debug("slide pictures showing skipped - the panel isn't up")
      return false
    }
    shown.leaving.show(at: progress)
    shown.entering?.show(at: progress)
    rearmSafety(after: Self.swipeHoldMargin)
    return true
  }

  package func settle(to progress: Double, over duration: Duration) async {
    guard let shown else {
      Self.log.debug("slide pictures settling skipped - the panel isn't up")
      return
    }
    rearmSafety(after: duration.seconds + Self.safetyMargin)
    await run {
      shown.leaving.settle(to: progress, over: duration.seconds)
      shown.entering?.settle(to: progress, over: duration.seconds)
    }
  }

  /// Starts the animations `start` adds in one transaction, and returns once they have run, the
  /// panel is lifted or another run takes over.
  private func run(_ start: () -> Void) async {
    let generation = generation
    runs += 1
    let run = runs
    finishing?.resume()
    await withCheckedContinuation { continuation in
      finishing = continuation
      CATransaction.begin()
      CATransaction.setCompletionBlock { [weak self] in
        MainActor.assumeIsolated { self?.finish(generation, run: run) }
      }
      start()
      CATransaction.commit()
    }
  }

  /// A group for `slide`'s entering windows, where its motion starts, their pictures joining it
  /// as each is taken.
  private func bringIn(_ slide: PictureSlide) -> PictureGroup? {
    guard let shown, let root = shown.panel.contentView?.layer else { return nil }
    let entering = PictureGroup(on: root, motion: slide.enteringMotion)
    self.shown?.entering = entering
    bring(slide.entering, into: entering, on: slide.display, since: shown.started)
    return entering
  }

  /// Moves the one timer rather than making another: a swipe calls this at each finger move.
  private func rearmSafety(after seconds: Double) {
    shown?.safety.fireDate = Date(timeIntervalSinceNow: seconds)
  }

  package func lift() {
    generation += 1
    for task in arriving { task.cancel() }
    arriving = []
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

  /// Lays the desktop, the pictures that stay and the leaving pictures on `panel`; the leaving
  /// group.
  private func lay(_ slide: PictureSlide, _ taken: SlidePictureTaker.Taken, on panel: SlidePanel)
    -> PictureGroup?
  {
    guard let root = panel.contentView?.layer else { return nil }
    let visible = slide.display.visibleFrame
    if let desktop = taken.desktop?.picture {
      root.addSublayer(Self.still(desktop, at: Self.local(slide.display.frame, in: visible)))
    }
    for (placement, picture) in taken.staying.reversed() {
      root.addSublayer(
        Self.still(
          picture.image, at: Self.local(picture.frame(showing: placement.frame), in: visible)))
    }
    let leaving = PictureGroup(on: root, motion: slide.leavingMotion)
    for (placement, picture) in taken.leaving {
      leaving.add(
        picture.image, at: Self.local(picture.frame(showing: placement.frame), in: visible),
        rank: slide.leaving.firstIndex { $0.id == placement.id } ?? 0)
    }
    return leaving
  }

  /// Lifts the panel after `seconds`, unless it was lifted before.
  private func safetyTimer(after seconds: Double) -> Timer {
    let generation = generation
    let timer = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self, self.generation == generation else { return }
        Self.log.warning("slide pictures lifted - by the safety timer")
        self.lift()
      }
    }
    // Also while a menu is open, erwind's own included, when the run loop tracks events.
    RunLoop.main.add(timer, forMode: .common)
    return timer
  }

  /// Takes the entering windows' pictures side by side and adds them to `group`, each at its
  /// place in the stacking order.
  private func bring(
    _ entering: [Placement], into group: PictureGroup, on display: DisplayInfo,
    since started: ContinuousClock.Instant
  ) {
    let generation = generation
    let visible = display.visibleFrame
    arriving.append(
      Task {
        // The cover's list, kept: a swipe's other side may have windows it doesn't hold.
        guard let (list, _) = await pictures.list(holding: entering.map(\.id), displays: [])
        else {
          Self.log.debug("slide pictures arriving failed - no list of the windows")
          return
        }
        var taken = 0
        for (index, picture) in await pictures.pictures(of: entering, in: list).windows {
          let placement = entering[index]
          guard generation == self.generation, !Task.isCancelled else { return }
          group.add(
            picture.image, at: Self.local(picture.frame(showing: placement.frame), in: visible),
            rank: index)
          taken += 1
        }
        Self.log.debug(
          "slide pictures arrived - \(taken) of \(entering.count) entering windows, after "
            + "\(ContinuousClock.now - started)")
      })
  }

  private func finish(_ generation: Int, run: Int) {
    guard generation == self.generation, run == runs else { return }
    finishing?.resume()
    finishing = nil
  }

  private static func still(_ picture: CGImage, at frame: CGRect) -> CALayer {
    let layer = CALayer()
    layer.contents = picture
    layer.contentsGravity = .resize
    layer.frame = frame
    return layer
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
