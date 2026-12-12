import ErwinCore

/// The workspaces a previous erwind handed over, applied once windows are tracked.
struct PendingRestore {
  let state: SavedState
  /// Whether `state` names the windows of this boot; if not, its windows are found by their app.
  let isFromThisBoot: Bool
  /// Whether this erwind wrote `state` itself as it lost the Accessibility permission, to carry
  /// on once it is back.
  var resumesAfterPermissionLoss = false
}
