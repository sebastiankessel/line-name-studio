# Line names in the Line Manager: arrows, full names, scrolling

Agreed with Sebastian on 2026-12-22. Built on `claude/line-manager-arrows-scroll`, tested offline only; the
in-game checks are section I of `docs/testing.md`.

## Why the name can't hold the icon

The game's Line Manager draws a line's name as one plain text (manager_window.tl, the
"Select Line" button holds one `TextView`). Lato, the font it uses, has no circular arrows, so
↻/↺ in a name show as "?" boxes. Visual Auto Namer gets its icons by replacing the Line Manager
row with its own and drawing pictures there; the stored name stays plain text.

## How it works

1. The name keeps the Direction block's text (`CW` / `CCW`, or the word). Everywhere else in the
   game that text is what shows.
2. `name_hook.lua` puts our name in the row. The game does not export the row
   (`LineAndDepotListEntry`), but a line row calls `ColorWidget{ entity }` and then
   `TextView{ text = name }`. We replace ColorWidget by itself plus a note of the line, and take the
   next TextView of that row. TextView is watched only between those two calls.
3. `arrows.lua` finds the direction in the name. The line must be a loop and its own direction must
   stand in the name where the line's pattern writes it (Spanish `H` is also the helicopter type). In a
   name of the player's own, or one written with earlier settings, a single match will do, unless it is
   the type code, the line's number in letters or part of a stop's name.
4. `name_cell.lua` draws it. Without an arrow it is the game's own TextView with `tooltipWhenClipped`,
   the game's own "tooltip only when the text is cut". While the mouse is on it, a ScrollArea of the
   same measured width takes its place and `glide.lua` moves the name. A name with an arrow always has
   the ScrollArea.
5. The arrows (`loop_cw@2x.tga`, `loop_ccw@2x.tga`) come from `tools/art/make_arrows.py`. Nothing is
   copied from Visual Auto Namer or Line Roles.
6. Two switches in Settings, Line Manager, both on by default.

## Other mods

- Line Manager Stats replaces `ManagerNotificationWidget`; we never touch it. When something replaced
  it, names with an arrow get Line Manager Stats' narrower name width (`studio.css.lua`).
- Visual Auto Namer draws its own lines before the game's TextView is reached, so those never get here.
- If the game builds the row in another way, nothing is installed and one log line says so.

## Not known until it runs in the game

- Whether 270 pixels is the right room for a name with an arrow without Line Manager Stats.
- Whether ScrollBarPolicy.Simple draws anything under the name.
- Whether the row stays still when the TextView and the ScrollArea change places.
