import ApplicationServices
import CoreGraphics

/// The recordings (`macos-behaviour.md`, Native tabs). Window numbers and frames are the trace's
/// own; which frames are equal is as recorded. Those marked as transcribed were written from the
/// measurements before `ax-events --trace` existed.
extension TabTrace {
  static let recorded: [TabTrace] = [
    newTab, newTabFocusFirst, firstTabOpeningTaller, tabSelected, shownTabClosed,
    shownTabClosedAfterItsNeighbourMoved, shownTabMovedOut, finderNewTabThenClosed,
    finderTabSelected, finderTabMovedOutThenMerged,
  ]

  private static let groupFrame = WindowSystemHarness.frame(of: 1)
  private static let twoWindows = AppState(listed: [1, 2], focused: 1)

  /// Window 1 gets a new tab, 3, shown in its frame.
  private static let tabOpenedIn1 = AppState(
    listed: [3, 2], hidden: [1], tabs: [3: 2], frames: [3: groupFrame], focused: 3)

  private static let tabOpening: [Step] = [
    .state(tabOpenedIn1),
    .post(kAXMainWindowChangedNotification, 3),
    .post(kAXWindowCreatedNotification, 3),
  ]

  /// Ghostty and TextEdit, macOS 26.7; Terminal's later tabs, macOS 26. Transcribed.
  static let newTab = TabTrace(
    name: "a new tab: main window, then created",
    start: twoWindows,
    bursts: [tabOpening],
    expected: Outcome(shown: [2, 3], replaced: [.init(old: 1, new: 3)]))

  /// Finder, macOS 26.7 and 27.2: the focus comes first, and on macOS 27 the three arrive a
  /// millisecond apart. Transcribed.
  static let newTabFocusFirst = TabTrace(
    name: "a new tab: focus, main window, then created (Finder)",
    start: twoWindows,
    bursts: [
      [
        .state(tabOpenedIn1),
        .post(kAXFocusedWindowChangedNotification, 3),
        .post(kAXMainWindowChangedNotification, 3),
        .post(kAXWindowCreatedNotification, 3),
      ]
    ],
    expected: Outcome(shown: [2, 3], replaced: [.init(old: 1, new: 3)], focused: 3),
    knownIssue: 153)

  /// Terminal, macOS 26 (#146): the first tab opens taller, its top 33 points higher. Transcribed.
  static let firstTabOpeningTaller = TabTrace(
    name: "a window's first tab, opening taller (Terminal)",
    start: twoWindows,
    bursts: [
      [
        .state(
          AppState(
            listed: [3, 2], hidden: [1], tabs: [3: 2],
            frames: [
              3: CGRect(
                x: groupFrame.minX, y: groupFrame.minY - 33, width: groupFrame.width,
                height: groupFrame.height + 33)
            ],
            focused: 3)),
        .post(kAXMainWindowChangedNotification, 3),
        .post(kAXWindowCreatedNotification, 3),
      ]
    ],
    expected: Outcome(shown: [2, 3], replaced: [.init(old: 1, new: 3)]))

  /// Ghostty, Finder and TextEdit, macOS 26.7; Finder, macOS 27.2. Transcribed.
  static let tabSelected = TabTrace(
    name: "a hidden tab selected",
    start: twoWindows,
    bursts: [
      tabOpening,
      [
        .state(
          AppState(
            listed: [1, 2], hidden: [3], tabs: [1: 2], frames: [1: groupFrame, 3: groupFrame],
            focused: 1)),
        .post(kAXMainWindowChangedNotification, 1),
      ],
    ],
    expected: Outcome(shown: [1, 2], replaced: [.init(old: 1, new: 3), .init(old: 3, new: 1)]))

  /// Ghostty, Finder and TextEdit, macOS 26.7: the next tab's main window change, then the close.
  /// Transcribed.
  static let shownTabClosed = TabTrace(
    name: "the shown tab closed",
    start: twoWindows,
    bursts: [
      tabOpening,
      [
        .state(AppState(listed: [1, 2], frames: [1: groupFrame], focused: 1)),
        .post(kAXMainWindowChangedNotification, 1),
        .post(kAXUIElementDestroyedNotification, 3),
      ],
    ],
    expected: Outcome(shown: [1, 2], replaced: [.init(old: 1, new: 3), .init(old: 3, new: 1)]))

  /// Finder, macOS 27.2: the next tab, whose frame erwind had written while it was hidden, moves
  /// to the group's frame first. Transcribed.
  static let shownTabClosedAfterItsNeighbourMoved = TabTrace(
    name: "the shown tab closed, the next moving first (Finder)",
    start: twoWindows,
    bursts: [
      tabOpening,
      [.state(AppState(listed: [3, 2], hidden: [1], tabs: [3: 2], frames: [3: groupFrame]))],
      [
        .state(AppState(listed: [1, 2], frames: [1: groupFrame], focused: 1)),
        .post(kAXMovedNotification, 1),
        .post(kAXMainWindowChangedNotification, 1),
        .post(kAXUIElementDestroyedNotification, 3),
      ],
    ],
    expected: Outcome(shown: [1, 2], replaced: [.init(old: 1, new: 3), .init(old: 3, new: 1)]))

  /// Finder, macOS 27.2 (macOS 26.7 the same, the moved tab 29 points right of and below the
  /// group): the group shows its other tab, then the moved tab moves, is focused and is main. The
  /// group keeps its slot and the moved tab is new, as the manual says (#151). Transcribed.
  static let shownTabMovedOut = TabTrace(
    name: "the shown tab moved to a new window",
    start: twoWindows,
    bursts: [
      tabOpening,
      [
        .state(
          AppState(
            listed: [3, 1, 2], frames: [1: groupFrame, 3: WindowSystemHarness.frame(of: 7)],
            focused: 3)),
        .post(kAXMainWindowChangedNotification, 1),
        .post(kAXMovedNotification, 3),
        .post(kAXFocusedWindowChangedNotification, 3),
        .post(kAXMainWindowChangedNotification, 3),
      ],
    ],
    expected: Outcome(
      shown: [1, 2, 3], replaced: [.init(old: 1, new: 3), .init(old: 3, new: 1)], created: [3],
      focused: 3),
    knownIssue: 151)

  /// Finder, macOS 27.2, recorded: a group of two open before erwind started, a new tab, then
  /// closed again. erwind's moves of a hidden tab it took for a window are in the first burst.
  static let finderNewTabThenClosed = TabTrace(
    name: "Finder: a new tab in a group, then closed (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 416)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 3],
            frames: [
              1: CGRect(x: 100, y: -278, width: 1317, height: 288),
              2: CGRect(x: 100, y: 4, width: 1317, height: 462),
            ], focused: 2)),
        .post(kAXFocusedWindowChangedNotification, 2),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXWindowCreatedNotification, 2),
        .post(kAXMovedNotification, 1),
        .post(kAXResizedNotification, 1),
        .post(kAXResizedNotification, 2),
        .post(kAXMovedNotification, 2),
      ],
      [
        .state(
          AppState(
            listed: [3], hidden: [1], tabs: [3: 2],
            frames: [
              1: CGRect(x: 100, y: -278, width: 1317, height: 288),
              3: CGRect(x: 100, y: 4, width: 1317, height: 462),
            ], focused: 3)),
        .post(kAXMainWindowChangedNotification, 3),
        .post(kAXUIElementDestroyedNotification, 2),
      ],
    ],
    expected: Outcome(shown: [3], replaced: [.init(old: 1, new: 2), .init(old: 2, new: 3)]),
    knownIssue: 153)

  /// Finder, macOS 27.2, recorded: the other tab of a group open before erwind started selected.
  static let finderTabSelected = TabTrace(
    name: "Finder: a tab of a group open before start selected (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 462)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 2],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1317, height: 462),
              2: CGRect(x: 100, y: 50, width: 1317, height: 462),
            ], focused: 2)),
        .post(kAXMainWindowChangedNotification, 2),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]))

  /// Finder, macOS 27.2, recorded: the shown tab of a group of two moved to a new window (near the
  /// display's top left), then Merge All Windows (no notification), then another app in front and
  /// Finder again. The group keeps its slot (#151); the merge is seen once Finder is in front.
  static let finderTabMovedOutThenMerged = TabTrace(
    name: "Finder: the shown tab moved to a new window, then merged back (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 462)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [1, 2],
            frames: [
              1: CGRect(x: -1065, y: -822, width: 1317, height: 462),
              2: CGRect(x: 100, y: 50, width: 1317, height: 462),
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
              1: CGRect(x: -1065, y: -822, width: 1317, height: 462),
              2: CGRect(x: 100, y: 50, width: 1317, height: 462),
            ], focused: 1))
        // AXApplicationDeactivated, of no window
      ],
      [
        .state(
          AppState(
            listed: [1], hidden: [2], tabs: [1: 2],
            frames: [
              1: CGRect(x: 100, y: 96, width: 1317, height: 416),
              2: CGRect(x: 100, y: 50, width: 1317, height: 462),
            ], focused: 1)),
        .activate,
        .post(kAXResizedNotification, 1),
        .post(kAXMovedNotification, 1),
      ],
    ],
    expected: Outcome(
      shown: [1], replaced: [.init(old: 1, new: 2)], created: [1], tabbed: [2], focused: 1),
    knownIssue: 151)
}
