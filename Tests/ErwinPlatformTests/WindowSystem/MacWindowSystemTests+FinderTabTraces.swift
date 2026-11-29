import ApplicationServices
import CoreGraphics

/// Finder on macOS 27.2, November 2026, recorded with `live-check ax-events --trace` on tiled
/// windows, driven from its menus. Window numbers and frames are the trace's own.
extension TabTrace {
  static let finderOnMacOS27: [TabTrace] = [
    finderNewTabThenClosed, finderTabSelected, finderTabMovedOutThenMerged,
  ]

  /// Finder: a new tab in a group of two, then closed. Its three notifications come a millisecond
  /// apart.
  static let finderNewTabThenClosed = TabTrace(
    name: "Finder: a new tab, then closed (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 288)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 288)],
            focused: 1)),
        .activate,
      ],
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 3],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1317, height: 288),
              2: CGRect(x: 100, y: 50, width: 1317, height: 320),
            ], focused: 2)),
        .post(kAXFocusedWindowChangedNotification, 2),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXWindowCreatedNotification, 2),
        .post(kAXMovedNotification, 1),
        .post(kAXMovedNotification, 2),
        .post(kAXResizedNotification, 2),
        .placed(1, CGRect(x: 100, y: -116, width: 1317, height: 288)),
        .placed(2, CGRect(x: 100, y: -42, width: 1317, height: 288)),
      ],
      [
        .state(
          AppState(
            listed: [1], tabs: [1: 2],
            frames: [1: CGRect(x: 100, y: -42, width: 1317, height: 288)], focused: 1)),
        .post(kAXMovedNotification, 1),
        .post(kAXMainWindowChangedNotification, 1),
        .post(kAXUIElementDestroyedNotification, 2),
        .placed(1, CGRect(x: 100, y: 50, width: 1317, height: 288)),
      ],
    ],
    expected: Outcome(shown: [1], replaced: [.init(old: 1, new: 2), .init(old: 2, new: 1)]),
    knownIssue: 153)

  /// Finder: the other tab of a group open before start selected.
  static let finderTabSelected = TabTrace(
    name: "Finder: a tab selected (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 288)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 2],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1317, height: 288),
              2: CGRect(x: 100, y: 50, width: 1317, height: 288),
            ], focused: 2)),
        .post(kAXMainWindowChangedNotification, 2),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]))

  /// Finder: the shown tab moved to a new window (to the display's top left), then Merge All
  /// Windows (no notification), then another app in front and Finder again: the merge is seen as
  /// Finder comes back. The group keeps its slot (#151).
  static let finderTabMovedOutThenMerged = TabTrace(
    name: "Finder: a tab moved out, then merged back (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 288)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [1, 2],
            frames: [
              1: CGRect(x: -1050, y: -1013, width: 1317, height: 288),
              2: CGRect(x: 100, y: 50, width: 1317, height: 288),
            ], focused: 1)),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXMovedNotification, 1),
        .post(kAXFocusedWindowChangedNotification, 1),
        .post(kAXMainWindowChangedNotification, 1),
      ],
      [
        .state(
          AppState(
            listed: [1], hidden: [2], tabs: [1: 2],
            frames: [
              1: CGRect(x: -1050, y: -1013, width: 1317, height: 288),
              2: CGRect(x: 100, y: 50, width: 1317, height: 288),
            ], focused: 1))
        // AXApplicationDeactivated, of no window
      ],
      [
        .state(
          AppState(
            listed: [1], hidden: [2], tabs: [1: 2],
            frames: [
              1: CGRect(x: -1050, y: -1013, width: 1317, height: 288),
              2: CGRect(x: 100, y: 50, width: 1317, height: 288),
            ], focused: 1)),
        .activate,
        .post(kAXMovedNotification, 1),
        .placed(1, CGRect(x: 100, y: 3, width: 1317, height: 288)),
      ],
    ],
    expected: Outcome(
      shown: [1], replaced: [.init(old: 1, new: 2)], created: [1], tabbed: [2], focused: 1),
    knownIssue: 151)
}
