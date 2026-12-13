import Foundation

/// A notification posted by `erwin` itself, through AppleScript, for when erwind isn't running to
/// post it; macOS shows it as Script Editor's. Not unit tested; keep it thin.
package enum DesktopNotice {
  package static func post(title: String, body: String) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    // The texts as arguments, not in the script, so no quote in them can change what it runs.
    process.arguments = [
      "-e", "on run argv",
      "-e", #"display notification (item 2 of argv) with title "erwin" subtitle (item 1 of argv)"#,
      "-e", "end run", title, body,
    ]
    try process.run()
    process.waitUntilExit()
  }
}
