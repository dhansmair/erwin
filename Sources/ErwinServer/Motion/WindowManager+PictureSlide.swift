import ErwinCore

/// Running a workspace slide shown with pictures: the panel covers the display, the windows are
/// placed under it, the pictures slide, the panel lifts. `WorkspaceController.show` decides.
extension WindowManager {
  /// Returns 0: the windows are placed later, under the panel, and a failure there is logged.
  func slidePictures(_ pictures: PictureSlide, fallback: Transition) -> Int {
    endSlideOrSwipe()
    guard let slidePresenter else {
      log.error("picture slide skipped - no slide presenter")
      return animate(fallback)
    }
    var pictures = pictures
    if let stacking { pictures.stack(stacking.appWindowsFrontToBack) }
    pictures.tracked = Set(registry.windows.map(\.id))
    slideCount += 1
    let run = PictureSlideRun(id: slideCount, finals: pictures.finals)
    let duration = animator.duration
    run.attach(
      Task { [weak self] in
        guard await slidePresenter.cover(pictures, lasting: duration) else {
          self?.fallBack(from: run, to: fallback)
          return
        }
        guard let self, pictureSlide === run else { return }
        placeFinals(of: run)
        await slidePresenter.slide()
        guard pictureSlide === run else { return }
        pictureSlide = nil
        slidePresenter.lift()
      })
    pictureSlide = run
    return 0
  }

  /// Ends the picture slide under way: its windows go where it was taking them, if they aren't
  /// there yet, and the panel lifts.
  func finishPictureSlide() {
    guard let run = pictureSlide else { return }
    pictureSlide = nil
    run.stop()
    if !run.isPlaced { place(run.finals) }
    slidePresenter?.lift()
  }

  /// Ends the picture slide under way, leaving the windows where they are.
  func cancelPictureSlide() {
    guard let run = pictureSlide else { return }
    pictureSlide = nil
    run.stop()
    slidePresenter?.lift()
  }

  func askToSlidePictures() {
    guard slidePresenter?.askForScreenRecording() == true else { return }
    log.info("screen recording asked - to slide workspaces with pictures")
    notify(.slidePicturesNeedRestart)
  }

  private func placeFinals(of run: PictureSlideRun) {
    place(run.finals)
    run.notePlaced()
  }

  /// The pictures couldn't be taken: the windows slide themselves.
  private func fallBack(from run: PictureSlideRun, to fallback: Transition) {
    guard pictureSlide === run else { return }
    log.info("picture slide fell back - the pictures couldn't be taken")
    pictureSlide = nil
    animate(fallback)
  }
}
