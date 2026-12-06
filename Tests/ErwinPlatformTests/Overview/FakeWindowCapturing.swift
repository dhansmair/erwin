import ErwinCore

@testable import ErwinPlatform

/// Pictures handed over when a test says: each call to `pictures(for:late:)` waits until
/// `finish` ends it, and `late` hands over a picture of another workspace's window for it.
@MainActor
final class FakeWindowCapturing: WindowCapturing {
  private struct Call {
    let late: @MainActor (WindowID, WindowPicture?) -> Void
    let continuation: CheckedContinuation<CapturedPictures, Never>
  }

  var isPermitted = true
  private(set) var asks = 0
  private var calls: [Call] = []

  var callCount: Int { calls.count }

  func askForPermission() {
    asks += 1
  }

  func pictures(
    for scene: OverviewScene, late: @escaping @MainActor (WindowID, WindowPicture?) -> Void
  ) async -> CapturedPictures {
    await withCheckedContinuation { calls.append(Call(late: late, continuation: $0)) }
  }

  /// A late picture for call `index` (the last by default), nil for one not taken.
  func late(_ windowID: WindowID, _ picture: WindowPicture?, call index: Int? = nil) {
    calls[index ?? calls.count - 1].late(windowID, picture)
  }

  /// Ends call `index` (the last by default) with the current workspaces' `windows`.
  func finish(_ windows: [WindowID: WindowPicture], call index: Int? = nil) {
    finish(CapturedPictures(windows: windows), call: index)
  }

  func finish(_ pictures: CapturedPictures, call index: Int? = nil) {
    calls[index ?? calls.count - 1].continuation.resume(returning: pictures)
  }
}
