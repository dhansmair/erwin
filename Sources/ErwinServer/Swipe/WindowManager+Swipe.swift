import CoreGraphics
import ErwinCore

/// A trackpad swipe in progress: its pacing, and how it ends early. `SwipeController` decides how
/// it begins and ends, `SwipeSession` each step.
extension WindowManager {
  /// A swipe acts on the display under the pointer (`location`), which becomes the focused
  /// display.
  func apply(_ update: SwipeUpdate, at location: CGPoint) {
    switch update {
    case .verticalBegan, .verticalMoved, .verticalEnded: applyVertical(update, at: location)
    case .began: beginSwipe(at: location)
    case .moved(let offset) where overviewRowSwipe != nil: moveOverviewRowSwipe(to: offset)
    case .moved(let travel) where overviewViewSwipe != nil: moveOverviewViewSwipe(to: travel)
    case .moved(let travel) where pictureSwipe != nil: movePictureSwipe(to: travel)
    case .moved(let travel): moveSwipe(to: travel)
    case .ended(let velocity) where overviewRowSwipe != nil:
      endOverviewRowSwipe(velocity: velocity)
    case .ended(let velocity) where overviewViewSwipe != nil:
      endOverviewViewSwipe(velocity: velocity)
    case .ended(let velocity) where pictureSwipe != nil: endPictureSwipe(velocity: velocity)
    case .ended(let velocity): endSwipe(velocity: velocity)
    }
  }

  var swipingWindows: Set<WindowID> {
    swipe?.session.windows ?? pictureSwipe?.swipe.windows ?? []
  }

  private func beginSwipe(at location: CGPoint) {
    let controller = SwipeController(context: context)
    let route = controller.route(
      vertical: false, at: location, isShowingOverview: isShowingOverview,
      overviewCardScrolls: overviewCardScrolls(at: location), model: model)
    switch route {
    case .overviewWorkspaces:
      beginOverviewRowSwipe(at: location)
      return
    case .overviewView:
      beginOverviewViewSwipe(at: location)
      return
    case .workspaces, .view, .overview, .nothing, nil: break
    }
    guard !isShowingOverview, overviewSwipe == nil else {
      log.info("swipe skipped - the overview is shown")
      return
    }
    guard let route else {
      log.debug("swipe skipped - off, a drag runs, or nothing for it to move")
      return
    }
    endSlideOrSwipe()
    let (start, effects) = controller.begin(route, at: location, model: &model)
    run(effects)
    begin(start)
  }

  /// Runs the swipe that `SwipeController.begin` started.
  func begin(_ start: SwipeStart?) {
    switch start {
    case .windows(let session): swipe = Swipe(session: session)
    case .pictures(let pictures): beginPictureSwipe(pictures)
    case .steps(let steps): workspaceStepSwipe = steps
    case nil: break
    }
  }

  /// Starts the windows' swipe from where the fingers are: a swipe shown with pictures whose
  /// pictures couldn't be taken.
  func beginWindowsSwipe(_ target: SwipeTarget, travel: Double) {
    var session = SwipeSession(target: target)
    session.move(travel: travel, distance: config.gestures.swipeDistance)
    swipe = Swipe(session: session, isPlaced: false)
    placeSwipe()
  }

  /// Moving every window is a round trip to its app each, and swipes report faster than slow
  /// apps move, so the windows are placed at most once a frame: offsets arriving in between
  /// replace each other.
  private func moveSwipe(to travel: Double) {
    guard swipe != nil else { return }
    swipe?.session.move(travel: travel, distance: config.gestures.swipeDistance)
    swipe?.isPlaced = false
    if swipe?.throttle.isHolding == false { placeSwipe() }
  }

  /// Places the windows for the newest offset, holding further steps back until a frame after
  /// this one began.
  func placeSwipe() {
    guard let current = swipe, !current.isPlaced else {
      swipe?.throttle.release()
      return
    }
    swipe?.isPlaced = true
    guard let step = swipe?.session.step() else { return }
    mover.frameStarted()
    swipe?.throttle.hold(for: animator.frameInterval, on: clock) { [weak self] in
      self?.placeSwipe()
    }
    run([.place(step.placements), .nudge(step.nudges)])
  }

  func endSwipe(velocity: Double) {
    guard let session = swipe?.session else { return }
    forgetSwipe()
    run(SwipeController(context: context).end(session, velocity: velocity, model: &model))
  }

  /// Ends a swipe early, every window back where it was when the swipe began.
  func abandonSwipe() {
    workspaceStepSwipe = nil
    abandonPictureSwipe()
    guard let session = swipe?.session else { return }
    forgetSwipe()
    place(session.abandon())
  }

  /// Forgets the swipe, and any step of it still waiting, leaving the windows where they are.
  func forgetSwipe() {
    forgetPictureSwipe()
    swipe?.throttle.release()
    swipe = nil
  }
}
