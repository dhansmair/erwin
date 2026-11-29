import ApplicationServices
import CoreGraphics

/// Terminal on macOS 27.2, November 2026, recorded with `live-check ax-events --trace` on tiled
/// windows, driven from its menus. Window numbers and frames are the trace's own.
extension TabTrace {
  static let terminalOnMacOS27: [TabTrace] = [
    terminalFirstTab, terminalSecondTab, terminalTabSelected, terminalTabMovedOut,
    terminalShownTabClosed,
  ]

  /// Terminal: a window's first tab, 36 points taller at the same top (on macOS 26 its top moved
  /// up, #146).
  static let terminalFirstTab = TabTrace(
    name: "Terminal: the first tab (macOS 27)",
    start: AppState(
      listed: [1], frames: [1: CGRect(x: 100, y: 50, width: 1318, height: 289)], focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 2],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1318, height: 280),
              2: CGRect(x: 100, y: 50, width: 1318, height: 325),
            ], focused: 2)),
        .post(kAXResizedNotification, 1),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXWindowCreatedNotification, 2),
        .placed(2, CGRect(x: 100, y: 50, width: 1318, height: 385)),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]))

  /// Terminal: a second new tab, in the group's frame.
  static let terminalSecondTab = TabTrace(
    name: "Terminal: a later tab (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1318, height: 385)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 3],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1318, height: 385),
              2: CGRect(x: 100, y: 50, width: 1318, height: 385),
            ], focused: 2)),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXWindowCreatedNotification, 2),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]))

  /// Terminal: Show Next Tab in a group of three.
  static let terminalTabSelected = TabTrace(
    name: "Terminal: a tab selected (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 3], frames: [1: CGRect(x: 100, y: 50, width: 1318, height: 385)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 3],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1318, height: 385),
              2: CGRect(x: 100, y: 50, width: 1318, height: 385),
            ], focused: 2)),
        .post(kAXMainWindowChangedNotification, 2),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]))

  /// Terminal: Move Tab to New Window from a group of three. The group keeps its slot (#151).
  static let terminalTabMovedOut = TabTrace(
    name: "Terminal: a tab moved out (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 3], frames: [1: CGRect(x: 100, y: 50, width: 1318, height: 385)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [1, 2], tabs: [2: 2],
            frames: [
              1: CGRect(x: -1094, y: 79, width: 1318, height: 379),
              2: CGRect(x: 100, y: 50, width: 1318, height: 385),
            ], focused: 1)),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXResizedNotification, 1),
        .post(kAXMovedNotification, 1),
        .post(kAXFocusedWindowChangedNotification, 1),
        .post(kAXMainWindowChangedNotification, 1),
        .post(kAXResizedNotification, 2),
        .post(kAXMovedNotification, 2),
        .placed(1, CGRect(x: 100, y: 50, width: 1318, height: 319)),
        .placed(2, CGRect(x: 100, y: 376, width: 1318, height: 160)),
      ]
    ],
    expected: Outcome(shown: [1, 2], replaced: [.init(old: 1, new: 2)], created: [1], focused: 1),
    knownIssue: 151)

  /// Terminal: Close Tab on the shown tab of three.
  static let terminalShownTabClosed = TabTrace(
    name: "Terminal: the shown tab closed (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 3], frames: [1: CGRect(x: 100, y: 50, width: 1318, height: 310)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], tabs: [2: 2], frames: [2: CGRect(x: 100, y: 50, width: 1318, height: 310)],
            focused: 2)),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXUIElementDestroyedNotification, 1),
        .post(kAXResizedNotification, 2),
        .post(kAXMovedNotification, 2),
        .placed(2, CGRect(x: 100, y: 50, width: 1318, height: 385)),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]))
}
