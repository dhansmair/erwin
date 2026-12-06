import ErwinCore
import ErwinRuntime

/// What the overview's windows show, from an opening to its close: it takes the pictures, hands
/// what the overview opens with to `opened` once the current workspaces' are in, and every
/// picture after that to `changed`. One that comes before the opening goes into it; one for an
/// overview since closed, or opened again, is dropped.
@MainActor
final class OverviewPictureSource {
  private static let log = ErwinLog(category: "indicator")

  private let capture: any WindowCapturing
  /// Each opening's, so a picture taken for an earlier one is told apart.
  private var session = 0
  private var taking: Task<Void, Never>?
  private var isOpen = false
  /// Came before the opening.
  private var early: [WindowID: OverviewWindowContent] = [:]
  private var changed: (WindowID, OverviewWindowContent) -> Void = { _, _ in }

  init(capture: any WindowCapturing) {
    self.capture = capture
  }

  var canTakePictures: Bool { capture.isPermitted }

  func askForPermission() {
    capture.askForPermission()
  }

  func open(
    _ scene: OverviewScene, opened: @escaping (OverviewOpening) -> Void,
    changed: @escaping (WindowID, OverviewWindowContent) -> Void
  ) {
    stop()
    let current = session
    self.changed = changed
    taking = Task { [weak self, capture] in
      let pictures = await capture.pictures(for: scene) { windowID, picture in
        self?.arrived(.picture(picture), of: windowID, for: current)
      }
      guard !Task.isCancelled, let self, session == current else { return }
      isOpen = true
      opened(opening(from: pictures))
    }
  }

  func stop() {
    taking?.cancel()
    taking = nil
    session += 1
    isOpen = false
    early = [:]
    changed = { _, _ in }
  }

  private func opening(from pictures: CapturedPictures) -> OverviewOpening {
    var windows = early
    early = [:]
    windows.merge(pictures.windows.mapValues(OverviewWindowContent.picture)) { _, taken in taken }
    return OverviewOpening(
      windows: windows, wallpapers: pictures.wallpapers, backgrounds: pictures.backgrounds)
  }

  private func arrived(_ content: OverviewWindowContent, of windowID: WindowID, for from: Int) {
    guard from == session else {
      Self.log.debug(
        "overview picture skipped - #\(windowID.rawValue) - taken for an earlier opening")
      return
    }
    guard isOpen else {
      early[windowID] = content
      return
    }
    changed(windowID, content)
  }
}
