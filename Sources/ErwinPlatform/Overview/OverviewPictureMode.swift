import ErwinCore

/// One way the overview's windows get what they show (`overview.pictures`): `OverviewPictureSource`
/// picks one for each opening, keeps the order its pictures come in, and stops it when the overview
/// closes. A mode only takes pictures; what is shown is said by the content it hands over.
@MainActor
protocol OverviewPictureMode: AnyObject, Sendable {
  /// Whether the windows behind the overview must keep drawing while it is shown.
  var keepsWindowsBehindDrawing: Bool { get }
  /// Whether the overview fades in and out, its first frame not being the display as it is.
  var fadesIn: Bool { get }
  /// What the overview opens with; what comes before or after goes to `late`.
  func take(
    for scene: OverviewScene,
    late: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void
  ) async -> OverviewOpening
  /// The overview has opened; what each window shows from now on goes to `changed`.
  func opened(
    _ scene: OverviewScene,
    changed: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void)
  func stop()
}
