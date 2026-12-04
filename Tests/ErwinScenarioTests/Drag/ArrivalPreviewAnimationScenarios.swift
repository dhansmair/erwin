import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// The preview of a window dragged onto another display moving windows over
/// `animations.drag-preview` (48 ms here: two steps, then the final placement), as the preview on
/// its own display does. The displays as in `DragAcrossDisplaysScenarios`: window 2 is dragged
/// from the laptop (windows 1 and 2) over the upper right of the external display above it
/// (windows 3 and 4), where window 4 makes room below and window 1 takes the whole laptop.
@Suite("Several displays: animated arrival preview")
@MainActor
struct ArrivalPreviewAnimationScenarios {
  private let upperRight = CGPoint(x: 1500, y: -1100)
  private let overItsOwnSlot = CGPoint(x: 1300, y: 600)
  private var externalSlots: [CGRect] {
    TallLayout().frames(count: 3, in: FakeDisplays.secondary.visibleFrame)
  }
  private let externalHalves = TallLayout().frames(
    count: 2, in: FakeDisplays.secondary.visibleFrame)
  private let laptopHalves = TallLayout().frames(count: 2, in: FakeDisplays.main.visibleFrame)

  private let scenario: Scenario
  private var windowSystem: FakeWindowSystem { scenario.windowSystem }

  init() async {
    scenario = await Self.scenario(layout: .tall)
  }

  private static func scenario(layout: LayoutKind) async -> Scenario {
    var config = Config()
    config.animations.dragPreview = 48
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary], workspaces: [1: [1, 2], 5: [3, 4]],
      layout: layout, config: config, animates: true, frameInterval: .milliseconds(16))
    await scenario.focus(2)
    scenario.windowSystem.clearRecordedCalls()
    return scenario
  }

  /// The user picks window 2 up by its title bar and carries it over the external display; no
  /// frame of the preview passes yet.
  private func carryOverTheExternalDisplay(in scenario: Scenario) async {
    let size = scenario.frame(of: 2)?.size ?? .zero
    await scenario.pickUp(2, to: CGRect(origin: CGPoint(x: 1000, y: 100), size: size))
    await scenario.moveByHand(
      2, to: CGRect(origin: CGPoint(x: 1100, y: -1110), size: size))
    scenario.windowSystem.clearRecordedCalls()
    await stepPointer(to: upperRight, in: scenario)
  }

  private func stepPointer(to location: CGPoint, in scenario: Scenario) async {
    scenario.pointer.drag(to: location)
    await scenario.harness.settle()
  }

  private func advanceOneFrame() async {
    await scenario.wait(.milliseconds(16))
  }

  private func steps(of id: UInt32) -> [CGRect] {
    windowSystem.frameSteps.filter { $0.id == WindowID(id) }.map(\.frame)
  }

  @Test func bothDisplaysMakeRoomStepByStep() async {
    await carryOverTheExternalDisplay(in: scenario)
    #expect(windowSystem.moves.isEmpty, "nothing jumps")

    await scenario.runUntilQuiet()
    #expect(steps(of: 4).count == 2)
    #expect(steps(of: 1).count == 2)
    #expect(steps(of: 3).isEmpty, "window 3 keeps its slot")
    #expect(windowSystem.frame(of: 4) == externalSlots[2])
    #expect(windowSystem.frame(of: 1) == scenario.rect(.full))
  }

  @Test func backOverItsOwnDisplayTheWindowsGoBackFromWhereTheyGotTo() async throws {
    await carryOverTheExternalDisplay(in: scenario)
    await advanceOneFrame()
    let reached = try #require(steps(of: 4).last)

    await stepPointer(to: overItsOwnSlot, in: scenario)
    #expect(windowSystem.moves.isEmpty, "nothing jumps")
    await advanceOneFrame()
    let back = try #require(steps(of: 4).last)
    #expect(back.height > reached.height, "back from where it got to")

    await scenario.runUntilQuiet()
    #expect(windowSystem.frame(of: 4) == externalHalves[1])
    #expect(windowSystem.frame(of: 1) == laptopHalves[0])
  }

  /// Ending the drag puts window 4 back although its steps aren't in the registry yet, which
  /// still has it in its slot; window 3, which the preview never moved, isn't touched.
  @Test func closingTheDraggedWindowDuringThePreviewPutsTheWindowsBack() async {
    await carryOverTheExternalDisplay(in: scenario)
    await advanceOneFrame()

    await scenario.close(2)
    await scenario.runUntilQuiet()
    #expect(windowSystem.frame(of: 4) == externalHalves[1])
    #expect(windowSystem.frame(of: 1) == scenario.rect(.full))
    #expect(!windowSystem.moves.contains { $0.id == WindowID(3) })
  }

  /// A strip's windows out of view would slide across the display: they jump, as on a drop.
  @Test func overAStripTheWindowsMoveAtOnce() async {
    let strip = await Self.scenario(layout: .strip)
    await carryOverTheExternalDisplay(in: strip)
    #expect(strip.windowSystem.frameSteps.isEmpty)
    #expect(!strip.windowSystem.moves.isEmpty)
  }
}
