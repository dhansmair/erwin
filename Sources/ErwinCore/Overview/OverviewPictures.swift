/// What the overview shows of each window (`overview.pictures`): its stream, moving while the
/// overview is shown, the picture taken as it opened, or an outline with its app's icon.
package enum OverviewPictures: String, CaseIterable, Sendable {
  case live
  case still
  case outlines

  /// Live and still pictures need the Screen Recording permission.
  package var wantsPermission: Bool { self != .outlines }

  /// What can be shown: without the permission, outlines.
  package func permitted(_ canTakePictures: Bool) -> Self {
    canTakePictures ? self : .outlines
  }
}
