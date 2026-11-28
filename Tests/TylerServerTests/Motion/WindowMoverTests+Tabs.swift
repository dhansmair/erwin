import CoreGraphics
import Testing
import TylerCore
import TylerTestSupport

@testable import TylerServer

@Suite("WindowMover: tabs")
@MainActor
struct WindowMoverTabsTests {
  private let windowSystem = FakeWindowSystem(windows: spread([1, 2]))
  private let mover: WindowMover
  private var registry = WindowRegistry()

  init() {
    mover = WindowMover(windowSystem: windowSystem, displays: FakeDisplays())
    registry.replaceAll(windowSystem.windows)
  }

  @Test func theTabShownInAWindowsPlaceCrossesToTheDisplayTheWindowWasSentTo() {
    let displays = FakeDisplays(displays: [FakeDisplays.main, FakeDisplays.right])
    let mover = WindowMover(windowSystem: windowSystem, displays: displays)
    let onTheRight = CGRect(
      origin: FakeDisplays.right.visibleFrame.origin, size: CGSize(width: 400, height: 300))
    mover.place([Placement(id: WindowID(1), frame: onTheRight)], known: registry)
    mover.replace(WindowID(1), with: WindowID(9))
    #expect(mover.crossing == [WindowID(9)])
  }

  @Test func theTabShownInAWindowsPlaceGoesBackWhereTheWindowWas() {
    mover.place(
      [Placement(id: WindowID(1), frame: .init(x: 100, y: 100, width: 50, height: 50))],
      known: registry)
    mover.replace(WindowID(1), with: WindowID(9))
    #expect(mover.originalFrames == [WindowID(9): ManagerHarness.originalFrame(index: 0)])
  }
}
