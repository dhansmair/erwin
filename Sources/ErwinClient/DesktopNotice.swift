import Foundation

/// A notification posted by `erwin` itself, through AppleScript, for when erwind can't post it;
/// macOS shows it as Script Editor's. Not unit tested; keep it thin.
package enum DesktopNotice {
  package struct Failure: Error, CustomStringConvertible {
    package let status: Int32
    package var description: String { "osascript exited with status \(status)" }
  }

  /// Posts unless the same notice was posted moments ago, as the file at `stampPath` (its text
  /// and its date) remembers.
  package static func post(title: String, body: String, stampPath: String) throws {
    let text = title + "\n" + body
    let stamp = URL(fileURLWithPath: stampPath)
    // No stamp, or one that can't be read, means no notice posted moments ago: post.
    if let last = try? String(contentsOf: stamp, encoding: .utf8),
      let date = try? stamp.resourceValues(forKeys: [.contentModificationDateKey])
        .contentModificationDate,
      FailureReport.repeats(text, last: last, elapsed: .seconds(Date().timeIntervalSince(date)))
    {
      return
    }
    try run(title: title, body: body)
    try text.write(to: stamp, atomically: true, encoding: .utf8)
  }

  private static func run(title: String, body: String) throws {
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
    guard process.terminationStatus == 0 else { throw Failure(status: process.terminationStatus) }
  }
}
