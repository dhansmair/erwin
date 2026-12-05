import AppKit
import ErwinCore
import ErwinRuntime
import ErwinServer

/// The real `OverviewPresenter`: takes the pictures, then shows a panel per display
/// (`OverviewPanel`, `OverviewView`). Its panel takes the keys while shown, for Esc and the
/// workspace numbers; the manager gives the focus back when the overview closes.
@MainActor
package final class MacOverviewPresenter: OverviewPresenter {
  private static let log = ErwinLog(category: "indicator")
  private static let escape: UInt16 = 53

  package let events: AsyncStream<OverviewEvent>
  private let continuation: AsyncStream<OverviewEvent>.Continuation
  private let capture = WindowCapture()
  private var scene: OverviewScene?
  private var panels: [OverviewPanel] = []
  /// Late pictures that came in before the panels were up.
  private var earlyPictures: [WindowID: CGImage] = [:]
  /// Zooming into a card, until they go.
  private var closingPanels: [OverviewPanel] = []
  /// Taking the pictures, before anything shows.
  private var opening: Task<Void, Never>?
  /// Waiting for the closing zoom to end before `closingPanels` go.
  private var closing: Task<Void, Never>?
  private var keyMonitor: Any?

  package init() {
    (events, continuation) = AsyncStream.makeStream()
  }

  package var canTakePictures: Bool { capture.isPermitted }

  package func show(_ scene: OverviewScene) throws(OverviewFailure) {
    guard capture.isPermitted else {
      capture.askForPermission()
      throw .noScreenRecording
    }
    opening?.cancel()
    closing?.cancel()
    removeClosingPanels()
    for panel in panels { panel.orderOut(nil) }
    panels = []
    self.scene = scene
    earlyPictures = [:]
    opening = Task { [weak self, capture] in
      let pictures = await capture.pictures(for: scene) { windowID, picture in
        self?.showLate(picture, of: windowID, in: scene)
      }
      guard !Task.isCancelled else { return }
      self?.present(scene, pictures)
    }
  }

  package func hide(into number: Int?) {
    opening?.cancel()
    opening = nil
    removeKeyMonitor()
    let duration = scene?.style.duration ?? .zero
    scene = nil
    guard !panels.isEmpty else { return }
    for panel in panels {
      (panel.contentView as? OverviewView)?.close(into: number)
    }
    closingPanels += panels
    panels = []
    closing?.cancel()
    closing = Task { [weak self] in
      do {
        try await Task.sleep(for: duration)
      } catch {
        // Shown again meanwhile: `show` has taken the panels off already.
        return
      }
      self?.removeClosingPanels()
    }
  }

  private func present(_ scene: OverviewScene, _ taken: WindowCapture.Pictures) {
    var pictures = taken
    pictures.windows.merge(earlyPictures) { current, _ in current }
    earlyPictures = [:]
    for row in scene.rows {
      guard let frame = PrimaryScreen.appKitRect(fromAX: row.display.frame) else {
        Self.log.warning("overview skipped - display \(row.display.id) - no screen listed")
        continue
      }
      let panel = OverviewPanel(frame: frame)
      let view = OverviewView(row: row, style: scene.style, pictures: pictures)
      view.onClick = { [weak self] in self?.clicked(at: $0) }
      panel.contentView = view
      panel.setFrame(frame, display: false)
      view.open()
      panel.orderFrontRegardless()
      panels.append(panel)
    }
    let mouse = NSEvent.mouseLocation
    let key = panels.first { $0.frame.contains(mouse) } ?? panels.first
    key?.makeKey()
    keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      self?.pressed(event) == true ? nil : event
    }
    Self.log.info("overview shown - \(panels.count) displays")
  }

  /// A picture that came in after the overview opened, while that overview is still shown.
  private func showLate(_ picture: CGImage, of windowID: WindowID, in shown: OverviewScene) {
    guard scene == shown else { return }
    guard !panels.isEmpty else {
      earlyPictures[windowID] = picture
      return
    }
    for panel in panels { (panel.contentView as? OverviewView)?.show(picture, of: windowID) }
  }

  private func clicked(at point: CGPoint) {
    guard let scene else { return }
    continuation.yield(scene.card(at: point).map { .picked($0.number) } ?? .dismissed)
  }

  /// Whether the overview took the key: Esc, or the number of one of its workspaces.
  private func pressed(_ event: NSEvent) -> Bool {
    guard let scene else { return false }
    if event.keyCode == Self.escape {
      continuation.yield(.dismissed)
      return true
    }
    guard let number = event.charactersIgnoringModifiers.flatMap({ Int($0) }),
      scene.rows.contains(where: { $0.cards.contains { $0.number == number } })
    else { return false }
    continuation.yield(.picked(number))
    return true
  }

  private func removeKeyMonitor() {
    if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
    keyMonitor = nil
  }

  private func removeClosingPanels() {
    for panel in closingPanels { panel.orderOut(nil) }
    closingPanels = []
  }
}
