// `ax-events --trace`: one app's notifications and states as a `TabTrace`, the Swift the replay in
// Tests/ErwinPlatformTests/WindowSystem/MacWindowSystemTests+TabTraces.swift takes. It records
// states, never what they mean: which window is a tab of which is left to erwind. Window numbers
// are renumbered from 1 in the order seen, and frames moved so the first window starts at 100,50,
// so a trace says nothing about the display it was recorded on.

import ApplicationServices
import CoreGraphics
import Foundation

/// One window as a snapshot reads it.
struct TracedWindow {
  let number: CGWindowID
  let frame: CGRect
  let tabCount: Int
}

@MainActor
final class TabTraceRecorder {
  private var numbers: [CGWindowID: Int] = [:]
  private var offset: CGPoint?
  /// Windows listed at some point: the only unlisted ones a trace names, as hidden.
  private var everListed: Set<CGWindowID> = []
  private var start: String?
  /// The burst under way: every window's frame as its first notification came, and the frames
  /// read at notifications in its first 3 ms. erwind answers a notification by moving windows
  /// from 4 ms on (measured), before the burst is over, while an app's own moves come within 1 or
  /// 2 ms (TextEdit moving a tab out); a replay without tiling must see the app's frames only.
  private var baseline: [CGWindowID: CGRect]?
  private var burstStart = Date()
  private var appFrames: [CGWindowID: CGRect] = [:]
  private var burstState: String?
  /// Frames that changed after the app's own: erwind's moves in reply, which the replay makes
  /// through the window system as erwind does, so it knows where the windows went.
  private var placements: [String] = []
  private var bursts: [[String]] = []
  private var posts: [String] = []

  var isInBurst: Bool { baseline != nil }

  func beginBurst(frames: [CGWindowID: CGRect]) {
    baseline = frames
    burstStart = Date()
    appFrames = [:]
  }

  /// A move or resize is kept once per window and burst: the replay posts every notification in
  /// the state the burst ended in, so a repeat (erwind's own moves during a slide, dozens of them)
  /// would only multiply the splits.
  func received(_ notification: String, window: CGWindowID?, frame: CGRect?) {
    if let window, let frame, Date().timeIntervalSince(burstStart) <= 0.003 {
      appFrames[window] = frame
    }
    let step: String
    if notification == kAXApplicationActivatedNotification {
      step = ".activate,"
    } else if let window {
      step = ".post(kAX\(notification.dropFirst(2))Notification, \(number(window))),"
    } else {
      step = "// \(notification), of no window"
    }
    let isMove = [kAXMovedNotification, kAXResizedNotification].contains(notification)
    guard !isMove || !posts.contains(step) else { return }
    posts.append(step)
  }

  /// The state the burst ended in, or the start: what the app lists, the window server's frames of
  /// its windows, and the window focused. Frames are the app's (see `baseline`); where the end
  /// differs, the difference is erwind's placement. A late move of the app's own would be taken
  /// for one too.
  func state(listed: [TracedWindow], server: [CGWindowID: CGRect], focused: CGWindowID?) {
    if offset == nil, let first = listed.first {
      offset = CGPoint(x: 100 - first.frame.minX, y: 50 - first.frame.minY)
    }
    for window in listed { _ = number(window.number) }
    everListed.formUnion(listed.map(\.number))
    let listedNumbers = Set(listed.map(\.number))
    let hidden = everListed.subtracting(listedNumbers).filter { server[$0] != nil }
      .sorted { number($0) < number($1) }
    let early = { (window: CGWindowID) in self.appFrames[window] ?? self.baseline?[window] }
    var ends = listed.map { ($0.number, $0.frame) }
    ends += hidden.compactMap { window in server[window].map { (window, $0) } }
    let frames = ends.map { window, end in (number(window), early(window) ?? end) }
    let moved = ends.filter { window, end in
      early(window).map {
        abs($0.minX - end.minX) + abs($0.minY - end.minY) + abs($0.width - end.width)
          + abs($0.height - end.height) > 1
      } == true
    }
    let tabs = listed.filter { $0.tabCount > 1 }.map { "\(number($0.number)): \($0.tabCount)" }
    var parts = ["listed: [\(listed.map { String(number($0.number)) }.joined(separator: ", "))]"]
    if !hidden.isEmpty {
      parts.append("hidden: [\(hidden.map { String(number($0)) }.joined(separator: ", "))]")
    }
    if !tabs.isEmpty { parts.append("tabs: [\(tabs.joined(separator: ", "))]") }
    let framed = frames.sorted { $0.0 < $1.0 }.map { "\($0.0): \(literal($0.1))" }
    if !framed.isEmpty { parts.append("frames: [\(framed.joined(separator: ", "))]") }
    if let focused, numbers[focused] != nil { parts.append("focused: \(number(focused))") }
    let state = "AppState(\(parts.joined(separator: ", ")))"
    guard start != nil else {
      start = state
      posts = []
      return
    }
    if burstState == nil {
      burstState = state
      placements = moved.sorted { number($0.0) < number($1.0) }.map { window, frame in
        ".placed(\(number(window)), \(literal(frame))),"
      }
    }
  }

  /// The burst is over: its state and the notifications it brought.
  func endBurst() {
    guard let burstState else { return }
    bursts.append([".state(\(burstState)),"] + posts + placements)
    self.burstState = nil
    placements = []
    baseline = nil
    posts = []
  }

  /// The trace as Swift, its name, expected outcome and source left to fill in.
  func swift() -> String {
    let burstLines = bursts.map { burst in
      "    [\n" + burst.map { "      \($0)\n" }.joined() + "    ],\n"
    }
    return "/// <# app, macOS version: what was done #>\n"
      + "static let <#name#> = TabTrace(\n"
      + "  name: \"<# what the user did #>\",\n"
      + "  start: \(start ?? "AppState(listed: [])"),\n"
      + "  bursts: [\n" + burstLines.joined() + "  ],\n"
      + "  expected: Outcome(shown: [<# windows shown at the end #>]))"
  }

  private func number(_ window: CGWindowID) -> Int {
    if let number = numbers[window] { return number }
    let number = numbers.count + 1
    numbers[window] = number
    return number
  }

  private func literal(_ frame: CGRect) -> String {
    let moved = frame.offsetBy(dx: offset?.x ?? 0, dy: offset?.y ?? 0)
    return "CGRect(x: \(Int(moved.minX.rounded())), y: \(Int(moved.minY.rounded())), "
      + "width: \(Int(moved.width.rounded())), height: \(Int(moved.height.rounded())))"
  }
}
