---
title: Documentation
---

# erwin documentation

erwin is a tiling window manager for macOS. It has two parts:

- **`erwind`**, the server. It runs in the background, keeps track of your windows and moves them.
- **`erwin`**, the command-line client. Each call sends one command to `erwind` and prints the reply.

erwin has no hotkeys of its own. To drive it from the keyboard, bind keys to `erwin` commands with a tool such as skhd, Karabiner-Elements or Raycast: see [Keybindings](https://github.com/dhansmair/erwin/blob/main/docs/keybindings.md).

- [Concepts](concepts.md): displays, workspaces, windows, the tiling list and layouts
- [Running erwind](running-erwind.md): starting, stopping and restarting it, and its permissions
- [Configuration](configuration.md): the config file and every setting
- [Command reference](commands.md): every `erwin` command
- [Limits](limits.md): what erwin can't do by its design

The documentation is moving here from the repository. These pages are still on GitHub:

- [Install from source](https://github.com/dhansmair/erwin/blob/main/docs/install-from-source.md)
- [Layouts](https://github.com/dhansmair/erwin/blob/main/docs/layouts.md): `tall`, `grid`, `full`, `hstack`, `vstack`, `float` and the experimental `strip`
- [Features](https://github.com/dhansmair/erwin/blob/main/docs/features.md): swiping, the mouse, the overview, the menu bar, several displays, app assignments
- [Keybindings](https://github.com/dhansmair/erwin/blob/main/docs/keybindings.md): binding keys to `erwin` commands
- [Troubleshooting](https://github.com/dhansmair/erwin/blob/main/docs/troubleshooting.md): when windows go missing or nothing happens

Bugs and what isn't built yet are the [open issues](https://github.com/dhansmair/erwin/issues).
