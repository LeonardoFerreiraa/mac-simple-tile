# mac-simple-tile — Specification

> Domain: `leonardoferreira.com.br` · Bundle ID: `br.com.leonardoferreira.mac-simple-tile`

A minimal, keyboard-driven window tiler for macOS. Inspired by gTile (Linux/GNOME),
but simpler: no mouse, no GUI. A leader-key mode + numeric keys snap the focused
window into TOML-defined grid positions.

## Goal

1. Divide the screen into a logical `cols × rows` grid.
2. Map keys `1`–`9` to predefined rectangles in that grid.
3. Flow: focus a window → press hotkey to arm → press a number → window moves → mode exits.
4. Everything configured in TOML (grid size + what each number means). No GUI.
5. When armed, show a visual indicator that the next key triggers a rearrange.

## Non-goals

- No automatic tiling (not yabai/AeroSpace style; windows are floating, tiled on demand).
- No mouse selection / drag overlay.
- No GUI / preferences window.
- No SIP disabling, no scripting addition, no external hotkey daemon (skhd).

## Platform & Stack

- macOS (target 13+).
- Swift + AppKit. Single lightweight binary.
- Background app: `LSUIElement` (no Dock icon), `NSStatusItem` menubar entry.
- TOML parser (e.g. TOMLKit). File-watch for live reload.

## Permissions

- **Accessibility API** only (System Settings → Privacy & Security → Accessibility).
- No SIP changes required.

## Core Flow (leader-key model)

1. User focuses the window to move.
2. Global hotkey → enters **armed mode**; colored border shown on the focused window's screen.
3. User presses `1`–`9`:
   - If a position is defined → compute rect → apply via Accessibility API → **exit mode**.
   - If no position defined → ignore, **stay armed**.
4. Any other key (not `1`–`9`, not cancel) → ignore, **stay armed**.
5. Cancel key (`Esc`) → exit mode, no change.

Mode exits **only** on a valid applied position or on cancel. No timeout. One action per arm.

## Configuration (TOML)

Locations (checked in order):
- `$XDG_CONFIG_HOME/mac-simple-tile/config.toml`
- `$HOME/.config/mac-simple-tile/config.toml`
- `$HOME/.mac-simple-tile.toml`

```toml
[grid]
cols = 12
rows = 12
gap = 8        # px between adjacent windows
margin = 8     # px inset from screen edge

[hud]
border_color = "#00BFFF"
border_width = 6     # thickness in px — tune per monitor size
fade_ms = 0          # optional border fade animation

[hotkey]
arm = "cmd+alt+space"
cancel = "escape"

# Each number 1-9 maps to a rectangle in grid cells.
# col/row = top-left start cell (0-indexed); width/height = span in cells.
[positions.1]
label = "left half"
col = 0
row = 0
width = 6
height = 12

[positions.2]
label = "right half"
col = 6
row = 0
width = 6
height = 12

[positions.5]
label = "center"
col = 2
row = 2
width = 8
height = 8
```

## Rect Computation

```
screen   = NSScreen of the focused window → visibleFrame (excludes menubar/Dock)
cellW    = (screen.w - 2*margin - (cols-1)*gap) / cols
cellH    = (screen.h - 2*margin - (rows-1)*gap) / rows
x        = margin + col*(cellW + gap)
y        = margin + row*(cellH + gap)
w        = width*cellW  + (width-1)*gap
h        = height*cellH + (height-1)*gap
```

⚠️ Coordinate systems differ: Accessibility API uses **top-left origin**;
`NSScreen` uses **bottom-left**. Convert Y before applying.

Retina/scaled displays: AX works in logical points; `visibleFrame` handles it. No special case.

## Multi-monitor

- Target screen = the monitor where the **focused window** currently lives.
- Windows are not moved across monitors.

## Visual Indicator (HUD)

- Colored border drawn around the target screen while armed.
- Borderless, transparent, click-through `NSWindow` (one per relevant screen).
- `border_color` + `border_width` from TOML (width tunable for different monitor sizes).
- Used for error signaling too (red flash) — see edge cases.

## Components

| Component        | Tech                                   | Responsibility                          |
|------------------|----------------------------------------|-----------------------------------------|
| Background app   | `NSApplication` + `NSStatusItem`, LSUIElement | runs headless in menubar          |
| Global hotkey    | Carbon `RegisterEventHotKey` / HotKey lib | arms mode                            |
| Key capture      | `CGEventTap` (active only while armed) | grabs 1-9 / Esc, consumes events        |
| HUD border       | borderless transparent `NSWindow` per screen | draws hollow rectangle           |
| Window mover     | Accessibility `AXUIElement` set pos+size | applies computed rect                 |
| Target resolver  | `NSScreen` of focused window           | resolves visibleFrame                   |
| Config           | TOML parser + file-watch               | load + live reload                      |

## Edge Cases

| Case | Behavior |
|------|----------|
| Number with no defined position (e.g. `7`, no `positions.7`) | Ignore, **stay armed**. |
| Invalid key while armed (not 1-9, not cancel) | Ignore, **stay armed**. |
| Mode timeout | None. Stays armed until valid action or cancel. |
| Multiple windows in a row | No — one action per arm; re-arm for next window. |
| No focused window when arming | Do not arm; short beep. |
| Non-resizable window (modal/fixed); AX set fails | Silent AX failure → red border flash; do not hang. |
| Invalid TOML on reload | Keep previous config + macOS notification with error/line. Never crash. |
| Retina / mixed display scales | AX in logical points; `visibleFrame` handles it. No special handling. |

## Open / Future

- Project scaffold: SPM package, `Info.plist` with `LSUIElement` + bundle ID `br.com.leonardoferreira.mac-simple-tile`, AX entitlement, signing.
- Optional: per-monitor position sets; named layouts; config validation command.
