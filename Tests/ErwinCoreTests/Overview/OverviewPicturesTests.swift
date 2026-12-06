import Testing

@testable import ErwinCore

@Suite("OverviewPictures")
struct OverviewPicturesTests {
  @Test(arguments: OverviewPictures.allCases)
  func withThePermissionItShowsWhatIsAskedFor(pictures: OverviewPictures) {
    #expect(pictures.permitted(true) == pictures)
  }

  @Test(arguments: OverviewPictures.allCases)
  func withoutThePermissionItShowsOutlines(pictures: OverviewPictures) {
    #expect(pictures.permitted(false) == .outlines)
  }

  @Test(arguments: [(OverviewPictures.live, true), (.still, true), (.outlines, false)])
  func onlyPicturesWantThePermission(pictures: OverviewPictures, wantsPermission: Bool) {
    #expect(pictures.wantsPermission == wantsPermission)
  }
}
