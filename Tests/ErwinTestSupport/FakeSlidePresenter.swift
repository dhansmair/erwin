import ErwinCore

@testable import ErwinServer

/// A `SlidePresenter` that records each step, in order. Its cover is done at once unless a test
/// holds it (`holdsCover`), to switch again while the pictures are being taken.
@MainActor
package final class FakeSlidePresenter: SlidePresenter {
  package enum Step: Equatable {
    case cover(PictureSlide)
    case slide
    case reveal(PictureSlide)
    case show(progress: Double)
    case settle(progress: Double)
    case lift
  }

  package var canTakePictures = true
  /// Whether the pictures can be taken: false, `cover` shows nothing.
  package var canCover = true
  /// Leaves each `cover` waiting until `releaseCover()` or `lift()`.
  package var holdsCover = false
  /// Leaves each `slide` running until `lift()`.
  package var holdsSlide = false
  package private(set) var steps: [Step] = []
  package private(set) var permissionPrompts = 0
  /// Whether the panel is up: from a cover that was done until the lift.
  package private(set) var isCovering = false
  /// Runs at each `lift`, before the panel is gone, so a test can see what it covered.
  package var onLift: (() -> Void)?
  private var heldCover: CheckedContinuation<Bool, Never>?
  private var heldSlide: CheckedContinuation<Void, Never>?

  package init() {}

  package var covered: [PictureSlide] {
    steps.compactMap { if case .cover(let slide) = $0 { slide } else { nil } }
  }

  package func askForScreenRecording() -> Bool {
    permissionPrompts += 1
    return permissionPrompts == 1
  }

  package func cover(_ slide: PictureSlide, lasting duration: Duration) async -> Bool {
    steps.append(.cover(slide))
    let isCovered =
      holdsCover ? await withCheckedContinuation { heldCover = $0 } : canCover
    isCovering = isCovered
    return isCovered
  }

  /// The held cover is done, with its pictures taken unless `canCover` is false.
  package func releaseCover() {
    heldCover?.resume(returning: canCover)
    heldCover = nil
  }

  package func slide() async {
    steps.append(.slide)
    if holdsSlide { await withCheckedContinuation { heldSlide = $0 } }
  }

  package func reveal(_ slide: PictureSlide) {
    steps.append(.reveal(slide))
  }

  package func show(progress: Double) -> Bool {
    steps.append(.show(progress: progress))
    return isCovering
  }

  /// Held like `slide`, by `holdsSlide`.
  package func settle(to progress: Double, over duration: Duration) async {
    steps.append(.settle(progress: progress))
    if holdsSlide { await withCheckedContinuation { heldSlide = $0 } }
  }

  package func lift() {
    onLift?()
    steps.append(.lift)
    isCovering = false
    heldCover?.resume(returning: false)
    heldCover = nil
    heldSlide?.resume()
    heldSlide = nil
  }
}
