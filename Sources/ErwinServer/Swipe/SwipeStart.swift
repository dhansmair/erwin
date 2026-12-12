import ErwinCore

/// What a swipe that begins moves: the windows themselves, or their pictures over a panel
/// (`slides.mode = "pictures"`, on the row of workspaces only).
enum SwipeStart {
  case windows(SwipeSession)
  case pictures(PictureSwipe)
}
