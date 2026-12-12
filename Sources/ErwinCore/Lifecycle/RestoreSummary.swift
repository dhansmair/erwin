/// What a start took over from the state file, in the words of the notice that says so.
package struct RestoreSummary: Equatable, Sendable {
  package var workspaces: Int
  package var windows: Int
  package var matchedByApp: Int
  package var waiting: Int

  package init(workspaces: Int, windows: Int, matchedByApp: Int, waiting: Int) {
    self.workspaces = workspaces
    self.windows = windows
    self.matchedByApp = matchedByApp
    self.waiting = waiting
  }

  package var message: String {
    var details: [String] = []
    if matchedByApp > 0 { details.append("\(matchedByApp) matched by app") }
    if waiting > 0 { details.append("\(waiting) waiting") }
    let suffix = details.isEmpty ? "" : " (\(details.joined(separator: ", ")))"
    return "Restored \(workspaces) \(workspaces == 1 ? "workspace" : "workspaces"), "
      + "\(windows) \(windows == 1 ? "window" : "windows")\(suffix)"
  }

  package static let startedAfresh = "Started afresh: no saved arrangement"
}
