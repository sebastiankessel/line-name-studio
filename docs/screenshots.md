# Mod images

`tools/mod_images.py` builds the cards in `src/kesso247_line_name_studio/_metadata/` (Pillow, dev
only). Same look as Line Manager Stats and Warehouse Transfer. A missing shot shows as a dark
placeholder with its file name.

| Card | Title | Views (names in `SHOTS`) |
| --- | --- | --- |
| `0.png`, `1.png` | Line Name Studio (cover) | `studio`, `names` |
| `2.png` | Line names | `studio`; tiles `roles`, `blocks`, `preview` |
| `3.png` | Arrows and long names | `manager`; below it `switches` |
| `4.png` | Short names | `short` |
| `5.png` | Vehicles and colors | `vehicles`; below it `colors` |
| `6.png` | Roles and locks | `settings`; below it `panel` |

`names` and `manager` are crops of `manager.png`, `roles` and `blocks` of `studio.png`, `switches` of
`settings.png`.

## Shots (Argentina save, English, medium font)

In `assets/screenshots/`. The crops are in `SHOTS`, in each shot's own pixels, so a new shot needs
a new crop. Taken 2026-12-23 on the v1.2.0 build, unless it says otherwise.

1. `manager.png`: the Line Manager with arrows. Only the names are used: the icons beside them come
   from other mods. The crop stops above LC-B-004, which stood one space further right in this shot.
2. `studio.png`: Line names tab, RG Regional. The crop leaves out the preview, whose old names have a
   double dash from an earlier test pattern.
3. `preview.png`: the preview from the shot of 2026-12-21 (LC Local). It looks the same in v1.2.0.
4. `short.png`: Short names tab, Roles. Older than v1.3.0: the How the mod picks a role button is missing.
5. `vehicles.png`: Vehicle names tab, switched on, with Year in the pattern. Taken 2026-12-21, with
   the older buttons.
6. `colors.png`: Colors tab, By role. Taken 2026-12-21, with the older buttons.
7. `settings.png`: Settings tab.
8. `panel.png`: a line's window. The crop leaves out the name, an old one without its space.

Rebuild with `python3 tools/mod_images.py`.
