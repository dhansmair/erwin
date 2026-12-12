import CoreGraphics
import ErwinClient
import ErwinConfig
import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A running erwind on fakes, set up as a context (displays, which windows each workspace holds,
/// the layout), given inputs in the words of `docs/`, and read back as what the user would see:
/// each workspace's list, the frames, which windows are parked. See `devdocs/testing-strategy.md`.
///
/// Each input runs until things are quiet: the events handled, and the clock advanced until no
/// animation, swipe or debounce waits on it.
@MainActor
struct Scenario {
  let harness: ManagerHarness
  let pointer = FakePointer()
  /// What the window server stacks where: the tiled windows, and whatever a test puts in front.
  let stacking = FakeStacking()
  let gapCursor = FakeGapCursor()
  let screenNotice = FakeScreenNotice()
  let overview = FakeOverviewPresenter()
  let slides = FakeSlidePresenter()
  /// The notifications erwind posted.
  let notifier = FakeNotifier()
  let restoreGuard = FakeRestoreGuard()
  let stateStore = FakeStateStore()
  /// Whether erwind writes its workspaces down (into `stateStore`). Off unless asked for: a write
  /// is due 2 s after a change, and running the clock frame by frame to it doubles the suite's
  /// time, while writing only reads the model.
  let savesState: Bool
  /// The menu bar items: what erwind last showed in them.
  let indicator = FakeIndicator()
  let clock = TestClock()
  /// How far the clock moves for each frame of an animation.
  let frameInterval: Duration
  private let displays: FakeDisplays
  private let gate: FakeGate

  /// `workspaces` maps a workspace number to its windows, in list order; each starts focused on
  /// its first window. `showing` lists the workspaces on screen; by default each display shows
  /// its first. Numbers belong to displays as the config's defaults say (1 to 4 on display 1, 5
  /// to 8 on display 2). With `animates`, animations step frame by frame on `clock` instead of
  /// snapping, so a test can see the windows on their way; a slide between workspaces takes
  /// `slide`.
  ///
  /// erwind starts from these workspaces as after a restart: it takes them over from a hand-over
  /// state and finds each window where the previous erwind left it, on its workspace's display,
  /// parked unless its workspace is on screen.
  init(
    displays: [DisplayInfo] = [FakeDisplays.main],
    workspaces: [Int: [UInt32]],
    showing: [Int] = [],
    layout: LayoutKind = .tall,
    config: Config = Config(),
    configFile: FakeConfigFile? = nil,
    gate: FakeGate = FakeGate(isTrusted: true),
    animates: Bool = false,
    slide: Duration = Animator.defaultDuration,
    frameInterval: Duration = Animator.defaultFrameInterval
  ) async {
    self.frameInterval = frameInterval
    savesState = false
    self.gate = gate
    self.displays = FakeDisplays(displays: displays)
    // Displays of its own: a manager consumes its displays' changes, so the probe must not see
    // the ones a test sends.
    let probe = ManagerHarness(
      windows: [], displays: FakeDisplays(displays: displays), config: config)
    let arranged = probe.manager.rows.keys.compactMap { probe.manager.display(for: $0) }
    guard var saved = probe.manager.handOver(), var rows = saved.displays else {
      preconditionFailure("a running erwind hands its workspaces over")
    }
    Self.place(workspaces, showing: showing, layout: layout, in: &rows)
    saved.displays = rows
    saved.seen = workspaces.values.flatMap { $0 }.map(WindowID.init)
    harness = ManagerHarness(
      windows: Self.windows(in: rows, on: arranged), displays: self.displays, gate: gate,
      animator: animates
        ? Animator(duration: slide, frameInterval: frameInterval, clock: clock) : .snap,
      config: config, configFile: configFile,
      pointer: pointer, stacking: stacking, gapCursor: gapCursor, screenNotice: screenNotice,
      overviewPresenter: overview, slidePresenter: slides, notifier: notifier,
      indicator: indicator,
      clock: clock,
      restoring: saved)
    await runUntilQuiet()
  }

  /// erwind starts for the first time with `windows` open, as `erwin start` finds them, and
  /// tiles them. Their frames are where `erwin stop` and `tiling off` put them back. What erwind
  /// asked of the window system to tile them stays recorded in `windowSystem`.
  init(
    openAtStart windows: [WindowInfo],
    displays: [DisplayInfo] = [FakeDisplays.main],
    config: Config = Config(),
    configFile: FakeConfigFile? = nil,
    gate: FakeGate = FakeGate(isTrusted: true),
    animates: Bool = false,
    slide: Duration = Animator.defaultDuration,
    frameInterval: Duration = Animator.defaultFrameInterval,
    savesState: Bool = false
  ) async {
    self.frameInterval = frameInterval
    self.savesState = savesState
    self.gate = gate
    self.displays = FakeDisplays(displays: displays)
    harness = ManagerHarness(
      windows: windows, displays: self.displays, gate: gate,
      animator: animates
        ? Animator(duration: slide, frameInterval: frameInterval, clock: clock) : .snap,
      config: config, configFile: configFile,
      pointer: pointer, stacking: stacking, gapCursor: gapCursor, screenNotice: screenNotice,
      overviewPresenter: overview, slidePresenter: slides, notifier: notifier,
      indicator: indicator,
      clock: clock,
      stateStore: savesState ? stateStore : nil, clearRecordedCalls: false)
    await runUntilQuiet()
  }

  /// The erwind that `previous` hands `saved` over to on `erwin restart`, started with `config`
  /// behind `gate`. It finds `windows`, and keeps the calls `previous` recorded.
  private init(
    after previous: Scenario, saved: SavedState?, windows: [WindowInfo], config: Config,
    gate: FakeGate, savedInThisBoot: Bool = true
  ) async {
    frameInterval = previous.frameInterval
    savesState = previous.savesState
    self.gate = gate
    displays = FakeDisplays(displays: previous.displays.displays)
    harness = ManagerHarness(
      windows: windows, displays: displays, gate: gate, config: config,
      pointer: pointer, stacking: stacking, gapCursor: gapCursor, screenNotice: screenNotice,
      overviewPresenter: overview, slidePresenter: slides, notifier: notifier,
      indicator: indicator,
      clock: clock,
      restoring: saved, savedInThisBoot: savedInThisBoot, restoreGuard: restoreGuard,
      stateStore: savesState ? stateStore : nil,
      clearRecordedCalls: false)
    await runUntilQuiet()
  }

  private static func place(
    _ workspaces: [Int: [UInt32]], showing: [Int], layout: LayoutKind,
    in rows: inout [SavedState.SavedDisplay]
  ) {
    for (number, windows) in workspaces {
      guard let display = rows.firstIndex(where: { $0.numbers.contains(number) }),
        let index = rows[display].numbers.firstIndex(of: number)
      else { preconditionFailure("no display has workspace \(number)") }
      let ids = windows.map(WindowID.init)
      rows[display].workspaces[index].windows = ids
      rows[display].workspaces[index].focused = ids.first
    }
    for display in rows.indices {
      for index in rows[display].workspaces.indices {
        rows[display].workspaces[index].layout = layout
      }
      if let shown = showing.compactMap({ rows[display].numbers.firstIndex(of: $0) }).first {
        rows[display].currentIndex = shown
      }
    }
  }

  /// The windows of `rows`, each on its display (`arranged`, in the same order), parked unless
  /// its workspace is on screen.
  private static func windows(
    in rows: [SavedState.SavedDisplay], on arranged: [DisplayInfo]
  ) -> [WindowInfo] {
    zip(rows, arranged).flatMap { row, display in
      row.workspaces.indices.flatMap { index in
        row.workspaces[index].windows.enumerated().map { position, windowID in
          let area = display.visibleFrame
          let frame = CGRect(
            x: area.minX + 50 + CGFloat(position) * 50, y: area.minY + 50, width: 300,
            height: 200)
          let isShown = index == row.currentIndex
          return makeWindow(
            id: windowID.rawValue,
            frame: isShown ? frame : Parking.frame(for: frame, on: display))
        }
      }
    }
  }

  // MARK: - Inputs

  /// Runs `erwin <command>` (as typed, without `erwin`) and returns erwind's answer.
  @discardableResult
  func command(_ command: String) async -> Response {
    let response = await start(command)
    await runUntilQuiet()
    return response
  }

  /// Gives `erwin <command>` and returns erwind's answer before the first frame of what it
  /// starts, so a test can follow an animation with `wait(_:)`.
  @discardableResult
  func start(_ command: String) async -> Response {
    let words = command.split(separator: " ").map(String.init)
    guard let invocation = try? CommandLineParser.parse(words),
      case .send(let request) = invocation.action
    else {
      Issue.record("not a command for erwind: \(command)")
      return .error("not a command")
    }
    let response = harness.manager.handle(request)
    await harness.settle()
    return response
  }

  /// A request as any client may send it, including ones the CLI never makes; returns
  /// erwind's answer.
  @discardableResult
  func send(_ request: Request) async -> Response {
    let response = harness.manager.handle(request)
    await runUntilQuiet()
    return response
  }

  /// The user clicks into `window`, or macOS focuses it.
  func focus(_ window: UInt32) async {
    harness.windowSystem.send(.focused(WindowID(window)))
    await runUntilQuiet()
  }

  /// macOS focuses `windows` one after the other, faster than focus settles, as when an app comes
  /// to the front on the window it remembers on its way to the one asked for.
  func focusInTurn(_ windows: UInt32...) async {
    for window in windows { harness.windowSystem.send(.focused(WindowID(window))) }
    await runUntilQuiet()
  }

  /// An app opens `window`.
  func open(_ window: WindowInfo) async {
    harness.windowSystem.windows.append(window)
    harness.windowSystem.send(.created(window))
    await runUntilQuiet()
  }

  /// `window` closes, by its app or its close button.
  func close(_ window: UInt32) async {
    harness.windowSystem.windows.removeAll { $0.id.rawValue == window }
    harness.windowSystem.send(.destroyed(WindowID(window)))
    await runUntilQuiet()
  }

  /// macOS reports `window` changed: minimized or back, full screen, moved, a dialog.
  func change(_ window: WindowInfo) async {
    if let index = harness.windowSystem.windows.firstIndex(where: { $0.id == window.id }) {
      harness.windowSystem.windows[index] = window
    }
    harness.windowSystem.send(.updated(window))
    await runUntilQuiet()
  }

  /// Lets `time` pass in one go, as when moving the windows took that long, and lets erwind
  /// handle what is due.
  func wait(_ time: Duration) async {
    clock.advance(by: time)
    await harness.settle()
  }

  /// The displays change to `connected` (one plugged in or unplugged, or the Mac waking), and
  /// erwind waits for them to settle.
  func changeDisplays(to connected: [DisplayInfo]) async {
    await beginDisplayChange(to: connected)
    await runUntilQuiet()
  }

  /// macOS reports that the displays are now `connected`; erwind waits for them to settle, which
  /// a test lets happen with `wait(_:)`.
  func beginDisplayChange(to connected: [DisplayInfo]) async {
    displays.displays = connected
    displays.sendChange()
    await harness.settle()
  }

  /// `erwin stop`: erwind puts every window back where it was before it moved it.
  func stop() async {
    harness.manager.stop()
    await harness.settle()
  }

  /// `erwin restart`: this erwind hands its workspaces over, and the next one, with `config`,
  /// takes over behind `gate`. The windows in `closing` close in between, or belong to apps that
  /// haven't answered the next erwind yet. With `puttingWindowsBack`, as on a restart onto
  /// another grant, this erwind first puts every window back where it was. Read the next one's
  /// view from the scenario returned.
  func restart(
    config: Config = Config(), closing: [UInt32] = [], puttingWindowsBack: Bool = false,
    gate: FakeGate = FakeGate(isTrusted: true)
  ) async -> Scenario {
    let saved = harness.manager.handOver(puttingWindowsBack: puttingWindowsBack)
    let windows = windowSystem.windows.filter { !closing.contains($0.id.rawValue) }
    return await Scenario(
      after: self, saved: saved, windows: windows, config: config, gate: gate)
  }

  /// `erwin restart` with the Mac restarted in between: the next erwind finds `windows`, which
  /// are new windows with other IDs, and the state this erwind handed over.
  func restart(afterRebootWith windows: [WindowInfo]) async -> Scenario {
    let saved = harness.manager.handOver()
    return await Scenario(
      after: self, saved: saved, windows: windows, config: Config(),
      gate: FakeGate(isTrusted: true), savedInThisBoot: false)
  }

  /// `erwin stop`, then `erwin start`: this erwind puts every window back and writes its
  /// workspaces down, and the next one, behind `gate`, carries on from them. Read the next one's
  /// view from the scenario returned.
  func stopAndStart(gate: FakeGate = FakeGate(isTrusted: true)) async -> Scenario {
    let saved = harness.manager.stop()
    await harness.settle()
    return await Scenario(
      after: self, saved: saved, windows: windowSystem.windows, config: Config(), gate: gate)
  }

  /// The user grants Accessibility permission, and erwind, which was waiting for it, starts.
  func grantPermission() async {
    gate.isTrusted = true
    harness.manager.startIfPermitted()
    await runUntilQuiet()
  }

  /// How far ahead `runUntilQuiet` looks: only the end of the wait for windows by their app after
  /// a reboot (`WindowManager.appSlotLifetime`, 3 minutes) is further, and a test that needs it
  /// runs the clock there with `wait`. Anything due sooner is run, or reported as still busy.
  static let quietHorizon: Duration = .seconds(60)

  /// Lets the manager handle what it was sent, and advances the clock until nothing due within
  /// `quietHorizon` waits on it.
  func runUntilQuiet() async {
    await harness.settle()
    for _ in 0..<1000 {
      guard clock.hasSleepers(dueWithin: Self.quietHorizon) else { return }
      clock.advance(by: frameInterval)
      await harness.settle()
    }
    Issue.record("still busy after 1000 frames")
  }
}
