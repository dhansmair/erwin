extension Notice {
  /// erwind asked for the Screen Recording permission to slide with pictures: macOS tells a
  /// process of a grant only once it restarts.
  package static let slidePicturesNeedRestart = Notice(
    key: "slide-pictures", title: "Restart erwin to slide with pictures",
    body: "Once Screen Recording is allowed for erwin, run `erwin restart`. Until then the "
      + "windows themselves slide.",
    opening: .config)
}
