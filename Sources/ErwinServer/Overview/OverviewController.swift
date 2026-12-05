import CoreGraphics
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

  /// How a swipe of the overview ended.
  enum SwipeOutcome: Equatable {
    case shown
    case hidden
    /// Closed into the card of a workspace, which comes into view.
    case picked(Int)
  }

  /// While `gestures.overview` is on, a swipe up opens the overview and one down closes it, into
  /// the card under the pointer (`location`), as a click on it does; a swipe the other way is
  /// left to macOS (Mission Control, App Exposé). A swipe never asks for the Screen Recording
  /// permission: a swipe meant for Mission Control mustn't bring up macOS's prompt, so without
  /// it a swipe does nothing.
  func beginSwipe(
    _ direction: VerticalSwipe, at location: CGPoint, isShown: Bool, canTakePictures: Bool,
    model: Model
  ) -> (swipe: OverviewSwipe, decision: Decision)? {
    guard context.config.gestures.overview, canTakePictures else { return nil }
    switch (direction, isShown) {
    case (.upward, false):
      return (
        OverviewSwipe(isOpening: true),
        Decision("overview swipe began", effects: [.followOverview(.prepare(scene(model)))])
      )
    case (.downward, true):
      let target = scene(model).card(at: location)?.number
      return (OverviewSwipe(isOpening: false, target: target), Decision("overview swipe began"))
    case (.upward, true), (.downward, false):
      return nil
    }
  }

  func moveSwipe(_ swipe: inout OverviewSwipe, travel: Double) -> Effect {
    swipe.move(travel: travel, distance: context.config.gestures.overviewDistance)
    return .followOverview(.track(swipe.progress, into: swipe.target))
  }

  /// The fingers lifted: the overview settles shown or hidden. A swipe down that closes it gives
  /// the keys it took back, to the workspace of the card it closed into: the caller switches to
  /// that one (`pick`), as a command.
  func endSwipe(
    _ swipe: OverviewSwipe, velocity: Double
  ) -> (outcome: SwipeOutcome, decision: Decision) {
    let ending = swipe.end(
      velocity: velocity, distance: context.config.gestures.overviewDistance,
      wholeDuration: OverviewStyle(context.config).duration)
    let settle = Effect.followOverview(.settle(ending.motion, into: swipe.target))
    if ending.isShown { return (.shown, Decision("overview shown", effects: [settle])) }
    if swipe.isOpening { return (.hidden, Decision("overview swipe fell back", effects: [settle])) }
    if let target = swipe.target { return (.picked(target), Decision(effects: [settle])) }
    return (.hidden, Decision("overview hidden", effects: [settle, .focusCurrentWorkspace]))
  }

  /// A command came during the swipe: the overview closes back out to the current workspaces.
  func abandonSwipe(_ swipe: OverviewSwipe) -> Decision {
    let closing = OverviewMotion(
      from: swipe.progress, to: 0, wholeDuration: OverviewStyle(context.config).duration)
    let focus: [Effect] = swipe.isOpening ? [] : [.focusCurrentWorkspace]
    return Decision(
      "overview swipe abandoned", effects: [.followOverview(.settle(closing, into: nil))] + focus)
  }

  func show(model: Model) -> Decision {
    Decision("overview shown", effects: [.showOverview(scene(model))])
  }

  private func scene(_ model: Model) -> OverviewScene {
    OverviewScene(
      rows: model.rows, displays: context.displays, gaps: context.gaps,
      style: OverviewStyle(context.config), current: context.frame(of:))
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
    let switching: Decision
    do {
      switching = try WorkspaceController(context: context).switchWorkspace(
        .number(number), instantly: true, model: &model)
    } catch {
      context.log.warning("overview pick failed - workspace \(number) - \(error)")
      return Decision(effects: [.focusCurrentWorkspace])
    }
    let focus: [Effect] =
      switching.effects.contains(.focusCurrentWorkspace) ? [] : [.focusCurrentWorkspace]
    return Decision(switching.summary, effects: switching.effects + focus)
  }
}
