import ErwinCore
import ErwinProtocol

extension WindowManager {
  /// Every command that changes windows starts here: it ends any slide in progress (jumping to
  /// its final state) and forgets any mouse drag, then checks that tiling can run. Windows still
  /// on their way to another display are let go: a move the app refused is never reported, and
  /// the window then belongs where it is. `keepingOverview`, a command the overview shows (a
  /// workspace switch) leaves it open; `keepingSlide`, a command that takes over a slide in
  /// progress lets it run until it does.
  func beginCommand(keepingOverview: Bool = false, keepingSlide: Bool = false) -> Response? {
    endInteraction(keepingOverview: keepingOverview, keepingSlide: keepingSlide)
    parkedFocus.cancel()
    mover.letGoOfCrossings()
    guard state == .running else { return .error(Self.permissionMessage) }
    guard tilingEnabled else { return .error(Self.tilingOffMessage) }
    return nil
  }

  func handleTilingRequest(_ request: Request) -> Response {
    switch request {
    case .retile: retile()
    case .focus(let target, let scope): focus(target, within: scope ?? .workspace)
    case .focusTab(let target, let scope): focus(target, within: scope ?? .workspace)
    case .swap(let target): swap(target)
    case .promote: promote()
    case .demote: demote()
    case .layout, .size, .ratio: handleLayoutRequest(request)
    case .float(let mode): setFloat(mode)
    case .ping, .status, .list, .reload, .configGet, .configSet, .configEdit, .tiling, .overview,
      .close,
      .workspace,
      .moveToWorkspace, .display, .moveToDisplay, .moveWorkspaceToDisplay, .debugAt,
      .debugWindows:
      .error("not a tiling request")
    }
  }

  private func handleLayoutRequest(_ request: Request) -> Response {
    switch request {
    case .layout(let choice): setLayout(choice)
    case .size(let choice): setSize(choice)
    case .ratio(let delta): adjustRatio(by: delta)
    case .ping, .status, .list, .reload, .configGet, .configSet, .configEdit, .tiling, .overview,
      .retile,
      .focus, .focusTab, .swap, .promote, .demote, .float, .close, .workspace, .moveToWorkspace,
      .display, .moveToDisplay, .moveWorkspaceToDisplay, .debugAt, .debugWindows:
      .error("not a layout request")
    }
  }

  package func retile() -> Response {
    if let failure = beginCommand() { return failure }
    return respond { tilingController.retile(model: &model) }
  }

  package func focus(_ target: ListTarget, within scope: StepScope = .workspace) -> Response {
    if let tabTarget = tilingController.tabTarget(standingFor: target) {
      return focus(tabTarget, within: scope)
    }
    if let failure = beginCommand() { return failure }
    return respond { () throws(Refusal) in
      try tilingController.focus(target, within: scope, model: &model)
    }
  }

  package func focus(_ target: TabTarget, within scope: StepScope = .workspace) -> Response {
    if let failure = beginCommand() { return failure }
    let tabs = tilingController.tabs(for: target, within: scope, model: model) {
      windowSystem.tabs(of: $0)
    }
    return respond { () throws(Refusal) in
      try tilingController.focus(target, within: scope, tabs: tabs, model: &model)
    }
  }

  package func swap(_ target: ListTarget) -> Response {
    if let failure = beginCommand() { return failure }
    return respond { () throws(Refusal) in try tilingController.swap(target, model: &model) }
  }

  package func promote() -> Response {
    if let failure = beginCommand() { return failure }
    return respond { () throws(Refusal) in try tilingController.promote(model: &model) }
  }

  package func demote() -> Response {
    if let failure = beginCommand() { return failure }
    return respond { () throws(Refusal) in try tilingController.demote(model: &model) }
  }

  package func setFloat(_ mode: FloatMode) -> Response {
    if let failure = beginCommand() { return failure }
    return respond { () throws(Refusal) in try tilingController.setFloat(mode, model: &model) }
  }

  package func setTiling(_ mode: TilingMode) -> Response {
    endInteraction()
    return respond { tilingController.setTiling(mode, model: &model) }
  }

  package func setLayout(_ choice: LayoutChoice) -> Response {
    if let failure = beginCommand() { return failure }
    return respond { layoutController.setLayout(choice, model: &model) }
  }

  package func adjustRatio(by delta: Double) -> Response {
    if let failure = beginCommand() { return failure }
    return respond { () throws(Refusal) in
      try layoutController.adjustRatio(by: delta, model: &model)
    }
  }

  package func setSize(_ choice: SizeChoice) -> Response {
    if let failure = beginCommand() { return failure }
    return respond { () throws(Refusal) in try layoutController.setSize(choice, model: &model) }
  }

  func handleWorkspaceRequest(_ request: Request) -> Response {
    switch request {
    case .workspace(let target, let scope): switchWorkspace(target, within: scope ?? .display)
    case .moveToWorkspace(let target, let follow, let scope):
      moveToWorkspace(target, follow: follow, within: scope ?? .display)
    case .overview(let mode): setOverview(mode)
    case .ping, .status, .list, .reload, .configGet, .configSet, .configEdit, .tiling,
      .retile,
      .focus, .focusTab, .swap, .promote, .demote,
      .layout, .size, .ratio, .float, .close, .display, .moveToDisplay, .moveWorkspaceToDisplay,
      .debugAt,
      .debugWindows:
      .error("not a workspace request")
    }
  }

  package func switchWorkspace(
    _ target: WorkspaceTarget, within scope: StepScope = .display
  ) -> Response {
    if isShowingOverview { return switchWorkspaceInOverview(target, within: scope) }
    if let failure = beginCommand() { return failure }
    return respond { () throws(Refusal) in
      try workspaceController.switchWorkspace(target, within: scope, model: &model)
    }
  }

  package func moveToWorkspace(
    _ target: WorkspaceTarget, follow: Bool, within scope: StepScope = .display
  ) -> Response {
    let destination = Result { () throws(Refusal) in
      try workspaceController.destination(of: target, within: scope, model: model)
    }
    let carries =
      switch destination {
      case .success(let found): workspaceController.carries(to: found, follow: follow)
      case .failure: false
      }
    // A carry onto another display can't be taken over: it lands first, or the window would be
    // read where it was caught.
    let takesOver = carries && slide?.canBeTakenOver == true
    if let failure = beginCommand(keepingSlide: takesOver) { return failure }
    return respond { () throws(Refusal) in
      try workspaceController.moveToWorkspace(destination.get(), follow: follow, model: &model)
    }
  }

  func handleDisplayRequest(_ request: Request) -> Response {
    switch request {
    case .display(let target): switchDisplay(target)
    case .moveToDisplay(let target, let follow): moveToDisplay(target, follow: follow)
    case .moveWorkspaceToDisplay(let target): moveWorkspaceToDisplay(target)
    case .ping, .status, .list, .reload, .configGet, .configSet, .configEdit, .tiling, .overview,
      .retile,
      .focus, .focusTab, .swap, .promote, .demote,
      .layout, .size, .ratio, .float, .close, .workspace, .moveToWorkspace, .debugAt,
      .debugWindows:
      .error("not a display request")
    }
  }

  package func switchDisplay(_ target: DisplayTarget) -> Response {
    if let failure = beginCommand() { return failure }
    return respond { () throws(Refusal) in
      try displayController.switchDisplay(target, model: &model)
    }
  }

  package func moveToDisplay(_ target: DisplayTarget, follow: Bool) -> Response {
    if let failure = beginCommand() { return failure }
    return respond { () throws(Refusal) in
      try displayController.moveToDisplay(target, follow: follow, model: &model)
    }
  }

  package func moveWorkspaceToDisplay(_ target: DisplayTarget) -> Response {
    if let failure = beginCommand() { return failure }
    run(SyncController(context: context).sync(model: &model).effects)
    return respond { () throws(Refusal) in
      try displayController.moveWorkspaceToDisplay(target, model: &model)
    }
  }

  package func windows() -> Response {
    guard state == .running else { return .error(Self.permissionMessage) }
    return .windows(displayController.windowList(model))
  }

  /// Closing a window isn't tiling, so it works with tiling off too.
  package func closeWindow() -> Response {
    guard state == .running else { return .error(Self.permissionMessage) }
    endInteraction()
    return respond { () throws(Refusal) in try tilingController.close() }
  }

  private var layoutController: LayoutController { LayoutController(context: context) }

  private var displayController: DisplayController { DisplayController(context: context) }

  var workspaceController: WorkspaceController { WorkspaceController(context: context) }

  var tilingController: TilingController { TilingController(context: context) }
}
