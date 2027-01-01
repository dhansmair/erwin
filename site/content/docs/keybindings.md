---
title: Keybindings
weight: 60
---

# Keybindings

erwin has no hotkeys of its own: every action is an `erwin` command, and you bind keys to those
commands with the tool you already use. This keeps erwin out of your keyboard: it never sees a key
press, so it can't clash with your apps or your key remapper.

Any tool that runs a shell command on a key press works. Three common ones are below. The examples
call `erwin` by name and assume it is on the `PATH` the tool runs commands with. That `PATH` may not
be your shell's, so if a key does nothing, call `erwin` by its full path instead: after
`make install`, `~/.local/bin/erwin` (`$HOME/.local/bin/erwin` where `~` isn't expanded); installed
with Homebrew, `/opt/homebrew/bin/erwin`.

Every command is described in the [command reference](commands.md).

## A suggested set

A starting point in the style of xmonad, with Command (`cmd`) as the modifier: Cmd moves the focus
and switches workspaces, Cmd+Shift moves windows. Apps use many Command shortcuts (Cmd+O opens a
file, Cmd+1 picks a browser tab), and binding a key takes that shortcut away in every app; pick
another modifier, such as Option or Ctrl+Option, if you need them.

| Keys | Command |
| --- | --- |
| Cmd+J / Cmd+K | `erwin window focus next-tab` / `erwin window focus prev-tab` |
| Cmd+Shift+J / Cmd+Shift+K | `erwin window swap next` / `erwin window swap prev` |
| Cmd+Shift+H / Cmd+Shift+L | `erwin window promote` / `erwin window demote` |
| Cmd+Shift+- / Cmd+Shift+= | `erwin layout ratio -0.05` / `erwin layout ratio +0.05` |
| Cmd+Shift+Space | `erwin layout next` |
| Option+T | `erwin window float toggle` |
| Cmd+Shift+T | `erwin tiling toggle` |
| Cmd+Option+O | `erwin overview toggle` |
| Cmd+Shift+Q | `erwin window close` |
| Cmd+I / Cmd+O | `erwin workspace focus prev` / `erwin workspace focus next` |
| Cmd+Shift+I / Cmd+Shift+O | `erwin window move-to-workspace prev --follow` / `next --follow` |
| Cmd+1 … Cmd+8 | `erwin workspace focus 1` … `erwin workspace focus 8` |
| Cmd+Shift+1 … Cmd+Shift+8 | `erwin window move-to-workspace 1 --follow` … `8 --follow` |
| Cmd+Option+, / Cmd+Option+. | `erwin display focus prev` / `erwin display focus next` |
| Cmd+Option+Shift+, / Cmd+Option+Shift+. | `erwin window move-to-display prev --follow` / `next --follow` |

To go by where the windows are instead of by the list, bind `erwin window focus left` and `right` and
`erwin window move left` and `right`; in `pages` they reach the windows of the next page too.

`next-tab` and `prev-tab` walk every window of the workspace and every tab of a native tab group;
a window without tabs counts as one tab. Bind `erwin window focus next` and `prev` instead to go
from window to window, skipping the tabs. With several displays, add `--within all` to the `prev`
and `next` bindings of `workspace focus` and `window move-to-workspace` to step on from one
display's workspaces to the next display's, and `--within display` or `all` to `window focus` to
walk on past the workspace's last window; on `next-tab` and `prev-tab`, it walks on past the last tab ([commands](commands.md#window-focus)). Cmd+Shift+Q logs you out in macOS; bound here, it closes
the window instead.

## skhd

[skhd](https://github.com/koekeishiya/skhd) is a small hotkey daemon configured with a text file.
Install it with `brew install koekeishiya/formulae/skhd`, start it with `skhd --start-service`, and
grant it Accessibility permission when macOS asks. Put the bindings in `~/.config/skhd/skhdrc`:

```
cmd - j : erwin window focus next-tab
cmd - k : erwin window focus prev-tab
cmd + shift - j : erwin window swap next
cmd + shift - k : erwin window swap prev
cmd + shift - h : erwin window promote
cmd + shift - l : erwin window demote
cmd + shift - 0x1B : erwin layout ratio -0.05
cmd + shift - 0x18 : erwin layout ratio +0.05
cmd + shift - space : erwin layout next
alt - t : erwin window float toggle
cmd + shift - t : erwin tiling toggle
cmd + alt - o : erwin overview toggle
cmd + shift - q : erwin window close

cmd - i : erwin workspace focus prev
cmd - o : erwin workspace focus next
cmd + shift - i : erwin window move-to-workspace prev --follow
cmd + shift - o : erwin window move-to-workspace next --follow

cmd - 1 : erwin workspace focus 1
cmd - 2 : erwin workspace focus 2
cmd - 3 : erwin workspace focus 3
cmd - 4 : erwin workspace focus 4
cmd - 5 : erwin workspace focus 5
cmd - 6 : erwin workspace focus 6
cmd - 7 : erwin workspace focus 7
cmd - 8 : erwin workspace focus 8
cmd + shift - 1 : erwin window move-to-workspace 1 --follow
cmd + shift - 2 : erwin window move-to-workspace 2 --follow
cmd + shift - 3 : erwin window move-to-workspace 3 --follow
cmd + shift - 4 : erwin window move-to-workspace 4 --follow
cmd + shift - 5 : erwin window move-to-workspace 5 --follow
cmd + shift - 6 : erwin window move-to-workspace 6 --follow
cmd + shift - 7 : erwin window move-to-workspace 7 --follow
cmd + shift - 8 : erwin window move-to-workspace 8 --follow

cmd + alt - 0x2B : erwin display focus prev
cmd + alt - 0x2F : erwin display focus next
cmd + alt + shift - 0x2B : erwin window move-to-display prev --follow
cmd + alt + shift - 0x2F : erwin window move-to-display next --follow
```

(`0x1B` and `0x18` are the `-` and `=` keys, `0x2B` and `0x2F` the comma and period keys.) skhd reloads the file when it changes.

## Karabiner-Elements

[Karabiner-Elements](https://karabiner-elements.pqrs.org) can run a shell command from a complex
modification. Add a rule under Complex Modifications > Add your own rule, for example:

```json
{
  "description": "erwin: focus and workspaces",
  "manipulators": [
    {
      "type": "basic",
      "from": { "key_code": "j", "modifiers": { "mandatory": ["command"] } },
      "to": [{ "shell_command": "erwin window focus next-tab" }]
    },
    {
      "type": "basic",
      "from": { "key_code": "k", "modifiers": { "mandatory": ["command"] } },
      "to": [{ "shell_command": "erwin window focus prev-tab" }]
    },
    {
      "type": "basic",
      "from": { "key_code": "1", "modifiers": { "mandatory": ["command"] } },
      "to": [{ "shell_command": "erwin workspace focus 1" }]
    }
  ]
}
```

Add one manipulator per binding of the table above.

## Raycast

[Raycast](https://www.raycast.com) runs *script commands*: shell scripts with a few comment lines
that Raycast reads. Make a folder for them, add it under Settings > Extensions > Script Commands,
and put one script per command in it, for example `erwin-workspace-next.sh`:

```bash
#!/bin/bash
# @raycast.schemaVersion 1
# @raycast.title Next workspace
# @raycast.packageName erwin
# @raycast.mode silent

erwin workspace focus next
```

Make it executable (`chmod +x`), then give it a hotkey in Raycast's settings. Raycast also lets you
run the commands from its search bar without a hotkey.
