# Testing Guide

## Automated checks

```sh
make build   # compile both targets
make test    # run swift-testing suite (must use make, not bare swift test)
make lint    # swift-format lint — exit 0 = clean
```

> **Toolchain note:** `make test` injects `-F` and `-rpath` flags so the
> `Testing.framework` (Command Line Tools location) is found. Bare `swift test`
> fails on a CLT-only machine. Always use `make test`.

All three must be green before a change is considered complete.

---

## Manual smoke checklist

Run via `make app && open mac-simple-tile.app` (requires Accessibility grant).
Each row: **action → expected observable result | pass criterion**.

### Accessibility grant & startup

| # | Action | Expected | Pass |
|---|--------|----------|------|
| S1 | Launch without Accessibility access | Menubar shows `⚠ Needs Accessibility`; system prompt appears | Prompt shown, app does not crash |
| S2 | Grant access in System Settings → Privacy & Security → Accessibility | Menubar switches to `✓ Active` within ~1 s | State updates without restart |
| S3 | Re-launch after grant | No second prompt; starts in `✓ Active` state | Single grant persists |

### Single-instance guard

| # | Action | Expected | Pass |
|---|--------|----------|------|
| SI1 | Launch a second instance while one is already running | Second instance posts a notice and exits immediately | Only one process remains |

### Basic arm → snap flow

| # | Action | Expected | Pass |
|---|--------|----------|------|
| A1 | Focus a normal window; press arm hotkey (`cmd+alt+space`) | Colored border appears on that window's screen | Border visible, mode entered |
| A2 | While armed, press `2` (right half) | Window snaps to right half of screen; border disappears; mode exits | Window at expected position |
| A3 | Arm again; press `1` (left half) | Window snaps to left half | Correct position, mode exits |

### Undefined position — stay armed

| # | Action | Expected | Pass |
|---|--------|----------|------|
| U1 | Remove `[positions.7]` from config; reload; arm; press `7` | Nothing happens, mode stays armed | No snap, no exit; border still visible |

### Cancel with Escape

| # | Action | Expected | Pass |
|---|--------|----------|------|
| E1 | Arm; press `Escape` | Mode exits; window not moved; border disappears | Clean cancel, no side-effects |

### Bare-key swallow (non-1-9, non-cancel)

| # | Action | Expected | Pass |
|---|--------|----------|------|
| K1 | Arm; type letters or other bare keys (e.g. `a`, `z`) | Keys are swallowed (not typed into the app behind); mode stays armed | No characters appear; border visible |

### Modifier passthrough

| # | Action | Expected | Pass |
|---|--------|----------|------|
| M1 | Arm; press `cmd+tab` | App switcher activates normally | Modifier-bearing events are not consumed; mode stays armed |
| M2 | Arm; press `cmd+w` | Foreground app handles it (e.g. closes a tab) | Modifier combos pass through |

### Re-arm toggles disarm

| # | Action | Expected | Pass |
|---|--------|----------|------|
| R1 | Arm; press arm hotkey again (without pressing a number) | Mode exits immediately; border disappears | Toggle disarm works |

### Fixed-size window — red flash, stay armed

| # | Action | Expected | Pass |
|---|--------|----------|------|
| F1 | Focus a window that rejects AX moves (e.g. a fixed-size modal or some system dialogs); arm; press a number | Border flashes red briefly (~150 ms); mode stays armed (no exit) | Red flash visible; border returns to armed color; mode active |

### No focused window — beep

| # | Action | Expected | Pass |
|---|--------|----------|------|
| N1 | Ensure no window is focused (click desktop/hide all); press arm hotkey | Short system beep; mode does NOT arm; no border appears | Beep heard; no border |

### Fullscreen window — beep, no arm

| # | Action | Expected | Pass |
|---|--------|----------|------|
| FS1 | Make a window fullscreen (green traffic-light button); press arm hotkey | Short system beep; mode does NOT arm; no border | Beep heard; no border |

### Screen-change disarms

| # | Action | Expected | Pass |
|---|--------|----------|------|
| SC1 | Arm (border visible); connect or disconnect a monitor (or change display arrangement in System Settings) | Mode exits immediately; border disappears | No stuck border after screen change |

### Live reload — valid config

| # | Action | Expected | Pass |
|---|--------|----------|------|
| LR1 | Edit config (change a position label or grid size) and save via an editor that does atomic rename-on-save (e.g. VS Code, vim `:w`) | A notification confirms reload; new layout takes effect on next arm | Notification shown; new positions apply |
| LR2 | Edit config and save in-place (e.g. `echo … >> config.toml`) | Same reload behavior | Notification shown; new positions apply |

### Invalid config — keep last-good

| # | Action | Expected | Pass |
|---|--------|----------|------|
| IC1 | Write syntactically invalid TOML to config file and save | Notification shows error message and line number; old layout still works | Error notified; prior positions still active; no crash |
| IC2 | Fix the config and save | Notification confirms successful reload; new layout applies | Recovery works |

### Subcommands

| # | Action | Expected | Pass |
|---|--------|----------|------|
| CMD1 | `mac-simple-tile version` | Prints version string | Output non-empty, exit 0 |
| CMD2 | `mac-simple-tile validate` (valid config) | Prints "OK — N positions, grid C×R"; exits 0 | Exit code 0 |
| CMD3 | `mac-simple-tile validate` (invalid config) | Prints error with line number on stderr; exits 1 | Exit code 1, error on stderr |
| CMD4 | `mac-simple-tile apply 2` (normal window focused) | Snaps window to position 2; prints applied rect; exits 0 | Window moved, exit 0 |
| CMD5 | `mac-simple-tile apply 2` (no focused window) | Prints "no focused window"; exits 1 | Exit code 1 |
| CMD6 | `mac-simple-tile apply 2` (focused window is fullscreen) | Prints "focused window is fullscreen"; exits 1 | Exit code 1 |
