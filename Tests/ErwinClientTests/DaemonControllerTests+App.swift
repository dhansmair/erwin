import ErwinCore
import ErwinProtocol
import Testing

@testable import ErwinClient

/// `erwin start` launches the `Erwin.app` next to `erwin` when there is one, so erwind holds its
/// own Accessibility grant, and the bare `erwind` otherwise.
@Suite("DaemonController: the app")
struct DaemonControllerAppTests {
  private let app = AppLaunch(
    path: FakeDaemonSystem.appPath, installedPath: FakeDaemonSystem.installedAppPath,
    environment: ["ERWIN_SOCKET": "/home/.erwin/erwin.sock"])

  private func controller(_ system: FakeDaemonSystem, hasApp: Bool = true) -> DaemonController {
    if hasApp { system.executables.insert(app.executablePath) }
    return DaemonController(
      system: system, serverPath: FakeDaemonSystem.serverPath, logPath: FakeDaemonSystem.logPath,
      app: app)
  }

  @Test func startLaunchesTheApp() {
    let system = FakeDaemonSystem()
    let response = controller(system).run(.start)
    #expect(response == .message("started erwind (pid 200), output in /home/.erwin/erwin.log"))
    #expect(system.launchedApps.map(\.path) == [FakeDaemonSystem.appPath])
    #expect(system.launchedApps.map(\.environment) == [app.environment])
    #expect(system.spawned.isEmpty)
  }

  @Test func startRunsTheBareErwindWithoutTheApp() {
    let system = FakeDaemonSystem()
    _ = controller(system, hasApp: false).run(.start)
    #expect(system.launchedApps.isEmpty)
    #expect(system.spawned.map(\.executable) == [FakeDaemonSystem.serverPath])
  }

  @Test func restartLaunchesTheAppAfterTheHandOver() {
    let system = FakeDaemonSystem()
    system.server = .running(FakeDaemonSystem.status(pid: 77, executablePath: app.executablePath))
    let response = controller(system).run(.restart)
    #expect(
      response
        == .message("restarted erwind (pid 77 → 200), output in /home/.erwin/erwin.log"))
    #expect(system.handedOver == [77])
    #expect(system.launchedApps.count == 1)
  }

  @Test func anAppOlderThanTheErwindNextToItIsRefused() {
    let system = FakeDaemonSystem()
    system.modificationDates[app.executablePath] = FakeDaemonSystem.start.addingTimeInterval(-60)
    #expect(
      controller(system).run(.start)
        == .error(DaemonError.staleApp(FakeDaemonSystem.appPath).description))
    #expect(system.launchedApps.isEmpty)
    #expect(system.spawned.isEmpty)
  }

  /// The app holds a grant of its own, maybe none yet: until it has one, it couldn't take on the
  /// parked windows of an erwind that ran under the terminal's.
  /// The workspaces are handed over all the same, and come back once the app has its grant.
  @Test func restartFromTheBareErwindToTheAppPutsTheWindowsBack() {
    let system = FakeDaemonSystem()
    system.server = .running(FakeDaemonSystem.status(pid: 77))
    let response = controller(system).run(.restart)
    #expect(system.handedOverPuttingWindowsBack == [77])
    #expect(system.handedOver.isEmpty)
    #expect(system.terminated.isEmpty)
    #expect(system.launchedApps.count == 1)
    #expect(
      response
        == .message(
          "restarted erwind (pid 77 → 200), output in /home/.erwin/erwin.log\n(the new erwind "
            + "runs from elsewhere, with a permission of its own, so the old one put its windows "
            + "back where they were; they go back to their workspaces once the new one has the "
            + "permission)"))
  }

  @Test func restartFromTheAppToTheBareErwindPutsTheWindowsBack() {
    let system = FakeDaemonSystem()
    system.server = .running(FakeDaemonSystem.status(pid: 77, executablePath: app.executablePath))
    _ = controller(system, hasApp: false).run(.restart)
    #expect(system.handedOverPuttingWindowsBack == [77])
    #expect(system.spawned.count == 1)
  }

  /// An erwind from before SIGUSR2 would die on it without cleaning up, leaving windows parked.
  @Test func aErwindTooOldToPutWindowsBackOnAHandOverIsStopped() {
    let system = FakeDaemonSystem()
    system.server = .running(FakeDaemonSystem.status(pid: 77, putsWindowsBack: nil))
    let response = controller(system).run(.restart)
    #expect(system.terminated == [77])
    #expect(system.handedOverPuttingWindowsBack.isEmpty)
    #expect(
      response
        == .message(
          "restarted erwind (pid 77 → 200), output in /home/.erwin/erwin.log\n(the new erwind "
            + "runs from elsewhere, with a permission of its own, so the old one put its windows "
            + "back where they were)"))
  }

  @Test func statusWarnsWhenTheRunningAppIsOlderThanTheErwindNextToIt() {
    let system = FakeDaemonSystem()
    system.server = .running(FakeDaemonSystem.status(pid: 77, executablePath: app.executablePath))
    system.modificationDates[app.executablePath] = FakeDaemonSystem.start.addingTimeInterval(-60)
    guard case .message(let text) = controller(system).run(.status) else {
      Issue.record("status reported an error")
      return
    }
    #expect(text.contains("warning: /build/Erwin.app is older than the erwind next to it"))
  }

  /// Stopping first would leave the old erwind's windows parked with no erwind to take them on.
  @Test func restartRefusesAStaleAppBeforeStopping() {
    let system = FakeDaemonSystem()
    system.server = .running(FakeDaemonSystem.status(pid: 77))
    system.modificationDates[app.executablePath] = FakeDaemonSystem.start.addingTimeInterval(-60)
    #expect(
      controller(system).run(.restart)
        == .error(DaemonError.staleApp(FakeDaemonSystem.appPath).description))
    #expect(system.handedOver.isEmpty)
    #expect(system.isRunning(77))
  }

  @Test func anAppAsNewAsTheErwindNextToItIsLaunched() {
    let system = FakeDaemonSystem()
    system.modificationDates[app.executablePath] = FakeDaemonSystem.start
    _ = controller(system).run(.start)
    #expect(system.launchedApps.count == 1)
  }

  @Test func aFailingLaunchIsAnError() {
    let system = FakeDaemonSystem()
    system.launchFailure = "open /build/Erwin.app failed: no such app"
    #expect(
      controller(system).run(.start)
        == .error("cannot start erwind: open /build/Erwin.app failed: no such app"))
  }

  @Test func anAppThatNeverAnswersHasNoPidToName() {
    let system = FakeDaemonSystem()
    system.spawnBehaviour = .neverAnswers
    #expect(
      controller(system).run(.start)
        == .error("erwind started but did not answer; see /home/.erwin/erwin.log"))
  }

  @Test func theAdviceNamesTheApp() {
    let system = FakeDaemonSystem()
    system.server = .running(
      FakeDaemonSystem.status(pid: 77, access: .notTrusted, appName: "Erwin.app"))
    guard case .message(let text) = controller(system).run(.status) else {
      Issue.record("status reported an error")
      return
    }
    #expect(text.contains("Turn on Erwin.app under System Settings"))
    #expect(!text.contains("terminal"))
  }
}
