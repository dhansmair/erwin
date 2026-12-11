import CoreGraphics

/// How the windows move when another workspace comes into view: worked out up front, so a slide
/// or a trackpad swipe can run it forwards, part-way, or back.
package struct SlidePlan: Equatable, Sendable {
  /// The index of the workspace coming into view.
  package let target: Int
  /// Where the incoming windows wait before they slide in: resized to their slots, off screen.
  package private(set) var start: [Placement] = []
  package private(set) var tracks: [Track] = []
  /// Where every window ends up once the target workspace is on screen.
  package private(set) var finals: [Placement] = []
  /// Where every window goes back to if the target doesn't come into view after all: the current
  /// windows to where they were, the incoming ones to their parked frames.
  package private(set) var returns: [Placement] = []
  /// The window carried over the slide, if any.
  private var carried: WindowID?

  /// The windows on screen now (`leaving`, with their current frames) slide out towards
  /// `direction` and park; the target's windows (`entering`, in their slots) come in from the
  /// other side. The leaving frames must be read before any of these windows moves.
  ///
  /// Nothing slides onto another display, so on a display with a neighbour beside it every
  /// window jumps instead: a leaving one straight to its parking spot, an entering one straight
  /// into its slot (both in `start`, with no track). Only the windows whose way passes the
  /// neighbour would have to jump, but half a switch sliding and half jumping looked worse than
  /// an instant one.
  package init(
    to target: Int, direction: ScrollDirection, leaving: [Placement], entering: [Placement],
    on display: DisplayInfo
  ) {
    self.target = target
    let jumps = !display.neighbours.isEmpty
    for window in leaving {
      let parked = Placement(id: window.id, frame: Parking.frame(for: window.frame, on: display))
      if jumps {
        start.append(parked)
      } else {
        tracks.append(.leaving(window.id, from: window.frame, direction: direction, on: display))
      }
      finals.append(parked)
      returns.append(window)
    }
    for slot in entering {
      if jumps {
        start.append(slot)
      } else {
        let track = Track.entering(slot.id, into: slot.frame, direction: direction, on: display)
        // Coming in from the parking edge, this is where the window is parked already.
        start.append(
          Placement(
            id: slot.id, frame: CGRect(origin: track.position(at: 0), size: slot.frame.size)))
        tracks.append(track)
      }
      finals.append(slot)
      returns.append(Placement(id: slot.id, frame: Parking.frame(for: slot.frame, on: display)))
    }
  }

  /// Windows of the current workspace that nobody sees (`frame`s as they are now), as their app
  /// is hidden: they don't slide, but park with their workspace once the target is in view, so
  /// they don't come back over it.
  package mutating func park(unseen windows: [Placement], on display: DisplayInfo) {
    for window in windows {
      finals.append(Placement(id: window.id, frame: Parking.frame(for: window.frame, on: display)))
      returns.append(window)
    }
  }

  /// `window`, an entering one that is on screen already (`frame` as it is now), travels from
  /// there straight to its slot, resizing on the way, instead of sliding in with its workspace.
  /// Nothing changes on a display where the slide jumps.
  ///
  /// A window coming from another display (`source`, the plan's own being `display`) crosses the
  /// border in one jump (`BorderCrossing`), eased in and out over its whole way, as a carry
  /// onto a workspace on screen there does.
  package mutating func carry(
    _ window: Placement, from source: DisplayInfo? = nil, on display: DisplayInfo? = nil
  ) {
    guard let slot = finals.first(where: { $0.id == window.id }),
      tracks.contains(where: { $0.id == window.id })
    else { return }
    let sizes =
      window.frame.size == slot.frame.size
      ? nil : Track.Sizes(start: window.frame.size, end: slot.frame.size)
    let carried: Track
    if let source, let display, source.key != display.key {
      carried = .across(window, from: source, into: slot.frame, on: display)
    } else {
      carried = Track(
        id: window.id, start: window.frame.origin, end: slot.frame.origin, sizes: sizes,
        span: CarryTiming.window, pace: .easeOut)
    }
    tracks = tracks.filter { $0.id != window.id }.map { $0.during(CarryTiming.others) } + [carried]
    start.removeAll { $0.id == window.id }
    self.carried = window.id
  }

  /// The windows of another display (`before`, where they are) going to their slots there
  /// (`after`), with the page: the display a carried window left closing the gap. Those whose
  /// frame stays take no part.
  package mutating func retile(_ before: [Placement], to after: [Placement]) {
    let closing = Transition(retiling: before, to: after, duration: .zero)
    let span = carried == nil ? 0...1 : CarryTiming.others
    tracks += closing.tracks.map { $0.during(span) }
    finals += closing.finals
    returns += closing.finals
  }

  /// Takes over from a slide still under way, which put each of its windows last at `frames`
  /// and was taking them to `finals`: each window this plan moves starts from there instead of
  /// from where this plan would start it, and the slide's other windows go on to where it was
  /// taking them, from where they are, with the page.
  package mutating func takeOver(
    from frames: [WindowID: CGRect], finishing finals: [Placement], on display: DisplayInfo
  ) {
    let ends = Dictionary(
      self.finals.map { ($0.id, $0.frame.size) }, uniquingKeysWith: { first, _ in first })
    tracks = tracks.map { track in
      guard let frame = frames[track.id], let size = ends[track.id] else { return track }
      return track.starting(from: frame, endingAt: size)
    }
    let moving = Set(tracks.map(\.id))
    start.removeAll { frames[$0.id] != nil && moving.contains($0.id) }
    let ownWindows = windows
    for final in finals where !ownWindows.contains(final.id) {
      guard let frame = frames[final.id] else { continue }
      let track = Track(
        id: final.id, start: frame.origin, end: final.frame.origin,
        allowedX: Parking.allowedX(width: final.frame.width, on: display),
        sizes: frame.size == final.frame.size
          ? nil : Track.Sizes(start: frame.size, end: final.frame.size),
        span: carried == nil ? 0...1 : CarryTiming.others)
      tracks.append(track)
      self.finals.append(final)
      returns.append(final)
    }
  }

  /// The windows taking part, sliding or jumping.
  package var windows: Set<WindowID> {
    Set(finals.map(\.id))
  }
}
