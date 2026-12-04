import ApplicationServices
import CoreGraphics

/// Ghostty, Finder, TextEdit and Terminal on macOS 26, transcribed from the measurements in
/// `macos-behaviour.md` (Native tabs) before `ax-events --trace` existed, until recordings in the
/// VM replace them. Window numbers and frames are the trace's own.
extension TabTrace {
  static let transcribedOnMacOS26: [TabTrace] = [
    newTab, newTabFocusFirst, firstTabOpeningTaller, tabSelected, shownTabClosed, shownTabMovedOut,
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
    // erwind tiles the new tab in the group's slot.
    .placed(3, groupFrame),
  ]

  /// Ghostty and TextEdit, macOS 26.7; Terminal's later tabs, macOS 26.
  static let newTab = TabTrace(
    name: "a new tab: main window, then created",
    start: twoWindows,
    bursts: [tabOpening],
    expected: Outcome(shown: [2, 3], replaced: [.init(old: 1, new: 3)]))

  /// Finder, macOS 26.7: the focus comes first.
  static let newTabFocusFirst = TabTrace(
    name: "a new tab: focus, main window, then created (Finder, macOS 26)",
    start: twoWindows,
    bursts: [
      [
        .state(tabOpenedIn1),
        .post(kAXFocusedWindowChangedNotification, 3),
        .post(kAXMainWindowChangedNotification, 3),
        .post(kAXWindowCreatedNotification, 3),
      ]
    ],
    expected: Outcome(shown: [2, 3], replaced: [.init(old: 1, new: 3)], focused: 3))

  /// Terminal, macOS 26 (#146): the first tab opens taller, its top 33 points higher.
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

  /// Ghostty, Finder and TextEdit, macOS 26.7.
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

  /// Finder and TextEdit, macOS 26.7: the group shows its other tab, then the moved tab moves (29
  /// points right of and below the group), is focused and is main. The group keeps its slot and
  /// the moved tab is new, as the manual says (#151).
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
      focused: 3))

}
