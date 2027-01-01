import ErwinCore

extension Refusal {
  /// Why a step changed nothing, or `nil` if it did.
  init?(_ outcome: StepOutcome) {
    switch outcome {
    case .changed: return nil
    case .alreadyFull: self = .message("the window is already as wide as it gets")
    case .nothingToPullIn: self = .message("there is no window after this column to pull in")
    case .columnFull:
      self = .message("a column holds at most \(StripLayoutState.maxPerColumn) windows")
    case .atTheEnd: self = .message("there is nowhere to go on that side")
    case .notInList: self = .declined("the focused window is not tiled")
    }
  }
}
