# Mod images

`tools/mod_images.py` builds the cards in `src/kesso247_line_name_studio/_metadata/` (Pillow, dev
only). Same look as Line Manager Stats and Warehouse Transfer. A missing shot shows as a dark
placeholder with its file name.

| Card | Title | Views (names in `SHOTS`) |
| --- | --- | --- |
| `0.png`, `1.png` | Line Name Studio (cover) | `studio`, `manager` |
| `2.png` | Line names | `studio`; tiles `roles`, `blocks`, `preview` |
| `3.png` | Short names | `short` |
| `4.png` | Vehicles and colors | `vehicles`; below it `colors` |
| `5.png` | Your lines, your call | `settings`; below it `panel` |

`roles`, `blocks` and `preview` are crops of `studio.png`, not separate shots.

## Shots (Argentina save, English, medium font, taken 2026-12-21)

In `assets/screenshots/` (local only, git ignores it). The crops are in `SHOTS`, in each shot's own pixels, so a new shot needs
a new crop.

1. `manager.png`: the Line Manager with renamed lines. Only the names are used: the cargo icons and
   the numbers in these rows come from other mods.
2. `studio.png`: Line names tab, LC Local, with changes in the preview.
3. `short.png`: Short names tab, Roles.
4. `vehicles.png`: Vehicle names tab, switched on, with Year in the pattern.
5. `colors.png`: Colors tab, By role.
6. `settings.png`: Settings tab.
7. `panel.png`: a line's window. The crop starts below the color bar, which did not match the
   line's role color in this shot.

Rebuild with `python3 tools/mod_images.py`.
