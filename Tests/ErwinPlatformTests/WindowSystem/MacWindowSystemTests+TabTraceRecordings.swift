import ApplicationServices
import CoreGraphics

/// The recordings, with `live-check ax-events` in tiled windows (`macos-behaviour.md`, Native
/// tabs). Window numbers and frames are the trace's own; what they share or not is as recorded.
extension TabTrace {
  static let recorded: [TabTrace] = [
    newTab, newTabFocusFirst, firstTabOpeningTaller, tabSelected, shownTabClosed,
    shownTabClosedAfterItsNeighbourMoved, shownTabMovedOut,
  ]

  /// Window 1's frame, which a new tab shows in.
  private static let groupFrame = WindowSystemHarness.frame(of: 1)

  /// A new tab, 3, in window 1, as in `newTab`: the setup of the traces that change a group.
  private static let tabOpened: [Step] = [
    .showTab(3, inPlaceOf: 1, tabs: 2),
    .post(kAXMainWindowChangedNotification, 3),
    .post(kAXWindowCreatedNotification, 3),
  ]

  /// Ghostty and TextEdit, macOS 26.7; Terminal's later tabs, macOS 26.
  static let newTab = TabTrace(
    name: "a new tab: main window, then created",
    burst: tabOpened,
    expected: Outcome(shown: [2, 3], replaced: [.init(old: 1, new: 3)]))

  /// Finder, macOS 26.7 and 27.2: the focus comes first. On macOS 27 the three arrive a
  /// millisecond apart.
  static let newTabFocusFirst = TabTrace(
    name: "a new tab: focus, main window, then created (Finder)",
    burst: [
      .showTab(3, inPlaceOf: 1, tabs: 2),
      .post(kAXFocusedWindowChangedNotification, 3),
      .post(kAXMainWindowChangedNotification, 3),
      .post(kAXWindowCreatedNotification, 3),
    ],
    expected: Outcome(shown: [2, 3], replaced: [.init(old: 1, new: 3)], focused: 3),
    knownIssue: 153)

  /// Terminal, macOS 26 (#146): the first tab opens taller, its top 33 points higher.
  static let firstTabOpeningTaller = TabTrace(
    name: "a window's first tab, opening taller (Terminal)",
    burst: [
      .showTab(3, inPlaceOf: 1, tabs: 2),
      .move(
        3,
        frame: CGRect(
          x: groupFrame.minX, y: groupFrame.minY - 33, width: groupFrame.width,
          height: groupFrame.height + 33)),
      .post(kAXMainWindowChangedNotification, 3),
      .post(kAXWindowCreatedNotification, 3),
    ],
    expected: Outcome(shown: [2, 3], replaced: [.init(old: 1, new: 3)]))

  /// Ghostty, Finder and TextEdit, macOS 26.7; Finder, macOS 27.2.
  static let tabSelected = TabTrace(
    name: "a hidden tab selected",
    setup: tabOpened,
    burst: [
      .showTab(1, inPlaceOf: 3, tabs: 2),
      .post(kAXMainWindowChangedNotification, 1),
    ],
    expected: Outcome(shown: [1, 2], replaced: [.init(old: 3, new: 1)]))

  /// Ghostty, Finder and TextEdit, macOS 26.7: the next tab's main window change, then the close.
  static let shownTabClosed = TabTrace(
    name: "the shown tab closed",
    setup: tabOpened,
    burst: [
      .showTab(1, inPlaceOf: 3, tabs: 1),
      .close(3),
      .post(kAXMainWindowChangedNotification, 1),
      .post(kAXUIElementDestroyedNotification, 3),
    ],
    expected: Outcome(shown: [1, 2], replaced: [.init(old: 3, new: 1)]))

  /// Finder, macOS 27.2: the next tab, whose frame erwind had written while it was hidden, moves
  /// to the group's frame first.
  static let shownTabClosedAfterItsNeighbourMoved = TabTrace(
    name: "the shown tab closed, the next moving first (Finder)",
    setup: tabOpened + [.move(1, frame: WindowSystemHarness.frame(of: 4))],
    burst: [
      .showTab(1, inPlaceOf: 3, tabs: 1),
      .close(3),
      .post(kAXMovedNotification, 1),
      .post(kAXMainWindowChangedNotification, 1),
      .post(kAXUIElementDestroyedNotification, 3),
    ],
    expected: Outcome(shown: [1, 2], replaced: [.init(old: 3, new: 1)]))

  /// Finder, macOS 27.2 (on macOS 26.7 the same, the moved tab 29 points right of and below the
  /// group): the group shows its other tab, then the moved tab moves, is focused and is main.
  /// The group keeps its slot and the moved tab is new, as the manual says (#151).
  static let shownTabMovedOut = TabTrace(
    name: "the shown tab moved to a new window",
    setup: tabOpened,
    burst: [
      .showTab(1, inPlaceOf: 3, tabs: 1),
      .list(3),
      .move(3, frame: WindowSystemHarness.frame(of: 7)),
      .focus(3),
      .post(kAXMainWindowChangedNotification, 1),
      .post(kAXMovedNotification, 3),
      .post(kAXFocusedWindowChangedNotification, 3),
      .post(kAXMainWindowChangedNotification, 3),
    ],
    expected: Outcome(
      shown: [1, 2, 3], replaced: [.init(old: 3, new: 1)], created: [3], focused: 3),
    knownIssue: 151)
}
