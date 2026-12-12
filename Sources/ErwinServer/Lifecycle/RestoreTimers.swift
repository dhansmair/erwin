/// The waits after a start that took over a state file.
@MainActor
final class RestoreTimers {
  /// Waits for the windows of a restore that appear late before the restore counts as done.
  let settling: Debounce
  /// Ends the wait for windows by their app after a reboot (`LateHandOver`).
  let appSlotExpiry: Debounce

  init(clock: any Clock<Duration>) {
    settling = Debounce(clock: clock)
    appSlotExpiry = Debounce(clock: clock)
  }
}
