import ErwinCore

/// The overview of every display's workspaces. The real one takes pictures of the windows and
/// draws them in panels of erwind's own (`ErwinPlatform.MacOverviewPresenter`); tests use a fake.
@MainActor
package protocol OverviewPresenter: AnyObject {
  /// What the user picks in the overview, from the moment the manager starts.
  var events: AsyncStream<OverviewEvent> { get }
  /// Whether it may take pictures of the windows (the Screen Recording permission).
  var canTakePictures: Bool { get }
  /// Shows `scene` on every display in it; the pictures come in without holding up the caller.
  /// Without the Screen Recording permission it opens macOS's prompt and shows nothing.
  func show(_ scene: OverviewScene) throws(OverviewFailure)
  /// Closes the overview, into the card of workspace `number` if given, or back out to the
  /// current workspaces.
  func hide(into number: Int?)
}
