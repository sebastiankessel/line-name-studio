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
   `glide.lua` moves it (seen working on 2026-12-22). An arrow at the end of the name stands next to the
   ScrollArea, so it always shows. When nothing can be measured, the plain text stays.
   The room can change later, when Line Insights or SJ Line Manager UI shows or hides columns. An arrow name looks
   at it twice a second and follows it after two equal looks; nothing runs on each frame. A cut name has a hidden copy of
   the plain name under it, one pixel high, because its ScrollArea has a fixed width (measured in the game on
   2026-12-27: the copy went 643, 503, 643 with the columns). A name that fits has no copy, since that would take
   more room than the name needs; there the places of its first and last piece tell when the row squeezes it.
   The game tells no places from a timer ("API is currently restricted"), so the timers leave their look to
   `looks.lua`, which the step of the mod's button runs. The rulers are pictures: an empty TextView of 32 pixels comes
   out about 33.8 wide, which made every long name stop 5% short of its end (also in 2.2.0).
   Nodes that are no longer shown are never measured: the game can answer with the width of another node.
5. The arrows (`loop_cw@2x.tga`, `loop_ccw@2x.tga`) come from `tools/art/make_arrows.py`. Nothing is
   copied from Visual Auto Namer or Line Roles.
6. Two switches in Settings, Line Manager, both on by default.

## Other mods

- Line Insights replaces `ManagerNotificationWidget`; we never touch it.
- Visual Auto Namer draws its own lines before the game's TextView is reached, so those never get here.
- If the game builds the row in another way, nothing is installed and one log line says so.

## Not known until it runs in the game

- Whether the bar under the name is gone (AsNeeded with a transparent bar instead of Simple).
- Whether every arrow is whole: the row is asked for 8 no-break spaces more than the text.
- Whether the row stays still when the TextView and the ScrollArea change places.
