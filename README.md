# erwin

<img width="30%" align="right" src="https://github.com/user-attachments/assets/00535a9a-426a-4074-b075-0e31888675b7" />

erwin is a dynamic tiling window manager for macOS.  

It arranges your windows using preset layouts,
and you can rearrange them with the keyboard or the mouse. It also supports animations and
trackpad gestures.

Homepage: <https://dhansmair.github.io/erwin/>

Why dynamic tiling? Because the mental model is extremely simple: each workspace is a single list of
windows, and you move windows up and down that list. I always found tree-based tilers too
complicated, since I rarely want more than two or three windows on a workspace.

> [!WARNING]
> **erwin is alpha software.**
> Expect bugs, and expect commands and settings to change before 1.0.
>
> It is largely written by Claude Code,
> with a human deciding what to build, trying it on real windows and reviewing the result.
> [`CLAUDE.md`](CLAUDE.md) and [`devdocs/`](devdocs) show how it is built.

### Demo

https://github.com/user-attachments/assets/ee6f163b-b495-4a65-b34a-2030451f2b55

## Features

- Tiling: Provides basic layouts out of the box: `tall`, `grid`, `full`, `hstack`, `vstack`, `float`.
  See [Layouts](docs/layouts.md).
- Animations: window swapping, resizing, closing or moving between workspaces can be animated.
- Several displays: each display has its own workspaces.
- Mouse Support: resize tiled windows or drag a window onto another to swap them.
- Swipe Gestures: swipe with three fingers to switch between workspaces.
- Menu bar indicators: shows the workspaces as numbers or as a small map of every workspace and its
  windows.
- No SIP changes. erwin moves windows through the public Accessibility API, with no scripting
  additions, so System Integrity Protection stays on. It uses private calls in two
  places: to read a window's ID and for the resize cursor over a gap.

See [Features](docs/features.md) for the details.

## Requirements

- macOS 14 or later. Only macOS 26 on an Apple silicon Mac has been tried so far.
- The Xcode Command Line Tools with Swift 6 (`xcode-select --install`)
- Accessibility permission for `Erwin.app`, which is requested on the first start.
- One macOS Space per display. erwin's workspaces replace Spaces: it leaves windows on other Spaces
  alone, and with more than one Space a three-finger swipe can switch the Space too, unless macOS's
  swipe is set to four fingers ([details](docs/troubleshooting.md#a-swipe-also-switches-spaces-or-goes-back-a-page)).

## Installation

You can install erwin with [Homebrew](https://brew.sh):

```bash
brew install dhansmair/tap/erwin        # builds the latest release
brew install dhansmair/tap/erwin@0.x.y  # a specific release
brew install --HEAD dhansmair/tap/erwin # builds from main
```

To build erwin yourself, see [Installing from source](docs/install-from-source.md).

Installing adds `Erwin.app`, which runs `erwind` in the background (see [Running erwind](https://dhansmair.github.io/erwin/docs/running-erwind/)).

Then start it:

```bash
erwin start
```

> [!IMPORTANT]
> The daemon `erwind` now runs in the background and keeps running when you close
> the terminal. It will prompt for Accessibility permission: System Settings > Privacy &
> Security > Accessibility lists `Erwin.app`; turn it on.
> erwin tiles your windows once it notices (if it doesn't within a few seconds, run `erwin restart`).

Check the status:
```bash
erwin status
```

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
erwin start >/dev/null 2>&1   # does nothing if erwind already runs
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

## Keybindings

erwin has no hotkeys of its own: every action is an `erwin` command, and you bind keys to them with
[skhd](https://github.com/koekeishiya/skhd),
[Karabiner-Elements](https://karabiner-elements.pqrs.org) or [Raycast](https://www.raycast.com).
With skhd, for example:

```
cmd - j : erwin window focus next-tab
cmd - k : erwin window focus prev-tab
cmd + shift - h : erwin window promote
cmd - 1 : erwin workspace focus 1
cmd + shift - 1 : erwin window move-to-workspace 1 --follow
```

[Keybindings](docs/keybindings.md) has a full suggested set for all three tools.

## Configuration

erwin reads `~/.config/erwin/erwin.toml`. After editing it, run `erwin config reload`. When there is no such file, `erwind` writes
[`docs/erwin.toml`](docs/erwin.toml) there: every setting at its default with a comment each, to
edit; the
[Configuration](https://dhansmair.github.io/erwin/docs/configuration/) page explains every setting.

```toml
[gaps]
inner = 8
outer = 8

[mouse]
focus-follows = true

[apps.Firefox]
workspace = 2
```

## Documentation

- [The documentation](https://dhansmair.github.io/erwin/docs/): concepts, running erwind, the config file, every command
- [Layouts](docs/layouts.md) and [Features](docs/features.md)
- [Keybindings](docs/keybindings.md) and [Troubleshooting](docs/troubleshooting.md)
- [Limits](https://dhansmair.github.io/erwin/docs/limits/), the [open issues](https://github.com/dhansmair/erwin/issues)
  and the [changelog](CHANGELOG.md)
- [Contributing](CONTRIBUTING.md), and how erwin is built: [`CLAUDE.md`](CLAUDE.md),
  [`devdocs/design.md`](devdocs/design.md)

## License

[MIT](LICENSE)
