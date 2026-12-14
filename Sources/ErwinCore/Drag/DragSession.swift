import CoreGraphics

/// A tiled window the user is dragging, and what the preview shows of where it would go: there
/// is always exactly one open slot, the one the window would take. It decides; the caller moves
/// the windows and changes the lists.
package struct DragSession: Equatable, Sendable {
  package let windowID: WindowID
  /// Whether the window changed size, not only place. A resize never moves it to another place.
  package var isResize = false
  /// Where a window dragged by its title bar or its edges was when the drag began.
  package let startFrame: CGRect?
  /// For a drag with the modifier, where it started; `nil` for a window dragged by its title bar
  /// or its edges.
  package var grab: ModifierGrab?
  /// Where in its own display's list the preview shows the window going in; `nil` while it shows
  /// the window in its own place.
  package private(set) var previewPlace: ListPlace?
  /// Where the window would go in on another display, while the pointer is over it; the preview
  /// has made room for it there.
  package private(set) var arrival: Arrival?

  package init(windowID: WindowID, startFrame: CGRect? = nil) {
    self.windowID = windowID
    self.startFrame = startFrame
  }

  /// The place where the window would go in on another display if released at `location`: the
  /// one whose slot is under the pointer (see `Workspace.arrivalPlace`). In a gap, it is the place
  /// the preview shows already, or last. `nil` while the pointer isn't over another display.
  package func arrival(at location: CGPoint, in tiling: TilingSnapshot) -> Arrival? {
    guard let position = tiling.position(under: location),
      position != tiling.rows.location(of: windowID)?.position,
      let display = tiling.display(at: position)
    else { return nil }
    let workspace = tiling.rows[position].current
    let shown = arrival.flatMap { $0.position == position ? $0.place : nil }
    let place =
      workspace.arrivalPlace(of: windowID, at: location, on: display, gaps: tiling.gaps)
      ?? shown ?? ListPlace(index: workspace.count)
    return Arrival(position: position, place: place)
  }

  /// Where on its own display the window goes in if released at `location`: the place whose
  /// slot is under the pointer (see `Workspace.dropPlace`). In a gap, it is the place the
  /// preview shows already. `nil` over its own slot or outside its display's visible area.
  package func place(at location: CGPoint, in tiling: TilingSnapshot) -> ListPlace? {
    guard let position = tiling.onScreenPosition(of: windowID),
      let display = tiling.display(at: position), display.visibleFrame.contains(location)
    else { return nil }
    let workspace = tiling.rows[position].current
    guard
      let place = workspace.dropPlace(
        for: windowID, at: location, on: display, gaps: tiling.gaps)
    else { return previewPlace }
    return place == workspace.place(of: windowID) ? nil : place
  }

  /// Over the window's own display: its windows lay out as if the window were at the place a
  /// release at `location` would put it, leaving its slot open. Returns the windows that move
  /// for that; empty while the place stays the same.
  package mutating func previewMove(
    at location: CGPoint, in tiling: TilingSnapshot
  ) -> [Placement] {
    let target = place(at: location, in: tiling)
    guard target != previewPlace else { return [] }
    return show(in: tiling) { $0.previewPlace = target }
  }

  /// Puts back the windows the move preview moved; the dragged window stays under the pointer.
  package mutating func undoMovePreview(in tiling: TilingSnapshot) -> [Placement] {
    guard previewPlace != nil else { return [] }
    return show(in: tiling) { $0.previewPlace = nil }
  }

  /// Forgets the move preview without moving its windows: the list it was worked out from has
  /// changed (a window closed).
  package mutating func forgetMovePreview() {
    previewPlace = nil
  }

  /// Makes room for the window on another display: the windows of its own display close up as if
  /// it had left, and those of the display under the pointer lay out as if it were in at
  /// `arrival`, leaving its slot open. Returns the windows that move for that; empty if it is
  /// shown already.
  package mutating func preview(_ arrival: Arrival, in tiling: TilingSnapshot) -> [Placement] {
    guard arrival != self.arrival, tiling.onScreenPosition(of: windowID) != nil else {
      return []
    }
    return show(in: tiling) {
      $0.previewPlace = nil
      $0.arrival = arrival
    }
  }

  /// Puts back the windows an arrival preview moved, on both displays; the dragged window stays
  /// under the pointer.
  package mutating func undoArrival(in tiling: TilingSnapshot) -> [Placement] {
    guard arrival != nil else { return [] }
    return show(in: tiling) { $0.arrival = nil }
  }

  /// Away from another display: the windows an arrival preview moved go back, and those of the
  /// window's own display lay out for a release at `location`, as `previewMove` does. Each window
  /// that moves once, where it ends up, for a preview to animate.
  package mutating func previewAway(
    at location: CGPoint, in tiling: TilingSnapshot
  ) -> [Placement] {
    let target = place(at: location, in: tiling)
    return show(in: tiling) {
      $0.arrival = nil
      $0.previewPlace = target
    }
  }

  /// Changes what the preview shows, returning the windows that move for it.
  private mutating func show(
    in tiling: TilingSnapshot, _ change: (inout Self) -> Void
  ) -> [Placement] {
    let before = self
    change(&self)
    let positions = Set(
      [tiling.onScreenPosition(of: windowID), before.arrival?.position, arrival?.position]
        .compactMap { $0 }
    ).sorted()
    let shown = before.shownPlacements(at: positions, in: tiling)
    return shownPlacements(at: positions, in: tiling).filter { !shown.contains($0) }
  }

  /// Where the preview shows the windows of the displays at `positions`, the dragged window left
  /// out: the arrival's display making room for it; its own display closed up while an arrival
  /// shows, laid out for the move preview otherwise; any other as it rests.
  private func shownPlacements(at positions: [Int], in tiling: TilingSnapshot) -> [Placement] {
    let own = tiling.onScreenPosition(of: windowID)
    return positions.flatMap { position -> [Placement] in
      guard let display = tiling.display(at: position) else { return [] }
      var workspace = tiling.rows[position].current
      if let arrival, arrival.position == position {
        workspace = workspace.arriving(windowID, at: arrival.place)
      } else if position == own, arrival != nil {
        workspace.remove(windowID)
      } else if position == own, let previewPlace {
        workspace = workspace.moving(windowID, to: previewPlace)
      }
      return workspace.restingPlacements(on: display, gaps: tiling.gaps).filter {
        $0.id != windowID
      }
    }
  }

  /// Keeps what the arrival preview shows: a drop there leaves the windows where they are.
  package mutating func forgetArrival() {
    arrival = nil
  }

  /// The positions of the displays whose windows `drop` moves: the dragged window's own, the one
  /// it arrives on, and one an arrival preview made room on. Asked before the lists change.
  package func displays(touchedBy drop: DragDrop, in tiling: TilingSnapshot) -> [Int] {
    var positions = Set(tiling.onScreenPosition(of: windowID).map { [$0] } ?? [])
    if case .arrive(let arrival) = drop { positions.insert(arrival.position) }
    if let shown = arrival?.position { positions.insert(shown) }
    return positions.sorted()
  }

  /// What a release at `location` does, the window being at `frame`: it joins another display if
  /// released over one; a resize makes the layout follow the window's last size; a move onto
  /// another window's slot puts it in there, the others making room. The layout must still be
  /// able to follow the drag.
  package func drop(at location: CGPoint, frame: CGRect?, in tiling: TilingSnapshot) -> DragDrop {
    if let arrival = arrival(at: location, in: tiling) { return .arrive(arrival) }
    guard let position = tiling.onScreenPosition(of: windowID), let frame,
      let slot = tiling.slot(of: windowID)
    else { return .back }
    // A grabbed window's resize was followed as it went; its frame may lag behind.
    if isResize && grab == nil && frame.hasOtherSize(than: slot.frame) {
      return .resize(position: position, frame: frame)
    }
    guard !isResize, let place = place(at: location, in: tiling) else { return .back }
    return .move(position: position, place: place)
  }
}
