import AppKit
import ErwinCore
import ErwinRuntime
import ErwinServer

/// The real `OverviewPresenter`: takes the pictures, then shows a panel per display
/// (`OverviewPanel`, `OverviewView`). Its panel takes the keys once it settles shown, for Esc and
/// the workspace numbers; the manager gives the focus back when the overview closes.
@MainActor
package final class MacOverviewPresenter: OverviewPresenter {
  /// What the drawing does once the panels are up: they wait for the current workspaces'
  /// pictures, so the first frame is the display as it is.
  private enum Goal {
    case follow(Double)
    case settle(OverviewMotion)
  }

  private static let log = ErwinLog(category: "indicator")
  private static let escape: UInt16 = 53
  /// Return, and Enter on the keypad.
  private static let returnKeys: Set<UInt16> = [36, 76]

  package let events: AsyncStream<OverviewEvent>
  private let continuation: AsyncStream<OverviewEvent>.Continuation
  private let pictures = OverviewPictureSource(
    capture: WindowCapture(), streams: WindowStreams(), desktop: DesktopReader())
  private var scene: OverviewScene?
  private var panels: [OverviewPanel] = []
  /// The panels' views, kept: a stream's frame goes to them, 15 times a second for each window.
  private var views: [OverviewView] = []
  /// Zooming into a card, until they go.
  private var closingPanels: [OverviewPanel] = []
  private let prompt: PermissionPrompt
  private var goal = Goal.follow(0)
  private var keyMonitor: Any?

  package init() {
    (events, continuation) = AsyncStream.makeStream()
    prompt = PermissionPrompt(ask: pictures.askForPermission, raiser: PromptRaiser())
  }

  package var canTakePictures: Bool { pictures.canTakePictures }

  package func askForScreenRecording() {
    prompt.request()
  }

  package func show(_ scene: OverviewScene) {
    prepare(scene)
    settle(OverviewMotion(from: 0, to: 1, wholeDuration: scene.style.duration))
  }

  package func prepare(_ scene: OverviewScene) {
    removeKeyMonitor()
    removeClosingPanels()
    for panel in panels { panel.orderOut(nil) }
    panels = []
    views = []
    self.scene = scene
    goal = .follow(0)
    pictures.open(
      scene, opened: { [weak self] in self?.present(scene, $0) },
      changed: { [weak self] windowID, content in
        guard let self else { return }
        for view in views { view.show(content, of: windowID) }
      })
  }

  package func track(_ progress: Double) {
    goal = .follow(progress)
    for view in views { view.follow(progress) }
  }

  package func settle(_ motion: OverviewMotion) {
    goal = .settle(motion)
    guard motion.end > 0 else {
      close(motion, into: nil)
      return
    }
    guard !panels.isEmpty else { return }
    for view in views { view.settle(motion, into: nil) }
    takeKeys()
  }

  package func highlight(_ position: Double, on display: DisplayKey) {
    views.first { $0.row.display.key == display }?.highlight(at: position)
  }

  package func select(_ number: Int) {
    for view in views { view.select(number) }
  }

  package func scrollCard(_ number: Int, to offset: CGFloat, isSettling: Bool) {
    for view in views { view.scrollCard(number, to: offset, isSettling: isSettling) }
  }

  /// Each display shows its current workspace. Its windows aren't taken again: the overview has
  /// every window at full size from when it opened.
  package func refresh(_ scene: OverviewScene) {
    guard self.scene != nil else {
      Self.log.debug("overview refresh skipped - it is closing or not shown")
      return
    }
    self.scene = scene
    for view in views {
      if let row = scene.rows.first(where: { $0.display.id == view.row.display.id }) {
        view.update(row)
      }
    }
  }

  package func hide(into number: Int?) {
    let duration = scene?.style.duration ?? .zero
    close(OverviewMotion(from: 1, to: 0, wholeDuration: duration), into: number)
  }

  /// Zooms into the card of `number`, from wherever each display's drawing is, and then the
  /// panels go; before they are up, nothing shows.
  private func close(_ motion: OverviewMotion, into number: Int?) {
    pictures.stop()
    removeKeyMonitor()
    scene = nil
    for panel in panels {
      (panel.contentView as? OverviewView)?.settle(motion, into: number) {
        [weak self, weak panel] in
        guard let self, let panel else { return }
        panel.orderOut(nil)
        closingPanels.removeAll { $0 === panel }
        if closingPanels.isEmpty { prompt.overviewClosed() }
      }
    }
    if panels.isEmpty { prompt.overviewClosed() }
    closingPanels += panels
    panels = []
    views = []
  }

  private func present(_ scene: OverviewScene, _ opening: OverviewOpening) {
    for row in scene.rows {
      guard let frame = PrimaryScreen.appKitRect(fromAX: row.display.frame) else {
        Self.log.warning("overview skipped - display \(row.display.id) - no screen listed")
        continue
      }
      let panel = OverviewPanel(
        frame: frame, keepsWindowsBehindDrawing: opening.keepsWindowsBehindDrawing)
      let view = OverviewView(row: row, style: scene.style, opening: opening)
      view.onClick = { [weak self] in self?.clicked(at: $0) }
      panel.contentView = view
      panel.setFrame(frame, display: false)
      panel.orderFrontRegardless()
      panels.append(panel)
      views.append(view)
    }
    switch goal {
    case .follow(let progress):
      for view in views { view.follow(progress) }
    case .settle(let motion):
      for view in views { view.settle(motion, into: nil) }
      takeKeys()
    }
    Self.log.info("overview shown - \(panels.count) displays")
  }

  /// The panel under the pointer takes the keys, for Esc and the workspace numbers.
  private func takeKeys() {
    guard keyMonitor == nil else { return }
    let mouse = NSEvent.mouseLocation
    let key = panels.first { $0.frame.contains(mouse) } ?? panels.first
    key?.makeKey()
    keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      self?.pressed(event) == true ? nil : event
    }
  }

  private func clicked(at point: CGPoint) {
    guard let scene else { return }
    continuation.yield(scene.card(at: point).map { .picked($0.number) } ?? .dismissed)
  }

  /// Whether the overview took the key: Return, Esc, or the number of one of its workspaces.
  private func pressed(_ event: NSEvent) -> Bool {
    guard let scene else { return false }
    if Self.returnKeys.contains(event.keyCode) {
      continuation.yield(.confirmed)
      return true
    }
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
