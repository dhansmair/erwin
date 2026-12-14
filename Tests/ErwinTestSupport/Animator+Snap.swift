import ErwinServer

extension Animator {
  /// An animator that never animates, whatever duration an animation asks for (see `over`).
  package static var snap: Animator { Animator(duration: .zero) }
}
