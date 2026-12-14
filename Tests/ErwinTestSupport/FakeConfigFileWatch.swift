import ErwinServer

@MainActor
package final class FakeConfigFileWatch: ConfigFileWatch {
  package private(set) var watchedPath: String?
  private var onChange: (@MainActor () -> Void)?

  package init() {}

  package func start(path: String, onChange: @escaping @MainActor () -> Void) {
    watchedPath = path
    self.onChange = onChange
  }

  /// The file was written, as an editor's save does.
  package func fire() {
    onChange?()
  }
}
