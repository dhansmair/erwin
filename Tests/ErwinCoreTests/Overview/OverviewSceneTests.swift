import CoreGraphics
import Testing

@testable import ErwinCore

/// Two displays side by side, 1000 × 600 each: the laptop (workspaces 1 and 2) and the external
/// display (3 and 4). Workspace 1 holds windows 1 and 2 and the floating window 8; workspace 2
/// holds window 3 and the floating window 9 (parked); workspace 3 holds the strip 4, 5, 6, 7, of
/// which 4 and 5 are in view.
@Suite("OverviewScene")
struct OverviewSceneTests {
  private let laptop = DisplayInfo(
    id: 1, key: DisplayKey("laptop"), frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 25, width: 1000, height: 575))
  private let external = DisplayInfo(
    id: 2, key: DisplayKey("external"), frame: CGRect(x: 1000, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 1000, y: 25, width: 1000, height: 575))
  private let gaps = LayoutGaps()
  private let floatingNow = CGRect(x: 300, y: 200, width: 200, height: 150)
  private let floatingWhenParked = CGRect(x: 100, y: 100, width: 300, height: 200)

  private var rows: DisplayRows {
    var rows = DisplayRows(keys: [laptop.key, external.key], configured: [[1, 2], [3, 4]])
    rows[0][0].sync(eligible: ids(1, 2, 8))
    rows[0][0].float(WindowID(8))
    rows[0][1].sync(eligible: ids(3, 9))
    rows[0][1].float(WindowID(9))
    rows[0][1].rememberFloatingFrames([Placement(id: WindowID(9), frame: floatingWhenParked)])
    var strip = Workspace(layout: .strip)
    for value in UInt32(4)...7 { strip.append(WindowID(value)) }
    strip.setFocus(WindowID(4))
    rows[1][0] = strip
    return rows
  }

  private func scene(
    connected: [DisplayInfo]? = nil, style: OverviewStyle = OverviewStyle()
  ) -> OverviewScene {
    OverviewScene(
      rows: rows, displays: DisplayArrangement.sided(connected ?? [laptop, external]), gaps: gaps,
      style: style, stackingOrder: [], windows: window(withID:))
  }

  /// Window 8 is where `floatingNow` has it; each window's app's process is 100 more than its
  /// number.
  private func window(withID windowID: WindowID) -> WindowInfo? {
    WindowInfo(
      id: windowID, processID: Int32(windowID.rawValue) + 100, appName: "App",
      frame: windowID == WindowID(8) ? floatingNow : .zero)
  }

  private func card(_ number: Int) throws -> OverviewScene.Card {
    try #require(scene().rows.flatMap(\.cards).first { $0.number == number })
  }

  @Test func eachConnectedDisplayShowsItsRowOfWorkspaces() {
    let scene = scene()
    #expect(scene.rows.map(\.display.key) == [laptop.key, external.key])
    #expect(scene.rows.map { $0.cards.map(\.number) } == [[1, 2], [3, 4]])
    #expect(scene.rows.map { $0.cards.map(\.isCurrent) } == [[true, false], [true, false]])
  }

  @Test func aCardIsLabelledWithItsWorkspacesNameOrElseItsNumber() {
    let scene = scene(style: OverviewStyle(names: [2: "Mail", 3: "📬"]))
    #expect(scene.rows.map { $0.cards.map(\.label) } == [["1", "Mail"], ["📬", "4"]])
  }

  @Test func aDisplayNotConnectedIsLeftOut() {
    #expect(scene(connected: [laptop]).rows.map(\.display.key) == [laptop.key])
  }

  @Test func windowsInViewShowAtTheirSlotsThenTheFloatingOnesWhereTheyAre() throws {
    let card = try card(1)
    let slots = rows[0][0].placements(on: laptop, gaps: gaps)
    #expect(card.windows.map(\.id) == ids(1, 2, 8))
    #expect(Array(card.windows.prefix(2).map(\.frame)) == slots.map(\.frame))
    #expect(card.windows.last?.frame == floatingNow)
  }

  @Test func aParkedWorkspacesWindowsShowAtTheirSlotsNotWhereTheyWait() throws {
    let card = try card(2)
    #expect(card.windows.map(\.id) == ids(3, 9))
    let window = try #require(card.windows.first)
    #expect(laptop.visibleFrame.contains(window.frame))
    #expect(window.frame == rows[0][1].placements(on: laptop, gaps: gaps).first?.frame)
    #expect(card.windows.last?.frame == floatingWhenParked)
  }

  @Test func aStripShowsOnlyTheWindowsInView() throws {
    #expect(try card(3).windows.map(\.id) == ids(4, 5))
  }

  @Test func anEmptyWorkspaceHasACardWithoutWindows() throws {
    #expect(try card(4).windows.isEmpty)
  }

  @Test func windowsAreDrawnInTheirCardAndLoosenedThere() throws {
    let card = try card(1)
    for window in card.windows {
      #expect(card.frame.insetBy(dx: -0.001, dy: -0.001).contains(window.miniature))
      #expect(window.resting.width < window.miniature.width)
    }
  }

  @Test func eachWindowCarriesItsAppsProcess() {
    let windows = scene().windows
    #expect(windows.map(\.processID) == windows.map { Int32($0.id.rawValue) + 100 })
  }

  @Test func theCardUnderAPointIsFoundOnEitherDisplay() throws {
    let scene = scene()
    let three = try card(3)
    #expect(scene.card(at: CGPoint(x: three.frame.midX, y: three.frame.midY))?.number == 3)
    #expect(scene.card(at: CGPoint(x: 1, y: 599)) == nil, "the background")
    let overshoot = OverviewStyle.overshoot
    #expect(
      scene.card(at: CGPoint(x: three.frame.maxX + overshoot.width / 2, y: three.frame.minY))?
        .number == 3, "a window overshooting the card")
  }

  /// Six workspaces in a column showing three, workspace 5 current: the column is moved up so 5
  /// is in the middle, and a point finds the card drawn there.
  @Test func inAColumnThatScrollsThePointFindsTheCardDrawnThere() throws {
    var rows = DisplayRows(keys: [laptop.key], configured: [[1, 2, 3, 4, 5, 6]])
    _ = rows[0].select(4)
    let scene = OverviewScene(
      rows: rows, displays: DisplayArrangement.sided([laptop]), gaps: gaps,
      style: OverviewStyle(axis: .vertical, columnLength: 3), stackingOrder: [],
      windows: window(withID:))
    let row = try #require(scene.rows.first)
    let viewport = try #require(row.viewport)
    let five = row.cards[4].frame
    let scroll = row.scroll(at: nil)
    #expect(scroll > 0)
    #expect(scene.card(at: CGPoint(x: five.midX, y: five.midY - scroll))?.number == 5)
    #expect(scene.card(at: CGPoint(x: five.midX, y: five.midY)) == nil, "past the viewport")
    let three = row.cards[2].frame
    #expect(viewport.contains(CGPoint(x: three.midX, y: three.midY)))
    #expect(
      scene.card(at: CGPoint(x: three.midX, y: three.midY))?.number == 6,
      "the column is moved up by three cards: 6 is drawn where 3 is before it moves")
  }
}
