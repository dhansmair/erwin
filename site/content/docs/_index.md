---
title: Documentation
---

# erwin documentation

erwin is a tiling window manager for macOS. It runs in the background, keeps track of your windows and moves them, and you control it with the `erwin` command: each call does one thing and prints the reply. (The part that runs in the background is a program of its own, `erwind`; a few places name it, such as `pkill erwind`.)

erwin has no hotkeys of its own. To drive it from the keyboard, bind keys to `erwin` commands with a tool such as skhd, Karabiner-Elements or Raycast: see [Keybindings](keybindings.md).

- [Features](features.md): swiping, the mouse, the overview, the menu bar, several displays, app assignments
- [Installation](installation.md): with Homebrew or from source
- [Getting started](getting-started.md): the first start, the permissions, first commands, keys and settings
- [Layouts](layouts.md): `tall`, `grid`, `full`, `hstack`, `vstack`, `float` and the experimental `strip` and `pages`
- [Configuration](configuration.md): the config file and every setting
- [Keybindings](keybindings.md): binding keys to `erwin` commands
- [Command reference](commands.md): every `erwin` command
- [Concepts](concepts.md): displays, workspaces, windows, the tiling list and layouts
- [Troubleshooting](troubleshooting.md): when windows go missing or nothing happens
- [Limitations](limitations.md): what erwin can't do by its design

Bugs and what isn't built yet are the [open issues](https://github.com/dhansmair/erwin/issues).
