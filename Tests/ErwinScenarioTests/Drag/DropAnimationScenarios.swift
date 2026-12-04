import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A drop slides the windows into their slots over `animations.drop` (48 ms here: two steps, then
/// the final placement). The windows tile as in `MoveByDragScenarios`; window 3 dropped over the
/// upper half of the master's slot joins the master section above window 1.
@Suite("Move by drag: animated drop")
@MainActor
struct DropAnimationScenarios {
  private let lower = CGRect(x: 928, y: 604, width: 872, height: 565)
  private let mainUpper = CGRect(x: 55, y: 38, width: 873, height: 566)
  private let mainLower = CGRect(x: 55, y: 604, width: 873, height: 565)
  /// Where the user carried window 3 by its title bar.
  private let carried = CGRect(x: 600, y: 300, width: 872, height: 565)

  private let overMain = CGPoint(x: 300, y: 500)
  private let outside = CGPoint(x: 10, y: 10)

  private let scenario: Scenario
  private var windowSystem: FakeWindowSystem { scenario.windowSystem }

  init() async {
    var config = Config()
    config.animations.dragPreview = 0
    config.animations.drop = 48
    scenario = await Scenario(
      workspaces: [1: [1, 2, 3]], config: config, animates: true,
      frameInterval: .milliseconds(16))
    windowSystem.clearRecordedCalls()
  }

  /// The user drags window 3 by its title bar to `location`; the preview there is shown.
  private func carryLowerWindow(to location: CGPoint) async {
    await scenario.pickUp(3, to: carried)
    await scenario.dragPointer(to: location)
    windowSystem.clearRecordedCalls()
  }

  /// Lets go without letting a frame pass, so a test can step the drop.
  private func stepRelease(at location: CGPoint) async {
    scenario.pointer.release(at: location)
    await scenario.harness.settle()
  }

  private func advanceOneFrame() async {
    await scenario.wait(.milliseconds(16))
  }

  /// Where each step of the drop put the window, resizing or not.
  private func origins(of id: UInt32) -> [CGPoint] {
    windowSystem.nudges.filter { $0.id == WindowID(id) }.map(\.origin)
      + windowSystem.frameSteps.filter { $0.id == WindowID(id) }.map(\.frame.origin)
  }

  private func isOnTheWay(_ point: CGPoint, from start: CGPoint, to end: CGPoint) -> Bool {
    (min(start.x, end.x)...max(start.x, end.x)).contains(point.x)
      && (min(start.y, end.y)...max(start.y, end.y)).contains(point.y) && point != start
      && point != end
  }

  @Test func droppedOverAnotherSlotTheWindowSlidesIntoIt() async {
    await carryLowerWindow(to: overMain)
    await stepRelease(at: overMain)
    #expect(windowSystem.moves.isEmpty, "nothing jumps")

    await scenario.runUntilQuiet()
    #expect(origins(of: 3).count == 2)
    #expect(
      origins(of: 3).allSatisfy { isOnTheWay($0, from: carried.origin, to: mainUpper.origin) })
    #expect(scenario.list(1) == [3, 1, 2])
    #expect(windowSystem.frame(of: 3) == mainUpper)
    #expect(windowSystem.frame(of: 1) == mainLower)
  }

  @Test func droppedElsewhereTheWindowSlidesBack() async {
    await carryLowerWindow(to: outside)
    await stepRelease(at: outside)
    #expect(windowSystem.moves.isEmpty, "nothing jumps")

    await scenario.runUntilQuiet()
    #expect(origins(of: 3).allSatisfy { isOnTheWay($0, from: carried.origin, to: lower.origin) })
    #expect(!origins(of: 3).isEmpty)
    #expect(scenario.list(1) == [1, 2, 3])
    #expect(windowSystem.frame(of: 3) == lower)
  }

  @Test func aZeroDurationPutsTheWindowInAtOnce() async {
    await scenario.command("config set animations.drop 0")
    await carryLowerWindow(to: overMain)
    await stepRelease(at: overMain)
    #expect(windowSystem.frame(of: 3) == mainUpper)
    #expect(origins(of: 3).isEmpty)
  }

  @Test func aCommandDuringTheDropPutsTheWindowsInAtOnce() async {
    await carryLowerWindow(to: overMain)
    await stepRelease(at: overMain)
    await advanceOneFrame()

    await scenario.command("workspace retile")
    #expect(windowSystem.frame(of: 3) == mainUpper)
    #expect(windowSystem.frame(of: 1) == mainLower)
  }

  /// The app reports where the user left the window after the button is up, while the drop
  /// already moves it.
  @Test func aLateMoveFromTheAppDoesNotStopTheDrop() async {
    await carryLowerWindow(to: overMain)
    await stepRelease(at: overMain)
    await windowSystem.userMoves(3, to: carried.offsetBy(dx: 2, dy: 0))

    await scenario.runUntilQuiet()
    #expect(scenario.list(1) == [3, 1, 2])
    #expect(windowSystem.frame(of: 3) == mainUpper)
  }

  /// The registry still has window 3 in its slot: carrying it with the modifier reports nothing.
  @Test func aWindowMovedWithTheModifierSlidesFromWhereThePointerTookIt() async {
    let press = CGPoint(x: 1300, y: 900)
    let release = CGPoint(x: 300, y: 300)
    scenario.pointer.beginGrab(.move, at: press)
    scenario.pointer.moveGrab(to: release)
    await scenario.harness.settle()
    scenario.pointer.endGrab(at: release)
    await scenario.harness.settle()
    let grabbed = lower.offsetBy(dx: release.x - press.x, dy: release.y - press.y)

    await scenario.runUntilQuiet()
    #expect(!origins(of: 3).dropFirst().isEmpty)
    #expect(
      origins(of: 3).dropFirst().allSatisfy {
        isOnTheWay($0, from: grabbed.origin, to: mainUpper.origin)
      }, "the first is the carry")
    #expect(windowSystem.frame(of: 3) == mainUpper)
  }

  /// The strip's view moves to show the window, so the windows jump, as on a retile.
  @Test func inTheStripLayoutADropPutsTheWindowBackAtOnce() async throws {
    var config = Config()
    config.animations.drop = 48
    let strip = await Scenario(
      workspaces: [1: [1, 2]], layout: .strip, config: config, animates: true,
      frameInterval: .milliseconds(16))
    let slot = try #require(strip.frame(of: 1))
    await strip.pickUp(1, to: slot.offsetBy(dx: 40, dy: 200))
    strip.windowSystem.clearRecordedCalls()

    strip.pointer.release(at: outside)
    await strip.harness.settle()
    #expect(strip.frame(of: 1) == slot)
    #expect(strip.windowSystem.nudges.isEmpty && strip.windowSystem.frameSteps.isEmpty)
  }

  /// The layout followed the resize as it went; the last step, made in passing, isn't in the
  /// registry yet when the button comes up.
  @Test func aResizeIsDroppedInPlaceAtOnce() async {
    let start = CGPoint(x: 800, y: 300)
    scenario.pointer.beginGrab(.resize, at: start)
    scenario.pointer.moveGrab(to: CGPoint(x: 900, y: 300))
    await scenario.harness.settle()
    scenario.pointer.moveGrab(to: CGPoint(x: 974, y: 300))
    scenario.pointer.endGrab(at: CGPoint(x: 974, y: 300))
    await scenario.runUntilQuiet()

    #expect(windowSystem.nudges.isEmpty && windowSystem.frameSteps.isEmpty, "nothing slides back")
    #expect(scenario.frame(of: 1) == CGRect(x: 55, y: 38, width: 1047, height: 1131))
    #expect(scenario.frame(of: 2) == CGRect(x: 1102, y: 38, width: 698, height: 566))
  }
}
