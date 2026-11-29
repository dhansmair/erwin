import ApplicationServices
import CoreGraphics

/// Ghostty on macOS 27.2, November 2026, recorded with `live-check ax-events --trace` on tiled
/// windows, driven from its menus. Window numbers and frames are the trace's own.
extension TabTrace {
  static let ghosttyOnMacOS27: [TabTrace] = [
    ghosttyNewTab, ghosttySecondTab, ghosttyTabSelected, ghosttyTabMovedOut, ghosttyShownTabClosed,
  ]

  /// Ghostty: a window's first tab: main window, then created, no focus change.
  static let ghosttyNewTab = TabTrace(
    name: "Ghostty: the first tab (macOS 27)",
    start: AppState(
      listed: [1], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 275)], focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 2],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1317, height: 275),
              2: CGRect(x: 100, y: 50, width: 1317, height: 275),
            ], focused: 2)),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXWindowCreatedNotification, 2),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]))

  /// Ghostty: a second new tab.
  static let ghosttySecondTab = TabTrace(
    name: "Ghostty: a later tab (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 275)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 3],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1317, height: 275),
              2: CGRect(x: 100, y: 50, width: 1317, height: 275),
            ], focused: 2)),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXWindowCreatedNotification, 2),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]))

  /// Ghostty: Show Next Tab in a group of three.
  static let ghosttyTabSelected = TabTrace(
    name: "Ghostty: a tab selected (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 3], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 275)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 3],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1317, height: 275),
              2: CGRect(x: 100, y: 50, width: 1317, height: 275),
            ], focused: 2)),
        .post(kAXMainWindowChangedNotification, 2),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]))

  /// Ghostty: Move Tab to New Window from a group of three. The group keeps its slot (#151).
  static let ghosttyTabMovedOut = TabTrace(
    name: "Ghostty: a tab moved out (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 3], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 275)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [1, 2], tabs: [2: 2],
            frames: [
              1: CGRect(x: -1108, y: 79, width: 1317, height: 275),
              2: CGRect(x: 100, y: 50, width: 1317, height: 275),
            ], focused: 1)),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXMovedNotification, 1),
        .post(kAXFocusedWindowChangedNotification, 1),
        .post(kAXMainWindowChangedNotification, 1),
        .post(kAXResizedNotification, 1),
        .post(kAXResizedNotification, 2),
        .post(kAXMovedNotification, 2),
        .placed(1, CGRect(x: 100, y: -43, width: 1317, height: 228)),
        .placed(2, CGRect(x: 100, y: 191, width: 1317, height: 228)),
      ]
    ],
    expected: Outcome(shown: [1, 2], replaced: [.init(old: 1, new: 2)], created: [1], focused: 1),
    knownIssue: 151)

  /// Ghostty: Close Tab on the shown tab of three.
  static let ghosttyShownTabClosed = TabTrace(
    name: "Ghostty: the shown tab closed (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 3], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 228)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], tabs: [2: 2], frames: [2: CGRect(x: 100, y: 50, width: 1317, height: 228)],
            focused: 2)),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXUIElementDestroyedNotification, 1),
        .post(kAXMovedNotification, 2),
        .post(kAXResizedNotification, 2),
        .placed(2, CGRect(x: 100, y: 143, width: 1317, height: 275)),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]))
}
