import ErwinCore

/// What is moving the windows besides tiling (a slide, a trackpad swipe or a mouse drag), or the
/// overview covering them or being swiped open or closed over them. At most one runs at a time,
/// and the enum makes any other state impossible to write: a command or a slide ends a drag, a
/// swipe ends a slide, a swipe never starts during a drag or the overview, and a command closes
/// the overview, or ends its swipe closing it.
enum Interaction {
  case idle
  case sliding(RunningTransition)
  /// A workspace slide shown with pictures over the display.
  case slidingPictures(PictureSlideRun)
  case swiping(Swipe)
  /// A swipe between workspaces shown with pictures, until the fingers lift.
  case swipingPictures(PictureSwipeRun)
  /// A swipe between workspaces lying one above the other, without pictures: nothing moves until
  /// the fingers lift.
  case steppingWorkspaces(WorkspaceStepSwipe)
  case dragging(Drag)
  /// With the card the pointer selected, and the swipe moving the border or scrolling a card's
  /// view while one runs.
  case showingOverview(OverviewSelection, OverviewShownSwipe?)
  case swipingOverview(OverviewSwipe)

  /// The kind, for `erwin debug at`.
  var name: String {
    switch self {
    case .idle: "idle"
    case .sliding: "sliding"
    case .slidingPictures: "sliding pictures"
    case .swiping: "swiping"
    case .swipingPictures: "swiping pictures"
    case .steppingWorkspaces: "workspace swipe"
    case .dragging: "dragging"
    case .showingOverview: "overview"
    case .swipingOverview: "overview swipe"
    }
  }

  var isIdle: Bool {
    if case .idle = self { true } else { false }
  }

  /// Shown, or being swiped open or closed.
  var isOverview: Bool {
    switch self {
    case .showingOverview, .swipingOverview: true
    case .idle, .sliding, .slidingPictures, .swiping, .swipingPictures, .steppingWorkspaces,
      .dragging:
      false
    }
  }

  /// Whether a mouse drag may start or go on: not while a slide or a swipe moves the windows, or
  /// the overview covers them.
  var allowsDrag: Bool {
    switch self {
    case .idle, .dragging: true
    case .sliding, .slidingPictures, .swiping, .swipingPictures, .steppingWorkspaces,
      .showingOverview, .swipingOverview:
      false
    }
  }
}

/// Each kind of interaction seen on its own, so code that deals with one reads and changes it
/// directly (`drag?.pendingFrame = …`). Setting one replaces whatever ran before; setting `nil` ends it
/// only if it is the one running. Callers end the running interaction first (`endInteraction`),
/// so replacing one is a bug, and logged.
extension WindowManager {
  /// What waits for the windows to come to rest: writing the state down, and a retile for widths
  /// windows took during the interaction.
  func interactionEnded() {
    scheduleStateSaving()
    if widthRetile.isDue { scheduleWidthRetile() }
  }

  var slide: RunningTransition? {
    get {
      if case .sliding(let running) = interaction { running } else { nil }
    }
    set { setInteraction(newValue.map(Interaction.sliding), wasRunning: slide != nil) }
  }

  var pictureSlide: PictureSlideRun? {
    get {
      if case .slidingPictures(let run) = interaction { run } else { nil }
    }
    set {
      setInteraction(newValue.map(Interaction.slidingPictures), wasRunning: pictureSlide != nil)
    }
  }

  var swipe: Swipe? {
    get {
      if case .swiping(let session) = interaction { session } else { nil }
    }
    set { setInteraction(newValue.map(Interaction.swiping), wasRunning: swipe != nil) }
  }

  var pictureSwipe: PictureSwipeRun? {
    get {
      if case .swipingPictures(let run) = interaction { run } else { nil }
    }
    set {
      setInteraction(newValue.map(Interaction.swipingPictures), wasRunning: pictureSwipe != nil)
    }
  }

  var workspaceStepSwipe: WorkspaceStepSwipe? {
    get {
      if case .steppingWorkspaces(let swipe) = interaction { swipe } else { nil }
    }
    set {
      setInteraction(
        newValue.map(Interaction.steppingWorkspaces), wasRunning: workspaceStepSwipe != nil)
    }
  }

  var drag: Drag? {
    get {
      if case .dragging(let drag) = interaction { drag } else { nil }
    }
    set { setInteraction(newValue.map(Interaction.dragging), wasRunning: drag != nil) }
  }

  var overviewSwipe: OverviewSwipe? {
    get {
      if case .swipingOverview(let swipe) = interaction { swipe } else { nil }
    }
    set {
      setInteraction(newValue.map(Interaction.swipingOverview), wasRunning: overviewSwipe != nil)
    }
  }

  var isShowingOverview: Bool {
    if case .showingOverview = interaction { true } else { false }
  }

  /// While the overview is shown: setting one shows it, nil ends it.
  var overviewSelection: OverviewSelection? {
    get {
      if case .showingOverview(let selection, _) = interaction { selection } else { nil }
    }
    set {
      setInteraction(
        newValue.map { .showingOverview($0, overviewShownSwipe) }, wasRunning: isShowingOverview)
    }
  }

  private var overviewShownSwipe: OverviewShownSwipe? {
    if case .showingOverview(_, let swipe) = interaction { swipe } else { nil }
  }

  /// Shown, or being swiped open or closed: what is done in it and `overview hide` count.
  var isOverviewOnScreen: Bool {
    interaction.isOverview
  }

  /// A swipe along the workspaces in the overview, while it is shown.
  var overviewRowSwipe: OverviewRowSwipe? {
    get {
      if case .row(let swipe) = overviewShownSwipe { swipe } else { nil }
    }
    set {
      setOverviewShownSwipe(newValue.map(OverviewShownSwipe.row), ending: overviewRowSwipe != nil)
    }
  }

  /// A swipe scrolling a card's view in the overview, while it is shown.
  var overviewViewSwipe: OverviewViewSwipe? {
    get {
      if case .view(let swipe) = overviewShownSwipe { swipe } else { nil }
    }
    set {
      setOverviewShownSwipe(
        newValue.map(OverviewShownSwipe.view), ending: overviewViewSwipe != nil)
    }
  }

  /// Starts or replaces `swipe`, or with nil ends the running one only if it is of that kind
  /// (`ending`), so ending one kind leaves the other running.
  private func setOverviewShownSwipe(_ swipe: OverviewShownSwipe?, ending: Bool) {
    guard let overviewSelection else {
      log.error("overview swipe skipped - the overview isn't shown")
      return
    }
    guard swipe != nil || ending else { return }
    interaction = .showingOverview(overviewSelection, swipe)
  }

  /// The overview goes from shown to swiped closed, or from swiped to shown, without passing
  /// through idle, which would stop watching the pointer's moves only to start again.
  func handOverOverview(to next: Interaction) {
    guard interaction.isOverview, next.isOverview else {
      log.error("overview handover skipped - not between two states of the overview")
      return
    }
    interaction = next
  }

  /// Sets one kind of interaction, or ends it (`nil`). `wasRunning` is whether that kind was
  /// running before; if it wasn't, it may only start from idle.
  private func setInteraction(_ new: Interaction?, wasRunning: Bool) {
    guard let new else {
      if wasRunning {
        logMotionCost()
        interaction = .idle
      }
      return
    }
    if !wasRunning {
      if !interaction.isIdle {
        log.error("interaction started - while another was still running")
        logMotionCost()
      }
      mover.startMeasuring()
    }
    interaction = new
  }

  /// One line per slide, swipe or drag that moved windows: how smooth it could be, and what
  /// held it up.
  private func logMotionCost() {
    guard let cost = mover.stopMeasuring(), cost.writes > 0 else { return }
    let kind =
      switch interaction {
      case .idle: "interaction"
      case .sliding: "slide"
      case .slidingPictures: "picture slide"
      case .swiping: "swipe"
      case .swipingPictures: "picture swipe"
      case .steppingWorkspaces: "workspace swipe"
      case .dragging: "drag"
      case .showingOverview: "overview"
      case .swipingOverview: "overview swipe"
      }
    log.info("\(kind) finished - \(cost.summary(naming: named))")
  }
}

/// How an interaction ends, in one place, so no caller has to know which kinds there are.
extension WindowManager {
  /// Ends a slide or a swipe, letting a drag go on: a slide jumps to its end, a swipe's windows
  /// go back where they started.
  func endSlideOrSwipe() {
    abandonSwipe()
    finishSlide()
  }

  /// Ends whatever moves the windows besides tiling (a slide, a swipe or a drag), or closes the
  /// overview, giving the keys it took back to the current workspace; `keepingOverview`, it stays
  /// open; `keepingSlide`, a slide goes on.
  func endInteraction(keepingOverview: Bool = false, keepingSlide: Bool = false) {
    if keepingSlide { abandonSwipe() } else { endSlideOrSwipe() }
    endDrag()
    abandonOverviewSwipe()
    abandonOverviewRowSwipe()
    abandonOverviewViewSwipe()
    if isShowingOverview, !keepingOverview {
      run(OverviewController(context: context).hide().effects)
    }
  }
}
