/// What a window in the overview shows.
enum OverviewWindowContent {
  /// Nothing yet: its picture is still being taken.
  case waiting
  case picture(WindowPicture)
}
