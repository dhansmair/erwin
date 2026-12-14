import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("FloatLayout")
struct FloatLayoutTests {
  @Test(arguments: [0, 1, 3])
  func placesNoWindow(count: Int) {
    let windows = (0..<count).map { WindowID(UInt32($0 + 1)) }
    let frames = FloatLayout().frames(
      of: windows.map { TiledWindow($0) }, state: FloatLayoutState(),
      in: CGRect(x: 0, y: 0, width: 100, height: 100),
      gaps: LayoutGaps(inner: 8, outer: 12))
    #expect(frames.isEmpty)
    #expect(!FloatLayout.placesWindows)
  }
}
