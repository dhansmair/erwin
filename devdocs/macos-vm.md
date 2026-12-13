# Running erwin in a macOS VM

A VM is a place to run erwind where it can't touch the windows in use, and where switching the
Accessibility grant off can't freeze the machine. Nothing in the repository depends on one yet:
`design.md` (Testing) has the decision to run the end-to-end catalogue in a VM, which isn't built.

The tool is [Tart](https://github.com/openai/tart), on Apple's Virtualization.framework. Its
licence is FSL-1.1-ALv2, which allows anything but a competing commercial product. macOS lets two
macOS VMs run at once on one Mac.

## Setting one up

On the host:

```bash
brew install openai/tools/tart
tart clone ghcr.io/cirruslabs/macos-tahoe-base:latest erwin-base   # about 25 GB
devtools/vm-setup erwin-base
```

The guest logs in by itself as `admin`, password `admin`. The image has Homebrew and a Swift 6
toolchain, but no Xcode. `devtools/vm-setup <vm> [<ref>]` does the rest from the host, through
`tart exec`:

1. With the VM stopped, sets it to 6 CPUs, 12 GB and a 1920x1080 display, and starts it. A VM that
   is already running keeps its size.
2. Installs SwiftLint in `~/.local/bin` with the host's `devtools/install-swiftlint`, the
   version CI pins: Homebrew's needs a full Xcode.
3. Clones erwin into `~/erwin`, on the guest's own disk rather than a shared folder, over https,
   checks out the ref (`main` by default; it must be pushed) and runs `make build`.
4. Links the build as `~/.erwin/current` and puts that on the PATH, as `devtools/erwin-use` does on
   the host, unless the link is already there. A hotkey daemon's config that calls
   `~/.erwin/current/erwin` then works in the guest unchanged.
5. Copies what is personal from `$ERWIN_VM_CONFIG` (by default `~/.config/erwin-vm` on the host),
   which stays out of the repository: `home/` into the guest's home, following symbolic links, so a
   link there to the host's skhdrc copies the file itself; then runs `setup` in the guest, a script
   for a terminal, a shell, a hotkey daemon and the like.

Each step skips what is already there (`home/` is copied again, over the guest's copies), so running it again brings the checkout to another ref in
about two seconds plus the build. Then, once, on the VM's screen (no script can grant these):

1. Give the terminal the Accessibility permission, then reopen it; the same for a hotkey daemon
   (skhd then needs `skhd --restart-service`).
2. Approve the Automation prompts the first AppleScript raises (`live-check` reads windows through
   System Events).
3. Run `erwin start`.

### A VM to clone from

Set up one VM this way, shut it down, and clone the VM to work in from it:
`tart clone erwin-base erwin-dev`. A clone takes a moment and little disk (APFS copies on write),
and the permissions granted in `erwin-base` live on its disk, so a clone should have them too
(not checked yet). A working VM can live long and follow erwin with `devtools/vm-setup erwin-dev
<ref>`. A fresh clone is for when the state it starts in matters: a run of the catalogue, where
what was done between rows changed what later rows found (the 0.4.0 run), or after a crash left
windows parked. Set up `erwin-base` again only when the base image or the setup changes.

## Which way to run it

| | `tart run` | `tart run --vnc`, with Screen Sharing |
|---|---|---|
| Displays | One | Two, side by side |
| Speed | Direct | Clearly slower to use with two displays |
| For | Everyday use | Work on several displays |

## Input from the host

The host's event taps see input aimed at the VM's window, so an erwind and a hotkey daemon on the
host act on it too:

- A hotkey daemon takes the keys before the guest gets them. skhd's `.blacklist` lets them through
  while the VM is in front: list `"tart"` and, with `--vnc`, `"screen sharing"`. Host hotkeys then
  don't work until a host window has the focus.
- A swipe over the VM's window reaches the host's gesture tap with its touches (measured), so a
  host erwind can act on it. Turn the host's swipes off (`gestures.workspaces`, `scroll` and `overview` set to `"off"`) to be sure it doesn't.

## Running commands in the guest

`tart exec erwin-dev <command>` needs no ssh or keys. The command runs as the logged-in user in the
GUI session (`launchctl managername` says `Aqua`). An erwind started this way saw the windows and a
probe opened an event tap; which grant allowed that wasn't found out. So does a bare `erwind`
from a fresh build (no `Erwin.app` beside its `erwin`), started with `erwin start` through `tart
exec`: no grant had to be switched on for it (November 2026). AppleScript through `tart exec` can
drive apps by their menus (System Events), which is how WIN-TABS ran in the guest: a script
there opens its own windows, gives `erwin` commands and prints `erwin window list --json`.

## What was measured

On 2026-10-31, with Tart 2.41.1 on a macOS 26.7 host and a macOS 26 guest.

**A swipe reaches the guest without touches**, so swipes stay a check on real hardware. A
listen-only tap for gesture events read the same three-finger swipes on host and guest at once: 264
of the host's 2,378 events had three touches, and all 12,971 of the guest's had none, from both
`touches(matching:in:)` and `allTouches()`. The guest's events have a few fixed sizes (224 to 404
bytes, the host's reach 1,208), so no field looks like it holds the fingers. Starting the VM with
only the trackpad device (`tart run --suspendable`) gave the same: 0 touches in 296 events.
Two-finger scrolling and pinching work in the guest's apps, so the guest does get gestures, as
finished ones.

**`tart run --vnc` with a Screen Sharing client gives a second display.** The guest reported two
1920x1080 "Screen Sharing Virtual Display"s side by side, where the default view has one. erwind
numbered both, tiled a workspace on the second and switched workspaces there. With the second
display on the right, it parked the first display's windows past its left edge (x = -950) and the
second's past its right edge (x = 3839), the sides that touch no display. `erwin debug windows`
showed no differences. These are the frames erwind reports; they weren't compared on screen. The
displays come from the Screen Sharing session, so nothing yet opens them without a person.

## What a VM can't show

Swipes, plugging a display in, the lid, and anything measured on a virtual display until it is
checked against real hardware. Other arrangements of the two displays weren't tried.
