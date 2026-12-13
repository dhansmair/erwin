import CoreGraphics
import Testing

@testable import ErwinCore

/// One display, 1800 × 1169, with workspace 1 a strip of four half-width columns (1 and 2 in
/// view, 3 and 4 to the right) and workspace 2 tall with windows 5 and 6.
@Suite("OverviewScene: strip")
struct OverviewSceneStripTests {
  private let laptop = DisplayInfo(
    id: 1, key: DisplayKey("laptop"), frame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
    visibleFrame: CGRect(x: 0, y: 38, width: 1800, height: 1131))

  private var rows: DisplayRows {
    var rows = DisplayRows(keys: [laptop.key], configured: [[1, 2]])
    var strip = Workspace(layout: .strip)
    for value in UInt32(1)...4 { strip.append(WindowID(value)) }
    strip.setFocus(WindowID(1))
    rows[0][0] = strip
    rows[0][1].sync(eligible: [WindowID(5), WindowID(6)])
    return rows
  }

  private func scene(axis: WorkspaceAxis) -> OverviewScene {
    OverviewScene(
      rows: rows, displays: [laptop], gaps: LayoutGaps(), style: OverviewStyle(axis: axis),
      stackingOrder: [], windows: { _ in nil })
  }

  private func card(_ number: Int, axis: WorkspaceAxis = .vertical) throws -> OverviewScene.Card {
    try #require(scene(axis: axis).rows.flatMap(\.cards).first { $0.number == number })
  }

  @Test func onTheVerticalAxisAStripCardShowsItsWindowsOutOfViewBesideIt() throws {
    let card = try card(1)
    #expect(card.windows.map(\.id.rawValue).sorted() == [1, 2, 3, 4])
    let byID = Dictionary(uniqueKeysWithValues: card.windows.map { ($0.id.rawValue, $0) })
    let inView = try [#require(byID[1]), #require(byID[2])]
    let outOfView = try [#require(byID[3]), #require(byID[4])]
    for window in inView { #expect(card.frame.insetBy(dx: -1, dy: -1).contains(window.miniature)) }
    for window in outOfView { #expect(window.miniature.minX >= card.frame.maxX - 1) }
    #expect(outOfView[0].miniature.maxX <= outOfView[1].miniature.minX + 1)
    #expect(card.reach.width > card.frame.width)
    #expect(abs(card.reach.midX - card.frame.midX) < 0.001)
  }

  @Test func aStripWindowRestsWhereItIsAcrossSoAScrollMovesItAsItWillRest() throws {
    for window in try card(1).windows {
      #expect(abs(window.resting.midX - window.miniature.midX) < 0.001)
      #expect(window.resting.width < window.miniature.width)
    }
  }

  @Test func onTheHorizontalAxisAStripCardShowsOnlyItsView() throws {
    let card = try card(1, axis: .horizontal)
    #expect(card.windows.map(\.id.rawValue).sorted() == [1, 2])
    #expect(card.reach == card.frame)
  }

  @Test func aCardWithoutAViewStaysWithinItself() throws {
    let card = try card(2)
    #expect(card.reach == card.frame)
    #expect(card.windows.count == 2)
    for window in card.windows { #expect(card.frame.contains(window.resting)) }
  }

  @Test func aClickOnAWindowOutOfViewPicksItsWorkspace() throws {
    let card = try card(1)
    let outOfView = try #require(card.windows.first { $0.id == WindowID(3) })
    let point = CGPoint(x: outOfView.resting.midX, y: outOfView.resting.midY)
    #expect(!card.frame.contains(point))
    #expect(scene(axis: .vertical).card(at: point)?.number == 1)
  }
}
