import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("PointerFocus")
struct PointerFocusTests {
  private static let displays = [
    CGRect(x: 0, y: 0, width: 1800, height: 1169),
    CGRect(x: -305, y: -1440, width: 2560, height: 1440),
  ]

  @Test(arguments: [
    (20, CGRect(x: 0, y: 0, width: 1800, height: 1169), true),  // the Dock's
    (21, CGRect(x: -305, y: -1440, width: 2560, height: 1440), true),  // Notification Centre's
    (0, CGRect(x: 0, y: 0, width: 1800, height: 1169), false),  // a normal window as large
    (25, CGRect(x: 1657, y: 0, width: 145, height: 39), false),  // a status item
    (21, CGRect(x: 0, y: 0, width: 1800, height: 1168), false),  // not the whole display
    (2_147_483_630, CGRect(x: 541, y: 819, width: 28, height: 40), true),  // the shared cursor
    (2_147_483_631, CGRect(x: 842, y: -1410, width: 267, height: 32), true),  // above the cursor
    (2_147_483_629, CGRect(x: 541, y: 819, width: 28, height: 40), false),  // just below it
  ])
  func overlaysCoverADisplayOrSitAtTheCursor(layer: Int, frame: CGRect, isOverlay: Bool) {
    #expect(
      PointerFocus.isOverlay(layer: layer, frame: frame, displayFrames: Self.displays) == isOverlay)
  }
}
