# Next step: loop arrow icons in the Line Manager

Agreed with Sebastian on 2026-12-22, to build after v0.1.0 is on mod.io.

## Why the name can't hold the icon

The game's Line Manager draws a line's name as one plain text (manager_window.tl, the
"Select Line" button holds one `TextView`). Lato, the font it uses, has no circular arrows, so
↻/↺ in a name show as "?" boxes. Visual Auto Namer gets its icons by replacing the Line Manager
row with its own and drawing pictures there; the stored name stays plain text.

## Plan

1. The name keeps the Direction block's code (`CW` / `CCW`, or the role's word). Everywhere
   else in the game (line window, map, vehicle names) that text is what shows.
2. Our own `.tga` arrows (clockwise and counterclockwise, @2x), drawn from scratch. Nothing is
   copied from Visual Auto Namer or Line Roles.
3. A Line Manager row wrapper: where the name holds the Direction code as its own piece
   (bounded by separators or the ends), draw the name as text + icon + text.
   - A setting "Show Direction as an arrow in the Line Manager" (On by default).
4. **Works with Line Manager Stats** (Seb's own mod, `kesso247_line_manager_stats`):
   - Line Manager Stats installs early (order -999999999) and wraps `ReplaceRecipe` so later
     replacements of the row chain onto its row. Our wrapper must chain the same way: call the
     recipe that was there before us and change only the name cell, never rebuild the row.
   - Same for UI Overhaul and Visual Auto Namer: if another mod has already replaced the name
     cell, leave it alone and log one line.
   - If anything fails, fall back to the row as it was (pcall, hooks first).
5. Tests: specs for finding the code piece in a name; in game, all four combinations of Line
   Manager Stats and Visual Auto Namer on and off, in the Argentina save.
