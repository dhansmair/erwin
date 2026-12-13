import ErwinCore
import ErwinRuntime

/// Posts the failure notices the gate lets through, or logs why one wasn't posted.
@MainActor
final class NoticePoster {
  private let notifier: (any Notifier)?
  private let log: ErwinLog
  private let elapsed: @MainActor () -> Duration
  private var gate = NoticeGate()

  init(notifier: (any Notifier)?, clock: any Clock<Duration>, log: ErwinLog) {
    self.notifier = notifier
    self.log = log
    elapsed = Self.stopwatch(on: clock)
  }

  func post(_ notice: Notice, isEnabled: Bool) {
    guard isEnabled else {
      log.debug("notice skipped - \(notice.key) - notifications.enabled is off")
      return
    }
    guard let notifier else {
      log.info("notice skipped - \(notice.key) - erwind doesn't run in Erwin.app")
      return
    }
    guard gate.admits(notice.key, saying: notice.title + "\n" + notice.body, at: elapsed()) else {
      log.debug("notice skipped - \(notice.key) - posted moments ago")
      return
    }
    log.info("notice posting - \(notice.key)")
    notifier.post(notice)
  }

  func withdraw(_ key: String) {
    gate.forget(key)
    notifier?.withdraw(key)
  }

  /// The time since now on `clock`: the gate compares offsets, and `any Clock`'s instants can't
  /// be subtracted without opening it.
  private static func stopwatch<C: Clock<Duration>>(on clock: C) -> @MainActor () -> Duration {
    let start = clock.now
    return { start.duration(to: clock.now) }
  }
}
