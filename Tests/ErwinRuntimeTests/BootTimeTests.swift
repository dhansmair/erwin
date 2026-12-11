import Foundation
import Testing

@testable import ErwinRuntime

@Suite("Boot time")
struct BootTimeTests {
  @Test func theMacBootedBeforeNowAndTheReadingHolds() throws {
    let bootedAt = try #require(BootTime.current())
    #expect(bootedAt < Date())
    let again = try #require(BootTime.current())
    #expect(abs(again.timeIntervalSince(bootedAt)) < 1)
  }
}
