import ApplicationServices
import CoreGraphics

/// TextEdit on macOS 27.2, November 2026, recorded with `live-check ax-events --trace` on tiled
/// windows, driven from its menus. Window numbers and frames are the trace's own.
extension TabTrace {
  static let textEditOnMacOS27: [TabTrace] = [
    textEditDocumentMerged, textEditTabSelected, textEditTabMovedOut, textEditShownTabClosed,
    textEditUnseenTabClosed, textEditSeenTabClosed, textEditFullScreenOnAnotherSpace,
  ]

  /// TextEdit: a second document, then Merge All Windows, seen as TextEdit comes back to the front.
  static let textEditDocumentMerged = TabTrace(
    name: "TextEdit: a second document merged in (macOS 27)",
    start: AppState(
      listed: [1], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 206)], focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2, 1],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1317, height: 206),
              2: CGRect(x: -712, y: -257, width: 603, height: 505),
            ], focused: 2)),
        .post(kAXFocusedWindowChangedNotification, 2),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXWindowCreatedNotification, 2),
        .post(kAXMovedNotification, 1),
        .post(kAXResizedNotification, 1),
        .post(kAXResizedNotification, 2),
        .post(kAXMovedNotification, 2),
        .placed(1, CGRect(x: 100, y: -49, width: 1317, height: 164)),
        .placed(2, CGRect(x: 100, y: 121, width: 1317, height: 275)),
      ],
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 2],
            frames: [
              1: CGRect(x: 100, y: -49, width: 1317, height: 164),
              2: CGRect(x: 100, y: 121, width: 1317, height: 275),
            ], focused: 2))
        // AXApplicationDeactivated, of no window
      ],
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 2],
            frames: [
              1: CGRect(x: 100, y: -49, width: 1317, height: 164),
              2: CGRect(x: 100, y: 121, width: 1317, height: 275),
            ], focused: 2)),
        .activate,
        .post(kAXResizedNotification, 2),
        .post(kAXMovedNotification, 2),
        .placed(2, CGRect(x: 100, y: 50, width: 1317, height: 206)),
      ],
    ],
    expected: Outcome(shown: [2], created: [2], tabbed: [1]))

  /// TextEdit: Show Next Tab in a group of two.
  static let textEditTabSelected = TabTrace(
    name: "TextEdit: a tab selected (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 206)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], hidden: [1], tabs: [2: 2],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1317, height: 206),
              2: CGRect(x: 100, y: 50, width: 1317, height: 206),
            ], focused: 2)),
        .post(kAXMainWindowChangedNotification, 2),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]))

  /// TextEdit: Move Tab to New Window, the moved tab 29 points below the group. The group keeps its
  /// slot (#151).
  static let textEditTabMovedOut = TabTrace(
    name: "TextEdit: a tab moved out (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 206)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [1, 2],
            frames: [
              1: CGRect(x: -1050, y: 79, width: 1317, height: 206),
              2: CGRect(x: 100, y: 50, width: 1317, height: 206),
            ], focused: 1)),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXMovedNotification, 1),
        .post(kAXFocusedWindowChangedNotification, 1),
        .post(kAXMainWindowChangedNotification, 1),
        .post(kAXResizedNotification, 1),
        .post(kAXResizedNotification, 2),
        .post(kAXMovedNotification, 2),
        .placed(1, CGRect(x: 100, y: -49, width: 1317, height: 164)),
        .placed(2, CGRect(x: 100, y: 121, width: 1317, height: 275)),
      ]
    ],
    expected: Outcome(shown: [1, 2], replaced: [.init(old: 1, new: 2)], created: [1], focused: 1),
    knownIssue: 151)

  /// TextEdit: Close Tab on the shown tab of two: the last tab left shows no tab bar.
  static let textEditShownTabClosed = TabTrace(
    name: "TextEdit: the shown tab closed (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 164)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [2], frames: [2: CGRect(x: 100, y: 50, width: 1317, height: 164)], focused: 2)),
        .post(kAXMainWindowChangedNotification, 2),
        .post(kAXUIElementDestroyedNotification, 1),
        .post(kAXMovedNotification, 2),
        .post(kAXResizedNotification, 2),
        .placed(2, CGRect(x: 100, y: 149, width: 1317, height: 206)),
      ]
    ],
    expected: Outcome(shown: [2], replaced: [.init(old: 1, new: 2)]),
    knownIssue: 157)

  /// TextEdit: a hidden tab erwind never saw closed (AppleScript): only the shown tab's resize, as
  /// its tab bar goes.
  static let textEditUnseenTabClosed = TabTrace(
    name: "TextEdit: a hidden tab never shown closed (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 275)],
      focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [1], frames: [1: CGRect(x: 100, y: 46, width: 1317, height: 269)], focused: 1)),
        .post(kAXResizedNotification, 1),
        .post(kAXMovedNotification, 1),
        .placed(1, CGRect(x: 100, y: -21, width: 1317, height: 206)),
      ]
    ],
    expected: Outcome(shown: [1]))

  /// TextEdit: both tabs shown in turn, then the hidden one closed (AppleScript).
  static let textEditSeenTabClosed = TabTrace(
    name: "TextEdit: a hidden tab closed (macOS 27)",
    start: AppState(
      listed: [1], tabs: [1: 2], frames: [1: CGRect(x: 100, y: 50, width: 1317, height: 275)],
      focused: 1),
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
        .post(kAXResizedNotification, 2),
        .post(kAXMovedNotification, 2),
        .placed(2, CGRect(x: 100, y: -21, width: 1317, height: 206)),
      ],
      [
        .state(
          AppState(
            listed: [1], hidden: [2], tabs: [1: 2],
            frames: [
              1: CGRect(x: 100, y: -21, width: 1317, height: 206),
              2: CGRect(x: 100, y: -21, width: 1317, height: 206),
            ], focused: 1)),
        .post(kAXResizedNotification, 1),
        .post(kAXMainWindowChangedNotification, 1),
      ],
      [
        .state(
          AppState(
            listed: [1], frames: [1: CGRect(x: 100, y: -21, width: 1317, height: 206)], focused: 1)),
        .post(kAXUIElementDestroyedNotification, 2),
      ],
    ],
    expected: Outcome(shown: [1], replaced: [.init(old: 1, new: 2), .init(old: 2, new: 1)]))

  /// TextEdit: one of two windows into native full screen and out again. The other is on another
  /// Space meanwhile and unlisted; both stay, nothing is a tab. 3 and 4 are the transient windows
  /// of the transitions.
  static let textEditFullScreenOnAnotherSpace = TabTrace(
    name: "TextEdit: a window full screen beside another (macOS 27)",
    start: AppState(
      listed: [1, 2],
      frames: [
        1: CGRect(x: 100, y: 50, width: 1317, height: 275),
        2: CGRect(x: 100, y: -120, width: 1317, height: 164),
      ], focused: 1),
    bursts: [
      [
        .state(
          AppState(
            listed: [3], hidden: [1, 2],
            frames: [
              1: CGRect(x: -1137, y: -547, width: 2560, height: 1440),
              2: CGRect(x: 100, y: -120, width: 1317, height: 164),
              3: CGRect(x: -1137, y: -547, width: 2560, height: 1440),
            ], focused: 1)),
        .post(kAXWindowCreatedNotification, 3),
        .post(kAXResizedNotification, 1),
        .post(kAXMovedNotification, 2),
        .post(kAXResizedNotification, 2),
        .placed(2, CGRect(x: 100, y: -21, width: 1317, height: 206)),
      ],
      [
        .state(
          AppState(
            listed: [1], hidden: [2],
            frames: [
              1: CGRect(x: -1137, y: -547, width: 2560, height: 1440),
              2: CGRect(x: 100, y: -21, width: 1317, height: 206),
            ], focused: 1)),
        .post(kAXUIElementDestroyedNotification, 3),
      ],
      [
        .state(
          AppState(
            listed: [4], hidden: [1, 2],
            frames: [
              1: CGRect(x: 100, y: 50, width: 1317, height: 275),
              2: CGRect(x: -1205, y: -21, width: 1317, height: 206),
              4: CGRect(x: -1137, y: -547, width: 2560, height: 1440),
            ], focused: 1)),
        .post(kAXWindowCreatedNotification, 4),
        .post(kAXResizedNotification, 1),
        .post(kAXMovedNotification, 2),
        .post(kAXResizedNotification, 2),
        .post(kAXMovedNotification, 1),
        .placed(1, CGRect(x: 100, y: 331, width: 1317, height: 275)),
        .placed(2, CGRect(x: -267, y: -120, width: 1317, height: 164)),
      ],
      [
        .state(
          AppState(
            listed: [1, 2],
            frames: [
              1: CGRect(x: 100, y: 331, width: 1317, height: 275),
              2: CGRect(x: 100, y: -120, width: 1317, height: 164),
            ], focused: 1)),
        .post(kAXUIElementDestroyedNotification, 4),
      ],
    ],
    expected: Outcome(shown: [1, 2], created: [3, 4], destroyed: [3, 4]))
}
