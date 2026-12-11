import CoreGraphics
import ErwinCore
import ErwinRuntime

/// Switching between workspaces with a slide, and sending windows to another one.
struct WorkspaceController {
  let context: ControllerContext

  /// The target's windows slide in while the current ones slide out and park, then focus goes
  /// to the target's focused window (none if it is empty). `prev` and `next` reach as far as
  /// `scope`; a workspace on another display is shown there, and that display becomes the
  /// focused one. `instantly`, they jump instead, for a switch something else already shows
  /// moving (the overview zooming into the target's card).
  func switchWorkspace(
    _ target: WorkspaceTarget, within scope: StepScope = .display, instantly: Bool = false,
    model: inout Model
  ) throws(Refusal) -> Decision {
    guard scope != .workspace else { throw Self.workspaceScope }
    let current = model.rows.focused.number(at: model.rows.focused.currentIndex)
    guard let number = model.rows.number(of: target, within: scope, from: current) else {
      throw outOfRange(target, in: model.rows)
    }
    return try show(number: number, going: target, instantly: instantly, model: &model)
  }

  /// Shows workspace `number`, reached by stepping with `target`: `prev` and `next` slide their
  /// way on the focused display even when they wrap.
  func show(
    number: Int, going target: WorkspaceTarget, instantly: Bool = false, model: inout Model
  ) throws(Refusal) -> Decision {
    let changedDisplay = model.focusDisplay(holding: number)
    guard let index = model.rows.focused.index(ofNumber: number) else {
      throw outOfRange(target, in: model.rows)
    }
    let summary = "workspace \(number)"
    let shown = model.rows.focused.currentIndex
    guard index != shown else {
      let effects = changedDisplay ? [.focusCurrentWorkspace] + workspaceNotice(in: model.rows) : []
      return Decision(summary, effects: effects)
    }
    // On another display, which way the row moves follows where the workspace is in it.
    let direction: ScrollDirection =
      changedDisplay ? (index > shown ? .next : .prev) : target.direction(from: shown, to: index)
    let effects = show(index, direction: direction, instantly: instantly, model: &model)
    return Decision(summary, effects: effects + [.focusCurrentWorkspace])
  }

  /// The focused window goes to another workspace, where it becomes that workspace's focused
  /// window; a floated one goes on floating, and comes back where it floats. Without `follow` it
  /// slides off and parks, and focus stays on this workspace; with `follow` the view switches
  /// along with it. `prev` and `next` count from the window's workspace and reach as far as
  /// `scope`.
  func moveToWorkspace(
    _ target: WorkspaceTarget, follow: Bool, within scope: StepScope = .display,
    model: inout Model
  ) throws(Refusal) -> Decision {
    try moveToWorkspace(
      destination(of: target, within: scope, model: model), follow: follow, model: &model)
  }

  /// `moveToWorkspace(_:follow:within:)` to a destination already found.
  func moveToWorkspace(
    _ destination: MoveDestination, follow: Bool, model: inout Model
  ) throws(Refusal) -> Decision {
    let (windowID, source, number) = (destination.windowID, destination.source, destination.number)
    model.focusDisplay(of: windowID, in: context)
    let from = model.rows.focused.number(at: source)
    let following = follow ? ", following" : ""
    guard let index = destination.index else {
      let effects = moveToOtherDisplay(windowID, number: number, follow: follow, model: &model)
      if effects != nil, let target = model.rows.location(ofNumber: number) {
        context.log.info(
          "window moving to workspace - \(context.name(of: windowID)) - "
            + "from \(from) to \(number) on display \(target.position + 1)\(following)")
      }
      return Decision("moved to workspace \(number)", effects: effects ?? [])
    }
    guard index != source else { throw .message("already on workspace \(number)") }
    context.log.info(
      "window moving to workspace - \(context.name(of: windowID)) - "
        + "from \(from) to \(number)\(following)")
    let current = destination.shown
    let direction = destination.target.direction(from: source, to: index)
    let slots = context.focusedSlots(in: model.rows)
    let carried = context.currentPlacements(of: [windowID]).first
    // Where a floated window is now, not where it was when its workspace last left the screen.
    model.rows = context.rowsRememberingFloatingFrames(model.rows)
    model.rows.focused.move(windowID, to: index)
    var effects: [Effect]
    if follow && index != current {
      effects =
        show(index, direction: direction, carrying: carried, model: &model)
        + [.focusCurrentWorkspace]
    } else if source == current {
      effects = sendOff(windowID, towards: direction, leaving: slots, rows: model.rows)
      effects.append(.focusCurrentWorkspace)
    } else {
      effects = [.reconcile()]
    }
    return Decision("moved to workspace \(model.rows.focused.number(at: index))", effects: effects)
  }

  /// The window sent away slides off while the others slide from `slots` into their new ones
  /// over `animations.retile`, as one transition: only one runs at a time. With a zero
  /// `animations.retile`, or in a scrolling layout, the others jump once the window is off.
  private func sendOff(
    _ windowID: WindowID, towards direction: ScrollDirection, leaving slots: [Placement],
    rows: DisplayRows
  ) -> [Effect] {
    guard let departure = slideOut(windowID, towards: direction, rows: rows) else {
      return [.reconcile()]
    }
    let duration = Duration.milliseconds(context.config.animations.retile)
    let retile = Transition(
      retiling: slots, to: context.focusedSlots(in: rows), duration: duration)
    guard duration > .zero, !rows.focused.current.scrolls, !retile.tracks.isEmpty else {
      return [.animate(departure), .reconcile()]
    }
    let together = Transition(
      tracks: departure.tracks + retile.tracks, finals: departure.finals + retile.finals,
      duration: duration)
    return [.animate(together)]
  }

  /// Sends a window to workspace `number` on another display. If that workspace is on screen
  /// there, the window takes its slot at once, or a floated one goes to the same place there;
  /// otherwise it parks on that display. With `follow`, that display becomes the focused one and
  /// shows the workspace.
  /// `nil` if the window couldn't be moved: the rows don't hold it, or no workspace has that
  /// number.
  func moveToOtherDisplay(
    _ windowID: WindowID, number: Int, follow: Bool, model: inout Model
  ) -> [Effect]? {
    let wasOnScreen =
      model.rows.focused.index(showing: windowID) == model.rows.focused.currentIndex
    let leftDisplay = model.rows.focusedKey
    model.rows = context.rowsRememberingFloatingFrames(model.rows)
    let start = carryStart(of: windowID, to: number, wasOnScreen: wasOnScreen, in: model.rows)
    guard model.rows.moveWindow(windowID, toNumber: number),
      let target = model.rows.location(ofNumber: number)
    else {
      context.log.warning(
        "window moving failed - \(context.name(of: windowID)) - not moved to workspace \(number)")
      return nil
    }
    let isOnScreen = target.index == model.rows[target.position].currentIndex
    let focus: [Effect] = follow || wasOnScreen ? [.focusCurrentWorkspace] : []
    if let start, let carry = carryAcross(windowID, from: start, rows: model.rows) {
      if follow { model.focusDisplay(holding: number) }
      return [.animate(carry)] + focus
    }
    var effects: [Effect] = isOnScreen ? [] : [context.parking([windowID], in: model.rows)]
    let slides = follow && !isOnScreen
    if follow { model.focusDisplay(holding: number) }
    if slides {
      let direction: ScrollDirection =
        target.index > model.rows.focused.currentIndex ? .next : .prev
      effects += show(target.index, direction: direction, model: &model)
    }
    // The windows left behind close the gap; a reconcile of the target display would cut
    // its slide short.
    effects.append(slides ? .reconcile(displays: [leftDisplay]) : .reconcile())
    return effects + focus
  }

  /// How long a focus on a parked window must last before its workspace comes into view. An app
  /// with windows on two displays can report the one it remembers on its way to the one asked for
  /// (`macos-behaviour.md`, "An app's focus across displays"): the wanted window followed within
  /// 21 ms in every measured case.
  static let parkedFocusSettling: Duration = .milliseconds(60)

  /// How long a window that closed with the focus counts as where the next focus came from. macOS
  /// focused the next window within 1 to 22 ms of a close in every measured case.
  static let closedFocusMemory: Duration = .milliseconds(60)

  /// How long the window a focus nobody asked for left still counts as the focused one, should it
  /// close: on macOS 27 the app's pick came 4 to 16 ms before the close, and the next app's focus
  /// 18 to 22 ms before a quit.
  static let focusHandoverMemory: Duration = .milliseconds(60)

  /// How long a focus on another window of the same app counts as the app's answer to a request.
  /// The wait ended 88 to 120 ms after the request in the four cases measured. A real move to a
  /// parked window (cmd-`) arriving in this time is asked back, so it stays short.
  static let focusRequestMemory: Duration = .milliseconds(200)

  /// Whether a focus on `windowID` would bring a parked workspace into view.
  func isParked(_ windowID: WindowID, in model: Model) -> Bool {
    guard context.isTiling(model), let location = model.rows.location(showing: windowID) else {
      return false
    }
    return location.index != model.rows[location.position].currentIndex
  }

  /// A focus on `windowID` lasted. If the window that held the focus went away, macOS chose this
  /// one and nobody asked for it: its workspace stays parked and the focus comes back. If erwind
  /// just asked its app for another window, the app ended on the one it remembers: erwind asks
  /// again, once.
  func focusSettled(
    on windowID: WindowID, from previous: FocusedWindow?, previousIsGone: Bool,
    request: FocusRequest?, model: inout Model
  ) -> SettledFocus {
    let isParked = isParked(windowID, in: model)
    let unmet = unmetRequest(request, focusedOn: windowID, model: model)
    let verdict = ParkedFocusVerdict(
      isParked: isParked, previous: previous, previousIsGone: previousIsGone, unmetRequest: unmet)
    switch verdict {
    case .askAgain(let wanted):
      context.log.info(
        "window focus asked again - \(context.name(of: wanted)) - the focus ended on \(context.name(of: windowID))"
      )
      return SettledFocus(effects: [.focus(wanted)], asksAgain: true)
    case .follow:
      if isParked, let unmet {
        context.log.info(
          "window focus not held - \(context.name(of: unmet.window)) - "
            + "the focus stayed on \(context.name(of: windowID))")
      }
      return SettledFocus(
        effects: focusChanged(to: windowID, isEcho: false, model: &model), asksAgain: false)
    case .decline:
      context.log.info(
        "window focus not followed - \(context.name(of: windowID)) - the focused window went away")
      return SettledFocus(effects: [.focusCurrentWorkspace], asksAgain: false)
    }
  }

  /// A focus on `windowID`, which needs no wait: it isn't parked, or it is erwind's own. After a
  /// close, the app or macOS picks the next window, and erwind has handed the focus to the window
  /// that took the closed one's place. A pick that comes after that goes back to it, on the
  /// closed window's display, even to an empty workspace: macOS picks across displays, and what
  /// the user types or opens next belongs on theirs.
  func focusInView(
    on windowID: WindowID, isEcho: Bool, from origin: FocusOrigin?, isGone: (WindowID) -> Bool,
    model: inout Model
  ) -> [Effect] {
    guard !isEcho, context.isTiling(model), let origin,
      let closedOn = position(of: origin.window, in: model)
    else { return focusChanged(to: windowID, isEcho: isEcho, model: &model) }
    let verdict = FocusAfterCloseVerdict(
      focused: windowID, closed: origin.window, closedIsGone: isGone(origin.window.id),
      situation: .init(
        isAfterClose: origin.isAfterClose,
        isOnClosedDisplay: closedOn == model.displayPosition(of: windowID, in: context),
        handedTo: model.rows[closedOn].current.lastFocused,
        isListed: model.rows.location(showing: windowID) != nil))
    guard verdict == .takeBack else {
      return focusChanged(to: windowID, isEcho: isEcho, model: &model)
    }
    context.log.info(
      "window focus not followed - \(context.name(of: windowID)) - the focused window went away")
    model.focusDisplay(at: closedOn)
    return [.focusCurrentWorkspace]
  }

  /// The position of the display `window` was on.
  private func position(of window: FocusedWindow, in model: Model) -> Int? {
    window.frame.flatMap { DisplayGeometry.display(containing: $0, in: context.displays) }
      .flatMap { model.rows.position(of: $0.key) }
  }

  /// `request`, if the app it went to ended on its other window `windowID` instead, and the window
  /// asked for can still take the focus.
  private func unmetRequest(
    _ request: FocusRequest?, focusedOn windowID: WindowID, model: Model
  ) -> FocusRequest? {
    guard let request, request.window != windowID,
      let wanted = context.registry.window(withID: request.window),
      wanted.processID == context.registry.window(withID: windowID)?.processID,
      !isParked(request.window, in: model)
    else { return nil }
    return request
  }

  /// The OS focused `windowID` (a click, cmd-tab, an app raising itself). If it lives on a
  /// parked workspace and the focus wasn't erwind's own doing (`isEcho`), that workspace comes
  /// into view. If it is out of view in a scrolling layout on the current workspace, the view
  /// scrolls to it.
  func focusChanged(to windowID: WindowID, isEcho: Bool, model: inout Model) -> [Effect] {
    let isListed = model.rows.location(showing: windowID) != nil
    if isListed || !model.bookkeeping.takeFirstFocusOfNewWindow(windowID) {
      model.focusDisplay(of: windowID, in: context)
    }
    let isTiling = context.isTiling(model)
    let before = isTiling ? context.viewSnapshot(of: model.rows) : nil
    model.recordFocus(windowID)
    let row = model.rows.focused
    let index = row.index(showing: windowID)
    if index == row.currentIndex, let scroll = before?.scroll(to: row.current) {
      return [.animate(scroll)]
    }
    guard !isEcho, isTiling, let index, index != row.currentIndex else { return [] }
    context.log.info(
      "workspace switching - \(row.number(at: index)) on display "
        + "\((model.rows.position(of: model.rows.focusedKey) ?? 0) + 1) - focus moved to "
        + WindowInfo.logName(windowID, context.registry.window(withID: windowID)))
    return show(index, direction: index > row.currentIndex ? .next : .prev, model: &model)
  }

  /// Slides one visible window off the display towards the workspace it was sent to, and parks
  /// it. The view stays put, so the window moves the opposite way to windows leaving when the
  /// view scrolls: one sent to the `next` workspace goes right, where that workspace comes from.
  /// On a display with a neighbour beside it, it jumps to its parking spot instead (see
  /// `SlidePlan`).
  private func slideOut(
    _ windowID: WindowID, towards direction: ScrollDirection, rows: DisplayRows
  ) -> Transition? {
    guard let display = context.display(for: rows.focusedKey),
      let frame = context.registry.window(withID: windowID)?.frame
    else { return nil }
    let parked = [Placement(id: windowID, frame: Parking.frame(for: frame, on: display))]
    let tracks: [Track] =
      display.neighbours.isEmpty
      ? [.leaving(windowID, from: frame, direction: direction.opposite, on: display)] : []
    return Transition(tracks: tracks, finals: parked)
  }

  static let notOnAWorkspace = Refusal.error("the focused window is not on a workspace")

  private static let workspaceScope = Refusal.error(
    "--within workspace goes with window focus, not with a workspace command")

  private func isOnOtherDisplay(_ number: Int, in rows: DisplayRows) -> Bool {
    guard let location = rows.location(ofNumber: number) else { return false }
    return rows.entries[location.position].key != rows.focusedKey
  }

  private func outOfRange(_ target: WorkspaceTarget, in rows: DisplayRows) -> Refusal {
    guard case .number(let number) = target else { return .error("no such workspace") }
    let numbers = rows.entries.flatMap(\.row.numbers).sorted()
    return .error("workspace \(number) does not exist (use \(Self.describe(numbers)))")
  }

  /// "1 to 4" when the numbers follow each other, else listed ("5, 6, 9").
  static func describe(_ numbers: [Int]) -> String {
    guard let first = numbers.first, let last = numbers.last else { return "none" }
    if numbers.count > 1, last - first == numbers.count - 1 { return "\(first) to \(last)" }
    return numbers.map(String.init).joined(separator: ", ")
  }
}

/// Where `moveToWorkspace` sends the focused window, and whether it carries it there.
extension WorkspaceController {
  /// The focused window and the workspace it goes to, seen from the window's display: the index
  /// of the window's workspace there, the number of the target and its index there (`nil` on
  /// another display), and the index shown there.
  struct MoveDestination {
    let windowID: WindowID
    let target: WorkspaceTarget
    let source: Int
    let number: Int
    let index: Int?
    let shown: Int
  }

  func destination(
    of target: WorkspaceTarget, within scope: StepScope, model: Model
  ) throws(Refusal) -> MoveDestination {
    guard let windowID = context.registry.focusedID, model.rows.location(showing: windowID) != nil
    else { throw Self.notOnAWorkspace }
    guard scope != .workspace else { throw Self.workspaceScope }
    var model = model
    model.focusDisplay(of: windowID, in: context)
    let row = model.rows.focused
    guard let source = row.index(showing: windowID) else { throw Self.notOnAWorkspace }
    guard
      let number = model.rows.number(
        of: target, within: scope, from: row.number(at: row.currentIndex))
    else { throw outOfRange(target, in: model.rows) }
    let index = row.index(ofNumber: number)
    guard index != nil || isOnOtherDisplay(number, in: model.rows) else {
      throw outOfRange(target, in: model.rows)
    }
    return MoveDestination(
      windowID: windowID, target: target, source: source, number: number, index: index,
      shown: row.currentIndex)
  }

  /// Whether `moveToWorkspace` carries the window to another workspace of its display, ahead of
  /// the slide there, so a slide under way can go on until that one takes it over.
  func carries(to destination: MoveDestination, follow: Bool) -> Bool {
    guard follow, let index = destination.index else { return false }
    return index != destination.source && index != destination.shown
  }
}
