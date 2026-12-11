import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

@Suite("Animator: part-way runs")
@MainActor
struct AnimatorTests {
  private let clock = TestClock()
  /// 100 ms in 10 ms frames.
  private var animator: Animator {
    Animator(duration: .milliseconds(100), frameInterval: .milliseconds(10), clock: clock)
  }
  private let track = Track(
    id: WindowID(1), start: CGPoint(x: 0, y: 0), end: CGPoint(x: 1000, y: 0))

  /// Runs the animation to the end, advancing the clock a frame at a time, and returns the x of
  /// every step and whether it completed.
  private func run(
    from start: Double, to end: Double, minimumDuration: Duration = .zero
  ) async -> (steps: [CGFloat], isDone: Bool) {
    var steps: [CGFloat] = []
    let animator = animator
    let track = track
    let task = Task { @MainActor in
      let record: (WindowID, CGPoint, CGSize?) -> Void = { _, origin, _ in steps.append(origin.x) }
      return await animator.run(
        [track], from: start, to: end, minimumDuration: minimumDuration, move: record)
    }
    await Task.yield()
    while !clock.hasSleepers { await Task.yield() }
    while clock.hasSleepers {
      clock.advance(by: .milliseconds(10))
      for _ in 0..<5 { await Task.yield() }
    }
    return (steps, await task.value)
  }

  @Test func theStepCountFollowsTheDurationAndZeroSnaps() {
    #expect(Animator().stepCount == 32)
    #expect(
      Animator(duration: .milliseconds(48), frameInterval: .milliseconds(16), clock: clock)
        .stepCount == 3)
    #expect(Animator.snap.stepCount == 0)
  }

  @Test func eachFrameIsAnnouncedBeforeItsMoves() async {
    var events: [String] = []
    let animator = animator
    let track = track
    let task = Task { @MainActor in
      await animator.run(
        [track], frameStarted: { events.append("frame") },
        move: { _, _, _ in events.append("move") })
    }
    await Task.yield()
    while !clock.hasSleepers { await Task.yield() }
    while clock.hasSleepers {
      clock.advance(by: .milliseconds(10))
      for _ in 0..<5 { await Task.yield() }
    }
    #expect(await task.value)
    #expect(events.count == 18, "100 ms in 10 ms frames: nine steps, then the caller places")
    #expect(events == Array(repeating: ["frame", "move"], count: 9).flatMap { $0 })
  }

  @Test func theRestOfAWayTakesItsShareOfTheDuration() async {
    let (steps, isDone) = await run(from: 0.6, to: 1)
    #expect(isDone)
    #expect(steps.count == 3, "40 ms in 10 ms frames: three steps, then the caller places")
    #expect(steps.allSatisfy { $0 > 600 && $0 < 1000 })
    #expect(steps == steps.sorted())
  }

  @Test func goingBackMovesTheOtherWay() async {
    let (steps, _) = await run(from: 0.5, to: 0)
    #expect(!steps.isEmpty)
    #expect(steps.allSatisfy { $0 < 500 && $0 > 0 })
    #expect(steps == steps.sorted(by: >))
  }

  @Test func itEasesOut() async {
    let (steps, _) = await run(from: 0, to: 1)
    let first = steps[1] - steps[0]
    let last = steps[steps.count - 1] - steps[steps.count - 2]
    #expect(first > last, "fast first, slow at the end")
  }

  @Test func aShortWayTakesAtLeastTheMinimum() async {
    let (quick, _) = await run(from: 0.9, to: 1)
    #expect(quick.isEmpty, "10 ms: done before the first frame")
    let (steps, isDone) = await run(from: 0.9, to: 1, minimumDuration: .milliseconds(60))
    #expect(isDone)
    #expect(steps.count == 5)
  }

  @Test func nothingLeftToGoFinishesAtOnce() async {
    let isDone = await animator.run([track], from: 1, to: 1) { _, _, _ in
      Issue.record("nothing should move")
    }
    #expect(isDone)
  }

  @Test func aTrackMovesOnlyInItsSpanAndLandsOnceAfterIt() async {
    var moved: [(id: WindowID, x: CGFloat)] = []
    let animator = animator
    let waiting = Track(
      id: WindowID(2), start: .zero, end: CGPoint(x: 1000, y: 0), span: 0.5...1)
    let early = Track(id: WindowID(3), start: .zero, end: CGPoint(x: 1000, y: 0), span: 0...0.2)
    let tracks = [track, waiting, early]
    let task = Task { @MainActor in
      await animator.run(
        tracks, move: { windowID, origin, _ in moved.append((windowID, origin.x)) })
    }
    await Task.yield()
    while !clock.hasSleepers { await Task.yield() }
    for _ in 0..<3 {
      clock.advance(by: .milliseconds(10))
      for _ in 0..<5 { await Task.yield() }
    }
    #expect(!moved.contains { $0.id == WindowID(2) }, "a third of the way in, it waits for half")
    // Past a fifth, the early one is put at its end once, then left alone.
    #expect(moved.last { $0.id == WindowID(3) }?.x == 1000)
    let earlyMoves = moved.filter { $0.id == WindowID(3) }.count
    while clock.hasSleepers {
      clock.advance(by: .milliseconds(10))
      for _ in 0..<5 { await Task.yield() }
    }
    _ = await task.value
    #expect(moved.contains { $0.id == WindowID(2) })
    #expect(moved.filter { $0.id == WindowID(3) }.count == earlyMoves)
  }

  /// Runs `tracks` to the end a frame at a time, recording each frame's moves.
  private func frames(of tracks: [Track]) async -> [[(id: WindowID, x: CGFloat)]] {
    var frames: [[(id: WindowID, x: CGFloat)]] = []
    let animator = animator
    let task = Task { @MainActor in
      await animator.run(
        tracks, frameStarted: { frames.append([]) },
        move: { windowID, origin, _ in frames[frames.count - 1].append((windowID, origin.x)) })
    }
    await Task.yield()
    while !clock.hasSleepers { await Task.yield() }
    while clock.hasSleepers {
      clock.advance(by: .milliseconds(10))
      for _ in 0..<5 { await Task.yield() }
    }
    _ = await task.value
    return frames
  }

  @Test func aWindowOnTwoLegsIsMovedOnceAFrame() async {
    let toBorder = Track(
      id: WindowID(1), start: .zero, end: CGPoint(x: 400, y: 0), span: 0...0.45)
    let fromBorder = Track(
      id: WindowID(1), start: CGPoint(x: 600, y: 0), end: CGPoint(x: 1000, y: 0), span: 0.45...1)
    let frames = await frames(of: [toBorder, fromBorder])
    #expect(frames.allSatisfy { frame in frame.count { $0.id == WindowID(1) } <= 1 })
    #expect(frames.contains { $0.contains { $0.x > 600 } }, "it goes on past the border")
  }

  @Test func aPartWayRunMovesEveryTrackWhateverItsSpan() async {
    var steps: [CGFloat] = []
    let animator = animator
    let late = Track(
      id: WindowID(1), start: .zero, end: CGPoint(x: 1000, y: 0), span: 0.5...0.9)
    let task = Task { @MainActor in
      await animator.run(
        [late], from: 0.5, to: 1, move: { _, origin, _ in steps.append(origin.x) })
    }
    await Task.yield()
    while !clock.hasSleepers { await Task.yield() }
    clock.advance(by: .milliseconds(10))
    for _ in 0..<5 { await Task.yield() }
    #expect(!steps.isEmpty, "a released swipe's slide is under way at once")
    while clock.hasSleepers {
      clock.advance(by: .milliseconds(10))
      for _ in 0..<5 { await Task.yield() }
    }
    _ = await task.value
  }
}
