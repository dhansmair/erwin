import ApplicationServices
import Testing
import TylerCore
import TylerServer
import TylerTestSupport

@testable import TylerPlatform

/// Reading which tab a window shows, and showing another by pressing its tab button.
@Suite("MacWindowSystem: selecting a tab")
@MainActor
struct MacWindowSystemSelectTabTests {
  private let harness = WindowSystemHarness()
  private var accessibility: FakeAXClient { harness.accessibility }

  /// Window 1 shows the second of three tabs; window 2 has none.
  private func started() async -> WindowSystemHarness {
    harness.addApp(100, windows: [1, 2])
    accessibility.setTabs(1, 3)
    accessibility.selectTab(1, of: 1)
    await harness.start()
    _ = await harness.takeEvents()
    return harness
  }

  @Test func theShownTabsPositionIsRead() async {
    let harness = await started()
    #expect(harness.windowSystem.tabs(of: WindowID(1)) == TabPosition(index: 1, count: 3))
  }

  @Test func aWindowWithoutTabsHasNoPosition() async {
    let harness = await started()
    #expect(harness.windowSystem.tabs(of: WindowID(2)) == nil)
  }

  @Test func aTabViewHasNoPosition() async {
    let harness = await started()
    accessibility.showTabView(in: 2, panes: 3)
    #expect(harness.windowSystem.tabs(of: WindowID(2)) == nil)
  }

  @Test func anUnknownWindowHasNoPosition() async {
    let harness = await started()
    #expect(harness.windowSystem.tabs(of: WindowID(9)) == nil)
  }

  @Test func selectingATabPressesItsButton() async throws {
    let harness = await started()
    try harness.windowSystem.selectTab(2, of: WindowID(1))
    #expect(accessibility.calls(on: 1) == [.pressTab(2)])
  }

  @Test func aStaleTabButtonIsRefusedWithoutForgettingTheWindow() async {
    let harness = await started()
    accessibility.makeTabButtonsStale(of: 1)
    #expect(throws: WindowSystemError.self) {
      try harness.windowSystem.selectTab(2, of: WindowID(1))
    }
    #expect(harness.windowSystem.snapshot().map(\.id.rawValue) == [1, 2])
  }

  @Test func aPausedAppIsAskedNothing() async {
    let harness = await started()
    accessibility.answer(.cannotComplete, fromApp: 100)
    #expect(throws: WindowSystemError.self) { try harness.windowSystem.focus(WindowID(1)) }
    accessibility.answer(nil, fromApp: 100)
    #expect(harness.windowSystem.tabs(of: WindowID(1)) == nil)
    #expect(throws: WindowSystemError.self) {
      try harness.windowSystem.selectTab(2, of: WindowID(1))
    }
    #expect(!accessibility.calls(on: 1).contains(.pressTab(2)))
  }

  @Test func aTabPastTheGroupIsRefused() async {
    let harness = await started()
    #expect(throws: WindowSystemError.self) {
      try harness.windowSystem.selectTab(3, of: WindowID(1))
    }
    #expect(accessibility.calls(on: 1).isEmpty)
  }
}
