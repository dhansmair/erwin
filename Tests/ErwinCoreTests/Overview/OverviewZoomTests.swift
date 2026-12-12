import CoreGraphics
import Testing

@testable import ErwinCore

/// A 1000 × 600 display below another, so its frame doesn't start at the origin, with three
/// workspaces: 1, current, holding window 1; 2 holding window 2; 3 empty.
@Suite("OverviewZoom")
struct OverviewZoomTests {
  private let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 600, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 625, width: 1000, height: 575))

  private var row: OverviewScene.Row {
    let layout = OverviewLayout(display: display, count: 3, style: OverviewStyle())
    let frames = [
      CGRect(x: 0, y: 625, width: 500, height: 575),
      CGRect(x: 100, y: 700, width: 600, height: 400),
    ]
    let cards = layout.cards.enumerated().map { index, card in
      let windows = frames.indices.filter { $0 == index }.map { windowIndex in
        let miniature = layout.miniature(of: frames[windowIndex], in: card)
        return OverviewScene.Window(
          id: WindowID(UInt32(windowIndex + 1)), processID: nil, frame: frames[windowIndex],
          miniature: miniature,
          resting: layout.loosened(miniature, in: card))
      }
      return OverviewScene.Card(
        number: index + 1, isCurrent: index == 0, frame: card, windows: windows)
    }
    return OverviewScene.Row(display: display, cards: cards)
  }

  private func card(_ number: Int) throws -> OverviewScene.Card {
    try #require(row.cards.first { $0.number == number })
  }

  @Test(arguments: [1, 2, 3])
  func atZeroTheTargetCoversTheDisplay(_ number: Int) throws {
    let zoom = OverviewZoom(row: row, target: number)
    let drawn = zoom.camera(at: 0).apply(try card(number).frame)
    #expect(drawn.isClose(to: display.frame))
  }

  @Test func atZeroTheTargetMovedUpByTheScrollCoversTheDisplay() throws {
    let zoom = OverviewZoom(row: row, target: 2, scroll: 120)
    let drawn = zoom.camera(at: 0).apply(try card(2).frame.offsetBy(dx: 0, dy: -120))
    #expect(drawn.isClose(to: display.frame))
  }

  @Test func atZeroTheOtherCardsWaitOffScreenBesideTheTarget() throws {
    let camera = OverviewZoom(row: row, target: 2).camera(at: 0)
    #expect(camera.apply(try card(1).frame).maxX < display.frame.minX)
    #expect(camera.apply(try card(3).frame).minX > display.frame.maxX)
  }

  @Test(arguments: [1, 2])
  func atOneTheCardsAreWhereTheLayoutPutsThem(_ number: Int) {
    let camera = OverviewZoom(row: row, target: number).camera(at: 1)
    #expect(camera == OverviewZoom.Camera(scale: 1, offset: .zero))
  }

  /// Zooming evenly: each step of progress shrinks by the same factor, and the far card comes in
  /// as the camera zooms out.
  @Test func theZoomShrinksByTheSameFactorEachStep() throws {
    let zoom = OverviewZoom(row: row, target: 1)
    let scales = stride(from: 0.0, through: 1, by: 0.25).map { zoom.camera(at: $0).scale }
    let factors = zip(scales, scales.dropFirst()).map { $1 / $0 }
    for factor in factors {
      #expect(abs(factor - factors[0]) < 1e-9)
    }
    #expect(factors[0] < 1)
    let far = try card(3).frame
    let lefts = stride(from: 0.0, through: 1, by: 0.25).map { zoom.camera(at: $0).apply(far).minX }
    #expect(zip(lefts, lefts.dropFirst()).allSatisfy { $1 < $0 })
  }

  /// Part of the way open, the current card still covers most of the display: a click there is
  /// on it, not on the card that will be there once the overview is open.
  @Test func aClickDuringTheZoomIsOnTheCardDrawnThere() throws {
    let camera = OverviewZoom(row: row, target: 2).camera(at: 0.3)
    let drawn = camera.apply(try card(2).frame)
    let click = CGPoint(x: drawn.minX + 10, y: drawn.midY)
    #expect(try card(2).frame.contains(camera.point(drawnAt: click)))
    #expect(try !card(2).frame.contains(click), "where the open overview has another card")
  }

  /// Timed on screen: a share of the way moves the cards that share of their way, where equal
  /// steps of progress move them most at the start of opening.
  @Test(arguments: [0.1, 0.5, 0.9])
  func aShareOfTheWayIsThatShareOnScreen(share: Double) throws {
    let zoom = OverviewZoom(row: row, target: 1)
    let far = try card(3).frame
    let start = zoom.camera(at: 0).apply(far).minX
    let end = zoom.camera(at: 1).apply(far).minX
    let progress = zoom.progress(from: 0, to: 1, share: share)
    let drawn = zoom.camera(at: progress).apply(far).minX
    #expect(abs((drawn - start) / (end - start) - share) < 1e-9)
    #expect(zoom.camera(at: share).apply(far).minX != drawn, "not progress itself")
  }

  @Test(arguments: [0.0, 0.3, 1.0])
  func openingAndClosingMirrorEachOther(share: Double) {
    let zoom = OverviewZoom(row: row, target: 1)
    let opening = zoom.progress(from: 0, to: 1, share: share)
    let closing = zoom.progress(from: 1, to: 0, share: 1 - share)
    #expect(abs(opening - closing) < 1e-9)
  }

  @Test func aShareGoesFromWhereTheMotionStarts() {
    let zoom = OverviewZoom(row: row, target: 1)
    #expect(abs(zoom.progress(from: 0.4, to: 1, share: 0) - 0.4) < 1e-9)
    #expect(abs(zoom.progress(from: 0.4, to: 1, share: 1) - 1) < 1e-9)
  }

  @Test func aNumberNotInTheRowZoomsTheCurrentCard() {
    #expect(OverviewZoom(row: row, target: 9).target == 1)
    #expect(OverviewZoom(row: row, target: nil).target == 1)
  }

  @Test func aRowWithoutCardsKeepsTheCameraStill() {
    let zoom = OverviewZoom(row: OverviewScene.Row(display: display, cards: []), target: nil)
    #expect(zoom.target == nil)
    #expect(zoom.camera(at: 0) == OverviewZoom.Camera(scale: 1, offset: .zero))
  }

  @Test func aWindowGoesFromWhereItIsOnTheDisplayToALittleApart() throws {
    let zoom = OverviewZoom(row: row, target: 1)
    let window = try #require(try card(1).windows.first)
    #expect(zoom.camera(at: 0).apply(zoom.frame(of: window, at: 0)).isClose(to: window.frame))
    #expect(zoom.frame(of: window, at: 1) == window.resting)
    #expect(zoom.frame(of: window, at: 2) == window.resting, "past the end, it stays apart")
  }

  /// A window of the zoomed workspace that is on the display stays on it the whole way, before
  /// the start and past the end included: the zoom never draws it larger than it is.
  @Test(arguments: [-0.2, 0, 0.01, 0.05, 0.1, 0.3, 0.5, 0.7, 0.9, 0.99, 1, 1.2])
  func theTargetsWindowsStayOnTheDisplay(progress: Double) throws {
    let zoom = OverviewZoom(row: row, target: 1)
    for share in [0, 0.5, 1] {
      let timed = zoom.progress(from: 0, to: progress, share: share)
      for window in try card(1).windows {
        let drawn = zoom.camera(at: timed).apply(zoom.frame(of: window, at: timed))
        #expect(display.frame.insetBy(dx: -1e-9, dy: -1e-9).contains(drawn))
      }
    }
  }
}
