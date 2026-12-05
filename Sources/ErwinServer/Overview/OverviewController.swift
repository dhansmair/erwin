import ErwinCore

/// The overview of every display's workspaces: whether a command shows or hides it, what it
/// shows, and what a pick in it does.
struct OverviewController {
  enum Action: Equatable {
    case show
    case hide
  }

  let context: ControllerContext

  func action(for mode: OverviewMode, isShown: Bool) throws(Refusal) -> Action {
    switch (mode, isShown) {
    case (.show, true): throw .message("the overview is already shown")
    case (.hide, false): throw .message("the overview isn't shown")
    case (.show, false), (.toggle, false): .show
    case (.hide, true), (.toggle, true): .hide
    }
  }

  /// A swipe up shows the overview, one down hides it, while `gestures.overview` is on. A swipe
  /// never asks for the Screen Recording permission: a swipe meant for Mission Control mustn't
  /// bring up macOS's prompt, so without it a swipe does nothing.
  func mode(for swipe: VerticalSwipe, canTakePictures: Bool) -> OverviewMode? {
    guard context.config.gestures.overview, canTakePictures else { return nil }
    return swipe == .upward ? .show : .hide
  }

  func show(model: Model) -> Decision {
    let scene = OverviewScene(
      rows: model.rows, displays: context.displays, gaps: context.gaps,
      style: OverviewStyle(context.config), current: context.frame(of:))
    return Decision("overview shown", effects: [.showOverview(scene)])
  }

  /// erwind took the keyboard focus for the overview's keys, so the current workspace gets it
  /// back.
  func hide() -> Decision {
    Decision("overview hidden", effects: [.hideOverview(into: nil), .focusCurrentWorkspace])
  }

  /// The workspace picked comes into view behind the overview, which has closed into its card
  /// already, and gets the keys; if it can't, the current one gets them back.
  func pick(_ number: Int, model: inout Model) -> Decision {
    let switching: Decision
    do {
      switching = try WorkspaceController(context: context).switchWorkspace(
        .number(number), model: &model)
    } catch {
      context.log.warning("overview pick failed - workspace \(number) - \(error)")
      return Decision(effects: [.focusCurrentWorkspace])
    }
    let focus: [Effect] =
      switching.effects.contains(.focusCurrentWorkspace) ? [] : [.focusCurrentWorkspace]
    return Decision(switching.summary, effects: switching.effects + focus)
  }
}
