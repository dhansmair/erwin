import ErwinCore
import ErwinRuntime

/// What the overview's windows show, from an opening to its close: it takes the pictures with the
/// mode the scene asks for, hands what the overview opens with to `opened` once the current
/// workspaces' are in, and every picture after that to `changed`. One that comes before the
/// opening goes into it; one for an overview since closed, or opened again, is dropped.
@MainActor
final class OverviewPictureSource {
  private static let log = ErwinLog(category: "indicator")

  private let capture: any WindowCapturing
  private let still: StillPictureMode
  private let live: LivePictureMode
  private let outlines: OutlinePictureMode
  /// The current opening's.
  private var mode: (any OverviewPictureMode)?
  /// Each opening's, so a picture taken for an earlier one is told apart.
  private var session = 0
  private var taking: Task<Void, Never>?
  private var isOpen = false
  /// Came before the opening.
  private var early: [WindowID: OverviewWindowContent] = [:]
  private var changed: (WindowID, OverviewWindowContent) -> Void = { _, _ in }

  init(
    capture: any WindowCapturing, streams: any WindowStreaming, desktop: any DesktopReading
  ) {
    self.capture = capture
    still = StillPictureMode(capture: capture)
    live = LivePictureMode(still: still, streams: streams)
    outlines = OutlinePictureMode(desktop: desktop)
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
    let mode = mode(for: scene.style.pictures)
    self.mode = mode
    self.changed = changed
    taking = Task { [weak self] in
      let taken = await mode.take(for: scene) { windowID, content in
        self?.arrived(content, of: windowID, for: current)
      }
      guard !Task.isCancelled, let self, session == current else { return }
      isOpen = true
      opened(opening(from: taken, of: mode))
      mode.opened(scene) { [weak self] windowID, content in
        self?.arrived(content, of: windowID, for: current)
      }
    }
  }

  func stop() {
    taking?.cancel()
    taking = nil
    mode?.stop()
    mode = nil
    session += 1
    isOpen = false
    early = [:]
    changed = { _, _ in }
  }

  private func mode(for pictures: OverviewPictures) -> any OverviewPictureMode {
    switch pictures {
    case .still: still
    case .live: live
    case .outlines: outlines
    }
  }

  private func opening(
    from taken: OverviewOpening, of mode: any OverviewPictureMode
  ) -> OverviewOpening {
    var opening = taken
    opening.windows.merge(early) { taken, _ in taken }
    opening.keepsWindowsBehindDrawing = mode.keepsWindowsBehindDrawing
    opening.fadesIn = mode.fadesIn
    early = [:]
    return opening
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
