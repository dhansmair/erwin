import CoreGraphics
import IOSurface
import QuartzCore
import Testing

@testable import ErwinCore
@testable import ErwinPlatform

/// A window 1000 × 600 on its display, drawn at a fifth of that in a card whose top left is at
/// 100, 10.
@MainActor
@Suite("OverviewWindowLayer")
struct OverviewWindowLayerTests {
  private static let card = CGRect(x: 100, y: 10, width: 400, height: 240)
  private static let window = OverviewScene.Window(
    id: WindowID(7), frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    miniature: CGRect(x: 110, y: 20, width: 200, height: 120),
    loosened: CGRect(x: 110, y: 20, width: 200, height: 120))

  /// An image `width` × `height` pixels, a shadow half as opaque around the window when `window`
  /// is given, all window otherwise.
  private func image(width: Int, height: Int, window: CGRect? = nil) throws -> CGImage {
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(
      CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 4 * width,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    let all = CGRect(x: 0, y: 0, width: width, height: height)
    context.translateBy(x: 0, y: CGFloat(height))
    context.scaleBy(x: 1, y: -1)
    context.setFillColor(CGColor(gray: 0, alpha: 0.5))
    context.fill(window?.insetBy(dx: -25, dy: -25) ?? all)
    context.clear(window ?? all)
    context.setFillColor(CGColor(gray: 0.5, alpha: 1))
    context.fill(window ?? all)
    return try #require(context.makeImage())
  }

  /// A picture of the window, 200 × 120 pixels at 30, 20, in its shadow, 400 × 300.
  private func shadowed() throws -> WindowPicture {
    let window = CGRect(x: 30, y: 20, width: 200, height: 120)
    return try #require(
      WindowPicture(
        shadowed: try image(width: 400, height: 300, window: window), windowSize: window.size))
  }

  private func filling() throws -> WindowPicture {
    WindowPicture(filling: try image(width: 200, height: 120))
  }

  private func pictureLayer(of drawn: OverviewWindowLayer) throws -> CALayer {
    try #require(drawn.layer.sublayers?.first)
  }

  @Test func sitsAtItsMiniatureInTheCard() throws {
    let drawn = OverviewWindowLayer(Self.window, in: Self.card, content: .picture(try filling()))
    #expect(drawn.layer.frame == CGRect(x: 10, y: 10, width: 200, height: 120))
  }

  @Test func isHiddenUntilItsPictureComes() {
    let drawn = OverviewWindowLayer(Self.window, in: Self.card, content: .waiting)
    #expect(drawn.layer.opacity == 0)
  }

  @Test func aPictureWithoutAShadowGetsCornersAndAShadowOfItsOwn() throws {
    let drawn = OverviewWindowLayer(Self.window, in: Self.card, content: .picture(try filling()))
    let picture = try pictureLayer(of: drawn)
    #expect(drawn.layer.opacity == 1)
    #expect(picture.frame == drawn.layer.bounds)
    #expect(picture.cornerRadius == 2)
    #expect(picture.masksToBounds)
    #expect(drawn.layer.shadowOpacity > 0)
  }

  @Test func aPictureWithItsShadowIsPlacedSoTheWindowCoversTheLayer() throws {
    let drawn = OverviewWindowLayer(Self.window, in: Self.card, content: .picture(try shadowed()))
    let picture = try pictureLayer(of: drawn)
    #expect(picture.frame == CGRect(x: -30, y: -20, width: 400, height: 300))
    #expect(picture.cornerRadius == 0)
    #expect(!picture.masksToBounds)
    #expect(drawn.layer.shadowOpacity == 0)
  }

  @Test func aLatePictureFadesIn() throws {
    let drawn = OverviewWindowLayer(Self.window, in: Self.card, content: .waiting)
    let late = try shadowed()
    drawn.show(.picture(late))
    #expect(drawn.layer.opacity == 1)
    let fade = try #require(drawn.layer.animation(forKey: "fade") as? CABasicAnimation)
    #expect(fade.fromValue as? Float == 0)
    #expect(fade.toValue as? Float == 1)
    #expect(try pictureLayer(of: drawn).contents as AnyObject? === late.image)
  }

  @Test func goingBackToWaitingDropsThePictureAndItsFade() throws {
    let drawn = OverviewWindowLayer(Self.window, in: Self.card, content: .waiting)
    drawn.show(.picture(try shadowed()))
    drawn.show(.waiting)
    #expect(drawn.layer.opacity == 0)
    #expect(drawn.layer.animation(forKey: "fade") == nil)
    #expect(try pictureLayer(of: drawn).contents == nil)
  }

  private func frame() throws -> IOSurfaceRef {
    let properties: [CFString: Any] = [
      kIOSurfaceWidth: 4, kIOSurfaceHeight: 4, kIOSurfaceBytesPerElement: 4,
    ]
    return try #require(IOSurfaceCreate(properties as CFDictionary))
  }

  @Test func aStreamGetsCornersAndAShadowDrawnLikeMacOSs() throws {
    let drawn = OverviewWindowLayer(Self.window, in: Self.card, content: .live(try frame()))
    let picture = try pictureLayer(of: drawn)
    #expect(drawn.layer.opacity == 1)
    #expect(picture.frame == drawn.layer.bounds)
    #expect(picture.cornerRadius == 2)
    #expect(picture.masksToBounds)
    #expect(drawn.layer.shadowOpacity == 0.4)
    #expect(drawn.layer.shadowRadius == 4, "macOS's 20 points, in a card a fifth the size")
    #expect(drawn.layer.shadowOffset == CGSize(width: 0, height: 1.6))
  }

  @Test func theFirstFrameReplacesTheStillPicture() throws {
    let drawn = OverviewWindowLayer(Self.window, in: Self.card, content: .picture(try shadowed()))
    let live = try frame()
    drawn.show(.live(live))
    let picture = try pictureLayer(of: drawn)
    #expect(picture.contents as AnyObject? === live)
    #expect(picture.frame == drawn.layer.bounds)
    #expect(drawn.layer.animation(forKey: "fade") == nil)
  }

  @Test func aLiveWindowKeepsItsFramesOverALateStillPicture() throws {
    let drawn = OverviewWindowLayer(Self.window, in: Self.card, content: .waiting)
    let live = try frame()
    drawn.show(.live(live))
    drawn.show(.picture(try shadowed()))
    #expect(try pictureLayer(of: drawn).contents as AnyObject? === live)
  }

  @Test func eachNewFrameIsShown() throws {
    let drawn = OverviewWindowLayer(Self.window, in: Self.card, content: .live(try frame()))
    let next = try frame()
    drawn.show(.live(next))
    #expect(try pictureLayer(of: drawn).contents as AnyObject? === next)
  }
}
