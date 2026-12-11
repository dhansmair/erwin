import CoreGraphics
import ErwinCore

/// Moves windows along their tracks over `duration`, one eased position per frame. Progress
/// comes from the elapsed time, not the frame count, so a slow app makes the slide coarser but
/// never longer. Time comes from an injected clock, so tests can drive an animation without
/// sleeping. A zero duration means "snap": callers then skip the animation and place windows
/// directly.
@MainActor
package struct Animator {
  nonisolated package static let defaultDuration = Duration.milliseconds(250)
  /// Short enough for a 120 Hz display; with several windows the AX calls set the real pace.
  package static let defaultFrameInterval = Duration.milliseconds(8)

  package let duration: Duration
  package let frameInterval: Duration
  private let clock: any Clock<Duration>

  package init(
    duration: Duration = Animator.defaultDuration,
    frameInterval: Duration = Animator.defaultFrameInterval,
    clock: any Clock<Duration> = ContinuousClock()
  ) {
    self.duration = duration
    self.frameInterval = frameInterval
    self.clock = clock
  }

  /// An animator that never animates, whatever duration an animation asks for (see `over`).
  package static var snap: Animator { Animator(duration: .zero) }

  /// This animator, taking `duration` instead; a snap animator stays one.
  package func over(_ duration: Duration) -> Animator {
    guard self.duration > .zero else { return self }
    return Animator(duration: duration, frameInterval: frameInterval, clock: clock)
  }

  /// The most frames an animation has (fewer when moving the windows takes longer than a
  /// frame); 0 means it snaps.
  package var stepCount: Int {
    guard frameInterval > .zero, duration > .zero else { return 0 }
    return max(1, Int((duration / frameInterval).rounded(.up)))
  }

  /// Runs the intermediate steps, calling `move` for every track on every frame until the
  /// duration is up: the caller places windows at their final frames itself (with a full
  /// resize), so the last frame is a wait only. Returns false if the task was cancelled, in
  /// which case the caller must not touch the windows on this animation's behalf any more.
  package func run(
    _ tracks: [Track],
    frameStarted: () -> Void = {},
    move: (WindowID, CGPoint, CGSize?) -> Void
  ) async -> Bool {
    let clock = clock  // Swift opens the existential from a local, not from the stored property.
    let spans = Spans(tracks: tracks)
    return await run(tracks, over: duration, timedBy: clock, frameStarted: frameStarted) {
      index, track, fraction in
      guard spans.isMoving(index, at: fraction) else { return }
      move(track.id, track.position(at: fraction), track.size(at: fraction))
    }
  }

  /// Like `run(_:move:)`, but along part of the tracks: from progress `start` to `end`, easing
  /// out, so a motion that was already under way (a released swipe) carries on and slows to a
  /// stop. The time is the duration's share of the distance, so a short way left is quick, but
  /// never less than `minimumDuration` (when there is a way to go at all).
  package func run(
    _ tracks: [Track],
    from start: Double,
    to end: Double,
    minimumDuration: Duration = .zero,
    frameStarted: () -> Void = {},
    move: (WindowID, CGPoint, CGSize?) -> Void
  ) async -> Bool {
    let clock = clock  // Swift opens the existential from a local, not from the stored property.
    let share = start == end ? .zero : max(duration * abs(end - start), minimumDuration)
    guard share > .zero else { return !Task.isCancelled }
    return await run(tracks, over: share, timedBy: clock, frameStarted: frameStarted) {
      _, track, fraction in
      let progress = start + (end - start) * Easing.easeOut(fraction)
      move(
        track.id, track.position(at: progress, easing: Easing.linear),
        track.size(at: progress, easing: Easing.linear))
    }
  }

  private func run(
    _ tracks: [Track],
    over duration: Duration,
    timedBy clock: some Clock<Duration>,
    frameStarted: () -> Void,
    step: (Int, Track, Double) -> Void
  ) async -> Bool {
    let start = clock.now
    var deadline = start
    while true {
      // Frames sit on a fixed grid; one that overran skips the deadlines it missed.
      repeat {
        deadline = deadline.advanced(by: frameInterval)
      } while deadline <= clock.now
      do {
        try await clock.sleep(until: deadline, tolerance: nil)
      } catch {
        return false  // Cancelled: whoever cancelled has taken over the windows.
      }
      if Task.isCancelled { return false }
      let fraction = start.duration(to: clock.now) / duration
      guard fraction < 1 else { break }
      frameStarted()
      for (index, track) in tracks.enumerated() {
        step(index, track, fraction)
      }
    }
    return !Task.isCancelled
  }

  /// Which tracks move on a frame, by their spans. Before its span a window waits where it is:
  /// asking for that again only costs the app a layout. After it, it is put at its end on every
  /// frame, so a step the app missed is made up. A window with a next track (a carry's leg up to
  /// the border) stops the moment that one starts: the window would get both.
  private struct Spans {
    let tracks: [Track]
    /// For each track, where the next track of its window starts, if it has one.
    private let handovers: [Double?]

    init(tracks: [Track]) {
      self.tracks = tracks
      handovers = tracks.indices.map { index in
        tracks.indices
          .filter { other in
            other != index && tracks[other].id == tracks[index].id
              && tracks[other].span.lowerBound >= tracks[index].span.upperBound
          }
          .map { tracks[$0].span.lowerBound }.min()
      }
    }

    func isMoving(_ index: Int, at fraction: Double) -> Bool {
      guard fraction >= tracks[index].span.lowerBound else { return false }
      return handovers[index].map { fraction < $0 } ?? true
    }
  }
}
