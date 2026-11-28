import Testing
import TylerCore
import TylerTestSupport

@testable import TylerServer

/// The tab shown in a tab group's place, and a window joining a tab group.
@Suite("WindowRegistry: tabs")
struct WindowRegistryTabsTests {
  private func registry(focused: UInt32? = nil) -> WindowRegistry {
    var registry = WindowRegistry()
    registry.replaceAll([makeWindow(id: 1), makeWindow(id: 2), makeWindow(id: 3)])
    if let focused { registry.apply(.focused(WindowID(focused))) }
    return registry
  }

  @Test func theShownTabTakesTheOldOnesPlaceInTheOrder() {
    var registry = registry()
    registry.apply(.replaced(WindowID(2), with: makeWindow(id: 9)))
    #expect(registry.windows.map(\.id) == ids(1, 9, 3))
    #expect(registry.window(withID: WindowID(2)) == nil)
  }

  @Test func theFocusGoesWithIt() {
    var registry = registry(focused: 2)
    registry.apply(.replaced(WindowID(2), with: makeWindow(id: 9)))
    #expect(registry.focusedID == WindowID(9))
  }

  @Test func theFocusElsewhereStays() {
    var registry = registry(focused: 1)
    registry.apply(.replaced(WindowID(2), with: makeWindow(id: 9)))
    #expect(registry.focusedID == WindowID(1))
  }

  @Test func aReplacementOfAWindowItDoesntKnowAddsTheNewOne() {
    var registry = registry()
    registry.apply(.replaced(WindowID(7), with: makeWindow(id: 9)))
    #expect(registry.windows.map(\.id) == ids(1, 2, 3, 9))
  }

  @Test func aWindowJoiningATabGroupIsGone() {
    var registry = registry(focused: 2)
    registry.apply(.tabbed(WindowID(2)))
    #expect(registry.windows.map(\.id) == ids(1, 3))
    #expect(registry.focusedID == nil)
  }

  @Test(arguments: [
    WindowEvent.replaced(WindowID(1), with: makeWindow(id: 9)), .tabbed(WindowID(1)),
  ])
  func theWindowKnownBeforeIsTheOneLeaving(event: WindowEvent) {
    #expect(registry().window(before: event) == makeWindow(id: 1))
  }

  private func ids(_ values: UInt32...) -> [WindowID] { values.map(WindowID.init) }
}
