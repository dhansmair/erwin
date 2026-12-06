import CoreGraphics
import ErwinCore
import Testing

@testable import ErwinPlatform

/// Two displays, each showing a workspace: windows 1 and 2 of one app (process 10) and window 3,
/// whose process erwind doesn't know, on the first; window 4 of process 20 on the second.
@MainActor
@Suite("OutlinePictureMode")
struct OutlinePictureModeTests {
  private let desktop = FakeDesktopReading()
  private let mode: OutlinePictureMode
  private let first = Self.display(1, left: 0)
  private let second = Self.display(2, left: 1000)

  init() {
    mode = OutlinePictureMode(desktop: desktop)
  }

  private static func display(_ id: UInt32, left: CGFloat) -> DisplayInfo {
    DisplayInfo(
      id: id, key: DisplayKey("display \(id)"),
      frame: CGRect(x: left, y: 0, width: 1000, height: 600),
      visibleFrame: CGRect(x: left, y: 25, width: 1000, height: 575))
  }

  private var scene: OverviewScene {
    var rows = DisplayRows(keys: [first.key, second.key], configured: [[1], [2]])
    for value in UInt32(1)...3 { _ = rows[0][0].append(WindowID(value)) }
    _ = rows[1][0].append(WindowID(4))
    let processes: [UInt32: Int32] = [1: 10, 2: 10, 4: 20]
    return OverviewScene(
      rows: rows, displays: DisplayArrangement.sided([first, second]), gaps: LayoutGaps(),
      style: OverviewStyle(pictures: .outlines), stackingOrder: [],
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

  @Test func eachWindowIsAnOutlineWithItsAppsIcon() async throws {
    let app = try image()
    let other = try image()
    desktop.icons = [10: app, 20: other]

    let opening = await mode.take(for: scene) { _, _ in }

    #expect(icon(opening.windows[WindowID(1)]) == .some(app))
    #expect(icon(opening.windows[WindowID(2)]) == .some(app))
    #expect(icon(opening.windows[WindowID(4)]) == .some(other))
    #expect(icon(opening.windows[WindowID(3)]) == .some(nil), "an outline without an icon")
  }

  @Test func eachAppsIconIsAskedForOnce() async {
    _ = await mode.take(for: scene) { _, _ in }

    #expect(desktop.iconAsks.sorted() == [10, 20])
  }

  @Test func eachDisplaysWallpaperComesFromItsFile() async throws {
    let file = try image()
    desktop.wallpaperFiles = [1: file]

    let opening = await mode.take(for: scene) { _, _ in }

    #expect(opening.wallpapers[1]?.sharpPicture === file)
    #expect(opening.wallpapers[1]?.blurredPicture != nil)
    #expect(opening.wallpapers[2] == nil, "no file")
  }

  @Test func itFadesInAndLetsTheWindowsBehindRest() async {
    let opening = await mode.take(for: scene) { _, _ in }

    #expect(opening.fadesIn)
    #expect(!mode.keepsWindowsBehindDrawing)
  }
}
