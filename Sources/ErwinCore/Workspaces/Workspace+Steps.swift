import CoreGraphics

/// The steps that rearrange the windows around the one in use.
extension Workspace {
  /// Takes the step if the layout has a meaning of its own for it, else returns `nil`. In a layout
  /// that remembers its steps, the opposite of the last ones takes them back.
  package mutating func take(_ step: LayoutStep, with windowID: WindowID) -> StepOutcome? {
    let layout = layout.bound
    guard layout.takesStepsBack else { return rearrange(step, with: windowID) }
    let before = arrangedPages
    if let earlier = stepMemory.takeBack(step, from: before) {
      layoutStates.pages.restore(earlier.pages)
      reorderWindows(earlier.windows)
      refitView()
      return .changed
    }
    let outcome = rearrange(step, with: windowID)
    if outcome == .changed { stepMemory.record(step, from: before, to: arrangedPages) }
    return outcome
  }

  private var arrangedPages: StepMemory.Arrangement {
    StepMemory.Arrangement(windows: windows, pages: layoutStates.pages.shape(for: windows))
  }

  private mutating func rearrange(_ step: LayoutStep, with windowID: WindowID) -> StepOutcome? {
    var order = windows
    let outcome = layout.bound.take(step, with: windowID, in: &order, states: &layoutStates)
    if outcome == .changed {
      reorderWindows(order)
      refitView()
    }
    return outcome
  }

  /// Where `windowID` is among its neighbours, as the layout says it.
  package func placeDescription(of windowID: WindowID) -> String? {
    layout.bound.placeDescription(of: windowID, in: windows, states: layoutStates)
  }

  /// Moves `windowID` to that side: as the layout has it, or by trading places with the window
  /// there among `placements`, where the windows are.
  package mutating func move(
    _ windowID: WindowID, _ side: Side, among placements: [Placement]
  ) -> StepOutcome {
    if let outcome = take(.move(side), with: windowID) { return outcome }
    guard let index = windows.firstIndex(of: windowID) else { return .notInList }
    guard
      let beside = NearestBeside(side, of: windowID, among: placements, used: used).window,
      let other = windows.firstIndex(of: beside)
    else { return .atTheEnd }
    swapSlots(index, other)
    return .changed
  }

  /// Trades places with the window `target` names, as the layout has it. Where it has no rule of
  /// its own, `next` and `prev` go round at the ends of the list.
  package mutating func swap(_ windowID: WindowID, _ target: ListTarget) -> StepOutcome {
    let side: Side? =
      switch target {
      case .next: .right
      case .prev: .left
      case .main: nil
      }
    if let side, let outcome = take(.swap(side), with: windowID) { return outcome }
    return swap(target) ? .changed : .notInList
  }

  /// The window the focus goes to on that side of `windowID`: the one last used in the column
  /// there, or the nearest among `placements`, where the windows are.
  package func window(
    _ side: Side, of windowID: WindowID, among placements: [Placement]
  ) -> WindowID? {
    if let index = windows.firstIndex(of: windowID) {
      switch layout.bound.windows(side, of: index, in: windows, states: layoutStates) {
      case .nothing: return nil
      case .column(let column):
        let beside = windows[column]
        return used.first(where: beside.contains) ?? beside.first
      case .asFramesLie: break
      }
    }
    return NearestBeside(side, of: windowID, among: placements, used: used).window
  }
}
