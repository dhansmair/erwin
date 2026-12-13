/// Which gestures each action takes (`[gestures]` in the config). Switching workspaces and
/// scrolling may share a gesture: on a workspace whose layout scrolls it scrolls, elsewhere it
/// switches. The overview shares none: it opens on any workspace.
package struct GestureBindings: Equatable, Sendable {
  /// The overview's gesture that the other action also takes.
  package struct Clash: Equatable, Sendable {
    package let gesture: SwipeGesture
    package let action: GestureAction
  }

  private var bindings: [GestureAction: [GestureBinding]]

  package init(
    workspaces: [GestureBinding] = [.swipe3], scroll: [GestureBinding] = [.swipe3],
    overview: [GestureBinding] = []
  ) {
    bindings = [:]
    self[.workspaces] = workspaces
    self[.scroll] = scroll
    self[.overview] = overview
  }

  /// An action's gestures as set, each once, in the order given.
  package subscript(action: GestureAction) -> [GestureBinding] {
    get { bindings[action] ?? [] }
    set {
      var seen = Set<GestureBinding>()
      bindings[action] = newValue.filter { seen.insert($0).inserted }
    }
  }

  package func gestures(of action: GestureAction, on axis: WorkspaceAxis) -> Set<SwipeGesture> {
    Set(self[action].map { $0.gesture(for: action, on: axis) })
  }

  package func actions(for gesture: SwipeGesture, on axis: WorkspaceAxis) -> Set<GestureAction> {
    Set(GestureAction.allCases.filter { gestures(of: $0, on: axis).contains(gesture) })
  }

  /// The finger counts the actions take.
  package func fingers(of actions: [GestureAction] = GestureAction.allCases) -> Set<Int> {
    Set(actions.flatMap { self[$0].map(\.fingers) })
  }

  /// The first of the overview's gestures, in the order given, that another action takes too.
  package func clash(on axis: WorkspaceAxis) -> Clash? {
    for binding in self[.overview] {
      let gesture = binding.gesture(for: .overview, on: axis)
      if let other = [GestureAction.workspaces, .scroll].first(where: {
        gestures(of: $0, on: axis).contains(gesture)
      }) {
        return Clash(gesture: gesture, action: other)
      }
    }
    return nil
  }
}
