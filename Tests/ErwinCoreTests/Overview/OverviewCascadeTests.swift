import CoreGraphics
import Testing

@testable import ErwinCore

/// A laptop display, 1800 × 1169 with a 38-point menu bar, and the second of its four cards.
@Suite("OverviewCascade")
struct OverviewCascadeTests {
  private static let laptop = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
    visibleFrame: CGRect(x: 0, y: 38, width: 1800, height: 1131))
  private let layout = OverviewLayout(display: Self.laptop, count: 4, style: OverviewStyle())
  private var cascade: OverviewCascade { OverviewCascade(layout: layout) }
  private var card: CGRect { layout.cards[1] }
  private var visible: CGRect { Self.laptop.visibleFrame }

  private static func same(_ size: CGSize, _ other: CGSize) -> Bool {
    abs(size.width - other.width) < 0.001 && abs(size.height - other.height) < 0.001
  }

  private func miniature(_ frame: CGRect) -> CGRect {
    layout.miniature(of: frame, in: card)
  }

  @Test func aWindowOnItsOwnIsLoosened() {
    let left = miniature(
      CGRect(x: 0, y: 38, width: visible.width / 2, height: visible.height))
    #expect(cascade.restingFrames(of: [left], in: card) == [layout.loosened(left, in: card)])
  }

  /// A workspace in the full layout: the front window, last, past the card's bottom left corner by
  /// the overshoot; the back one, first, past its top right corner by as much; each window the
  /// same size, shaped as it is, the others evenly between, steeper than the card's diagonal.
  @Test(arguments: [2, 3, 6, 12])
  func windowsOnTopOfEachOtherFanOutAcrossTheCard(count: Int) throws {
    let window = miniature(visible.insetBy(dx: 8, dy: 8))
    let frames = cascade.restingFrames(of: Array(repeating: window, count: count), in: card)
    let front = try #require(frames.last)
    let back = try #require(frames.first)
    let overshoot = OverviewStyle.overshoot
    #expect(abs(front.minX - (card.minX - overshoot.width)) < 0.001)
    #expect(abs(front.maxY - (card.maxY + overshoot.height)) < 0.001)
    #expect(abs(back.maxX - (card.maxX + overshoot.width)) < 0.001)
    #expect(abs(back.minY - (card.minY - overshoot.height)) < 0.001)
    let space = CGSize(
      width: card.width + 2 * overshoot.width, height: card.height + 2 * overshoot.height)
    let least = OverviewCascade.scales.lowerBound - 0.001
    let most = OverviewCascade.scales.upperBound + 0.001
    for frame in frames {
      #expect(Self.same(frame.size, front.size))
      #expect(abs(frame.width / frame.height - window.width / window.height) < 0.001)
      let scale = Double(max(frame.width / space.width, frame.height / space.height))
      #expect(scale >= least && scale <= most)
    }
    let steps = zip(frames, frames.dropFirst()).map { behind, ahead in
      CGSize(width: behind.minX - ahead.minX, height: ahead.minY - behind.minY)
    }
    for step in steps {
      #expect(Self.same(step, steps[0]))
      #expect(step.width > 0 && step.height > 0, "each one behind is up and to the right")
      #expect(step.height / step.width > card.height / card.width, "steeper than the card")
    }
  }

  @Test func aPilesSpaceReachesTheCardsEdgesItNearlyReachesAndPastThemOnEverySide() {
    let overshoot = OverviewStyle.overshoot
    let nearlyAll = card.insetBy(dx: card.width * 0.05, dy: card.height * 0.05)
    #expect(
      OverviewCascade.space(of: nearlyAll, in: card).isClose(
        to: card.insetBy(dx: -overshoot.width, dy: -overshoot.height)))
    let middle = card.insetBy(dx: card.width * 0.3, dy: card.height * 0.3)
    #expect(
      OverviewCascade.space(of: middle, in: card).isClose(
        to: middle.insetBy(dx: -overshoot.width, dy: -overshoot.height)))
  }

  /// Floating windows hanging off the display's right edge: their fan stays within the card and
  /// its overshoot.
  @Test func aPileHangingOffTheCardFansOutWithinIt() {
    let hanging = miniature(CGRect(x: 1500, y: 300, width: 600, height: 400))
    let frames = cascade.restingFrames(of: [hanging, hanging], in: card)
    for frame in frames {
      #expect(frame.maxX <= card.maxX + OverviewStyle.overshoot.width + 0.001)
    }
  }

  @Test func windowsAlmostOnTopOfEachOtherFanOutToo() {
    let space = miniature(visible)
    let shifted = space.offsetBy(dx: card.width * 0.02, dy: -card.height * 0.02)
    let frames = cascade.restingFrames(of: [space, shifted], in: card)
    #expect(frames[0].size == frames[1].size)
    #expect(frames[0].width < space.width)
    #expect(frames[0].minX > frames[1].minX)
  }

  /// Three floating windows, each 2% of the card from the one before, so the first and the last
  /// are 4% apart: one pile, whatever their order from the back to the front.
  @Test(arguments: [[0, 1, 2], [1, 0, 2], [2, 0, 1], [0, 2, 1]])
  func aChainOfSmallOffsetsIsOnePileInAnyOrder(order: [Int]) {
    let first = miniature(CGRect(x: 400, y: 300, width: 600, height: 400))
    let chain = (0..<3).map { first.offsetBy(dx: card.width * 0.02 * CGFloat($0), dy: 0) }
    let frames = cascade.restingFrames(of: order.map { chain[$0] }, in: card)
    for frame in frames {
      #expect(Self.same(frame.size, frames[0].size), "all fanned, none loosened on its own")
    }
  }

  @Test func windowsSideBySideAreLoosenedEachOnItsOwn() {
    let half = visible.width / 2
    let main = miniature(CGRect(x: 0, y: 38, width: half, height: visible.height))
    let stack = (0..<2).map { index in
      miniature(
        CGRect(
          x: half, y: 38 + CGFloat(index) * visible.height / 2, width: half,
          height: visible.height / 2))
    }
    let windows = [main] + stack
    #expect(
      cascade.restingFrames(of: windows, in: card)
        == windows.map { layout.loosened($0, in: card) })
  }

  /// Two floating windows on top of each other over a tiled one: only the two fan out, across
  /// their own space.
  @Test func onlyThePileFansOut() {
    let tiled = miniature(visible)
    let floating = miniature(CGRect(x: 400, y: 300, width: 600, height: 400))
    let frames = cascade.restingFrames(of: [tiled, floating, floating], in: card)
    #expect(frames[0] == layout.loosened(tiled, in: card))
    let space = OverviewCascade.space(of: floating, in: card)
    #expect(abs(frames[2].minX - space.minX) < 0.001)
    #expect(abs(frames[1].maxX - space.maxX) < 0.001)
    #expect(frames[1].width < floating.width)
  }

  /// Two windows of about the same size on top of each other: each keeps its own shape.
  @Test func windowsOfAboutTheSameSizeKeepTheirShapes() {
    let smaller = miniature(CGRect(x: 400, y: 300, width: 600, height: 400))
    let larger = miniature(CGRect(x: 400, y: 300, width: 650, height: 450))
    let frames = cascade.restingFrames(of: [smaller, larger], in: card)
    #expect(abs(frames[0].width / frames[0].height - 1.5) < 0.001)
    #expect(abs(frames[1].width / frames[1].height - 650.0 / 450) < 0.001)
  }

  /// A card on a wrapped row is small: each window behind still shows a title bar's height.
  @Test func inASmallCardEachWindowBehindShowsItsStrip() {
    let space = CGRect(x: 0, y: 0, width: 96, height: 60)
    let frames = OverviewCascade.cascade(Array(repeating: space, count: 3), across: space)
    for (behind, ahead) in zip(frames, frames.dropFirst()) {
      #expect(ahead.minY - behind.minY >= OverviewCascade.leastStrip - 0.001)
    }
  }
}
