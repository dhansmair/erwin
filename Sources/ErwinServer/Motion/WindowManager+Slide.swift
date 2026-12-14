import CoreGraphics
import ErwinCore

/// Sliding windows: into view, out of view, between workspaces and along a scrolling layout's
/// view.
extension WindowManager {
  /// Windows that are sliding right now (or about to be placed at the end of a slide), or that
  /// a trackpad swipe may move.
  var animatingWindows: Set<WindowID> {
    Set(slideFinals.map(\.id)).union(swipingWindows)
      .union(drag?.preview?.finals.map(\.id) ?? [])
  }

  /// Where the slide under way, of the windows or of pictures, leaves its windows.
  var slideFinals: [Placement] {
    (slide?.finals ?? []) + (pictureSlide?.finals ?? [])
  }

  /// Returns how many windows could not be placed synchronously; failures during the slide are
  /// logged.
  @discardableResult
  func animate(_ animation: Transition) -> Int {
    if animation.takesOver {
      takeOverSlide(for: animation)
    } else {
      endSlideOrSwipe()
    }
    let animator = animation.duration.map(animator.over) ?? animator
    guard animator.stepCount > 0, !animation.tracks.isEmpty else { return place(animation.finals) }
    let failures = placeStep(animation.start)
    slideCount += 1
    let id = slideCount
    let running = RunningTransition(
      id: id, finals: animation.finals, frames: animation.startFrames,
      canBeTakenOver: animation.canBeTakenOver)
    let task = Task { [weak self, weak running] in
      let frameStarted: () -> Void = { self?.mover.frameStarted() }
      let move: (WindowID, CGPoint, CGSize?) -> Void = { windowID, origin, size in
        self?.nudge(windowID, to: origin, size: size)
        running?.step(windowID, to: origin, size: size)
      }
      let isComplete =
        animation.startProgress == 0 && animation.endProgress == 1
        ? await animator.run(animation.tracks, frameStarted: frameStarted, move: move)
        : await animator.run(
          animation.tracks, from: animation.startProgress, to: animation.endProgress,
          minimumDuration: animation.minimumDuration, frameStarted: frameStarted, move: move)
      if isComplete { self?.completeSlide(id) }
    }
    running.attach(task)
    slide = running
    return failures
  }

  /// Ends a slide early: the windows jump to where the slide would have left them, and the
  /// pictures of one shown with them go.
  func finishSlide() {
    finishPictureSlide()
    guard let running = slide else { return }
    slide = nil
    running.stop()
    place(running.finals)
  }

  /// Stops the slide under way for `animation`, which takes over its windows from where they are.
  /// It moves them all; any it doesn't go where the slide was taking them.
  private func takeOverSlide(for animation: Transition) {
    abandonSwipe()
    guard let running = slide else { return }
    slide = nil
    running.stop()
    let moving = Set(animation.finals.map(\.id))
    place(running.finals.filter { !moving.contains($0.id) })
  }

  /// Stops a slide and leaves the windows wherever they are.
  func cancelSlide() {
    cancelPictureSlide()
    slide?.stop()
    slide = nil
  }

  private func completeSlide(_ id: Int) {
    guard let running = slide, running.id == id else { return }
    slide = nil
    place(running.finals)
  }

  func nudge(_ windowID: WindowID, to origin: CGPoint, size: CGSize? = nil) {
    mover.nudge(windowID, to: origin, size: size, known: registry)
  }

  /// Returns 0: a failed carry is logged, and the drop places the window anyway.
  func carry(_ nudge: Nudge) -> Int {
    mover.carry(nudge.id, to: nudge.origin, known: registry)
    return 0
  }

  func carry(_ placement: Placement) -> Int {
    mover.carry(placement.id, toFrame: placement.frame, known: registry)
    return 0
  }

  /// Returns 0: a missed step is invisible, and the final placement reports real failures.
  func nudge(_ nudges: [Nudge]) -> Int {
    for nudge in nudges { self.nudge(nudge.id, to: nudge.origin) }
    return 0
  }
}
