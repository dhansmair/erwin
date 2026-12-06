/// What the overview shows of each window (`overview.pictures`): its stream, moving while the
/// overview is shown, or the picture taken as it opened.
package enum OverviewPictures: String, CaseIterable, Sendable {
  case live
  case still
}
