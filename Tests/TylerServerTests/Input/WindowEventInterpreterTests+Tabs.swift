import Testing
import TylerCore
import TylerTestSupport

@testable import TylerServer

/// A tab shown in a tab group's place, and a window joining a tab group: neither is a close.
@Suite("WindowEventInterpreter: tabs")
struct WindowEventInterpreterTabsTests {
  @Test func aReplacementSaysWhoTookWhosePlace() {
    var interpreter = WindowEventInterpreter()
    let intents = interpreter.intents(
      for: .replaced(WindowID(2), with: makeWindow(id: 9)), known: makeWindow(id: 2),
      displays: [])
    #expect(intents == [.replaced(WindowID(2), with: WindowID(9)), .listsMayHaveChanged])
  }

  @Test func theFocusKnownIsTheNewTabs() {
    var interpreter = WindowEventInterpreter()
    _ = interpreter.intents(for: .focused(WindowID(2)), known: makeWindow(id: 2), displays: [])
    let new = makeWindow(id: 9)
    _ = interpreter.intents(
      for: .replaced(WindowID(2), with: new), known: makeWindow(id: 2), displays: [])
    #expect(interpreter.lastFocused == FocusedWindow(id: new.id, kind: new.kind, frame: new.frame))
  }

  @Test func aFocusTylerAskedForIsExpectedOnTheNewTab() {
    var interpreter = WindowEventInterpreter()
    interpreter.expectFocus(of: WindowID(2))
    _ = interpreter.intents(
      for: .replaced(WindowID(2), with: makeWindow(id: 9)), known: makeWindow(id: 2),
      displays: [])
    #expect(interpreter.expectedFocus == [WindowID(9)])
  }

  @Test func aClosedShownTabReplacedFirstLeavesNoClosedFocus() {
    var interpreter = WindowEventInterpreter()
    _ = interpreter.intents(for: .focused(WindowID(2)), known: makeWindow(id: 2), displays: [])
    let intents = interpreter.intents(
      for: .replaced(WindowID(2), with: makeWindow(id: 9)), known: makeWindow(id: 2),
      displays: [])
    #expect(!intents.contains { if case .closedWithFocus = $0 { true } else { false } })
    #expect(interpreter.closedFocus == nil)
  }

  @Test func aWindowJoiningATabGroupIsForgottenWithoutAClose() {
    var interpreter = WindowEventInterpreter()
    _ = interpreter.intents(for: .focused(WindowID(2)), known: makeWindow(id: 2), displays: [])
    interpreter.expectFocus(of: WindowID(2))
    let intents = interpreter.intents(
      for: .tabbed(WindowID(2)), known: makeWindow(id: 2), displays: [])
    #expect(intents == [.tabbed(WindowID(2)), .listsMayHaveChanged])
    #expect(interpreter.lastFocused == nil)
    #expect(interpreter.expectedFocus.isEmpty)
    #expect(interpreter.closedFocus == nil)
  }
}
