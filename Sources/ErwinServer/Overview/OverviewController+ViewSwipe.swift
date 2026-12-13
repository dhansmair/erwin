import CoreGraphics
import ErwinCore

/// A sideways swipe in the overview on the vertical axis scrolls the view of the card with the
/// border, as the same swipe does outside the overview: the card's windows slide under the border,
/// and on release the workspace's view is set where they settle.
extension OverviewController {
  /// Whether a sideways swipe at `location` has a view to scroll: the card with the border on the
  /// display under it, the selected one or else the current one, shows its strip whole.
  func borderedCardScrolls(at location: CGPoint, selection: OverviewSelection, model: Model)
    -> Bool
  {
    guard let card = bordered(at: location, selection: selection, model: model),
      let display = context.display(for: model.rows.entries[card.position].key)
    else { return false }
    let row = model.rows[card.position]
    let layout = OverviewLayout(
      display: display, count: row.count, style: OverviewStyle(context.config))
    return layout.showsWhole(row[card.index])
  }

  /// No swipe if sideways swipes are off or the bordered card's view has nowhere to go.
  func beginViewSwipe(
    at location: CGPoint, selection: OverviewSelection, model: Model
  ) -> OverviewViewSwipe? {
    guard context.config.gestures.swipe,
      let card = bordered(at: location, selection: selection, model: model)
    else { return nil }
    let key = model.rows.entries[card.position].key
    let row = model.rows[card.position]
    guard let display = context.display(for: key),
      let scroll = ViewScroll(
        views: row[card.index].views(in: display.visibleFrame, gaps: context.gaps), on: display)
    else { return nil }
    return OverviewViewSwipe(display: key, number: row.number(at: card.index), scroll: scroll)
  }

  func moveViewSwipe(_ swipe: inout OverviewViewSwipe, travel: Double) -> Effect {
    swipe.move(travel: travel, distance: context.config.gestures.swipeDistance)
    return .stepOverview(.scrollCard(swipe.number, offset: swipe.offset, isSettling: false))
  }

  /// The fingers lifted: the card's windows settle on a view, which becomes the workspace's;
  /// on the current workspace its windows move there behind the overview. The selection stays.
  func endViewSwipe(_ swipe: OverviewViewSwipe, velocity: Double, model: inout Model) -> Decision {
    let view = swipe.end(velocity: velocity, distance: context.config.gestures.swipeDistance)
    let settle = Effect.stepOverview(
      .scrollCard(swipe.number, offset: view.offset, isSettling: true))
    guard !view.isCurrent, let location = model.rows.location(ofNumber: swipe.number) else {
      return Decision(effects: [settle])
    }
    model.rows[location.position][location.index].scroll(to: view.anchor)
    let isInView = location.index == model.rows[location.position].currentIndex
    return Decision(
      "scrolled the view of workspace \(swipe.number)",
      effects: [settle] + (isInView ? [.reconcile(displays: [swipe.display])] : []))
  }

  /// The card's windows go back to where they were when the swipe began.
  func abandonViewSwipe(_ swipe: OverviewViewSwipe) -> Effect {
    .stepOverview(.scrollCard(swipe.number, offset: swipe.startOffset, isSettling: true))
  }

  /// The display under `location`, and on it the selected card if it is there, else the current
  /// one, as a swipe along the workspaces starts from.
  private func bordered(
    at location: CGPoint, selection: OverviewSelection, model: Model
  ) -> (position: Int, index: Int)? {
    guard let position = model.displayPosition(under: location, in: context) else { return nil }
    let row = model.rows[position]
    let selected = selection.selected.flatMap { row.index(ofNumber: $0) }
    return (position, selected ?? row.currentIndex)
  }
}
