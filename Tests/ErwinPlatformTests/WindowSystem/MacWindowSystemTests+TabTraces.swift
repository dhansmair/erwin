import ApplicationServices
import CoreGraphics
import ErwinCore
import ErwinServer
import Testing

@testable import ErwinPlatform

/// Native tab sequences recorded on real apps, replayed with each burst settled at every point it
/// can be split at. An app's notifications arrive apart as often as together (a millisecond each
/// in Finder on macOS 27, #153), so what erwind makes of a burst must not depend on where a settle
/// falls in it.
@Suite("MacWindowSystem: recorded tab traces")
@MainActor
struct MacWindowSystemTabTracesTests {
  @Test(arguments: TabTrace.recorded)
  func everySplitOfABurstEndsTheSame(_ trace: TabTrace) async {
    guard let issue = trace.knownIssue else {
      await expectEverySplit(of: trace)
      return
    }
    await withKnownIssue("#\(issue)") { await expectEverySplit(of: trace) }
  }

  private func expectEverySplit(of trace: TabTrace) async {
    for split in trace.splits {
      let outcome = await replay(trace, split)
      let posts = split.posts.sorted()
      #expect(
        outcome == trace.expected,
        "burst \(split.burst) settled after posts \(posts), shown from post \(split.stateShown)")
    }
  }

  /// The events once every read waiting to be tried again has been: time passes between bursts,
  /// and before erwind places what a burst did.
  private func settledAfterRetries(_ harness: WindowSystemHarness) async -> [WindowEvent] {
    var events = await harness.takeEvents()
    for _ in 0..<AppTabs.readAttempts {
      harness.clock.advance(by: AppTabs.readRetryDelay)
      events += await harness.takeEvents()
    }
    return events
  }

  private func replay(_ trace: TabTrace, _ split: TabTrace.Split) async -> TabTrace.Outcome {
    let harness = WindowSystemHarness()
    harness.addApp(TabTrace.app)
    trace.start.apply(to: harness)
    await harness.start()
    // Recorded on tiled windows: erwind placed them where they start.
    for window in trace.start.listed {
      let frame = trace.start.frames[window] ?? WindowSystemHarness.frame(of: window)
      _ = try? harness.windowSystem.setFrame(frame, of: WindowID(window))
    }
    _ = await harness.takeEvents()
    var events: [WindowEvent] = []
    var shown = trace.start
    for (index, burst) in trace.bursts.enumerated() {
      var post = 0
      var isSettled = false
      var waiting: TabTrace.AppState?
      for step in burst {
        // erwind places windows once it has settled what the burst did.
        if case .placed = step, !isSettled {
          events += await settledAfterRetries(harness)
          isSettled = true
        }
        if case .state(let state) = step {
          if index == split.burst, split.stateShown > 0 {
            TabTrace.AppState.changing(from: shown, to: state).apply(to: harness)
            waiting = state
          } else {
            state.apply(to: harness)
          }
          shown = state
          continue
        }
        if step.isNotification, post == split.stateShown, let state = waiting {
          state.apply(to: harness)
          waiting = nil
        }
        step.apply(to: harness)
        guard step.isNotification else { continue }
        if index == split.burst, split.posts.contains(post) { events += await harness.takeEvents() }
        post += 1
      }
      events += await settledAfterRetries(harness)
    }
    let snapshot = harness.windowSystem.snapshot()
    return TabTrace.Outcome(
      events, shown: snapshot.map(\.id.rawValue),
      unlisted: snapshot.filter(\.isUnlisted).map(\.id.rawValue),
      checkingFocus: trace.expected.focused != nil)
  }
}

/// What one app did in a recording (`live-check ax-events --trace`): the state it started in, then
/// bursts of notifications, each with the state the app showed once the burst was over. The
/// notifications are replayed in that state, as an app has finished its change by the time erwind
/// reads it.
struct TabTrace: Sendable, CustomTestStringConvertible {
  static let app: pid_t = 100

  /// What the app shows: `AXWindows` lists `listed`, in that order; `hidden` are its windows not
  /// listed (hidden tabs, or windows on another Space); `tabs` the tab count of each listed window
  /// with a tab group. A window not in `frames` is in `WindowSystemHarness.frame(of:)`.
  struct AppState: Sendable {
    var listed: [UInt32]
    var hidden: [UInt32] = []
    var tabs: [UInt32: Int] = [:]
    var frames: [UInt32: CGRect] = [:]
    var focused: UInt32?

    /// The app part way from `before` to `after`: its new windows already there, but its list,
    /// tab counts, frames and focus still those of before, as an app may notify of a window it
    /// doesn't list yet (Finder, #153). Its closed windows are there until it shows `after`.
    static func changing(from before: AppState, to after: AppState) -> AppState {
      let windows = before.listed + before.hidden + after.listed + after.hidden
      var seen = Set(before.listed)
      return AppState(
        listed: before.listed, hidden: windows.filter { seen.insert($0).inserted },
        tabs: before.tabs, frames: after.frames.merging(before.frames) { _, old in old },
        focused: before.focused)
    }

    @MainActor
    func apply(to harness: WindowSystemHarness) {
      let windows = listed + hidden
      let frames = Dictionary(
        uniqueKeysWithValues: windows.map {
          ($0, self.frames[$0] ?? WindowSystemHarness.frame(of: $0))
        })
      harness.accessibility.setWindows(of: TabTrace.app, listed: listed, frames: frames, tabs: tabs)
      harness.accessibility.focus(focused, in: TabTrace.app)
    }
  }

  enum Step: Sendable {
    /// The state the app shows from now on: windows not in it have closed.
    case state(AppState)
    case post(String, UInt32)
    case activate
    /// erwind moved the window there in reply, as `WindowMover` does, through the window system.
    case placed(UInt32, CGRect)

    var isNotification: Bool {
      switch self {
      case .post, .activate: true
      case .state, .placed: false
      }
    }

    var isClose: Bool {
      if case .post(kAXUIElementDestroyedNotification, _) = self { true } else { false }
    }

    @MainActor
    func apply(to harness: WindowSystemHarness) {
      switch self {
      case .state(let state): state.apply(to: harness)
      case .post(let notification, let window):
        harness.accessibility.post(notification, for: window, in: TabTrace.app)
      case .activate: harness.workspace.activate(TabTrace.app)
      case .placed(let window, let frame):
        // Refused for a window the window system holds as a hidden tab, as erwind's move would be.
        _ = try? harness.windowSystem.setFrame(frame, of: WindowID(window))
      }
    }
  }

  struct Replacement: Equatable {
    let old: UInt32
    let new: UInt32
  }

  /// What the bursts reported, and the windows reported at the end, with those of them unlisted,
  /// which have no slot.
  struct Outcome: Equatable, CustomStringConvertible {
    var shown: [UInt32]
    var unlisted: [UInt32]
    var replaced: [Replacement]
    var created: [UInt32]
    var destroyed: [UInt32]
    var tabbed: [UInt32]
    /// The last window reported focused, if the trace checks it.
    var focused: UInt32?

    init(
      shown: [UInt32], unlisted: [UInt32] = [], replaced: [Replacement] = [],
      created: [UInt32] = [], destroyed: [UInt32] = [], tabbed: [UInt32] = [],
      focused: UInt32? = nil
    ) {
      self.shown = shown.sorted()
      self.unlisted = unlisted.sorted()
      self.replaced = replaced
      self.created = created.sorted()
      self.destroyed = destroyed.sorted()
      self.tabbed = tabbed.sorted()
      self.focused = focused
    }

    init(_ events: [WindowEvent], shown: [UInt32], unlisted: [UInt32], checkingFocus: Bool) {
      self.init(
        shown: shown, unlisted: unlisted, replaced: events.replaced, created: events.created,
        destroyed: events.destroyed, tabbed: events.tabbed,
        focused: checkingFocus ? events.focused.last ?? nil : nil)
    }

    var description: String {
      let replacements = replaced.map { "\($0.old)→\($0.new)" }
      return "shown \(shown), unlisted \(unlisted), replaced \(replacements), created \(created), "
        + "destroyed \(destroyed), tabbed \(tabbed), focused \(focused.map(String.init) ?? "-")"
    }
  }

  /// One replay: the posts of burst `burst` that a settle follows, and the post from which the app
  /// shows the burst's state, before which it shows the state it changes from; the other bursts
  /// whole, in their state.
  struct Split {
    let burst: Int
    let posts: Set<Int>
    let stateShown: Int
  }

  let name: String
  let start: AppState
  let bursts: [[Step]]
  let expected: Outcome
  /// The issue of a known failure, at some split at least.
  var knownIssue: Int?

  static let recorded =
    transcribedOnMacOS26 + finderOnMacOS27 + textEditOnMacOS27 + terminalOnMacOS27
    + ghosttyOnMacOS27

  var testDescription: String { name }

  /// Every burst split every way, any post but its last followed by a settle, as the last always
  /// is, with the app showing its new state from any post up to the last, and no later than a
  /// window's close. One burst at a time, so the replays grow with the bursts' lengths, not their
  /// product.
  var splits: [Split] {
    bursts.indices.flatMap { index -> [Split] in
      let posts = bursts[index].filter(\.isNotification)
      let points = max(0, posts.count - 1)
      let latestState = min(points, posts.firstIndex(where: \.isClose) ?? points)
      return (0...latestState).flatMap { stateShown in
        (0..<(1 << points)).map { mask in
          Split(
            burst: index, posts: Set((0..<points).filter { mask & (1 << $0) != 0 }),
            stateShown: stateShown)
        }
      }
    }
  }
}
