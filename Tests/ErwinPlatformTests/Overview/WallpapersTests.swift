import CoreGraphics
import ErwinCore
import Testing

@testable import ErwinPlatform

/// A display 1000 × 600 whose wallpaper is a 40 × 24 picture, kept for ten minutes.
@MainActor
@Suite("Wallpapers")
struct WallpapersTests {
  private final class Clock {
    var now = ContinuousClock.now
  }

  private let clock = Clock()
  private let wallpapers: Wallpapers
  private let display = DisplayInfo(
    id: 3, key: DisplayKey("display"), frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 25, width: 1000, height: 575))
  private let style = OverviewStyle()

  init() {
    wallpapers = Wallpapers(now: { [clock] in clock.now })
  }

  private func picture() throws -> CGImage {
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(
      CGContext(
        data: nil, width: 40, height: 24, bitsPerComponent: 8, bytesPerRow: 160, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.6, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 40, height: 24))
    return try #require(context.makeImage())
  }

  /// The wallpaper of `display`, counting the pictures taken for it in `takes`.
  private func wallpaper(
    on display: DisplayInfo? = nil, style: OverviewStyle? = nil, takes: inout Int
  ) async throws -> (wallpaper: Wallpaper, isKept: Bool)? {
    let taken = try picture()
    var count = takes
    let result = await wallpapers.wallpaper(of: display ?? self.display, style: style ?? self.style)
    {
      count += 1
      return taken
    }
    takes = count
    return result
  }

  @Test func theFirstIsTakenWithItsBlurredPictureAtHalfSize() async throws {
    var takes = 0
    let (wallpaper, isKept) = try #require(try await wallpaper(takes: &takes))
    #expect(takes == 1)
    #expect(!isKept)
    #expect(wallpaper.sharpPicture.width == 40)
    #expect(wallpaper.blurredPicture?.width == 20)
    #expect(wallpaper.blurredPicture?.height == 12)
  }

  @Test func theNextOpeningKeepsIt() async throws {
    var takes = 0
    let first = try #require(try await wallpaper(takes: &takes))
    clock.now += .seconds(599)
    let second = try #require(try await wallpaper(takes: &takes))
    #expect(takes == 1)
    #expect(second.isKept)
    #expect(second.wallpaper.sharpPicture === first.wallpaper.sharpPicture)
  }

  @Test func itIsTakenAgainAfterTenMinutes() async throws {
    var takes = 0
    _ = try await wallpaper(takes: &takes)
    clock.now += .seconds(600)
    let again = try #require(try await wallpaper(takes: &takes))
    #expect(takes == 2)
    #expect(!again.isKept)
  }

  @Test func itIsTakenAgainForANewFrameOrBlur() async throws {
    var takes = 0
    _ = try await wallpaper(takes: &takes)
    let moved = DisplayInfo(
      id: 3, key: DisplayKey("display"), frame: CGRect(x: 0, y: 0, width: 1200, height: 800),
      visibleFrame: CGRect(x: 0, y: 25, width: 1200, height: 775))
    _ = try await wallpaper(on: moved, takes: &takes)
    _ = try await wallpaper(on: moved, style: OverviewStyle(blur: 8), takes: &takes)
    #expect(takes == 3)
  }

  @Test func noneTakenIsNoneKept() async throws {
    let none = await wallpapers.wallpaper(of: display, style: style) { nil }
    #expect(none == nil)
    var takes = 0
    let next = try #require(try await wallpaper(takes: &takes))
    #expect(!next.isKept)
  }

  @Test func eachDisplayKeepsItsOwn() async throws {
    var takes = 0
    _ = try await wallpaper(takes: &takes)
    let other = DisplayInfo(
      id: 4, key: DisplayKey("other"), frame: display.frame, visibleFrame: display.visibleFrame)
    let first = try #require(try await wallpaper(on: other, takes: &takes))
    let again = try #require(try await wallpaper(takes: &takes))
    #expect(takes == 2)
    #expect(!first.isKept)
    #expect(again.isKept)
  }
}
