import AppKit
import ErwinConfig
import ErwinCore
import ErwinProtocol
import ErwinRuntime

/// The map menu bar item: a thumbnail of every workspace with its windows, as `WorkspaceMap`
/// lays them out: the current workspace's windows bright and the others' dimmed, the focused
/// window filled in a light accent colour. A left click on a thumbnail switches to that workspace;
/// a right click or ctrl-click opens the same menu as the text item; the thumbnail under the
/// pointer has a blue border. Hidden while tiling isn't running, and when
/// `[indicators.map] enabled = false`.
@MainActor
package final class MapIndicator: NSObject, Indicator {
  private static let cornerRadius: CGFloat = 2
  private static let hoverBorderWidth: CGFloat = 1
  private static let log = ErwinLog(category: "indicator")

  private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private let perform: @MainActor (MenuChoice) -> Void
  private let menuBuilder: MenuBuilder
  /// What the item shows now (`nil` while hidden), so it is only redrawn when that changes.
  private var map: WorkspaceMap?
  /// Until the first `show`, the item shows nothing yet but is visible.
  private var hasShown = false
  private let iconCache = IconCache()
  /// The menu a right click opens, kept up to date but only built when it opens.
  private var menu: IndicatorMenu?
  /// The app icons of `map`'s windows, so a change of hover redraws without looking them up.
  private var icons: MapIcons?
  /// The index of the thumbnail under the pointer, drawn with a border.
  private var hoveredIndex: Int?

  package init(perform: @escaping @MainActor (MenuChoice) -> Void) {
    self.perform = perform
    menuBuilder = MenuBuilder(perform: perform)
    super.init()
    // No `item.menu`: an item with a menu opens it on every click and never sends the action.
    item.button?.target = self
    item.button?.action = #selector(click(_:))
    item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    item.button?.addTrackingArea(
      NSTrackingArea(
        rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
        owner: self, userInfo: nil))
  }

  package func show(_ snapshot: IndicatorSnapshot) {
    menu = IndicatorMenu(snapshot)
    // As high as the status item's button allows (22 points; the menu bar around it is out of
    // reach).
    let map = WorkspaceMap(snapshot, height: NSStatusBar.system.thickness)
    guard !hasShown || map != self.map else { return }
    hasShown = true
    self.map = map
    item.isVisible = map != nil
    icons = map.map { iconCache.icons(for: $0) }
    // The thumbnails may have moved under a pointer at rest, or the item gone.
    if hoveredIndex != nil {
      hoveredIndex = thumbnailUnderPointer()
    }
    redraw()
  }

  private func redraw() {
    guard let map, let icons else { return }
    item.button?.image = Self.image(for: map, hoveredIndex: hoveredIndex, icons: icons)
  }

  @objc(mouseEntered:) private func mouseEntered(with event: NSEvent) {
    hover()
  }

  @objc(mouseMoved:) private func mouseMoved(with event: NSEvent) {
    hover()
  }

  @objc(mouseExited:) private func mouseExited(with event: NSEvent) {
    setHovered(nil)
  }

  private func hover() {
    setHovered(thumbnailUnderPointer())
  }

  /// The event's location is no use for the same reason as a click's (see `click`).
  private func thumbnailUnderPointer() -> Int? {
    guard let map, let button = item.button, let frame = Self.screenFrame(of: button) else {
      Self.log.debug("map hover skipped - the item has no map or no window")
      return nil
    }
    return map.workspaceIndex(under: NSEvent.mouseLocation, centredIn: frame)
  }

  private func setHovered(_ index: Int?) {
    guard index != hoveredIndex else { return }
    hoveredIndex = index
    Self.log.debug("map hovering - \(index.map { "thumbnail \($0 + 1)" } ?? "none")")
    redraw()
  }

  @objc private func click(_ sender: NSStatusBarButton) {
    guard let event = NSApp.currentEvent else { return }
    if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
      openMenu()
      return
    }
    // Not the event's location: macOS 27 draws the menu bar itself and reports every click at the
    // middle of the item (measured; see "Menu bar" in devdocs/macos-behaviour.md).
    guard let map, let item = Self.screenFrame(of: sender) else {
      Self.log.info("map click skipped - the item has no map or no window")
      return
    }
    let pointer = NSEvent.mouseLocation
    guard let number = map.workspaceNumber(under: pointer, centredIn: item) else {
      Self.log.info("map click skipped - pointer at \(pointer) - item at \(item)")
      return
    }
    Self.log.debug("map clicked - workspace \(number) - pointer at \(pointer), item at \(item)")
    perform(.request(.workspace(.number(number))))
  }

  /// Where the item is on screen: the button's width, and the height of its window, the menu bar's
  /// (the button is lower than the menu bar, and a click above or below it still counts).
  private static func screenFrame(of button: NSStatusBarButton) -> CGRect? {
    guard let window = button.window else { return nil }
    let buttonFrame = window.convertToScreen(button.convert(button.bounds, to: nil))
    return CGRect(
      x: buttonFrame.minX, y: window.frame.minY, width: buttonFrame.width,
      height: window.frame.height)
  }

  /// Pops the shared menu up under the item, the way an item with a menu opens it.
  private func openMenu() {
    guard let menu, let button = item.button else { return }
    // The menu takes the pointer's events while open, so the item may never hear it leave.
    setHovered(nil)
    item.menu = menuBuilder.menu(for: menu)
    button.performClick(nil)
    item.menu = nil
  }

  /// The focused window's fill: the accent colour (blue unless changed in System Settings),
  /// lightened. Blended here, while the image draws, so it follows the appearance and accent.
  private static var focusColor: NSColor {
    NSColor.controlAccentColor.blended(withFraction: 0.4, of: .white) ?? .controlAccentColor
  }

  /// The map as an image. Not a template image, so the accent colour and the app icons survive;
  /// the colours are dynamic and resolve against the menu bar's appearance each time the image
  /// is drawn.
  private static func image(
    for map: WorkspaceMap, hoveredIndex: Int?, icons: MapIcons
  ) -> NSImage {
    NSImage(size: map.size, flipped: true) { _ in
      for thumbnail in map.thumbnails {
        draw(thumbnail, icons: icons)
      }
      if let hoveredIndex, map.thumbnails.indices.contains(hoveredIndex) {
        drawHoverBorder(around: map.thumbnails[hoveredIndex].frame)
      }
      return true
    }
  }

  /// Inside the thumbnail, so it stays within the image, on the pixel grid.
  private static func drawHoverBorder(around frame: CGRect) {
    let inset = hoverBorderWidth / 2
    let path = NSBezierPath(
      roundedRect: frame.insetBy(dx: inset, dy: inset), xRadius: cornerRadius,
      yRadius: cornerRadius)
    path.lineWidth = hoverBorderWidth
    NSColor.systemBlue.setStroke()
    path.stroke()
  }

  /// The current workspace stands out by brightness, with no outline, so the thumbnails can
  /// take the button's full height: its windows are bright and the others' dimmed, and its slot
  /// is a little brighter, which marks it when it is empty. Each window shows its app's icon,
  /// dimmed like the window on other workspaces, or the SF Symbol or glyph set for the app, cut
  /// out of the window so it reads in light and dark menu bars alike.
  private static func draw(_ thumbnail: WorkspaceMap.Thumbnail, icons: MapIcons) {
    let slotColor: NSColor = thumbnail.isCurrent ? .tertiaryLabelColor : .quaternaryLabelColor
    let windowColor: NSColor = thumbnail.isCurrent ? .labelColor : .secondaryLabelColor
    slotColor.setFill()
    NSBezierPath(roundedRect: thumbnail.frame, xRadius: cornerRadius, yRadius: cornerRadius).fill()
    for index in thumbnail.drawingOrder {
      let window = thumbnail.windows[index]
      // The label colours are translucent: a window clears what is beneath it, and the slot
      // goes back under it, so a covered window and its icon don't show through.
      window.frame.fill(using: .clear)
      slotColor.setFill()
      window.frame.fill()
      (index == thumbnail.focusedIndex ? focusColor : windowColor).setFill()
      window.frame.fill()
      guard let iconFrame = window.iconFrame,
        !drawCustomIcon(window.customIcon, in: iconFrame, icons: icons),
        let icon = window.processID.flatMap({ icons.apps[$0] })
      else { continue }
      icon.draw(
        in: iconFrame, from: .zero, operation: .sourceOver,
        fraction: thumbnail.isCurrent ? 1 : 0.5, respectFlipped: true, hints: nil)
    }
  }

  /// Cuts the SF Symbol or glyph set for a window's app out of the window. Returns false if
  /// there is none, or it wasn't found, so the app's icon shows instead.
  private static func drawCustomIcon(
    _ icon: IndicatorIcon?, in frame: CGRect, icons: MapIcons
  ) -> Bool {
    switch icon {
    case .symbol(let name):
      guard let symbol = icons.symbols[name] else { return false }
      symbol.draw(
        in: aspectFit(symbol.size, in: frame), from: .zero, operation: .destinationOut,
        fraction: 1, respectFlipped: true, hints: nil)
    case .glyph(let character):
      guard let outline = icons.glyphs[character],
        let context = NSGraphicsContext.current?.cgContext
      else { return false }
      // The outline is y up; the map is drawn y down, so it is flipped as it is fitted.
      let bounds = outline.boundingBoxOfPath
      let fitted = aspectFit(bounds.size, in: frame)
      let scale = fitted.width / bounds.width
      var transform = CGAffineTransform(
        a: scale, b: 0, c: 0, d: -scale, tx: fitted.minX - bounds.minX * scale,
        ty: fitted.maxY + bounds.minY * scale)
      guard let placed = outline.copy(using: &transform) else { return false }
      context.saveGState()
      context.setBlendMode(.destinationOut)
      context.addPath(placed)
      context.fillPath()
      context.restoreGState()
    case nil:
      return false
    }
    return true
  }

  /// `size` scaled to fit in `frame`, keeping its shape, and centred there.
  private static func aspectFit(_ size: CGSize, in frame: CGRect) -> CGRect {
    guard size.width > 0, size.height > 0 else { return frame }
    let scale = min(frame.width / size.width, frame.height / size.height)
    let fitted = CGSize(width: size.width * scale, height: size.height * scale)
    return CGRect(
      x: frame.midX - fitted.width / 2, y: frame.midY - fitted.height / 2,
      width: fitted.width, height: fitted.height)
  }
}
