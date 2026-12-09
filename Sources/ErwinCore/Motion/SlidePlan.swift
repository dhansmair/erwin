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

  /// The part of the slide in which a carried window travels to its slot, and the part in which
  /// the workspaces slide underneath it: the window starts at once and arrives early, the
  /// workspaces start a little later and arrive last, so the two motions read apart. With both
  /// moving together, the window seemed to stay where it was.
  package static let carriedSpan = 0.0...0.6
  package static let pageSpan = 0.2...1.0

  /// `window`, an entering one that is on screen already (`frame` as it is now), travels from
  /// there straight to its slot, resizing on the way, instead of sliding in with its workspace.
  /// Nothing changes on a display where the slide jumps.
  package mutating func carry(_ window: Placement) {
    guard let slot = finals.first(where: { $0.id == window.id }),
      tracks.contains(where: { $0.id == window.id })
    else { return }
    let sizes =
      window.frame.size == slot.frame.size
      ? nil : Track.Sizes(start: window.frame.size, end: slot.frame.size)
    let carried = Track(
      id: window.id, start: window.frame.origin, end: slot.frame.origin, sizes: sizes,
      span: Self.carriedSpan, pace: .easeOut)
    tracks = tracks.filter { $0.id != window.id }.map { $0.during(Self.pageSpan) } + [carried]
    start.removeAll { $0.id == window.id }
  }

  /// Takes over from a slide still under way: each window it was moving starts from `frames`,
  /// where that slide last put it, instead of from where this plan would start it.
  package mutating func takeOver(from frames: [WindowID: CGRect]) {
    guard !frames.isEmpty else { return }
    tracks = tracks.map { track in frames[track.id].map(track.starting(from:)) ?? track }
    let moving = Set(tracks.map(\.id))
    start.removeAll { frames[$0.id] != nil && moving.contains($0.id) }
  }

  /// The windows taking part, sliding or jumping.
  package var windows: Set<WindowID> {
    Set(finals.map(\.id))
  }
}
