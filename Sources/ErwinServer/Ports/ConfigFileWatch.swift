/// Says when the config file may have changed, so a saved edit applies without a reload.
@MainActor
package protocol ConfigFileWatch: AnyObject {
  func start(path: String, onChange: @escaping @MainActor () -> Void)
}
