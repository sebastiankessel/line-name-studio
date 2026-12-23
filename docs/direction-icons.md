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
3. `arrows.lua` finds the direction in the name. The line must be a loop, its pattern must have a
   Direction block, and the name must hold the line's own direction exactly as that block writes it, with
   its Text before and Text after. Only the direction becomes an arrow; the text before and after stays.
   Names written with earlier settings get their arrows after Save and rename all lines.
4. `name_cell.lua` draws it. Every name starts as the game's own TextView with `tooltipWhenClipped`, so
   the row gives it the room it gives any name. That width is measured against a ruler of a known size.
   Then an arrow name, or a name with the mouse on it, is drawn in a ScrollArea of that width, and
   `glide.lua` moves it. When nothing can be measured, the plain text stays.
5. The arrows (`loop_cw@2x.tga`, `loop_ccw@2x.tga`) come from `tools/art/make_arrows.py`. Nothing is
   copied from Visual Auto Namer or Line Roles.
6. Two switches in Settings, Line Manager, both on by default.

## Other mods

- Line Manager Stats replaces `ManagerNotificationWidget`; we never touch it.
- Visual Auto Namer draws its own lines before the game's TextView is reached, so those never get here.
- If the game builds the row in another way, nothing is installed and one log line says so.

## Not known until it runs in the game

- Whether the ruler can be measured. The first version used an empty Component, and in the game names
  neither moved nor got their width; that it was the ruler is a guess. The log says what was measured
  ("long names move: ...") or that nothing could be ("could not measure a name").
- Whether the folded scroll bar is really gone.
- Whether the row stays still when the TextView and the ScrollArea change places.
