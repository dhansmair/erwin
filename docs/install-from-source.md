# Installing from source

The [README](../README.md#installation) installs erwin with Homebrew, which also builds it from
source. Building it yourself is for working on erwin, or for keeping the Accessibility permission
across updates with a signing identity of your own. It needs the same
[requirements](../README.md#requirements).

## Installing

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

Then start it with `erwin start`, as in the [README](../README.md#installation).

## Updating

```bash
git pull
make install
erwin restart         # windows stay where they are
```

## Development builds

`make build` builds into `.build/debug`. With `SIGN_ID` set it builds `Erwin.app` there too, and
`.build/debug/erwin start` runs it where it is. Without `SIGN_ID` it builds no app, and the bare
`erwind` runs under the permission of the terminal that starts it: start it from a terminal app
that has the Accessibility permission. [Running erwind](https://dhansmair.github.io/erwin/docs/running-erwind/) has the details.

## Switching between installs

With several installs (Homebrew, `make install`, a checkout), `devtools/erwin-use` picks one:

```bash
devtools/erwin-use brew      # the Homebrew install
devtools/erwin-use local     # what make install copied to ~/.local/bin
devtools/erwin-use main      # the main checkout's .build/debug
devtools/erwin-use ../other  # another checkout, or a folder holding erwin and erwind
devtools/erwin-use           # which is active, and what runs
```

It links `~/.erwin/current` to that install and restarts `erwind` from it. Put the link first on
your PATH, at the end of your shell's startup file, so `erwin` is always the chosen install:

```bash
export PATH="$HOME/.erwin/current:$PATH"
```

A hotkey daemon such as skhd has a PATH of its own: use `~/.erwin/current/erwin` in its bindings,
since a release may change the socket protocol. Each install has its own Accessibility permission,
and going to another one puts the windows back until it has that permission, as `erwin restart`
says. An older install can't read the state of a newer one: `erwin stop` first if the windows stay
parked.

## Uninstalling

```bash
erwin stop                                   # puts every window back
tccutil reset Accessibility io.github.dhansmair.erwin   # Erwin.app's permission
rm -r ~/.local/bin/erwin ~/.local/bin/erwind ~/.local/bin/Erwin.app ~/Applications/Erwin.app
rm -r ~/.erwin ~/.config/erwin               # the socket, log and config
```

Reset the permission before deleting the app: `tccutil` only finds an app that is still there.
Without `Erwin.app`, remove your terminal from the Accessibility list instead, if nothing else
needs it.
