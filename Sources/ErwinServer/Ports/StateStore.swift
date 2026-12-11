import ErwinCore

/// Keeps the workspaces for the next start. The real one is the state file
/// (`ErwinPlatform.MacStateStore`); tests use a fake.
@MainActor
package protocol StateStore: AnyObject {
  func save(_ state: SavedState)
}
