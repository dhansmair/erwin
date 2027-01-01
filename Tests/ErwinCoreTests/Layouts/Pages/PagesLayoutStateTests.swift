import Foundation
import Testing

@testable import ErwinCore

/// Opening and closing on pages, as `devdocs/workspace-model.md` describes them.
@Suite("Pages: opening and closing")
struct PagesLayoutStateTests {
  // MARK: - Opening

  @Test(arguments: [
    (1, "A"), (2, "A B"), (3, "A B/C"), (4, "A/B C/D"), (5, "A/B C/D │ E"),
    (8, "A/B C/D │ E/F G/H"),
  ])
  func windowsOpenedOneAfterTheOtherFillPages(count: Int, picture: String) {
    #expect(PagesSketch(opening: count).picture == picture)
  }

  @Test(arguments: [
    (1, "A"), (2, "A B"), (3, "A B/C"), (4, "A B/C/D"), (5, "A/B C/D/E"), (6, "A/B/C D/E/F"),
    (7, "A B/C/D E/F/G"), (9, "A/B/C D/E/F G/H/I"), (10, "A/B/C D/E/F G/H/I │ J"),
  ])
  func threeRowsAndColumnsFillTheRowsFirst(count: Int, picture: String) {
    let sketch = PagesSketch(opening: count, limits: PageLimits(rows: 3, columns: 3))
    #expect(sketch.picture == picture)
  }

  /// As after a reboot, which drops the places and keeps the list.
  @Test func aListWithoutPlacesFillsPagesUnderTheLimitsItGets() {
    let windows = windowIDs(count: 3)
    var state = PagesLayoutState()
    state.setLimits(PageLimits(rows: 1, columns: 3), for: windows)
    #expect(state.shape.pages.map { $0.map(\.heights.count) } == [[1, 1, 1]])
  }

  @Test func aWindowOpensAfterAFullPageAlsoInAListWithoutPlaces() {
    #expect(PagesLayoutState().openingIndex(at: 2, in: windowIDs(count: 4)) == 4)
  }

  @Test func aWindowGoesUnderTheOneInUseWhicheverColumnThatIsIn() {
    var sketch = PagesSketch(opening: 2)
    sketch.focus("A")
    sketch.open()
    #expect(sketch.picture == "A/C B")
  }

  @Test func aCrowdedColumnPassesAWindowToTheRightWhenTheLeftHasNoRoom() {
    var sketch = PagesSketch(opening: 2)
    sketch.focus("A")
    sketch.open()
    sketch.focus("A")
    sketch.open()
    #expect(sketch.picture == "A/D C/B")
  }

  @Test func onAFullPageAWindowGetsAPageOfItsOwnRightAfter() {
    var sketch = PagesSketch(opening: 5)
    sketch.focus("B")
    sketch.open()
    #expect(sketch.picture == "A/B C/D │ F │ E")
  }

  @Test func aPageWithRoomTakesAWindow() {
    var sketch = PagesSketch(opening: 5)
    sketch.open()
    #expect(sketch.picture == "A/B C/D │ E F")
  }

  // MARK: - A place of its own in the list

  @Test func aWindowPutInsideAFullPageMakesAColumnHigher() {
    var sketch = PagesSketch(opening: 4)
    sketch.put("X", at: 3)
    #expect(sketch.picture == "A/B C/X/D")
  }

  @Test(arguments: [(0, "X │ A/B C/D"), (4, "A/B C/D │ X")])
  func aWindowPutAtAnEndOfAFullPageGetsAPage(index: Int, picture: String) {
    var sketch = PagesSketch(opening: 4)
    sketch.put("X", at: index)
    #expect(sketch.picture == picture)
  }

  @Test func aWindowPutBetweenTwoPagesJoinsTheEarlierOne() {
    var sketch = PagesSketch(opening: 5)
    sketch.close("A")
    sketch.put("X", at: 3)
    #expect(sketch.picture == "B/C D/X │ E")
  }

  // MARK: - Closing

  @Test(arguments: ["A", "B", "C"] as [Character])
  func aStackGivesUpAWindowSoThePageKeepsItsColumns(letter: Character) {
    var sketch = PagesSketch(opening: 3)
    sketch.close(letter)
    #expect(sketch.pages.map { $0.map(\.count) } == [[1, 1]])
  }

  @Test func theOthersStayInTheirColumnsIfThoseAreEnough() {
    var sketch = PagesSketch(opening: 4)
    sketch.close("A")
    #expect(sketch.picture == "B C/D")
  }

  @Test func aWindowAloneTakesItsPageWithIt() {
    var sketch = PagesSketch(opening: 5)
    sketch.close()
    #expect(sketch.picture == "A/B C/D")
  }

  @Test func closingTheWindowThatMovedOthersPutsThemBack() {
    var sketch = PagesSketch(opening: 3)
    sketch.open()
    #expect(sketch.picture == "A/B C/D")
    sketch.close()
    #expect(sketch.picture == "A B/C", "not A/B C")
  }

  @Test func aPageThatChangedSinceIsNotPutBack() {
    var sketch = PagesSketch(opening: 4)
    sketch.swap("A", "B")
    sketch.close("D")
    #expect(sketch.picture == "B/A C")
  }

  @Test func anotherTabShownChangesNoPage() {
    var sketch = PagesSketch(opening: 4)
    sketch.replace("A", with: "T")
    sketch.close("D")
    #expect(sketch.picture == "T B/C")
    sketch = PagesSketch(opening: 4)
    sketch.replace("D", with: "T")
    sketch.close("T")
    #expect(sketch.picture == "A B/C")
  }

  // MARK: - Sizes

  @Test func aWindowTakesTheHeightOfTheOneAboveAndGivesItBack() {
    var sketch = PagesSketch(opening: 3)
    sketch.resize(page: 0, to: ColumnWeights(columns: [3, 1], rows: [[1], [1, 4]]))
    let before = sketch
    sketch.focus("A")
    sketch.open()
    #expect(sketch.state.shape.pages[0].map(\.width) == [3, 1])
    #expect(sketch.state.shape.pages[0].map(\.heights) == [[1, 1], [1, 4]])
    sketch.close()
    #expect(sketch.state.shape == before.state.shape)
  }

  @Test func sizesBelongToThePlaces() {
    var sketch = PagesSketch(opening: 3)
    sketch.resize(page: 0, to: ColumnWeights(columns: [3, 1]))
    sketch.close("A")
    #expect(sketch.picture == "B C")
    #expect(sketch.state.shape.pages[0].map(\.width) == [3, 1], "B is as wide as A was")
  }

  // MARK: - Limits

  @Test func fewerColumnsPutTheLastUnderTheOneBefore() {
    var sketch = PagesSketch(opening: 5, limits: PageLimits(rows: 1, columns: 3))
    #expect(sketch.picture == "A B C │ D E")
    sketch.setLimits(PageLimits(rows: 1, columns: 2))
    #expect(sketch.picture == "A B/C │ D E")
  }

  @Test func newLimitsForgetThePagesAsTheyWere() {
    var sketch = PagesSketch(opening: 4)
    sketch.setLimits(PageLimits(rows: 3, columns: 2))
    sketch.close()
    #expect(sketch.picture == "A/B C")
  }

  @Test func withOneColumnAllowedTheSecondWindowStillOpensBeside() {
    var sketch = PagesSketch(opening: 2, limits: PageLimits(minColumns: 1))
    #expect(sketch.picture == "A B")
    sketch.open()
    sketch.close("A")
    #expect(sketch.picture == "B/C", "the others stay in their column")
  }

  @Test func theMinimumIsNeverMoreThanTheMaximum() {
    let sketch = PagesSketch(opening: 3, limits: PageLimits(columns: 2, minColumns: 3))
    #expect(sketch.picture == "A B/C")
  }

  @Test func theSameLimitsForgetNothing() {
    var sketch = PagesSketch(opening: 4)
    sketch.setLimits(PageLimits())
    sketch.close()
    #expect(sketch.picture == "A B/C")
  }

  // MARK: - Saving

  @Test func theStateSurvivesAFile() throws {
    var sketch = PagesSketch(opening: 7, limits: PageLimits(rows: 2, columns: 3))
    sketch.resize(page: 0, to: ColumnWeights(columns: [1.0 / 3, 0.7], rows: [[0.1, 0.2]]))
    let data = try JSONEncoder().encode(sketch.state)
    #expect(try JSONDecoder().decode(PagesLayoutState.self, from: data) == sketch.state)
  }

  /// A file that can't be read loses every workspace.
  @Test func whatWindowsChangedKeepsItsNamesInAFile() throws {
    let data = try JSONEncoder().encode(PagesSketch(opening: 2).state)
    let text = try #require(String(bytes: data, encoding: .utf8))
    for name in ["openings", "opening", "before", "after"] { #expect(text.contains("\"\(name)\"")) }
  }

  @Test func limitsSavedWithoutAMinimumHaveTwo() throws {
    let limits = try JSONDecoder().decode(
      PageLimits.self, from: Data(#"{"rows": 3, "columns": 3}"#.utf8))
    #expect(limits == PageLimits(rows: 3, columns: 3, minColumns: 2))
  }

  @Test func sizesThatCannotShareSpaceAndEmptyPlacesAreMadeGood() throws {
    let text = """
      {"pages": [[], [{"width": 0, "heights": [-1, 2]}, {"width": 1, "heights": []}]]}
      """
    let shape = try JSONDecoder().decode(PagesShape.self, from: Data(text.utf8))
    #expect(shape == PagesShape(pages: [[.init(width: 1, heights: [1, 2])]]))
  }

  @Test func aListWithoutPlacesFillsPages() {
    #expect(
      PagesLayoutState().shape(for: windowIDs(count: 5)) == PagesSketch(opening: 5).state.shape)
  }
}

/// A workspace in `pages` by hand: its list, the shape and the window in use, drawn as
/// `A B/C │ D`, for A beside B above C, and D on a page of its own.
struct PagesSketch: Equatable {
  private(set) var windows: [WindowID] = []
  private(set) var state = PagesLayoutState()
  private(set) var focused: WindowID?

  init(limits: PageLimits = PageLimits()) {
    state.setLimits(limits, for: [])
  }

  /// `A`, `B` and so on opened one after the other.
  init(opening count: Int, limits: PageLimits = PageLimits()) {
    self.init(limits: limits)
    for _ in 0..<count { open() }
  }

  /// The next letter that no window has had.
  private var opened: UInt32 = 0

  mutating func open() {
    opened += 1
    let index = state.openingIndex(at: focusedIndex.map { $0 + 1 } ?? windows.count, in: windows)
    put(WindowID(opened), at: index)
    focused = WindowID(opened)
  }

  mutating func put(_ letter: Character, at index: Int) {
    put(Self.window(letter), at: index)
  }

  private mutating func put(_ window: WindowID, at index: Int) {
    windows.insert(window, at: index)
    state.join(window, in: windows)
  }

  mutating func focus(_ letter: Character) {
    focus(Self.window(letter))
  }

  mutating func focus(_ window: WindowID) {
    focused = window
  }

  /// The window in use, or `letter`. The focus goes to the one that takes its slot.
  mutating func close(_ letter: Character? = nil) {
    guard let window = letter.map(Self.window) ?? focused,
      let index = windows.firstIndex(of: window)
    else { return }
    state.leave(window, from: windows)
    windows.remove(at: index)
    if focused == window {
      focused = windows.isEmpty ? nil : windows[min(index, windows.count - 1)]
    }
  }

  mutating func swap(_ first: Character, _ second: Character) {
    swap(Self.window(first), Self.window(second))
  }

  /// The two trade places in the list.
  mutating func swap(_ first: WindowID, _ second: WindowID) {
    windows = windows.map { $0 == first ? second : $0 == second ? first : $0 }
  }

  mutating func setLimits(_ limits: PageLimits) {
    state.setLimits(limits, for: windows)
  }

  mutating func resize(page: Int, to weights: ColumnWeights) {
    state.resize(page: page, to: weights, for: windows)
  }

  mutating func replace(_ old: Character, with new: Character) {
    windows = windows.map { $0 == Self.window(old) ? Self.window(new) : $0 }
    state.replace(Self.window(old), with: Self.window(new))
  }

  var focusedIndex: Int? {
    focused.flatMap { windows.firstIndex(of: $0) }
  }

  /// Each page's columns of windows.
  var pages: [[[WindowID]]] {
    Pages(windows, shape: state.shape).pages.map { $0.columns.map { $0.rows.map(\.window) } }
  }

  var picture: String {
    pages.map { page in
      page.map { $0.map(Self.letter).joined(separator: "/") }.joined(separator: " ")
    }.joined(separator: " │ ")
  }

  private static func letter(of window: WindowID) -> String {
    String(UnicodeScalar(UInt8(64 + window.rawValue)))
  }

  private static func window(_ letter: Character) -> WindowID {
    WindowID(UInt32(letter.asciiValue ?? 64) - 64)
  }
}
