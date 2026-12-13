import AppKit
import ErwinCore
import ErwinRuntime

/// Watches the trackpad for swipes with the finger counts bound to an action, through a
/// listen-only event tap on gesture events, and reports them. A global `NSEvent` monitor gets no
/// gesture events at all, while the tap gets every touch frame, even with the same swipe assigned
/// to Spaces in System Settings (measured on macOS 26.7; see `devdocs/macos-behaviour.md`).
/// Listen-only: the events still reach macOS and the apps.
@MainActor
final class TrackpadGestureListener {
  private static let log = ErwinLog(category: "pointer")

  let fingers: Set<Int>
  /// One for each finger count: each sees every frame and starts a swipe only with its count.
  private var recognizers: [SwipeRecognizer]
  private let report: (SwipeUpdate) -> Void
  private var tap: CFMachPort?
  private var source: CFRunLoopSource?

  /// Starts watching for swipes with any of `fingers` fingers. Without permission to tap events,
  /// it logs that and stays silent.
  init(fingers: Set<Int>, report: @escaping (SwipeUpdate) -> Void) {
    self.fingers = fingers
    recognizers = fingers.sorted().map { SwipeRecognizer(fingers: $0) }
    self.report = report
    // NSEvent.EventType.gesture is 29; CGEventType has no case for it.
    let mask = CGEventMask(1) << CGEventMask(NSEvent.EventType.gesture.rawValue)
    guard
      let tap = CGEvent.tapCreate(
        tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
        eventsOfInterest: mask, callback: trackpadGestureCallback,
        userInfo: Unmanaged.passUnretained(self).toOpaque())
    else {
      Self.log.error(
        "trackpad gesture listener refused - the trackpad's gestures are off"
      )
      return
    }
    let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
    // On the main run loop, so the callback runs on the main thread.
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    self.tap = tap
    self.source = source
  }

  /// `false` when macOS refused the tap.
  var isListening: Bool { tap != nil }

  /// Stops watching. The tap holds an unretained pointer to this object, so this must run before
  /// it goes away.
  func invalidate() {
    if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
    if let tap { CFMachPortInvalidate(tap) }
    source = nil
    tap = nil
  }

  /// Feeds one gesture event's touches to the recognizers.
  /// `cancelled` and `lifted`: the event's touches that stopped, for the log.
  fileprivate func handle(_ frame: TouchFrame, cancelled: Int, lifted: Int) {
    for index in recognizers.indices {
      for update in recognizers[index].feed(frame) {
        if case .ended = update {
          Self.log.debug(
            "trackpad swipe ended - \(recognizers[index].fingers) fingers - "
              + "\(frame.positions.count) touching now, \(cancelled) cancelled, \(lifted) lifted")
        }
        report(update)
      }
    }
  }

  /// Turns the tap back on if macOS turned it off, and says whether it had.
  func turnBackOnIfOff() -> Bool {
    guard let tap, !CGEvent.tapIsEnabled(tap: tap) else { return false }
    CGEvent.tapEnable(tap: tap, enable: true)
    return true
  }
}

private let trackpadGestureCallback: CGEventTapCallBack = { _, type, event, userInfo in
  guard let userInfo else { return Unmanaged.passUnretained(event) }
  // Only Sendable values cross into the main actor: the touches, and the object's address.
  let address = UInt(bitPattern: userInfo)
  var frame: TouchFrame?
  var cancelled = 0
  var lifted = 0
  // `NSEvent(cgEvent:)` logs "unrecognized type" for the event that says the tap was turned off.
  // During a four-finger contact some gesture events carry no touches at all, not even lifted
  // ones (measured, `devdocs/macos-behaviour.md`): read as no fingers down, they ended the swipe.
  if type.rawValue == NSEvent.EventType.gesture.rawValue, let gesture = NSEvent(cgEvent: event),
    !gesture.touches(matching: .any, in: nil).isEmpty
  {
    let positions = gesture.touches(matching: .touching, in: nil).map(\.normalizedPosition)
    frame = TouchFrame(time: gesture.timestamp, positions: positions)
    cancelled = gesture.touches(matching: .cancelled, in: nil).count
    lifted = gesture.touches(matching: .ended, in: nil).count
  }
  let touches = frame
  let stopped = (cancelled: cancelled, lifted: lifted)
  // The tap's run loop source is on the main run loop, so this runs on the main thread.
  MainActor.assumeIsolated {
    guard let pointer = UnsafeMutableRawPointer(bitPattern: address) else { return }
    let tap = Unmanaged<TrackpadGestureListener>.fromOpaque(pointer).takeUnretainedValue()
    if let touches { tap.handle(touches, cancelled: stopped.cancelled, lifted: stopped.lifted) }
  }
  return Unmanaged.passUnretained(event)
}
