import ErwinCore

/// What a swipe that begins moves: the windows themselves, their pictures over a panel
/// (`slides.mode = "pictures"`, between workspaces only), or nothing until the fingers lift (a
/// swipe between workspaces one above the other, without pictures).
enum SwipeStart {
  case windows(SwipeSession)
  case pictures(PictureSwipe)
  case steps(WorkspaceStepSwipe)
}
