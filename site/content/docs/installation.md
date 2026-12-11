---
title: Installation
weight: 20
---

# Installation

## Requirements

- macOS 14 or later. Only macOS 26 on an Apple silicon Mac has been tried so far.
- The Xcode Command Line Tools with Swift 6 (`xcode-select --install`)
- Accessibility permission for `Erwin.app`, which is requested on the first start.
- One macOS Space per display. erwin's workspaces replace Spaces: it leaves windows on other Spaces
  alone, and with more than one Space a three-finger swipe can switch the Space too, unless macOS's
  swipe is set to four fingers ([details](troubleshooting.md#a-swipe-also-switches-spaces-goes-back-a-page-or-opens-mission-control)).

## With Homebrew

You can install erwin with [Homebrew](https://brew.sh):

```bash
brew install dhansmair/tap/erwin        # builds the latest release
brew install dhansmair/tap/erwin@0.x.y  # a specific release
brew install --HEAD dhansmair/tap/erwin # builds from main
```

To build erwin yourself, see [From source](#from-source).

Installing adds `Erwin.app`, which runs erwin in the background.

Then see [Getting started](getting-started.md).

### Updating

```bash
brew upgrade erwin
erwin restart         # windows stay where they are
```

The new build needs the permission again: `erwin restart` puts every window back where it was,
resets the old entry in System Settings, and macOS asks; once you turn `Erwin.app` on, the windows
go back to their workspaces.

### Starting at login

There is no login service yet. Run `erwin start` from your terminal after logging in, or let your
shell do it, for example in `~/.zprofile`:

```bash
erwin start >/dev/null 2>&1   # does nothing if erwin already runs
```

### Uninstalling

```bash
erwin stop                                   # puts every window back
tccutil reset Accessibility io.github.dhansmair.erwin   # Erwin.app's permission
brew uninstall erwin
rm -r ~/Applications/Erwin.app
rm -r ~/.erwin ~/.config/erwin               # the socket, log and config
```

Reset the permission before deleting the app: `tccutil` only finds an app that is still there.

## From source

Homebrew also builds erwin from source. Building it yourself is for working on erwin, or for
keeping the Accessibility permission across updates with a signing identity of your own. It needs
the same [requirements](#requirements).

### Installing

```bash
git clone https://github.com/dhansmair/erwin.git
cd erwin
make install          # builds a release and copies erwin, erwind and Erwin.app to ~/.local/bin
```

Add `~/.local/bin` to your `PATH` if it isn't there yet (for zsh, in `~/.zshrc`:
`export PATH="$HOME/.local/bin:$PATH"`). `make install PREFIX=/some/dir` installs elsewhere.

Built without a code-signing identity, `Erwin.app` is signed ad hoc, and macOS treats every update
as a new app: it asks for the permission again after each one. With an identity of your own (a
self-signed one is enough), `make install SIGN_ID=<identity>` keeps the permission across updates;
set `SIGN_ID := <identity>` in a `local.mk` next to the `Makefile` to use it for every build.

Then start it with `erwin start`, as in [Getting started](getting-started.md).

### Updating

```bash
git pull
make install
erwin restart         # windows stay where they are
```

### Development builds

`make build` builds into `.build/debug`. With `SIGN_ID` set it builds `Erwin.app` there too, and
`.build/debug/erwin start` runs it where it is. Without `SIGN_ID` it builds no app, and the bare
`erwind` runs under the permission of the terminal that starts it: start it from a terminal app
that has the Accessibility permission.

A development build runs where it was built. If the `erwind` inside `Erwin.app` is older than the one beside it (after a plain `swift build`), `start` refuses and says how to rebuild it. An app signed ad hoc (built without `SIGN_ID`) is a new app to macOS with every build: its entry in System Settings stays on but no longer works. `erwin restart` onto a new build of it puts every window back where it was, hands the workspaces over, removes the old entry once the old `erwind` has quit, and starts the new one, which asks for the permission; once you turn it on, the windows go back to their workspaces.

### Switching between installs

With several installs (Homebrew, `make install`, a checkout), `devtools/erwin-use` picks one:

```bash
devtools/erwin-use brew      # the Homebrew install
devtools/erwin-use local     # what make install copied to ~/.local/bin
devtools/erwin-use main      # the main checkout's .build/debug, built first
devtools/erwin-use ../other  # another checkout, built first, or a folder holding erwin and erwind
devtools/erwin-use           # which is active, and what runs
```

It links `~/.erwin/current` to that install and restarts erwin from it. Put the link first on
your PATH, at the end of your shell's startup file, so `erwin` is always the chosen install:

```bash
export PATH="$HOME/.erwin/current:$PATH"
```

A hotkey daemon such as skhd has a PATH of its own: use `~/.erwin/current/erwin` in its bindings,
since a release may change the socket protocol. Each install has its own Accessibility permission,
and going to another one puts the windows back until it has that permission, as `erwin restart`
says. An older install can't read the state of a newer one: `erwin stop` first if the windows stay
parked.

### Uninstalling

```bash
erwin stop                                   # puts every window back
tccutil reset Accessibility io.github.dhansmair.erwin   # Erwin.app's permission
rm -r ~/.local/bin/erwin ~/.local/bin/erwind ~/.local/bin/Erwin.app ~/Applications/Erwin.app
rm -r ~/.erwin ~/.config/erwin               # the socket, log and config
```

Reset the permission before deleting the app: `tccutil` only finds an app that is still there.
Without `Erwin.app`, remove your terminal from the Accessibility list instead, if nothing else
needs it.
