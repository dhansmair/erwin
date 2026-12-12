import CoreGraphics
import ErwinCore
import Testing

@testable import ErwinPlatform

@Suite("KeptDesktops")
@MainActor
struct KeptDesktopsTests {
  private let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
    visibleFrame: CGRect(x: 55, y: 38, width: 1745, height: 1131))

  private final class Takes {
    var count = 0
    var picture: CGImage? = image()

    func take() -> CGImage? {
      count += 1
      return picture
    }
  }

  @Test func aDesktopIsKeptForTheNextSlide() async {
    let desktops = KeptDesktops()
    let takes = Takes()
    _ = await desktops.desktop(of: display) { takes.take() }
    let second = await desktops.desktop(of: display) { takes.take() }
    #expect(takes.count == 1)
    #expect(second?.isKept == true)
  }

  @Test func anOldDesktopIsTakenAgain() async {
    var now = ContinuousClock.now
    let desktops = KeptDesktops(now: { now })
    let takes = Takes()
    _ = await desktops.desktop(of: display) { takes.take() }
    now += KeptDesktops.life
    let second = await desktops.desktop(of: display) { takes.take() }
    #expect(takes.count == 2)
    #expect(second?.isKept == false)
  }

  @Test func aDisplayOfAnotherFrameIsTakenAgain() async {
    let desktops = KeptDesktops()
    let takes = Takes()
    _ = await desktops.desktop(of: display) { takes.take() }
    var resized = display
    resized.frame.size.width = 2560
    _ = await desktops.desktop(of: resized) { takes.take() }
    #expect(takes.count == 2)
  }

  @Test func noDesktopIsKeptWhenNoneWasTaken() async {
    let desktops = KeptDesktops()
    let takes = Takes()
    takes.picture = nil
    #expect(await desktops.desktop(of: display) { takes.take() } == nil)
    takes.picture = image()
    _ = await desktops.desktop(of: display) { takes.take() }
    #expect(takes.count == 2)
  }
}

private func image() -> CGImage? {
  CGContext(
    data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
}
