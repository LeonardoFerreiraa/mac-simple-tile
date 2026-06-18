# mac-simple-tile

Keyboard-driven window tiler for macOS 13+. No mouse, no GUI, no auto-tiling.

**Flow:** focus a window → press global hotkey → colored border appears on that screen → press `1`–`9` → window snaps to the configured grid rectangle → mode exits.

## Build & Run

```sh
make install        # build, copy to /Applications, reset stale AX grant, launch
```

Or build/run without installing:

```sh
make app            # just build the .app bundle in the repo
make run            # build + open from the repo
```

On first launch macOS prompts for Accessibility access (required for the event tap and AX window moves). Grant it in **System Settings → Privacy & Security → Accessibility**; the menubar flips to `✓ Active` within ~1s.

> **Note:** ad-hoc signing means each rebuild changes the code hash and orphans the Accessibility grant. `make install` runs `tccutil reset Accessibility` so you get a clean re-prompt every time, instead of a stale entry that looks granted but does nothing.

## Subcommands

```sh
mac-simple-tile                   # default: start menubar app
mac-simple-tile apply <1-9>       # headless: snap focused window to position N, then exit
mac-simple-tile validate [path]   # parse + validate config; exit 1 on any error
mac-simple-tile version           # print version
```

`apply` and `validate` require Accessibility access (same grant as the app).

## Configuration

Config file locations, checked in order (first found wins):

1. `$XDG_CONFIG_HOME/mac-simple-tile/config.toml`
2. `$HOME/.config/mac-simple-tile/config.toml`
3. `$HOME/.mac-simple-tile.toml`

On first run, if no config exists, a starter file is written to `$HOME/.config/mac-simple-tile/config.toml` and the app runs from built-in defaults.

**Live reload:** the app watches the config directory with FSEvents. Save the file (including editors that do atomic rename-on-save) and the config reloads automatically. On parse/validation error the last-good config stays active and a notification reports the error and line number.

### Full TOML schema

```toml
[grid]
cols   = 20      # number of columns
rows   = 26      # number of rows
gap    = 0       # pixels between adjacent cells
margin = 0       # pixels inset from all screen edges

[hud]
border_color = "#00BFFF"   # color of the armed-mode border overlay
border_width = 6           # thickness in pixels
fade_ms      = 0           # border fade animation duration (0 = instant)

[hotkey]
arm    = "cmd+alt+enter"   # global hotkey to enter armed mode
cancel = "escape"          # key to cancel armed mode (bare, no modifiers)

# Positions: each [[positions]] entry maps a key (1–9) to a rectangle.
# col/row = top-left cell (0-indexed, row 0 = top); width/height = cell span.
[[positions]]
key    = 1
label  = "Left 30%"
col    = 0
row    = 0
width  = 6
height = 26

[[positions]]
key    = 2
label  = "Middle 55%"
col    = 6
row    = 0
width  = 11
height = 26

[[positions]]
key    = 3
label  = "Right 15%"
col    = 17
row    = 0
width  = 3
height = 26

[[positions]]
key    = 4
label  = "Center box"
col    = 6
row    = 2
width  = 10
height = 22

[[positions]]
key    = 5
label  = "Maximize"
col    = 0
row    = 0
width  = 20
height = 26
```

The default grid is `20×26`, chosen so the three-column split (30% / 55% / 15%, keys 1–3), the centered box (key 4), and maximize (key 5) all land on exact cell boundaries.

### Color formats

`border_color` accepts (case-insensitive, leading `#` optional):

- `#RGB` — 4-bit per channel shorthand
- `#RRGGBB` — 8-bit per channel
- `#RRGGBBAA` — 8-bit per channel with alpha

### Hotkey syntax

Modifiers (case-insensitive, aliases accepted): `cmd`/`command`/`⌘`, `alt`/`opt`/`option`/`⌥`, `ctrl`/`control`/`⌃`, `shift`/`⇧`.

Keys: letters, digits, `space`, `return`, `escape`, `tab`, arrow keys (`left`/`right`/`up`/`down`), `f1`–`f12`.

Combine with `+`, e.g. `cmd+alt+enter`, `ctrl+shift+f5`.

## Menubar

The status item shows `✓ Active` or `⚠ Needs Accessibility`. Menu actions:

- **Open Config** — opens config file in default editor
- **Reload Config** — manual reload (live reload handles most cases automatically)
- **Open Accessibility Settings…** — shown when Accessibility access is missing
- **Quit**

## Known Limitations

- Windows are never moved across monitors.
- The armed-mode border overlay may not draw over true-fullscreen apps; arming while the focused window is fullscreen is blocked (beep + no arm).
- Ad-hoc signing only — not notarized. Gatekeeper will warn on first open outside `make run`; Homebrew Cask and notarization are deferred.
