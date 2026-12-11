// `snapshot-slide`: replays a workspace switch as pictures, to judge the idea of animating pictures on real
// windows before any of it goes into erwind. A panel covers the display with pictures of the
// windows, the real windows jump to where they end up while it is up, and Core Animation slides
// the pictures. Compare with `slide`, which moves the real windows frame by frame.

import AppKit
import ApplicationServices
@preconcurrency import ScreenCaptureKit

/// The options only `snapshot-slide` has.
private struct SnapshotOptions {
  /// How long the panel fades out once the windows are in place.
  var fade = 0.1
  /// The panel's opacity while it is up: below 1, the windows behind keep drawing (the overview
  /// found they stop drawing behind an opaque panel).
  var alpha = 1.0
  /// Skips lifting the panel, to see the safety timer do it.
  var neverLift = false

  /// Takes `--fade <ms>`, `--alpha <a>` and `--never-lift` out of `arguments`.
  init(taking arguments: inout [String]) throws(UsageError) {
    if let flag = arguments.firstIndex(of: "--fade") {
      guard flag + 1 < arguments.count, let milliseconds = Double(arguments[flag + 1]) else {
        throw UsageError("--fade needs milliseconds")
      }
      fade = milliseconds / 1000
      arguments.removeSubrange(flag...(flag + 1))
    }
    if let flag = arguments.firstIndex(of: "--alpha") {
      guard flag + 1 < arguments.count, let value = Double(arguments[flag + 1]) else {
        throw UsageError("--alpha needs a number from 0 to 1")
      }
      alpha = value
      arguments.removeSubrange(flag...(flag + 1))
    }
    if let flag = arguments.firstIndex(of: "--never-lift") {
      neverLift = true
      arguments.remove(at: flag)
    }
  }
}

/// A window to take a picture of: where the picture starts and where the real window goes.
private struct Move {
  let mover: Mover
  let fromX: CGFloat
  let final: CGPoint
}

/// A window moving across the panel: its picture, where it starts (in Accessibility points) and
/// where the real window goes once the panel covers it.
private struct Piece {
  let mover: Mover
  let picture: CGImage
  let size: CGSize
  let from: CGPoint
  let finalOrigin: CGPoint
}

/// `snapshot-slide <seconds> <rounds> <out-ids> <in-id@x,y>... [--display <n>] [--park left|right]
/// [--fade <ms>] [--alpha <a>] [--never-lift]`: the same replay as `slide`, done with pictures.
/// Prints how long each step takes. Needs the Screen Recording permission.
@MainActor
func snapshotSlide(_ given: [String]) throws(UsageError) {
  let syntax =
    "snapshot-slide <seconds> <rounds> <out-ids> <in-id@x,y>... [--display <n>] "
    + "[--park left|right] [--fade <ms>] [--alpha <a>] [--never-lift]"
  var arguments = given
  let extra = try SnapshotOptions(taking: &arguments)
  let setup = try SlideSetup(parsing: arguments, syntax: syntax)
  guard CGPreflightScreenCaptureAccess() else {
    _ = CGRequestScreenCaptureAccess()
    throw UsageError("the terminal needs the Screen Recording permission (System Settings)")
  }
  _ = NSApplication.shared
  setlinebuf(stdout)
  let all = setup.outgoing + setup.incoming
  let display = setup.display
  let edge = setup.options.edge

  print("display \(display.number), parking at the \(edge.rawValue) edge")
  park(setup.incoming, at: edge, on: display)
  guard let content = wait(for: { try? await SCShareableContent.current }) else {
    throw UsageError("ScreenCaptureKit gave no list of windows")
  }
  let wallpaper = wait(for: { await desktop(of: display, in: content) })
  print("wallpaper: \(wallpaper == nil ? "not taken" : "taken")")
  for count in [3, 2, 1] {
    print("starting in \(count)…")
    sleep(1)
  }

  let width = display.visible.width
  let cover = Cover(display: display, wallpaper: wallpaper, options: extra)
  for round in 1...max(1, setup.rounds) {
    print("round \(round): out to the left, in from the right")
    cover.slide(
      pieces(setup.moves(leaving: true), content: content), by: -width, over: setup.seconds)
    usleep(1_500_000)
    print("round \(round): back")
    cover.slide(
      pieces(setup.moves(leaving: false), content: content), by: width, over: setup.seconds)
    if round < setup.rounds { sleep(1) }
  }
  report(all)
  for mover in all { Accessibility.setOrigin(mover.start, of: mover.element) }
  print("windows put back")
}

/// Takes each window's picture where it is now, all at once, and prints how long that took.
@MainActor
private func pieces(_ moves: [Move], content: SCShareableContent) -> [Piece] {
  let started = ContinuousClock.now
  let sizes = moves.map { Accessibility.size(of: $0.mover.element) }
  let ids = moves.map(\.mover.id)
  let pictures: [CGImage?] = wait(for: {
    await withTaskGroup(of: (Int, CGImage?).self) { group in
      for (index, size) in sizes.enumerated() {
        guard let size else { continue }
        group.addTask { (index, await picture(of: ids[index], size: size, in: content)) }
      }
      var result = [CGImage?](repeating: nil, count: sizes.count)
      for await (index, image) in group { result[index] = image }
      return result
    }
  })
  print("  pictures taken in \(ContinuousClock.now - started)")
  for index in moves.indices where sizes[index] == nil || pictures[index] == nil {
    let why = sizes[index] == nil ? "no size" : "no picture (not shareable or capture failed)"
    print("  window \(ids[index]) SKIPPED: \(why)")
  }
  return moves.indices.compactMap { index in
    guard let size = sizes[index], let image = pictures[index] else { return nil }
    let move = moves[index]
    return Piece(
      mover: move.mover, picture: image, size: size,
      from: CGPoint(x: move.fromX, y: move.mover.slot.y), finalOrigin: move.final)
  }
}

/// One window's picture at `size`, without its shadow.
private func picture(of id: CGWindowID, size: CGSize, in content: SCShareableContent) async
  -> CGImage?
{
  guard let window = content.windows.first(where: { $0.windowID == id }) else { return nil }
  let filter = SCContentFilter(desktopIndependentWindow: window)
  let configuration = SCStreamConfiguration()
  let scale = CGFloat(filter.pointPixelScale)
  configuration.width = max(1, Int(size.width * scale))
  configuration.height = max(1, Int(size.height * scale))
  configuration.sourceRect = CGRect(origin: .zero, size: size)
  configuration.showsCursor = false
  configuration.ignoreShadowsSingleWindow = true
  return try? await SCScreenshotManager.captureImage(
    contentFilter: filter, configuration: configuration)
}

/// The display's desktop: the windows below layer 0, as the overview takes its wallpaper.
private func desktop(of display: Display, in content: SCShareableContent) async -> CGImage? {
  guard let shareable = content.displays.first(where: { $0.displayID == display.id }) else {
    return nil
  }
  let windows = content.windows.filter { $0.windowLayer < 0 && $0.frame.intersects(display.frame) }
  let configuration = SCStreamConfiguration()
  let scale = CGFloat(SCContentFilter(display: shareable, including: windows).pointPixelScale)
  configuration.width = Int(display.frame.width * scale)
  configuration.height = Int(display.frame.height * scale)
  configuration.showsCursor = false
  return try? await SCScreenshotManager.captureImage(
    contentFilter: SCContentFilter(display: shareable, including: windows),
    configuration: configuration)
}

/// The result of `wait(for:)`, written once on the main actor and read after.
private final class Outcome<Value: Sendable>: @unchecked Sendable {
  var value: Value?
  var isDone = false
}

/// Runs `work` and spins the main run loop until it is done, since the command is synchronous.
@MainActor
private func wait<Value: Sendable>(for work: @escaping @Sendable () async -> Value) -> Value {
  let outcome = Outcome<Value>()
  Task { @MainActor in
    outcome.value = await work()
    outcome.isDone = true
  }
  while !outcome.isDone { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.005)) }
  return outcome.value!
}

/// The panel over the display, and the one slide of pictures it shows.
@MainActor
private final class Cover {
  private let display: Display
  private let wallpaper: CGImage?
  private let options: SnapshotOptions
  private let panel: NSPanel

  init(display: Display, wallpaper: CGImage?, options: SnapshotOptions) {
    self.display = display
    self.wallpaper = wallpaper
    self.options = options
    let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
    let visible = display.visible
    panel = NSPanel(
      contentRect: CGRect(
        x: visible.minX, y: primaryHeight - visible.maxY, width: visible.width,
        height: visible.height),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.isOpaque = true
    panel.backgroundColor = .black
    panel.hasShadow = false
    panel.level = .statusBar
    panel.animationBehavior = .none
    panel.ignoresMouseEvents = true
    panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    panel.contentView = NSView(frame: CGRect(origin: .zero, size: visible.size))
    panel.contentView?.wantsLayer = true
    panel.contentView?.layer?.masksToBounds = true
  }

  /// Puts the pieces on the panel, moves the real windows while it covers them, slides the
  /// pictures by `delta` over `seconds`, then lifts the panel.
  func slide(_ pieces: [Piece], by delta: CGFloat, over seconds: Double) {
    let started = ContinuousClock.now
    let layers = show(pieces)
    // Whatever else happens, the panel doesn't stay.
    let safety = Timer.scheduledTimer(withTimeInterval: seconds + 1, repeats: false) { _ in
      MainActor.assumeIsolated {
        print("  safety timer: lifting")
        self.panel.orderOut(nil)
      }
    }
    print("  panel up after \(ContinuousClock.now - started)")

    var finished = false
    animate(layers, by: delta, over: seconds) { finished = true }
    let begun = ContinuousClock.now
    print("  animating after \(begun - started)")

    // The panel covers the windows: they jump while the pictures slide.
    for piece in pieces {
      Accessibility.setOrigin(piece.finalOrigin, of: piece.mover.element)
    }
    print("  windows moved in \(ContinuousClock.now - begun)")

    let deadline = Date(timeIntervalSinceNow: seconds + 1)
    while !finished && Date() < deadline {
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.005))
    }
    print("  animation \(finished ? "finished" : "TIMED OUT") after \(ContinuousClock.now - begun)")
    if options.neverLift {
      while safety.isValid { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05)) }
    } else {
      lift()
    }
    safety.invalidate()
    print("  total \(ContinuousClock.now - started)")
  }

  /// Lays the wallpaper and the pieces on the panel and orders it front; the layers of the pieces.
  private func show(_ pieces: [Piece]) -> [CALayer] {
    guard let root = panel.contentView?.layer else { return [] }
    root.sublayers = nil
    if let wallpaper {
      let layer = CALayer()
      layer.contents = wallpaper
      layer.frame = local(display.frame)
      root.addSublayer(layer)
    }
    let layers = pieces.map { piece in
      let layer = CALayer()
      layer.contents = piece.picture
      layer.frame = local(CGRect(origin: piece.from, size: piece.size))
      layer.contentsGravity = .resize
      root.addSublayer(layer)
      return layer
    }
    panel.alphaValue = options.alpha
    panel.orderFrontRegardless()
    CATransaction.flush()
    return layers
  }

  private func animate(
    _ layers: [CALayer], by delta: CGFloat, over seconds: Double,
    completion: @escaping () -> Void
  ) {
    CATransaction.begin()
    CATransaction.setCompletionBlock(completion)
    for layer in layers {
      let animation = CABasicAnimation(keyPath: "position.x")
      animation.fromValue = layer.position.x
      animation.toValue = layer.position.x + delta
      animation.duration = seconds
      animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
      animation.fillMode = .forwards
      animation.isRemovedOnCompletion = false
      layer.add(animation, forKey: "slide")
    }
    CATransaction.commit()
    CATransaction.flush()
  }

  /// Fades the panel out and orders it out.
  private func lift() {
    NSAnimationContext.runAnimationGroup { context in
      context.duration = options.fade
      panel.animator().alphaValue = 0
    }
    RunLoop.main.run(until: Date(timeIntervalSinceNow: options.fade + 0.02))
    panel.orderOut(nil)
  }

  /// A rectangle in Accessibility points as the panel's layer coordinates (y up from its bottom).
  private func local(_ rect: CGRect) -> CGRect {
    CGRect(
      x: rect.minX - display.visible.minX,
      y: display.visible.height - (rect.maxY - display.visible.minY), width: rect.width,
      height: rect.height)
  }
}

extension SlideSetup {
  /// What a slide takes pictures of: leaving, the `out` windows go to the parking spot and the
  /// `in` ones come into their slots from the right; going back, the other way round.
  fileprivate func moves(leaving: Bool) -> [Move] {
    let width = display.visible.width
    let edge = options.edge
    let (staying, arriving) = leaving ? (outgoing, incoming) : (incoming, outgoing)
    let arrivingX: (Mover) -> CGFloat = { leaving ? $0.slot.x + width : $0.slot.x - width }
    return staying.map { Move(mover: $0, fromX: $0.slot.x, final: edge.parked($0, on: display)) }
      + arriving.map { Move(mover: $0, fromX: arrivingX($0), final: $0.slot) }
  }
}
