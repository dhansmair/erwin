import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinPlatform

/// The order pictures come in: before the opening, after it, and after the overview closed or
/// opened again.
@MainActor
@Suite("OverviewPictureSource")
struct OverviewPictureSourceTests {
  private let capture = FakeWindowCapturing()
  private let source: OverviewPictureSource
  private let scene = OverviewScene(
    rows: DisplayRows(keys: [], configured: []), displays: [], gaps: LayoutGaps(),
    style: OverviewStyle(), current: { _ in nil })
  private let recorder = Recorder()

  /// What the source handed over.
  @MainActor
  private final class Recorder {
    var openings: [OverviewOpening] = []
    var changes: [(WindowID, OverviewWindowContent)] = []
  }

  init() {
    source = OverviewPictureSource(capture: capture)
  }

  private func open() {
    source.open(
      scene, opened: { [recorder] in recorder.openings.append($0) },
      changed: { [recorder] in recorder.changes.append(($0, $1)) })
  }

  private func picture() throws -> WindowPicture {
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(
      CGContext(
        data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 16, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    return WindowPicture(filling: try #require(context.makeImage()))
  }

  private func image(_ content: OverviewWindowContent?) -> CGImage? {
    guard case .picture(let shown) = content else { return nil }
    return shown.image
  }

  @Test func opensOnceTheCurrentWorkspacesPicturesAreIn() async throws {
    let current = try picture()
    let wallpaper = try picture().image
    let background = try picture().image
    open()
    await settle()
    #expect(recorder.openings.isEmpty)
    capture.finish(
      CapturedPictures(
        windows: [WindowID(1): current],
        wallpapers: [3: Wallpaper(picture: wallpaper, background: background)]))
    await settle()
    let opening = try #require(recorder.openings.first)
    #expect(image(opening.windows[WindowID(1)]) === current.image)
    #expect(opening.wallpapers[3]?.picture === wallpaper)
    #expect(opening.wallpapers[3]?.background === background)
    #expect(recorder.openings.count == 1)
  }

  @Test func aPictureBeforeTheOpeningGoesIntoIt() async throws {
    let early = try picture()
    open()
    await settle()
    capture.late(WindowID(2), early)
    capture.finish([:])
    await settle()
    let opening = try #require(recorder.openings.first)
    #expect(image(opening.windows[WindowID(2)]) === early.image)
    #expect(recorder.changes.isEmpty)
  }

  @Test func aPictureAfterTheOpeningIsAChange() async throws {
    let late = try picture()
    open()
    await settle()
    capture.finish([:])
    await settle()
    capture.late(WindowID(2), late)
    #expect(recorder.changes.map(\.0) == [WindowID(2)])
    #expect(image(recorder.changes.first?.1) === late.image)
  }

  @Test func nothingComesForAnOverviewClosed() async throws {
    open()
    await settle()
    source.stop()
    capture.late(WindowID(2), try picture())
    capture.finish([WindowID(1): try picture()])
    await settle()
    #expect(recorder.openings.isEmpty)
    #expect(recorder.changes.isEmpty)
  }

  @Test func nothingComesAfterTheOverviewClosed() async throws {
    open()
    await settle()
    capture.finish([:])
    await settle()
    source.stop()
    capture.late(WindowID(2), try picture())
    #expect(recorder.openings.count == 1)
    #expect(recorder.changes.isEmpty)
  }

  @Test func anOpeningAgainDropsTheEarlierOnesPictures() async throws {
    let again = try picture()
    open()
    await settle()
    open()
    await settle()
    capture.finish([WindowID(1): try picture()], call: 0)
    capture.late(WindowID(2), try picture(), call: 0)
    await settle()
    #expect(recorder.openings.isEmpty)
    capture.finish([WindowID(1): again], call: 1)
    await settle()
    #expect(recorder.openings.count == 1)
    #expect(image(recorder.openings.first?.windows[WindowID(1)]) === again.image)
    #expect(recorder.openings.first?.windows[WindowID(2)] == nil)
    #expect(recorder.changes.isEmpty)
  }

  @Test func asksForThePermissionThroughTheCapture() {
    capture.isPermitted = false
    #expect(!source.canTakePictures)
    source.askForPermission()
    #expect(capture.asks == 1)
  }
}
