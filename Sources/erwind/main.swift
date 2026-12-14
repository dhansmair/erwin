import AppKit
import ErwinConfig
import ErwinCore
import ErwinIndicators
import ErwinPlatform
import ErwinProtocol
import ErwinRuntime
import ErwinServer
import Foundation

/// erwind's own lines, in the log's format but written whatever `log.level` says: which config,
/// socket and state it uses, and why it can't go on.
func announce(_ message: String) {
  say(message, level: .info, to: .standardOutput)
}

func warn(_ message: String) {
  say(message, level: .error, to: .standardError)
}

func say(_ message: String, level: LogLevel, to handle: FileHandle) {
  let line = LogOutput.line(message, level: level, category: "erwind", at: Date())
  handle.write(Data((line + "\n").utf8))
}

func die(_ message: String) -> Never {
  warn(message)
  exit(1)
}

let socketPath = Paths.socketPath()
// Before the log, the state and the menu bar: a second erwind (Erwin.app opened from Spotlight
// while another one runs) would empty the running one's log, and show its own items.
if IPCServer.isServed(path: socketPath) {
  die("socket taken - \(socketPath) - erwind is already running")
}

// Log lines at or above `log.level` go to stderr: `erwin start` sends it to ~/.erwin/erwin.log,
// and launched by LaunchServices, erwind opens that file itself.
do {
  let logPath = Paths.logPath()
  if try LogFile.takeDiscardedOutput(to: logPath) { announce("log opened - \(logPath)") }
} catch {
  warn("log opening failed - \(error)")
}
LogOutput.shared.setSink { line in FileHandle.standardError.write(Data((line + "\n").utf8)) }

let statePath = Paths.statePath(socketPath: socketPath)
let configSource = ConfigSource.file(at: Paths.configPath())
do {
  if try SampleConfig.writeIfMissing(at: configSource.path) {
    announce("config created - \(configSource.path)")
  }
} catch {
  warn("config creating failed - \(configSource.path) - \(error.localizedDescription)")
}
let configLoad = configSource.load()
switch configLoad {
case .loaded: announce("config loaded - \(configSource.path)")
case .missing: announce("config missing - \(configSource.path) - using the defaults")
case .broken(let error): warn("config broken - \(configSource.path) - \(error); using the defaults")
}

// AX observers, NSWorkspace notifications and the menu bar item all go through the main run
// loop, so the process runs a real AppKit application instead of `dispatchMain()`.
// The application exists before the menu bar item is created.
let application = NSApplication.shared
application.setActivationPolicy(.accessory)

// The erwind before this one left its workspaces here when it stopped; carry on from them instead
// of tiling everything onto the first workspace.
let bootSession = BootSession.current()
if bootSession == nil {
  warn("boot session reading failed - a state file is only read just after a restart")
}
// A start that died while applying the file would die again on it.
let restoreGuard = MacRestoreGuard(
  markerPath: Paths.restoreMarkerPath(socketPath: socketPath), statePath: statePath)
let restoreWasInterrupted = restoreGuard.dropStateIfInterrupted()
var saved: SavedState?
do {
  if !restoreWasInterrupted {
    saved = try SavedState.read(from: statePath, bootSession: bootSession)
  }
  if let saved {
    let origin = saved.isFromBoot(bootSession) ? "" : " (from before the Mac last started)"
    announce("state found - \(statePath)\(origin)")
  }
} catch {
  warn("state reading failed - \(error); starting afresh")
}

let screenLock = MacScreenLock()
let gate = MacAccessibilityGate(screenLock: screenLock)
// The menu bar items send requests through the router, which only exists once the items do;
// `indicatorRouter` closes that loop.
var indicatorRouter: CommandRouter?
let performFromIndicator: @MainActor (MenuChoice) -> Void = { choice in
  switch choice {
  case .request(let request):
    guard let response = indicatorRouter?.respond(to: request) else {
      warn("menu command dropped - \(request) - erwind isn't ready yet")
      return
    }
    switch response {
    case .error(let message): warn("menu command failed - \(message)")
    case .declined(let message): announce("menu command declined - \(message)")
    default: break
    }
  case .quit:
    announce("erwind quitting - chosen in the menu")
    shutDown(handingOver: false)
  }
}
// Items created later sit further left, so the map goes left of the text.
let indicator = IndicatorGroup([
  TextIndicator(perform: performFromIndicator), MapIndicator(perform: performFromIndicator),
])
let manager = WindowManager(
  windowSystem: MacWindowSystem(screenLock: screenLock),
  displays: MacDisplayProvider(),
  gate: gate,
  screenLock: screenLock,
  config: configLoad.config,
  configSource: configSource,
  configFileWatch: MacConfigFileWatch(),
  indicator: indicator,
  pointer: MacPointerInput(),
  stacking: MacWindowStacking(),
  gapCursor: MacGapCursor(),
  screenNotice: MacScreenNotice(),
  overviewPresenter: MacOverviewPresenter(),
  // For measuring only, not a setting: `defaults write <bundle id> slidePicturesAtOnePixelPerPoint
  // -bool true`, since `erwin start` hands Erwin.app only a few environment variables.
  slidePresenter: MacSlidePresenter(
    options: MacSlidePresenter.Options(
      isOnePixelPerPoint: UserDefaults.standard.bool(forKey: "slidePicturesAtOnePixelPerPoint"))),
  // Notification Center raises an exception in a process that isn't an app.
  notifier: Bundle.main.bundleURL.pathExtension == "app"
    ? MacNotifier { opening in openFromNotice(opening) } : nil,
  restoring: saved,
  savedInThisBoot: saved?.isFromBoot(bootSession) ?? true,
  restoreGuard: restoreGuard,
  stateStore: MacStateStore(path: statePath, bootSession: bootSession)
)
manager.configAtStart(configLoad)
if restoreWasInterrupted { manager.restoreWasInterrupted() }
// The binary's modification time at launch lets `erwin status` notice a rebuild since.
let executablePath =
  Bundle.main.executableURL?.resolvingSymlinksInPath().path ?? CommandLine.arguments[0]
var executableModified: Date?
do {
  executableModified =
    try FileManager.default.attributesOfItem(atPath: executablePath)[.modificationDate] as? Date
} catch {
  warn("binary reading failed - \(executablePath) - \(error.localizedDescription)")
}
let status = ServerStatus(
  pid: getpid(),
  executablePath: executablePath,
  executableModified: executableModified,
  startedAt: Date(),
  configPath: configSource.path,
  keepsWindowsOnRestart: true,
  putsWindowsBackOnHandOver: true,
  version: ErwinVersion.current,
  // System Settings lists the app by its file name, not its `CFBundleName` (measured).
  appName: Bundle.main.bundleIdentifier == nil ? nil : Bundle.main.bundleURL.lastPathComponent,
  appBundleID: Bundle.main.bundleIdentifier,
  appBuild: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
)
let router = CommandRouter(manager: manager, status: status) { openConfigFile() }
indicatorRouter = router
let server = IPCServer(path: socketPath) { [router] request in await router.handle(request) }

do {
  try server.start()
} catch IPCServer.Failure.alreadyRunning(let path) {
  die("socket taken - \(path) - erwind is already running")
} catch {
  die("socket opening failed - \(error)")
}
announce("socket listening - \(socketPath)")

/// The menu's Open config and `erwin config edit` outside a terminal.
@MainActor
func openConfigFile() -> Response {
  do {
    try TextEditor.open(configSource.path, command: manager.config.editor.command)
    return .message("opened \(configSource.path)")
  } catch {
    warn("config opening failed - \(configSource.path) - \(error.localizedDescription)")
    return .error("cannot open \(configSource.path): \(error.localizedDescription)")
  }
}

/// A click on a failure notice.
@MainActor
func openFromNotice(_ opening: Notice.Opening) {
  switch opening {
  case .config:
    if case .error(let message) = openConfigFile() { warn("notice opening failed - \(message)") }
  case .log:
    NSWorkspace.shared.open(URL(fileURLWithPath: Paths.logPath()))
  }
}

// Without permission the server still answers; `list` explains what to do. The manager starts
// by itself once permission is granted, and lets go of everything if it is taken away.
if manager.startIfPermitted() {
  announce("windows tracking started")
} else {
  switch manager.access {
  case .screenLocked:
    announce("screen locked - windows tracking starts once it is unlocked")
  case .refused:
    warn(
      "permission refused - Accessibility calls fail although the permission is on; its entry "
        + "in System Settings > Privacy & Security may be stale "
        + "(see Troubleshooting in erwin's documentation)")
  case .notTrusted, .ok, .checking, .blind:
    gate.prompt()
    announce("permission waiting - Accessibility, in System Settings > Privacy & Security")
  }
}
let permissionPoll = Task { @MainActor in
  await manager.followPermission {
    announce("windows tracking started - Accessibility works now")
  }
}

/// Shuts down cleanly, writing the workspaces down for the next start: `manager.stop()` puts every
/// window (parked ones included) back where it was before erwind moved it, and the socket file
/// doesn't linger. Handing over (`erwin restart`) leaves the windows in place instead, or puts them
/// back.
@MainActor
func shutDown(handingOver: Bool, puttingWindowsBack: Bool = false) {
  permissionPoll.cancel()
  if handingOver {
    _ = manager.handOver(puttingWindowsBack: puttingWindowsBack)
  } else {
    manager.stop()
  }
  server.stop()
  exit(0)
}

// SIGINT/SIGTERM stop; `erwin restart` sends SIGUSR1 to hand over, or SIGUSR2 to hand over with
// the windows put back. A crash or `kill -9` skips all of them and leaves parked windows at the
// edge.
var signalSources: [DispatchSourceSignal] = []
for signalNumber in [SIGINT, SIGTERM, SIGUSR1, SIGUSR2] {
  signal(signalNumber, SIG_IGN)
  let source = DispatchSource.makeSignalSource(signal: signalNumber, queue: .main)
  source.setEventHandler {
    MainActor.assumeIsolated {
      shutDown(
        handingOver: signalNumber == SIGUSR1 || signalNumber == SIGUSR2,
        puttingWindowsBack: signalNumber == SIGUSR2)
    }
  }
  source.resume()
  signalSources.append(source)
}

application.run()
