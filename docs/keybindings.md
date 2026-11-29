# Keybindings

erwin has no hotkeys of its own: every action is an `erwin` command, and you bind keys to those
commands with the tool you already use. This keeps erwin out of your keyboard: it never sees a key
press, so it can't clash with your apps or your key remapper.

Any tool that runs a shell command on a key press works. Three common ones are below. Each runs
commands without your shell's `PATH`, so call `erwin` by its full path: after `make install`,
`~/.local/bin/erwin` (`$HOME/.local/bin/erwin` where `~` isn't expanded); installed with Homebrew,
`/opt/homebrew/bin/erwin`.

Every command is described in the [command reference](manual.md#command-reference).

## A suggested set

A starting point in the style of xmonad, with Option (`alt`) as the modifier. Option with a letter
types special characters in macOS (Option+J is `∆`), so binding it takes those characters away in
every app; pick another modifier, such as Ctrl+Option, if you type them.

| Keys | Command |
| --- | --- |
| Option+J / Option+K | `erwin window focus next` / `erwin window focus prev` |
| Option+] / Option+[ | `erwin window focus next-tab` / `erwin window focus prev-tab` |
| Option+Shift+J / Option+Shift+K | `erwin window swap next` / `erwin window swap prev` |
| Option+Return | `erwin window swap master` |
| Option+H / Option+L | `erwin layout ratio -0.05` / `erwin layout ratio +0.05` |
| Option+Shift+H / Option+Shift+L | `erwin window promote` / `erwin window demote` |
| Option+Space | `erwin layout next` |
| Option+T | `erwin window float toggle` |
| Option+Shift+Q | `erwin window close` |
| Option+1 … Option+4 | `erwin workspace focus 1` … `erwin workspace focus 4` |
| Option+Shift+1 … Option+Shift+4 | `erwin window move-to-workspace 1` … `4` |
| Option+, / Option+. | `erwin display focus prev` / `erwin display focus next` |
| Option+Shift+, / Option+Shift+. | `erwin window move-to-display prev --follow` / `next --follow` |

## skhd

[skhd](https://github.com/koekeishiya/skhd) is a small hotkey daemon configured with a text file.
Install it with `brew install koekeishiya/formulae/skhd`, start it with `skhd --start-service`, and
grant it Accessibility permission when macOS asks. Put the bindings in `~/.config/skhd/skhdrc`:

```
alt - j : ~/.local/bin/erwin window focus next
alt - k : ~/.local/bin/erwin window focus prev
alt - 0x1E : ~/.local/bin/erwin window focus next-tab
alt - 0x21 : ~/.local/bin/erwin window focus prev-tab
alt + shift - j : ~/.local/bin/erwin window swap next
alt + shift - k : ~/.local/bin/erwin window swap prev
alt - return : ~/.local/bin/erwin window swap master
alt - h : ~/.local/bin/erwin layout ratio -0.05
alt - l : ~/.local/bin/erwin layout ratio +0.05
alt + shift - h : ~/.local/bin/erwin window promote
alt + shift - l : ~/.local/bin/erwin window demote
alt - space : ~/.local/bin/erwin layout next
alt - t : ~/.local/bin/erwin window float toggle
alt + shift - q : ~/.local/bin/erwin window close

alt - 1 : ~/.local/bin/erwin workspace focus 1
alt - 2 : ~/.local/bin/erwin workspace focus 2
alt - 3 : ~/.local/bin/erwin workspace focus 3
alt - 4 : ~/.local/bin/erwin workspace focus 4
alt + shift - 1 : ~/.local/bin/erwin window move-to-workspace 1
alt + shift - 2 : ~/.local/bin/erwin window move-to-workspace 2
alt + shift - 3 : ~/.local/bin/erwin window move-to-workspace 3
alt + shift - 4 : ~/.local/bin/erwin window move-to-workspace 4

alt - 0x2B : ~/.local/bin/erwin display focus prev
alt - 0x2F : ~/.local/bin/erwin display focus next
alt + shift - 0x2B : ~/.local/bin/erwin window move-to-display prev --follow
alt + shift - 0x2F : ~/.local/bin/erwin window move-to-display next --follow
```

(`0x1E` and `0x21` are the `]` and `[` keys, `0x2B` and `0x2F` the comma and period keys.) skhd reloads the file when it changes.

## Karabiner-Elements

[Karabiner-Elements](https://karabiner-elements.pqrs.org) can run a shell command from a complex
modification. Add a rule under Complex Modifications > Add your own rule, for example:

```json
{
  "description": "erwin: focus and workspaces",
  "manipulators": [
    {
      "type": "basic",
      "from": { "key_code": "j", "modifiers": { "mandatory": ["option"] } },
      "to": [{ "shell_command": "~/.local/bin/erwin window focus next" }]
    },
    {
      "type": "basic",
      "from": { "key_code": "k", "modifiers": { "mandatory": ["option"] } },
      "to": [{ "shell_command": "~/.local/bin/erwin window focus prev" }]
    },
    {
      "type": "basic",
      "from": { "key_code": "1", "modifiers": { "mandatory": ["option"] } },
      "to": [{ "shell_command": "~/.local/bin/erwin workspace focus 1" }]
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

~/.local/bin/erwin workspace focus next
```

Make it executable (`chmod +x`), then give it a hotkey in Raycast's settings. Raycast also lets you
run the commands from its search bar without a hotkey.
