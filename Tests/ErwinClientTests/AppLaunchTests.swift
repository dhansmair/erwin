import Foundation
import Testing

@testable import ErwinClient

@Suite("AppLaunch")
struct AppLaunchTests {
  @Test func theAppIsNextToErwin() {
    let app = AppLaunch.nextTo(
      URL(fileURLWithPath: "/opt/erwin/bin/erwin"), home: "/Users/x", socketPath: "/s.sock",
      environment: [:],
      workingDirectory: "/work")
    #expect(app.path == "/opt/erwin/bin/Erwin.app")
    #expect(app.executablePath == "/opt/erwin/bin/Erwin.app/Contents/MacOS/erwind")
    #expect(app.installedPath == "/Users/x/Applications/Erwin.app")
  }

  @Test func itIsToldTheSocketAndWhatASpawnedErwindInherited() {
    let environment = [
      "ERWIN_CONFIG": "/c.toml", "PATH": "/bin", "EDITOR": "vi", "VISUAL": "", "HOME": "/home",
      "ERWIN_SOCKET": "/ignored.sock",
    ]
    let app = AppLaunch.nextTo(
      URL(fileURLWithPath: "/bin/erwin"), home: "/Users/x", socketPath: "/s.sock",
      environment: environment,
      workingDirectory: "/work")
    #expect(
      app.environment
        == ["ERWIN_SOCKET": "/s.sock", "ERWIN_CONFIG": "/c.toml", "PATH": "/bin", "EDITOR": "vi"])
  }

  /// erwind reports its own path with symlinks resolved; the copy's path must compare equal.
  @Test func theInstalledPathIsResolvedThroughASymlinkedHome() throws {
    let files = FileManager.default
    let root = files.temporaryDirectory.appendingPathComponent("erwin-home-\(UUID().uuidString)")
    let real = root.appendingPathComponent("real")
    try files.createDirectory(
      at: real.appendingPathComponent("Applications/Erwin.app"), withIntermediateDirectories: true)
    defer {
      do { try files.removeItem(at: root) } catch { Issue.record("cleanup failed: \(error)") }
    }
    let link = root.appendingPathComponent("link")
    try files.createSymbolicLink(at: link, withDestinationURL: real)
    let app = AppLaunch.nextTo(
      URL(fileURLWithPath: "/bin/erwin"), home: link.path, socketPath: "/s.sock",
      environment: [:], workingDirectory: "/")
    #expect(
      app.installedPath
        == real.appendingPathComponent("Applications/Erwin.app").resolvingSymlinksInPath().path)
  }

  @Test func relativePathsAreMadeAbsoluteAgainstWhereErwinRuns() {
    let app = AppLaunch.nextTo(
      URL(fileURLWithPath: "/bin/erwin"), home: "/Users/x", socketPath: "x.sock",
      environment: ["ERWIN_CONFIG": "../conf/erwin.toml"], workingDirectory: "/work/erwin")
    #expect(app.environment["ERWIN_SOCKET"] == "/work/erwin/x.sock")
    #expect(app.environment["ERWIN_CONFIG"] == "/work/conf/erwin.toml")
  }

  /// `make` builds the bundle from `packaging/Info.plist`; LaunchServices needs these to run it
  /// as a menu bar app whose executable is the `erwind` that `executablePath` names.
  @Test func theBundlesInfoPlistLaunchesErwindAsAMenuBarApp() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
    let data = try Data(contentsOf: root.appendingPathComponent("packaging/Info.plist"))
    let plist = try #require(
      try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    #expect(plist["CFBundleExecutable"] as? String == "erwind")
    #expect(plist["CFBundlePackageType"] as? String == "APPL")
    #expect(plist["LSUIElement"] as? Bool == true)
  }
}
