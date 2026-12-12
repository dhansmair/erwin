import Testing

@testable import ErwinCore

@Suite("SlideMode")
struct SlideModeTests {
  @Test(arguments: SlideMode.allCases)
  func withThePermissionItSlidesAsAsked(mode: SlideMode) {
    #expect(mode.resolved(canTakePictures: true) == mode)
  }

  @Test(arguments: SlideMode.allCases)
  func withoutThePermissionTheWindowsSlide(mode: SlideMode) {
    #expect(mode.resolved(canTakePictures: false) == .windows)
  }

  @Test(arguments: [(SlideMode.pictures, true), (.windows, false)])
  func onlyPicturesWantThePermission(mode: SlideMode, wantsPermission: Bool) {
    #expect(mode.wantsPermission == wantsPermission)
  }
}
