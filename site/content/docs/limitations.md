---
title: Limitations
weight: 100
---

# Limitations

These come from how erwin works and from what macOS allows, and are not expected to change. Bugs, and what isn't built yet, are the [open issues](https://github.com/dhansmair/erwin/issues).

- **Parked windows show as a thin column at the edge of the display**, as macOS keeps every window at least one point on screen. With the Dock on the left, windows parked at the left edge show a 56-point strip beside the Dock.
- **On a display with another display beside it, switching workspaces is instant** rather than a slide, so no window passes over the other display, unless [`slides.mode = "pictures"`](features.md#slides-as-pictures) slides pictures there. The middle display of three has no free edge, and its parked windows lie on a neighbour.
- **In the strip, a column scrolling toward a display beside it disappears once a quarter of it is past the edge**, rather than sliding all the way out, and one coming in from there appears a quarter past. macOS pulls a window further past back, or moves it onto the other display and cuts it to that display's height.
- **A slide with pictures shows a still of each window** for its quarter of a second: a video or a terminal stands still, windows lose their shadows, a translucent window comes out opaque, and another app's menu or popup open at that moment is hidden until the slide ends. A window erwin doesn't track is drawn behind the sliding windows, even if it was in front of them. Pictures need the Screen Recording permission, and a grant takes effect at the next `erwin restart`.
- **Displays are numbered by position**, so a different display in the same place gets the same workspaces.
- **A crash or `kill -9` leaves windows parked** until the next `erwin start`, which puts them back on their workspaces; what changed in the last two seconds before the crash is lost, or since a drag began or the overview opened, if one was under way.
- **After the Mac restarts, only an app with one window comes back to its workspace**: macOS numbers the windows anew, so erwin finds a window by its app, and only when the app had one window before and has one now. An app with one window before that opens it later, within 3 minutes of the start, still gets it back on its workspace. The windows of an app with several, and any window that wasn't open before, are tiled as new windows. Each workspace keeps its layout, but not the layout's sizes (such as the main column's width). Windows still waiting when erwin restarts or stops are forgotten.
- **Native fullscreen windows, windows on other macOS Spaces and menu bar apps** are left alone.
- **erwin notices a window leaving or rejoining its app's list only when it reads that app's windows**: after a tab change, the app's focus changing while it has two windows or more, and, in an app with tab groups, a window opening or closing. While one of an app's windows is away, any focus change or window opening in that app reads them. A window that goes to another Space without any of these keeps its slot until then.
- **A window merged into a tab group gives up its slot only when its app next changes focus** (a click, a tab selected, the app coming to the front), as macOS reports nothing for Merge All Windows. erwin can't ask macOS which Space a window is on, so a window with tabs that comes into view from another Space at the top left corner and width of its app's window before would be taken for a tab of it.
- **`window focus next-tab` and `prev-tab` don't see the tabs of a window in native fullscreen**, which has no tab bar to read: there they act as `next` and `prev`. Ghostty with `macos-titlebar-style = hidden` has no tab groups either; its tabs are windows, tiled as such.
- **An app that doesn't answer slows erwin down** for a second, the first time erwin moves one of its windows. Its windows then stay where they are, and aren't focused, for 5 seconds (a command says so); the first switch or command after that tries again.
- **Option-drag in apps** (Finder's copy, block selection in terminals) is erwin's while `mouse.modifier` is Option.
- **Terminals and windows with a minimum size** don't fill their slot exactly, except in the strip, whose columns take a window's own width (a terminal's few points of rounding aside).
- **Switching off or removing the Accessibility permission while erwin runs can freeze input** until a forced restart, a macOS bug that hits any app that takes over mouse presses. Run `erwin stop` first ([Troubleshooting](troubleshooting.md#nothing-is-tiled-or-commands-say-there-is-no-permission)).
- **Tried on macOS 26 on Apple silicon, with one and two displays.** Older macOS versions, Intel Macs, three displays and long sleeps where an external display drops off haven't been tried.
