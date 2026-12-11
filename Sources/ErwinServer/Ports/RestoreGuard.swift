/// Marks the time a start spends applying the state file. A state that crashes erwind would
/// otherwise crash every start after it, since the file is kept; the next start finds the mark
/// and drops the file. The real one is a file beside the state file
/// (`ErwinPlatform.MacRestoreGuard`); tests use a fake.
@MainActor
package protocol RestoreGuard: AnyObject {
  func restoreStarting()
  func restoreFinished()
}
