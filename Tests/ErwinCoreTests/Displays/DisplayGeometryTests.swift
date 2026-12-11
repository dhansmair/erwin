import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("DisplayGeometry")
struct DisplayGeometryTests {
  // A primary display of 1800x1169, with a second 1920x1080 display to its right.
  private let primary = DisplayInfo(
    id: 1,
    frame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
    visibleFrame: CGRect(x: 55, y: 38, width: 1745, height: 1131)
  )
  private let secondary = DisplayInfo(
    id: 2,
    frame: CGRect(x: 1800, y: 0, width: 1920, height: 1080),
    visibleFrame: CGRect(x: 1800, y: 0, width: 1920, height: 1080)
  )

  @Test func flipsAppKitRectToAXCoordinates() {
    // AppKit: the full primary screen has origin (0, 0). In AX coordinates it's the same.
    let full = CGRect(x: 0, y: 0, width: 1800, height: 1169)
    #expect(DisplayGeometry.axRect(fromAppKit: full, primaryScreenHeight: 1169) == full)
  }

  @Test func flipsARectAtTheTopOfTheScreen() {
    // A 100pt-tall strip at the top of a 1000pt screen: AppKit y=900, AX y=0.
    let strip = CGRect(x: 0, y: 900, width: 500, height: 100)
    let flipped = DisplayGeometry.axRect(fromAppKit: strip, primaryScreenHeight: 1000)
    #expect(flipped == CGRect(x: 0, y: 0, width: 500, height: 100))
  }

  @Test func flipsADisplayAboveThePrimaryToNegativeY() {
    // A display sitting above the primary has AppKit y >= primary height, so AX y < 0.
    let above = CGRect(x: 0, y: 1000, width: 800, height: 600)
    let flipped = DisplayGeometry.axRect(fromAppKit: above, primaryScreenHeight: 1000)
    #expect(flipped == CGRect(x: 0, y: -600, width: 800, height: 600))
  }

  @Test func flippingTwiceIsTheIdentity() {
    let rect = CGRect(x: 12, y: 345, width: 67, height: 89)
    let once = DisplayGeometry.axRect(fromAppKit: rect, primaryScreenHeight: 1169)
    #expect(DisplayGeometry.axRect(fromAppKit: once, primaryScreenHeight: 1169) == rect)
  }

  @Test func picksTheDisplayContainingTheWindow() {
    let onPrimary = CGRect(x: 100, y: 100, width: 400, height: 300)
    let onSecondary = CGRect(x: 2000, y: 100, width: 400, height: 300)
    #expect(DisplayGeometry.display(containing: onPrimary, in: [primary, secondary])?.id == 1)
    #expect(DisplayGeometry.display(containing: onSecondary, in: [primary, secondary])?.id == 2)
  }

  @Test func aStraddlingWindowBelongsToTheDisplayItOverlapsMost() {
    // 300pt on the primary, 100pt on the secondary.
    let straddling = CGRect(x: 1500, y: 100, width: 400, height: 300)
    #expect(DisplayGeometry.display(containing: straddling, in: [primary, secondary])?.id == 1)
    // 100pt on the primary, 300pt on the secondary.
    let other = CGRect(x: 1700, y: 100, width: 400, height: 300)
    #expect(DisplayGeometry.display(containing: other, in: [primary, secondary])?.id == 2)
  }

  @Test func anOffScreenWindowBelongsToTheNearestDisplay() {
    let parked = CGRect(x: 5000, y: 500, width: 400, height: 300)
    #expect(DisplayGeometry.display(containing: parked, in: [primary, secondary])?.id == 2)
    let farLeft = CGRect(x: -3000, y: 500, width: 400, height: 300)
    #expect(DisplayGeometry.display(containing: farLeft, in: [primary, secondary])?.id == 1)
  }

  @Test func noDisplaysMeansNoAnswer() {
    #expect(DisplayGeometry.display(containing: .zero, in: []) == nil)
  }

  /// A 1000 × 575 visible frame below the menu bar, carried to a display above it with four
  /// times its area and the same shape: a window there is twice as wide and twice as tall.
  private let carrySource = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 25, width: 1000, height: 575))
  private let carryTarget = DisplayInfo(
    id: 2, frame: CGRect(x: 1000, y: -1150, width: 2000, height: 1150),
    visibleFrame: CGRect(x: 1000, y: -1150, width: 2000, height: 1150))

  /// A 300 × 200 window has 700 × 375 points of room around it on the source; doubled, it has
  /// 1400 × 750 on the target, and keeps its share of that room on each side.
  @Test(arguments: [
    (CGPoint(x: 0, y: 25), CGPoint(x: 1000, y: -1150), "top left stays top left"),
    (CGPoint(x: 700, y: 400), CGPoint(x: 2400, y: -400), "bottom right stays bottom right"),
    (CGPoint(x: 350, y: 212.5), CGPoint(x: 1700, y: -775), "centred stays centred"),
    (CGPoint(x: 70, y: 100), CGPoint(x: 1140, y: -1000), "a tenth and a fifth in"),
  ])
  func aFrameCarriedToAnotherDisplayKeepsItsPlaceAndItsShareOfTheDisplay(
    from origin: CGPoint, to expected: CGPoint, comment: String
  ) {
    let carried = DisplayGeometry.frame(
      CGRect(origin: origin, size: CGSize(width: 300, height: 200)), carriedFrom: carrySource,
      to: carryTarget)
    #expect(carried == CGRect(origin: expected, size: CGSize(width: 600, height: 400)))
  }

  @Test func aFrameCarriedThereAndBackIsWhereItWas() {
    let frame = CGRect(x: 70, y: 100, width: 300, height: 200)
    let there = DisplayGeometry.frame(frame, carriedFrom: carrySource, to: carryTarget)
    #expect(DisplayGeometry.frame(there, carriedFrom: carryTarget, to: carrySource) == frame)
  }

  /// A display of four times the area but wider and less tall: scaled, the window is cut to its
  /// height. Along a side it filled on the source, it had no place in the room there, and is
  /// centred.
  @Test func aFrameTooLargeOnceScaledIsShrunkToFit() {
    let wide = DisplayInfo(
      id: 2, frame: CGRect(x: 1000, y: -1000, width: 2300, height: 1000),
      visibleFrame: CGRect(x: 1000, y: -1000, width: 2300, height: 1000))
    let filling = DisplayGeometry.frame(
      CGRect(x: 0, y: 25, width: 1000, height: 575), carriedFrom: carrySource, to: wide)
    #expect(filling == CGRect(x: 1150, y: -1000, width: 2000, height: 1000))
    let centred = DisplayGeometry.frame(
      CGRect(x: 350, y: 25, width: 300, height: 575), carriedFrom: carrySource, to: wide)
    #expect(centred == CGRect(x: 1850, y: -1000, width: 600, height: 1000))
  }

  @Test func appKitRectUndoesAxRect() {
    let rect = CGRect(x: 10, y: 20, width: 300, height: 200)
    let flipped = DisplayGeometry.axRect(fromAppKit: rect, primaryScreenHeight: 1000)
    #expect(DisplayGeometry.appKitRect(fromAX: flipped, primaryScreenHeight: 1000) == rect)
  }
}
