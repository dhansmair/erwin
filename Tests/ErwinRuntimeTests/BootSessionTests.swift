import Foundation
import Testing

@testable import ErwinRuntime

@Suite("Boot session")
struct BootSessionTests {
  @Test func theBootHasAnIDThatHolds() throws {
    let session = try #require(BootSession.current())
    #expect(UUID(uuidString: session) != nil)
    #expect(BootSession.current() == session)
  }
}
