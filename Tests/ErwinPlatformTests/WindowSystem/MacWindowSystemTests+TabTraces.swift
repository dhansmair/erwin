import ApplicationServices
import CoreGraphics
import ErwinCore
import ErwinServer
import Testing

@testable import ErwinPlatform

/// Native tab sequences recorded on real apps, replayed with the burst under test settled at every
/// point it can be split at. An app's notifications arrive apart as often as together (a
/// millisecond each in Finder on macOS 27, #153), so what erwind makes of a burst must not depend
/// on where a settle falls in it.
@Suite("MacWindowSystem: recorded tab traces")
@MainActor
struct MacWindowSystemTabTracesTests {
  @Test(arguments: TabTrace.recorded)
  func everySplitOfTheBurstEndsTheSame(_ trace: TabTrace) async {
    guard let issue = trace.knownIssue else {
      await expectEverySplit(of: trace)
      return
    }
    await withKnownIssue("#\(issue)") { await expectEverySplit(of: trace) }
  }

  private func expectEverySplit(of trace: TabTrace) async {
    for splits in trace.splits {
      let outcome = await replay(trace, settlingAfter: splits)
      #expect(outcome == trace.expected, "settled after posts \(splits.sorted())")
    }
  }

  private func replay(_ trace: TabTrace, settlingAfter splits: Set<Int>) async -> TabTrace.Outcome {
    let harness = WindowSystemHarness()
    harness.addApp(TabTrace.app, windows: TabTrace.windows)
    harness.accessibility.focus(TabTrace.windows.first, in: TabTrace.app)
    await harness.start()
    for step in trace.setup { step.apply(to: harness.accessibility) }
    _ = await harness.takeEvents()
    var events: [WindowEvent] = []
    var post = 0
    for step in trace.burst {
      step.apply(to: harness.accessibility)
      guard case .post = step else { continue }
      if splits.contains(post) { events += await harness.takeEvents() }
      post += 1
    }
    events += await harness.takeEvents()
    return TabTrace.Outcome(
      events, shown: harness.windowSystem.snapshot().map(\.id.rawValue),
      checkingFocus: trace.expected.focused != nil)
  }
}

/// What an app did in a recording (`live-check ax-events`): the state Accessibility showed, as
/// read at the end of the burst, and the notifications in the order they came. It starts from
/// windows 1 and 2 of one app, 1 focused, and the setup, a burst replayed whole.
struct TabTrace: Sendable, CustomTestStringConvertible {
  static let app: pid_t = 100
  static let windows: [UInt32] = [1, 2]

  enum Step: Sendable {
    /// `tab` is shown in `window`'s place, in its frame, the group's tabs `tabs`.
    case showTab(UInt32, inPlaceOf: UInt32, tabs: Int)
    /// `AXWindows` lists the window again, as a tab moved to a window of its own.
    case list(UInt32)
    case close(UInt32)
    case move(UInt32, frame: CGRect)
    case focus(UInt32)
    case post(String, UInt32)

    @MainActor
    func apply(to accessibility: FakeAXClient) {
      switch self {
      case .showTab(let tab, let window, let tabs):
        accessibility.showTab(tab, inPlaceOf: window, tabs: tabs)
      case .list(let window): accessibility.list(window)
      case .close(let window): accessibility.removeWindow(window)
      case .move(let window, let frame): accessibility.change(window, frame: frame)
      case .focus(let window): accessibility.focus(window, in: TabTrace.app)
      case .post(let notification, let window):
        accessibility.post(notification, for: window, in: TabTrace.app)
      }
    }
  }

  /// What the burst reported, and the windows reported at the end.
  struct Replacement: Equatable {
    let old: UInt32
    let new: UInt32
  }

  struct Outcome: Equatable, CustomStringConvertible {
    var shown: [UInt32]
    var replaced: [Replacement] = []
    var created: [UInt32] = []
    var destroyed: [UInt32] = []
    /// The last window reported focused, if the trace checks it.
    var focused: UInt32?

    init(
      shown: [UInt32], replaced: [Replacement] = [], created: [UInt32] = [],
      destroyed: [UInt32] = [], focused: UInt32? = nil
    ) {
      self.shown = shown.sorted()
      self.replaced = replaced
      self.created = created.sorted()
      self.destroyed = destroyed.sorted()
      self.focused = focused
    }

    init(_ events: [WindowEvent], shown: [UInt32], checkingFocus: Bool) {
      let replaced = events.compactMap { event -> Replacement? in
        guard case .replaced(let old, let new) = event else { return nil }
        return Replacement(old: old.rawValue, new: new.id.rawValue)
      }
      self.init(
        shown: shown, replaced: replaced, created: events.created, destroyed: events.destroyed,
        focused: checkingFocus ? events.focused.last ?? nil : nil)
    }

    var description: String {
      let replacements = replaced.map { "\($0.old)→\($0.new)" }
      return "shown \(shown), replaced \(replacements), created \(created), "
        + "destroyed \(destroyed), focused \(focused.map(String.init) ?? "-")"
    }
  }

  let name: String
  var setup: [Step] = []
  let burst: [Step]
  let expected: Outcome
  /// The issue of a known failure, at some split at least.
  var knownIssue: Int?

  var testDescription: String { name }

  /// Every set of posts a settle may follow: any but the last, which is always settled after.
  var splits: [Set<Int>] {
    let posts = burst.filter { if case .post = $0 { true } else { false } }.count
    let points = max(0, posts - 1)
    return (0..<(1 << points)).map { mask in
      Set((0..<points).filter { mask & (1 << $0) != 0 })
    }
  }
}
