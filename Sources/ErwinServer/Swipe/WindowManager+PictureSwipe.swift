import ErwinCore

/// A swipe along the row shown with pictures: the panel covers the display, the pictures follow
/// the fingers and the windows move only under it; on release the pictures settle as a picture
/// slide and the panel lifts. `SwipeController` decides how it begins and ends, `PictureSwipe`
/// each step.
extension WindowManager {
  func beginPictureSwipe(_ pictures: PictureSwipe) {
    guard let slidePresenter else {
      log.error("picture swipe skipped - no slide presenter")
      fallBack(to: pictures.fallback, travel: 0)
      return
    }
    var pictures = pictures
    pictures.stack(
      stacking?.appWindowsFrontToBack ?? [], tracked: Set(registry.windows.map(\.id)))
    let swiping = PictureSwipeRun(swipe: pictures)
    let duration = animator.duration
    swiping.attach(
      Task { [weak self] in
        let isCovered = await slidePresenter.cover(pictures.cover, lasting: duration)
        guard let self, pictureSwipe === swiping else { return }
        guard isCovered else {
          fallBack(from: swiping)
          return
        }
        swiping.noteCovered()
        swiping.swipe.startDrawing()
        log.debug(
          "picture swipe covered - the fingers \(Int(abs(swiping.swipe.offset) * 100))% of the way")
        showPictureSwipe(swiping)
      })
    pictureSwipe = swiping
  }

  func movePictureSwipe(to travel: Double) {
    guard let swiping = pictureSwipe else { return }
    swiping.travel = travel
    swiping.swipe.move(travel: travel, distance: config.gestures.swipeDistance)
    if swiping.isCovered { showPictureSwipe(swiping) }
  }

  /// The fingers lifted: the windows go where the swipe ends, under the panel, the pictures
  /// settle and the panel lifts. Lifted before the panel was up, the windows' swipe ends instead.
  func endPictureSwipe(velocity: Double) {
    guard let swiping = pictureSwipe, let slidePresenter else { return }
    guard swiping.isCovered else {
      fallBack(from: swiping)
      if workspaceStepSwipe != nil {
        endWorkspaceStepSwipe(velocity: velocity)
      } else {
        endSwipe(velocity: velocity)
      }
      return
    }
    pictureSwipe = nil
    swiping.stop()
    let (ending, effects) = SwipeController(context: context).end(
      swiping.swipe, velocity: velocity, model: &model)
    place(ending.placements)
    if let revealed = ending.revealed { slidePresenter.reveal(revealed) }
    slideCount += 1
    let settling = PictureSlideRun(id: slideCount, finals: ending.placements)
    settling.notePlaced()
    let duration = animator.duration * ending.share
    settling.attach(
      Task { [weak self] in
        await slidePresenter.settle(to: ending.progress, over: duration)
        guard let self, pictureSlide === settling else { return }
        pictureSlide = nil
        slidePresenter.lift()
      })
    pictureSlide = settling
    run(effects)
  }

  /// Ends the swipe early, every window back where it was when it began, and lifts the panel.
  func abandonPictureSwipe() {
    guard let swiping = pictureSwipe else { return }
    forgetPictureSwipe()
    place(swiping.swipe.abandon())
  }

  /// Forgets the swipe and lifts the panel, leaving the windows where they are.
  func forgetPictureSwipe() {
    guard let swiping = pictureSwipe else { return }
    pictureSwipe = nil
    swiping.stop()
    slidePresenter?.lift()
  }

  private func showPictureSwipe(_ swiping: PictureSwipeRun) {
    let step = swiping.swipe.step()
    place(step.placements)
    if let revealed = step.revealed { slidePresenter?.reveal(revealed) }
    slidePresenter?.show(progress: step.progress)
  }

  /// The pictures couldn't be taken, or the fingers lifted before they were: the windows swipe
  /// from where the fingers are, or a swipe up or down steps.
  private func fallBack(from swiping: PictureSwipeRun) {
    log.info("picture swipe fell back - the pictures weren't up")
    forgetPictureSwipe()
    fallBack(to: swiping.swipe.fallback, travel: swiping.travel)
  }

  private func fallBack(to fallback: PictureSwipe.Fallback, travel: Double) {
    switch fallback {
    case .windows(let target):
      beginWindowsSwipe(target, travel: travel)
    case .steps:
      var steps = WorkspaceStepSwipe()
      steps.move(travel: travel)
      workspaceStepSwipe = steps
    }
  }
}
