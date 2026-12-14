import ErwinCore

/// The layout commands, on the focused display's current workspace: its layout, tall's master
/// ratio and the strip's columns.
struct LayoutController {
  let context: ControllerContext

  func setLayout(_ choice: LayoutChoice, model: inout Model) -> Decision {
    switch choice {
    case .set(let kind): model.rows.focused.current.layout = kind
    case .next: model.rows.focused.current.cycleLayout(through: context.config.layouts.cycle)
    }
    let layout = model.rows.focused.current.layout
    return Decision(
      "layout \(layout.rawValue)", effects: [.reconcile()] + notice(of: layout, in: model.rows))
  }

  /// Learns, from where placed windows `landed` against where they were `asked` to go, the widths
  /// they allow. Returns whether any changed: their workspaces need retiling.
  func learnWidths(asked: [Placement], landed: [Placement], model: inout Model) -> Bool {
    let askedFrames = Dictionary(asked.map { ($0.id, $0.frame) }) { _, last in last }
    var changed = false
    for placement in landed {
      guard let frame = askedFrames[placement.id],
        model.rows.learnWidth(
          of: placement.id, asked: frame, landed: placement.frame,
          area: { context.display(for: $0)?.visibleFrame }, gaps: context.gaps)
      else { continue }
      changed = true
      context.log.info(
        "window width limits learned - "
          + "\(WindowInfo.logName(placement.id, context.registry.window(withID: placement.id)))"
          + " - asked for \(Int(frame.width)) wide, took \(Int(placement.frame.width))")
    }
    return changed
  }

  /// Whether `window`, as reported, is outside the widths it was seen to allow.
  func contradictsWidthLimits(_ window: WindowInfo, in model: Model) -> Bool {
    model.rows.widthLimits(
      of: window.id, areContradictedBy: window.frame,
      area: { context.display(for: $0)?.visibleFrame }, gaps: context.gaps)
  }

  /// Drops the limits `window`'s report contradicted, and learns no more for it. Returns whether
  /// its workspace needs retiling.
  func distrustWidthLimits(of window: WindowInfo, model: inout Model) -> Bool {
    context.log.info(
      "window width limits dropped - \(WindowInfo.logName(window.id, window)) - "
        + "reported \(Int(window.frame.width)) wide, outside what it was seen to take")
    return model.rows.distrustWidthLimits(
      of: window.id, area: { context.display(for: $0)?.visibleFrame }, gaps: context.gaps)
  }

  private func notice(of layout: LayoutKind, in rows: DisplayRows) -> [Effect] {
    guard context.config.layouts.showsNotice else { return [] }
    return context.screenNotice(layout.rawValue, on: rows.focusedKey)
  }

  func adjustRatio(by delta: Double, model: inout Model) throws(Refusal) -> Decision {
    let layout = model.rows.focused.current.layout
    guard layout == .tall else { throw .message("\(layout.rawValue) has no master ratio") }
    guard model.rows.focused.current.update(\.tall, { tall, _ in tall.adjustRatio(by: delta) })
    else {
      let ratio = model.rows.focused.current.layoutStates.tall.mainRatio
      throw .message("master ratio is already at its limit (\(ratio))")
    }
    return Decision(effects: [.reconcile()])
  }

  func shrink(model: inout Model) throws(Refusal) -> Decision {
    try changeColumn("shrink", model: &model) { strip, windowID, windows in
      strip.shrink(windowID, in: windows)
    }
  }

  func grow(model: inout Model) throws(Refusal) -> Decision {
    try changeColumn("grow", model: &model) { strip, windowID, windows in
      strip.grow(windowID, in: windows)
    }
  }

  private func changeColumn(
    _ command: String, model: inout Model,
    _ change: (inout StripLayoutState, WindowID, [WindowID]) -> ColumnChange
  ) throws(Refusal) -> Decision {
    let layout = model.rows.focused.current.layout
    guard layout == .strip else {
      throw .message(
        "\(command) works in the strip layout, and this workspace is \(layout.rawValue)")
    }
    guard let windowID = context.registry.focusedID,
      model.rows.focused.current.tiles(windowID)
    else { throw .declined("the focused window is not tiled") }
    let slots = context.focusedArrangement(in: model.rows)
    let result = model.rows.focused.current.update(\.strip) { strip, windows in
      change(&strip, windowID, windows)
    }
    if let refusal = Self.refusal(for: result) { throw refusal }
    let workspace = model.rows.focused.current
    let place = workspace.layoutStates.strip.place(of: windowID, in: workspace.windows)
    let effect = context.retiling(
      from: slots, to: context.focusedArrangement(in: model.rows), in: model.rows,
      over: .milliseconds(context.config.animations.swap))
    return Decision(place?.description, effects: [effect])
  }

  private static func refusal(for change: ColumnChange) -> Refusal? {
    switch change {
    case .changed: nil
    case .alreadyFull: .message("the window is already full")
    case .nothingToPullIn: .message("there is no column after this one to pull a window from")
    case .columnFull:
      .message("a column holds at most \(StripLayoutState.maxPerColumn) windows")
    case .notInList: .declined("the focused window is not tiled")
    }
  }
}
