import CoreGraphics
import ErwinCore

/// The overview of every display's workspaces: whether a command shows or hides it, what it
/// shows, and what a pick in it does.
struct OverviewController {
  enum Action: Equatable {
    case show
    case hide
    /// `overview show` during a swipe of it: the swipe settles shown, whichever way it went.
    case settleShown(OverviewSwipe)
  }

  let context: ControllerContext

  /// `isShown` counts a swipe of it under way (`swipe`): `hide` and `toggle` close it then.
  func action(
    for mode: OverviewMode, isShown: Bool, swipe: OverviewSwipe? = nil
  ) throws(Refusal) -> Action {
    if mode == .show, let swipe { return .settleShown(swipe) }
    return switch (mode, isShown) {
    case (.show, true): throw .message("the overview is already shown")
    case (.hide, false): throw .message("the overview isn't shown")
    case (.show, false), (.toggle, false): .show
    case (.hide, true), (.toggle, true): .hide
    }
  }

  /// While `gestures.overview` is on, a swipe up opens the overview and one down closes it, into
  /// the current workspaces, as Esc does; a swipe the other way is left to macOS (Mission
  /// Control, App Exposé). Without the Screen Recording permission it opens with outlines, and asks
  /// for the permission as `overview show` does. `stackingOrder` is the window server's, front to
  /// back.
  func beginSwipe(
    _ direction: VerticalSwipe, isShown: Bool, canTakePictures: Bool, stackingOrder: [WindowID],
    model: Model
  ) -> (swipe: OverviewSwipe, decision: Decision)? {
    guard context.config.gestures.overview else { return nil }
    switch (direction, isShown) {
    case (.upward, false):
      let shown = whatToShow(canTakePictures: canTakePictures)
      let prepare = Effect.stepOverview(
        .prepare(scene(model, pictures: shown.pictures, stackingOrder: stackingOrder)))
      return (
        OverviewSwipe(isOpening: true),
        Decision("overview swipe began", effects: [prepare] + shown.asking)
      )
    case (.downward, true):
      return (OverviewSwipe(isOpening: false), Decision("overview swipe began"))
    case (.upward, true), (.downward, false):
      return nil
    }
  }

  func moveSwipe(_ swipe: inout OverviewSwipe, travel: Double) -> Effect {
    swipe.move(travel: travel, distance: context.config.gestures.overviewDistance)
    return .stepOverview(.track(swipe.progress))
  }

  /// The fingers lifted: the overview settles shown or hidden. Closing, it gives the keys it took
  /// back to the current workspace.
  func endSwipe(_ swipe: OverviewSwipe, velocity: Double) -> (isShown: Bool, decision: Decision) {
    let ending = swipe.end(
      velocity: velocity, distance: context.config.gestures.overviewDistance,
      wholeDuration: OverviewStyle(context.config).duration)
    let settle = Effect.stepOverview(.settle(ending.motion))
    if ending.isShown { return (true, Decision("overview shown", effects: [settle])) }
    if swipe.isOpening { return (false, Decision("overview swipe fell back", effects: [settle])) }
    return (false, Decision("overview hidden", effects: [settle, .focusCurrentWorkspace]))
  }

  /// `overview show` came during the swipe: it opens from where the fingers have it.
  func settleShown(_ swipe: OverviewSwipe) -> Decision {
    let opening = OverviewMotion(
      from: swipe.progress, to: 1, wholeDuration: OverviewStyle(context.config).duration,
      curve: .easeOut)
    return Decision("overview shown", effects: [.stepOverview(.settle(opening))])
  }

  /// A command came during the swipe: the overview closes back out to the current workspaces.
  func abandonSwipe(_ swipe: OverviewSwipe) -> Decision {
    let closing = OverviewMotion(
      from: swipe.progress, to: 0, wholeDuration: OverviewStyle(context.config).duration,
      curve: .easeOut)
    let focus: [Effect] = swipe.isOpening ? [] : [.focusCurrentWorkspace]
    return Decision(
      "overview swipe abandoned", effects: [.stepOverview(.settle(closing))] + focus)
  }

  /// The overview shows: nothing is selected until the pointer moves clearly from `anchor`, where
  /// it is now.
  func selection(model: Model, anchor: CGPoint) -> OverviewSelection {
    OverviewSelection(scene: scene(model), anchor: anchor)
  }

  /// The pointer moved while the overview is shown: the border and the lift go to the card it
  /// selects, if that changed.
  func movePointer(to location: CGPoint, selection: inout OverviewSelection) -> Effect? {
    guard selection.move(to: location), let number = selection.selected else { return nil }
    context.log.info("overview card selected - workspace \(number)")
    return .stepOverview(.select(number))
  }

  /// `workspace focus` while the overview is shown: the workspace comes into view behind it at
  /// once, and the overview shows it as the current one, the selection dropped. The keys stay
  /// with the overview, for Esc and the numbers, until it closes and hands them to the current
  /// workspace.
  func switchWorkspace(
    _ target: WorkspaceTarget, within scope: StepScope = .display,
    selection: inout OverviewSelection, model: inout Model
  ) throws(Refusal) -> Decision {
    let switching = try switchBehind(
      target, within: scope, handingKeysBack: false, model: &model)
    return Decision(
      switching.summary, effects: switching.effects + [showCurrent(&selection, model: model)])
  }

  /// A swipe along the workspaces while the overview is shown moves the current workspace of the display
  /// under the pointer (`location`), as it does outside the overview, from the selected card if
  /// it is on that display: no session if sideways swipes are off or the row has one workspace.
  func beginRowSwipe(
    at location: CGPoint, selection: OverviewSelection, model: inout Model
  ) -> OverviewRowSwipe? {
    guard context.config.gestures.swipe else { return nil }
    let position = model.displayPosition(under: location, in: context)
    let row = position.map { model.rows[$0] } ?? model.rows.focused
    guard row.count > 1 else { return nil }
    if let position { model.focusDisplay(at: position) }
    let selected = selection.selected.flatMap { row.numbers.firstIndex(of: $0) }
    return OverviewRowSwipe(
      display: model.rows.focusedKey, start: selected ?? row.currentIndex, count: row.count,
      axis: context.config.workspaces.axis)
  }

  func moveRowSwipe(_ swipe: inout OverviewRowSwipe, offset: Double) -> Effect {
    swipe.move(offset: offset, distance: context.config.gestures.swipeDistance)
    return .stepOverview(.highlight(swipe.position, on: swipe.display))
  }

  /// The fingers lifted: the workspace the highlight settles on comes into view, as with
  /// `workspace focus`; on the current one, the highlight goes back to it.
  func endRowSwipe(
    _ swipe: OverviewRowSwipe, velocity: Double, selection: inout OverviewSelection,
    model: inout Model
  ) -> Decision {
    let settled = swipe.end(velocity: velocity, distance: context.config.gestures.swipeDistance)
    guard let position = model.rows.position(of: swipe.display) else {
      return abandonRowSwipe(selection: &selection, model: model)
    }
    // A display change during the swipe can have taken workspaces off the row.
    let row = model.rows[position]
    let index = min(settled, row.count - 1)
    guard index >= 0, index != row.currentIndex else {
      return abandonRowSwipe(selection: &selection, model: model)
    }
    let number = row.number(at: index)
    do {
      return try switchWorkspace(.number(number), selection: &selection, model: &model)
    } catch {
      context.log.warning("overview swipe failed - workspace \(number) - \(error)")
      return abandonRowSwipe(selection: &selection, model: model)
    }
  }

  /// The highlight goes back to the current workspace, the selection dropped.
  func abandonRowSwipe(selection: inout OverviewSelection, model: Model) -> Decision {
    Decision(effects: [showCurrent(&selection, model: model)])
  }

  /// The overview shows the current workspaces as they are now; the selection goes, and the
  /// pointer must move clearly again to select.
  private func showCurrent(_ selection: inout OverviewSelection, model: Model) -> Effect {
    let scene = scene(model)
    selection.rearm(showing: scene)
    return .stepOverview(.refresh(scene))
  }

  /// Without the Screen Recording permission the overview shows outlines, and macOS is asked for
  /// it unless `overview.pictures` asks for outlines: the setting, not the input, decides whether
  /// erwind asks. The reply says why there are no pictures. `stackingOrder` is the window
  /// server's, front to back.
  func show(model: Model, canTakePictures: Bool, stackingOrder: [WindowID]) -> Decision {
    let shown = whatToShow(canTakePictures: canTakePictures)
    let showing = Effect.showOverview(
      scene(model, pictures: shown.pictures, stackingOrder: stackingOrder))
    guard shown.asking.isEmpty else {
      context.log.info("overview showing outlines - no Screen Recording permission")
      return Decision(Self.withoutPermission, effects: [showing] + shown.asking)
    }
    return Decision("overview shown", effects: [showing])
  }

  static let withoutPermission = """
    overview shown with outlines: pictures of the windows need the Screen Recording permission: \
    allow the app that runs erwind (Erwin.app, or your terminal) in System Settings > Privacy & \
    Security > Screen & System Audio Recording, or set overview.pictures = "outlines"
    """

  /// What the overview opens with, and whether to ask for the permission first.
  private func whatToShow(canTakePictures: Bool) -> (pictures: OverviewPictures, asking: [Effect]) {
    let wanted = context.config.overview.pictures
    let asks = wanted.wantsPermission && !canTakePictures
    return (wanted.permitted(canTakePictures), asks ? [.askForScreenRecording] : [])
  }

  /// For the overview already shown, whose current workspaces changed: the presenter keeps the
  /// pictures it opened with, and its windows in the order they opened in.
  private func scene(_ model: Model) -> OverviewScene {
    scene(model, pictures: context.config.overview.pictures, stackingOrder: [])
  }

  private func scene(
    _ model: Model, pictures: OverviewPictures, stackingOrder: [WindowID]
  ) -> OverviewScene {
    var style = OverviewStyle(context.config)
    style.pictures = pictures
    return OverviewScene(
      rows: model.rows, displays: context.displays, gaps: context.gaps, style: style,
      stackingOrder: stackingOrder, windows: context.registry.window(withID:))
  }

  /// erwind took the keyboard focus for the overview's keys, so the current workspace gets it
  /// back.
  func hide() -> Decision {
    Decision("overview hidden", effects: [.hideOverview(into: nil), .focusCurrentWorkspace])
  }

  /// The workspace picked comes into view behind the overview, which is closing into its card,
  /// and gets the keys; if it can't, the current one gets them back. The zoom into the card is
  /// the switch, so the windows don't slide as well: they would go on after it.
  func pick(_ number: Int, model: inout Model) -> Decision {
    do {
      return try switchBehind(.number(number), handingKeysBack: true, model: &model)
    } catch {
      context.log.warning("overview pick failed - workspace \(number) - \(error)")
      return Decision(effects: [.focusCurrentWorkspace])
    }
  }

  /// The windows jump to their places behind the overview, which shows the switch. The current
  /// workspace gets the keys only `handingKeysBack`: until the overview closes, they are its.
  private func switchBehind(
    _ target: WorkspaceTarget, within scope: StepScope = .display, handingKeysBack: Bool,
    model: inout Model
  ) throws(Refusal) -> Decision {
    let switching = try WorkspaceController(context: context).switchWorkspace(
      target, within: scope, instantly: true, model: &model)
    let effects = switching.effects.filter { $0 != .focusCurrentWorkspace }
    return Decision(
      switching.summary, effects: effects + (handingKeysBack ? [.focusCurrentWorkspace] : []))
  }
}
