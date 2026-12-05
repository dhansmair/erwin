import CoreGraphics
import Testing

@testable import ErwinCore

/// Window 1 is tiled and window 2 floats; window 2 was at `resting` when its workspace last left
/// the screen.
@Suite("Workspace floating windows in view")
struct WorkspaceParkingTests {
  private let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
    visibleFrame: CGRect(x: 55, y: 38, width: 1745, height: 1131))
  private let resting = CGRect(x: 400, y: 300, width: 600, height: 400)
  private let now = CGRect(x: 700, y: 200, width: 600, height: 400)

  private var workspace: Workspace {
    var workspace = Workspace()
    workspace.append(WindowID(1))
    workspace.append(WindowID(2))
    workspace.float(WindowID(2))
    workspace.rememberFloatingFrames([Placement(id: WindowID(2), frame: resting)])
    return workspace
  }

  private func frames(isInView: Bool, current: CGRect?) -> [CGRect] {
    workspace.shownFloatingPlacements(
      isInView: isInView, on: display, among: [display], current: { _ in current }
    ).map(\.frame)
  }

  @Test func inViewAFloatingWindowIsWhereItIsNow() {
    #expect(frames(isInView: true, current: now) == [now])
  }

  @Test func inViewAWindowStillParkedIsWhereItComesBack() {
    #expect(frames(isInView: true, current: Parking.frame(for: now, on: display)) == [resting])
  }

  @Test func inViewAWindowWithoutAFrameIsWhereItComesBack() {
    #expect(frames(isInView: true, current: nil) == [resting])
  }

  @Test func onAParkedWorkspaceAWindowIsWhereItComesBack() {
    #expect(frames(isInView: false, current: now) == [resting])
  }
}
