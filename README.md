# diva-launcher

A Project DIVA song-select–style app launcher for Hyprland, built with Quickshell.

Files:

- `shell.qml` — entry point, registers the IPC toggle handler
- `Launcher.qml` — the panel: search/filter, keyboard handling, the list viewport
- `LauncherItem.qml` — one row: icon, name, description, slanted green/white bar

## Dependencies

- **Hyprland** (any recent release — it implements wlr-layer-shell, which this uses)
- **Quickshell** — on Arch: `paru -S quickshell-git` (or `quickshell` if you want a tagged release)
- An icon theme (most systems already have one via `hicolor-icon-theme`; install
  `papirus-icon-theme` or similar if you want nicer icons than the fallback)

## Install

```bash
mkdir -p ~/.config/quickshell
cp -r diva-launcher ~/.config/quickshell/diva-launcher
```

Test it directly first:

```bash
qs -c diva-launcher
```

Nothing will appear — the window starts closed and only opens via IPC (next step).
In another terminal:

```bash
qs -c diva-launcher ipc call launcher toggle
```

You should see the launcher pop up centered on screen.

## Wire it into Hyprland

In `~/.config/hypr/hyprland.conf`:

```ini
# start the shell with Hyprland
exec-once = qs -c diva-launcher

# toggle the launcher
bind = $mainMod, SPACE, exec, qs -c diva-launcher ipc call launcher toggle
```

Reload with `hyprctl reload`. `$mainMod, SPACE` is just a suggestion — bind it to
whatever key you'd normally use for a launcher.

## Controls

- **Up / Down** — move the selection
- **Enter** — launch the selected app
- **Escape** — close the launcher
- **Typing** — filters the list (matches app name, description, and keywords);
  **Backspace** edits the filter

## How it matches the brief

- Reads `.desktop` entries from `/usr/share/applications` and
  `~/.local/share/applications` via Quickshell's built-in `DesktopEntries`
  singleton. It's an XDG-spec-compliant parser already, so rather than
  re-parsing `Name=`/`Comment=` by hand, `LauncherItem.qml` just reads
  `entry.name` and `entry.comment` — the same values those keys hold.
- Selection enlarges to 1.5x (`highlightScale`) and gets a white outline whose
  width is configurable (`outlineWidth`, default `5`), both in `Launcher.qml`.
- The list viewport height is computed so it always shows exactly
  `visibleFullRows` (default 6) full rows plus a `partialRowFraction` (default
  0.4) sliver of the next row at the top, and `ListView`'s
  `StrictlyEnforceRange` highlight mode keeps the current item pinned in that
  layout as you move, scrolling the rest of the list to follow — no difficulty
  stars or percentages, since those weren't asked for.
- No icon → a drawn "no image" placeholder; no `Comment=` → the description
  line is simply blank.

## Customizing

All of the tunable bits are declared together at the top of `Launcher.qml`:
`itemHeight`, `highlightScale`, `outlineWidth`, `visibleFullRows`,
`partialRowFraction`, `panelWidth`, `shearFactor`, and the color palette.
Quickshell hot-reloads on save, so you can tweak and watch it update live.

## Known limitations

- `DesktopEntry.execute()` ignores `Terminal=true`, so apps that need a
  terminal (`htop`, `vim`, etc.) are launched wrapped in `$TERMINAL -e ...`
  instead (falls back to `xterm` if `$TERMINAL` isn't set) — change
  `terminalCommand` in `Launcher.qml` if that guess is wrong for your setup.
- Centers on whatever Quickshell treats as the default screen; it doesn't
  track the currently-focused monitor on multi-monitor setups. If you want
  that, bind the window's `screen:` property to Hyprland's focused monitor
  via the `Quickshell.Hyprland` module.
- Navigation/selection is keyboard-only, matching the brief — there's no
  mouse click-to-launch. Easy to add (a `MouseArea` in `LauncherItem.qml`)
  if you'd like it.
