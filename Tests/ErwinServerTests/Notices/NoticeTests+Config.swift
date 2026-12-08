import Testing

@testable import ErwinServer

@Suite struct NoticeConfigTests {
  @Test(arguments: ["The file couldn't be opened.", "The file couldn't be opened"])
  func theBodyEndsTheErrorWithOneFullStop(error: String) {
    let notice = Notice.configBroken(
      path: "/test/erwin.toml", error: error, consequence: "Using the defaults.")
    #expect(notice.body == "/test/erwin.toml: The file couldn't be opened. Using the defaults.")
  }
}
