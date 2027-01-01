import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// The layout commands decided on their own: the model in, effects out, nothing moved.
@Suite("LayoutController")
struct LayoutControllerTests {
  private static let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 0, width: 1000, height: 600))

  /// Windows 1 to 3 on workspace 1 in `layout`, window `focused` focused.
  private func setUp(
    _ layout: LayoutKind = .tall, focused: UInt32 = 1, displays: [DisplayInfo] = [display]
  ) -> (LayoutController, Model) {
    var registry = WindowRegistry()
    registry.replaceAll((1...3).map { makeWindow(id: $0, isFocused: $0 == focused) })
    var rows = DisplayRows(keys: [Self.display.key], configured: [[1, 2]], newLayout: layout)
    for raw in 1...3 as ClosedRange<UInt32> { rows.focused.current.append(WindowID(raw)) }
    rows.focused.current.setFocus(WindowID(focused))
    let context = ControllerContext(registry: registry, displays: displays, config: Config())
    return (LayoutController(context: context), Model(rows: rows))
  }

  @Test func choosingALayoutLaysTheWorkspaceOut() {
    var (controller, model) = setUp()
    let decision = controller.setLayout(.set(.grid), model: &model)
    #expect(model.rows.focused.current.layout == .grid)
    #expect(decision.summary == "layout grid")
    #expect(
      decision.effects == [
        .reconcile(), .showScreenNotice("grid", over: Self.display.visibleFrame),
      ])
  }

  @Test func aDisplayGoneMeanwhileShowsNoNotice() {
    var (controller, model) = setUp(displays: [])
    let decision = controller.setLayout(.set(.grid), model: &model)
    #expect(model.rows.focused.current.layout == .grid)
    #expect(decision.effects == [.reconcile()])
  }

  @Test(arguments: LayoutKind.allCases.filter { $0 != .tall })
  func onlyTallTakesARatio(layout: LayoutKind) {
    var (controller, model) = setUp(layout)
    let before = model
    #expect(throws: Refusal.message("\(layout.rawValue) has no master ratio")) {
      try controller.adjustRatio(by: 0.05, model: &model)
    }
    #expect(model == before)
  }

  @Test(arguments: LayoutKind.allCases.filter { $0 != .strip && $0 != .pages })
  func theOtherLayoutsDoNotShrinkOrGrow(layout: LayoutKind) {
    var (controller, model) = setUp(layout)
    let before = model
    #expect(
      throws: Refusal.message(
        "shrink works in the strip and pages layouts, and this workspace is \(layout.rawValue)")
    ) {
      try controller.resize(.shrink, model: &model)
    }
    #expect(model == before)
  }

  @Test func shrinkSaysWhereTheWindowIsNow() throws {
    var (controller, model) = setUp(.strip)
    let decision = try controller.resize(.shrink, model: &model)
    #expect(decision.summary == "half, 1st of 2 in its column")
  }

  @Test func aRefusedStepChangesNothing() {
    var (controller, model) = setUp(.strip, focused: 3)
    let before = model
    #expect(
      throws: Refusal.message("there is no window after this column to pull in")
    ) {
      try controller.resize(.shrink, model: &model)
    }
    #expect(model == before)
  }

  @Test func aStepThatKeepsTheViewSlidesTheWindowsIntoTheirSlots() throws {
    var (controller, model) = setUp(.strip)
    let decision = try controller.resize(.shrink, model: &model)
    guard case .animate(let retile) = try #require(decision.effects.first),
      decision.effects.count == 1
    else {
      Issue.record("expected one retile, got \(decision.effects)")
      return
    }
    #expect(Set(retile.tracks.map(\.id)) == [WindowID(1), WindowID(2), WindowID(3)])
  }

  @Test func aStepThatMovesTheStripsViewScrollsIt() throws {
    var (controller, model) = setUp(.strip, focused: 2)
    let decision = try controller.resize(.grow, model: &model)
    #expect(decision.summary == "full")
    guard case .animate(let scroll) = try #require(decision.effects.first),
      decision.effects.count == 1
    else {
      Issue.record("expected one scroll, got \(decision.effects)")
      return
    }
    #expect(scroll.finals.contains { $0.id == WindowID(2) })
  }

  /// A window carried to another display can stop at the old display's edge even after a second
  /// write (`macos-behaviour.md`); its width there says nothing of the app, so it teaches nothing.
  @Test(arguments: [false, true])
  func aCrossingWindowTeachesNoWidth(isCrossing: Bool) {
    var (controller, model) = setUp(.strip)
    let asked = Placement(id: WindowID(1), frame: CGRect(x: 0, y: 0, width: 500, height: 600))
    let landed = Placement(id: WindowID(1), frame: CGRect(x: 0, y: 0, width: 300, height: 600))
    let learned = controller.learnWidths(
      asked: [asked], landed: [landed], crossing: isCrossing ? [WindowID(1)] : [], model: &model)
    #expect(learned == !isCrossing)
  }
}
