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

  /// The front window, last, at the bottom left of the space the windows share; the back one,
  /// first, at its top right; each the same size, shaped like the space, the others evenly
  /// between.
  @Test(arguments: [2, 3, 6, 12])
  func windowsOnTopOfEachOtherFanOutAcrossTheirSpace(count: Int) throws {
    let space = miniature(visible)
    let frames = cascade.restingFrames(of: Array(repeating: space, count: count), in: card)
    let front = try #require(frames.last)
    let back = try #require(frames.first)
    #expect(abs(front.minX - space.minX) < 0.001)
    #expect(abs(front.maxY - space.maxY) < 0.001)
    #expect(abs(back.maxX - space.maxX) < 0.001)
    #expect(abs(back.minY - space.minY) < 0.001)
    for frame in frames {
      #expect(Self.same(frame.size, front.size))
      #expect(abs(frame.width / frame.height - space.width / space.height) < 0.001)
      #expect(OverviewCascade.scales.contains(Double(frame.width / space.width)))
    }
    let steps = zip(frames, frames.dropFirst()).map { behind, ahead in
      CGSize(width: behind.minX - ahead.minX, height: ahead.minY - behind.minY)
    }
    for step in steps {
      #expect(Self.same(step, steps[0]))
      #expect(step.width > 0 && step.height > 0, "each one behind is up and to the right")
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
    #expect(abs(frames[2].minX - floating.minX) < 0.001)
    #expect(abs(frames[1].maxX - floating.maxX) < 0.001)
    #expect(frames[1].width < floating.width)
  }

  /// A card on a wrapped row is small: each window behind still shows a title bar's height.
  @Test func inASmallCardEachWindowBehindShowsItsStrip() {
    let space = CGRect(x: 0, y: 0, width: 96, height: 60)
    let frames = OverviewCascade.cascade(count: 3, across: space)
    for (behind, ahead) in zip(frames, frames.dropFirst()) {
      #expect(ahead.minY - behind.minY >= OverviewCascade.leastStrip - 0.001)
    }
  }
}
