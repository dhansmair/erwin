// `ax-events --trace`: one app's notifications and states as a `TabTrace`, the Swift the replay in
// Tests/ErwinPlatformTests/WindowSystem/MacWindowSystemTests+TabTraces.swift takes. It records
// states, never what they mean: which window is a tab of which is left to erwind. Window numbers
// are renumbered from 1 in the order seen, and frames moved so the first window starts at 100,50,
// so a trace says nothing about the display it was recorded on.

import ApplicationServices
import CoreGraphics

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
  private var bursts: [[String]] = []
  private var posts: [String] = []

  /// A move or resize is kept once per window and burst: the replay posts every notification in
  /// the state the burst ended in, so a repeat (erwind's own moves during a slide, dozens of them)
  /// would only multiply the splits.
  func received(_ notification: String, window: CGWindowID?) {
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

  /// The state after a burst, or the start if it is the first: what the app lists, the window
  /// server's frames of its windows, and the window focused.
  func snapshot(listed: [TracedWindow], server: [CGWindowID: CGRect], focused: CGWindowID?) {
    if offset == nil, let first = listed.first {
      offset = CGPoint(x: 100 - first.frame.minX, y: 50 - first.frame.minY)
    }
    for window in listed { _ = number(window.number) }
    everListed.formUnion(listed.map(\.number))
    let listedNumbers = Set(listed.map(\.number))
    let hidden = everListed.subtracting(listedNumbers).filter { server[$0] != nil }
      .sorted { number($0) < number($1) }
    var frames = listed.map { (number($0.number), $0.frame) }
    frames += hidden.compactMap { window in server[window].map { (number(window), $0) } }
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
    bursts.append([".state(\(state)),"] + posts)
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
