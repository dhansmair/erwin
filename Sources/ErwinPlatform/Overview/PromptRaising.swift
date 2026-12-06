/// What `PermissionPrompt` needs of macOS: a seam over Accessibility, so when it asks and raises
/// can be tested.
@MainActor
protocol PromptRaising: AnyObject {
  /// Brings macOS's prompt for a permission in front, with the keys; false if it isn't up.
  func raisePrompt() -> Bool
}
