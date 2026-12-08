/// How far `prev` and `next` reach (`--within`): the windows of one workspace, the workspaces of
/// one display, or every display's workspaces, display after display. They wrap around the end of
/// what they reach.
package enum StepScope: String, Codable, CaseIterable, Sendable {
  case workspace
  case display
  case all
}
