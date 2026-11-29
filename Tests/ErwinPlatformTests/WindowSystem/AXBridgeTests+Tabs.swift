import ApplicationServices
import ErwinCore
import Testing

@testable import ErwinPlatform

@Suite("AXBridge: tab counts")
struct AXBridgeTabsTests {
  @Test func aNativeTabBarCountsItsTabs() {
    let accessibility = FakeAXClient()
    accessibility.addWindow(id: 1, frame: CGRect(x: 0, y: 0, width: 800, height: 600), in: 100)
    accessibility.setTabs(1, 3)
    #expect(AXBridge(client: accessibility).tabCount(of: accessibility.element(of: 1)) == 3)
  }

  @Test func aTabViewIsNoTabGroupAsInASettingsWindow() {
    let accessibility = FakeAXClient()
    accessibility.addWindow(id: 1, frame: CGRect(x: 0, y: 0, width: 440, height: 680), in: 100)
    accessibility.showTabView(in: 1, panes: 2)
    #expect(AXBridge(client: accessibility).tabCount(of: accessibility.element(of: 1)) == 1)
  }
}
