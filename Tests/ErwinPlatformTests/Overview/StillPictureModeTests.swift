import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinPlatform

/// A window or wallpaper whose picture can't be taken (#219): one display, window 1 of process 10
/// on its current workspace, window 2 of process 20 on the next.
@MainActor
@Suite("StillPictureMode")
struct StillPictureModeTests {
  private let capture = FakeWindowCapturing()
  private let desktop = FakeDesktopReading()
  private let mode: StillPictureMode
  private let display = DisplayInfo(
    id: 1, key: DisplayKey("display 1"), frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 25, width: 1000, height: 575))
  private let recorder = Recorder()

  @MainActor
  private final class Recorder {
    var opening: OverviewOpening?
    var late: [(WindowID, OverviewWindowContent)] = []
  }

  init() {
    mode = StillPictureMode(capture: capture, outlines: OutlinePictureMode(desktop: desktop))
  }

  private var scene: OverviewScene {
    var rows = DisplayRows(keys: [display.key], configured: [[1, 2]])
    _ = rows[0][0].append(WindowID(1))
    _ = rows[0][1].append(WindowID(2))
    let processes: [UInt32: Int32] = [1: 10, 2: 20]
    return OverviewScene(
      rows: rows, displays: [display], gaps: LayoutGaps(),
      style: OverviewStyle(pictures: .still), stackingOrder: [],
      windows: { windowID in
        processes[windowID.rawValue].map {
          WindowInfo(id: windowID, processID: $0, appName: "App", frame: .zero)
        }
      })
  }

  private func image() throws -> CGImage {
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(
      CGContext(
        data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 16, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    return try #require(context.makeImage())
  }

  private func icon(_ content: OverviewWindowContent?) -> CGImage?? {
    guard case .outline(let icon) = content else { return nil }
    return .some(icon)
  }

  private func take(finishing pictures: CapturedPictures) async throws -> OverviewOpening {
    let scene = scene
    Task { [mode, recorder] in
      recorder.opening = await mode.take(for: scene) { recorder.late.append(($0, $1)) }
    }
    await settle()
    capture.finish(pictures)
    await settle()
    return try #require(recorder.opening)
  }

  @Test func aCurrentWindowWithoutAPictureIsAnOutlineAndTheOverviewFadesIn() async throws {
    let app = try image()
    desktop.icons = [10: app]

    let opening = try await take(finishing: CapturedPictures())

    #expect(icon(opening.windows[WindowID(1)]) == .some(app))
    #expect(opening.fadesIn)
  }

  @Test func withEveryCurrentPictureTheOverviewDoesntFade() async throws {
    let taken = try image()
    let opening = try await take(
      finishing: CapturedPictures(
        windows: [WindowID(1): WindowPicture(filling: taken)],
        wallpapers: [1: Wallpaper(sharpPicture: taken, blurredPicture: taken)]))

    guard case .picture = opening.windows[WindowID(1)] else {
      Issue.record("window 1 isn't its picture")
      return
    }
    #expect(!opening.fadesIn)
  }

  @Test func anotherWorkspacesWindowWithoutAPictureComesAsAnOutline() async throws {
    let app = try image()
    desktop.icons = [20: app]
    _ = try await take(finishing: CapturedPictures())

    capture.late(WindowID(2), nil)

    #expect(recorder.late.map(\.0) == [WindowID(2)])
    #expect(icon(recorder.late.first?.1) == .some(app))
  }

  @Test func aDisplayWithoutItsWallpaperTakenGetsItsFile() async throws {
    let file = try image()
    desktop.wallpaperFiles = [1: file]

    let opening = try await take(
      finishing: CapturedPictures(windows: [WindowID(1): WindowPicture(filling: try image())]))

    #expect(opening.wallpapers[1]?.sharpPicture === file)
    #expect(opening.fadesIn, "the file isn't the desktop as it is")
  }

  @Test func aWallpaperTakenIsKept() async throws {
    let taken = try image()
    desktop.wallpaperFiles = [1: try image()]

    let opening = try await take(
      finishing: CapturedPictures(
        wallpapers: [1: Wallpaper(sharpPicture: taken, blurredPicture: taken)]))

    #expect(opening.wallpapers[1]?.sharpPicture === taken)
  }
}
