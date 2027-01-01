import CoreGraphics

/// What the overview shows: each connected display's row of workspaces as cards, with every
/// window that can be seen at the frame it has when its workspace is in view. Parked workspaces
/// show their windows in their slots, not where they wait.
package struct OverviewScene: Equatable, Sendable {
  package struct Window: Equatable, Sendable {
    package let id: WindowID
    /// Its app's, for the app's icon on its outline; nil if erwind doesn't know the window.
    package let processID: Int32?
    /// Where the window is when its workspace is in view: the size its picture is taken at.
    package let frame: CGRect
    /// The window in its card, as it is on the display.
    package let miniature: CGRect
    /// Where the window rests in its card once the overview is shown (`OverviewCascade`).
    package let resting: CGRect
  }

  package struct Card: Equatable, Sendable {
    package let number: Int
    /// What it is called on screen: its name, or else its number.
    package let label: String
    package let isCurrent: Bool
    /// The workspace's view: where the border goes.
    package let frame: CGRect
    /// Where its windows are drawn across: wider than `frame` for a workspace with a view on the
    /// vertical axis, whose windows out of view lie beside it.
    package let reach: CGRect
    /// Where the view of a card that reaches past its frame is, in points from the first one
    /// (`Workspace.View.offset`): a swipe that scrolls it says where it goes from here.
    package let viewOffset: CGFloat
    /// From the bottom up, as the window server stacks them. The windows it doesn't list lie
    /// beneath all the others, among themselves the tiled ones in list order, then the floating
    /// ones.
    package let windows: [Window]

    /// `label` nil is the number, and `reach` nil is `frame`: the windows stay within the card.
    package init(
      number: Int, label: String? = nil, isCurrent: Bool, frame: CGRect, reach: CGRect? = nil,
      viewOffset: CGFloat = 0, windows: [Window]
    ) {
      self.number = number
      self.label = label ?? "\(number)"
      self.isCurrent = isCurrent
      self.frame = frame
      self.reach = reach ?? frame
      self.viewOffset = viewOffset
      self.windows = windows
    }
  }

  /// One display's row of workspaces.
  package struct Row: Equatable, Sendable {
    package let display: DisplayInfo
    package let cards: [Card]
    /// The cards of each line, top to bottom (`OverviewLayout.lines`).
    package let lines: [Range<Int>]
    /// Which way the lines run: across, or on the vertical axis down the one column.
    package let axis: WorkspaceAxis
    /// How far beside its card a strip's windows reach (`OverviewLayout.reach`).
    package let reach: CGFloat
    private let columnScroll: OverviewColumnScroll

    /// `lines` nil puts every card on one line.
    package init(
      display: DisplayInfo, cards: [Card], lines: [Range<Int>]? = nil,
      axis: WorkspaceAxis = .horizontal, reach: CGFloat = 0,
      columnScroll: OverviewColumnScroll = OverviewColumnScroll()
    ) {
      self.display = display
      self.cards = cards
      self.lines = lines ?? (cards.isEmpty ? [] : [0..<cards.count])
      self.axis = axis
      self.reach = reach
      self.columnScroll = columnScroll
    }

    /// Where the card of workspace `number` is along the row, in cards; nil if it has none.
    package func position(ofCard number: Int) -> Double? {
      cards.firstIndex { $0.number == number }.map(Double.init)
    }

    /// What a column that scrolls is seen through, in Accessibility coordinates; nil when every
    /// card is in view.
    package var viewport: CGRect? { columnScroll.viewport }

    /// How far the cards are moved up with the border at `position` along the row, in cards; nil
    /// is the current card.
    package func scroll(at position: Double?) -> CGFloat {
      columnScroll.offset(at: position ?? Double(currentIndex))
    }

    /// The scroll to close into the card at `index` with: `scroll` if it is in view there.
    package func scroll(showing index: Int, from scroll: CGFloat) -> CGFloat {
      columnScroll.offset(showing: index, from: scroll)
    }
  }

  package let rows: [Row]
  package let style: OverviewStyle

  /// `displays` are the connected ones; a row whose display isn't among them is left out.
  /// `windows` gives each window as it is now: its frame, for the floating windows of workspaces
  /// in view, and its app's process. `stackingOrder` is the window server's, front to back.
  package init(
    rows: DisplayRows, displays: [DisplayInfo], gaps: LayoutGaps, style: OverviewStyle,
    stackingOrder: [WindowID], windows: (WindowID) -> WindowInfo?
  ) {
    self.style = style
    let depths = Dictionary(
      stackingOrder.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
    let builder = Builder(displays: displays, gaps: gaps, style: style, depths: depths)
    self.rows = rows.entries.compactMap { entry in
      displays.first { $0.key == entry.key }.map { display in
        builder.row(entry.row, on: display, windows: windows)
      }
    }
  }

  /// Every window shown, on every card.
  package var windows: [Window] {
    rows.flatMap { $0.cards.flatMap(\.windows) }
  }

  /// The card drawn under `point`, in Accessibility coordinates, or under its windows beside it or
  /// overshooting it. A column that scrolls is drawn at its current card's scroll, and shows nothing
  /// past its viewport.
  package func card(at point: CGPoint) -> Card? {
    let overshoot = OverviewStyle.overshoot
    for row in rows where row.viewport?.contains(point) ?? true {
      let unscrolled = CGPoint(x: point.x, y: point.y + row.scroll(at: nil))
      if let card = row.cards.first(where: {
        $0.reach.insetBy(dx: -overshoot.width, dy: -overshoot.height).contains(unscrolled)
      }) {
        return card
      }
    }
    return nil
  }

  private struct Builder {
    let displays: [DisplayInfo]
    let gaps: LayoutGaps
    let style: OverviewStyle
    /// How far from the front each window the window server lists is.
    let depths: [WindowID: Int]

    func row(
      _ row: WorkspaceRow, on display: DisplayInfo, windows info: (WindowID) -> WindowInfo?
    ) -> Row {
      let layout = OverviewLayout(display: display, count: row.count, style: style)
      let cascade = OverviewCascade(layout: layout)
      let cards = zip(row.indices, layout.cards).map { index, frame in
        let number = row.number(at: index)
        let isCurrent = index == row.currentIndex
        let reachesOut = layout.showsWhole(row[index])
        let placements = stacked(
          placements(
            of: row[index], isCurrent: isCurrent, on: display, reachingOut: reachesOut,
            current: { info($0)?.frame }))
        let miniatures = placements.map { layout.miniature(of: $0.frame, in: frame) }
        let resting = cascade.restingFrames(of: miniatures, in: frame, reachesOut: reachesOut)
        let windows = placements.indices.map { place in
          Window(
            id: placements[place].id, processID: info(placements[place].id)?.processID,
            frame: placements[place].frame, miniature: miniatures[place],
            resting: resting[place])
        }
        return Card(
          number: number, label: style.label(ofWorkspace: number), isCurrent: isCurrent,
          frame: frame,
          reach: reachesOut ? frame.insetBy(dx: -layout.reach, dy: 0) : nil,
          viewOffset: reachesOut ? viewOffset(of: row[index], on: display) : 0, windows: windows)
      }
      return Row(
        display: display, cards: cards, lines: layout.lines, axis: style.axis,
        reach: layout.reach, columnScroll: layout.columnScroll)
    }

    private func viewOffset(of workspace: Workspace, on display: DisplayInfo) -> CGFloat {
      workspace.views(in: display.visibleFrame, gaps: gaps).first(where: \.isCurrent)?.offset ?? 0
    }

    /// Back to front; the unlisted beneath, in the order they came.
    private func stacked(_ windows: [Placement]) -> [Placement] {
      windows.enumerated().sorted { lower, upper in
        let lowerDepth = depths[lower.element.id] ?? Int.max
        let upperDepth = depths[upper.element.id] ?? Int.max
        return lowerDepth == upperDepth ? lower.offset < upper.offset : lowerDepth > upperDepth
      }.map(\.element)
    }

    /// The tiled windows in their slots, those out of view too where the card `reachesOut`, then
    /// the floating ones.
    private func placements(
      of workspace: Workspace, isCurrent: Bool, on display: DisplayInfo, reachingOut: Bool,
      current: (WindowID) -> CGRect?
    ) -> [Placement] {
      let tiled =
        reachingOut
        ? workspace.arrangement(in: display.visibleFrame, gaps: gaps)
        : workspace.placements(on: display, gaps: gaps)
      return tiled
        + workspace.shownFloatingPlacements(
          isInView: isCurrent, on: display, among: displays, current: current)
    }
  }
}
