# Mod images

`tools/mod_images.py` builds the cards in `src/kesso247_line_name_studio/_metadata/` (Pillow, dev
only). Same look as Line Insights and Warehouse Transfer. A missing shot shows as a dark
placeholder with its file name.

| Card | Title | Views (names in `SHOTS`) |
| --- | --- | --- |
| `0.png`, `1.png` | Line Name Studio (cover) | `studio`, `names` |
| `2.png` | Line names | `studio`; tiles `blocks`, `via`, `preview` |
| `3.png` | Your own roles and rules | `rule`; below it `rulelist` |
| `4.png` | Arrows and long names | `manager`; below it `switches` |
| `5.png` | Roles and names | `short` |
| `6.png` | Vehicles and colors | `vehicles`; below it `colors` |
| `7.png` | The line window | `panel`; below it `nickname` |

`names` and `nickname` are crops of `own_role.png`, `rule` and `rulelist` of `rules.png`,
`blocks` of `studio.png`, `manager` of `manager.png`, `switches` of `settings.png`.

## Shots (Argentina save, English, medium font)

In `assets/screenshots/`. The crops are in `SHOTS`, in each shot's own pixels, so a new shot needs
a new crop. Taken 2026-12-23 on the v1.2.0 build, unless it says otherwise.

1. `manager.png`: the Line Manager with arrows. Only the names are used: the icons beside them come
   from other mods. The crop stops above LC-B-004, which stood one space further right in this shot.
2. `studio.png`: Line names tab, SW Subway, with the Nickname block. Taken 2026-12-25 on the v2.0.0 build.
   The crop leaves out the preview, which says "no change" for every line.
3. `preview.png`: the preview from the shot of 2026-12-21 (LC Local). It looks the same in v1.2.0.
4. `short.png`: Roles and names tab (Short names until 2.1), Roles, with the own role SW Subway. Taken 2026-12-25 on the v2.0.0 build.
5. `vehicles.png`: Vehicle names tab, switched on, with Year in the pattern. Taken 2026-12-21, with
   the older buttons.
6. `colors.png`: Colors tab, By role. Taken 2026-12-21, with the older buttons.
7. `settings.png`: Settings tab.
8. `panel.png`: a Subway line's window with a nickname. Taken 2026-12-25 on the v2.0.0 build.
9. `rules.png`: Roles and names tab (Short names until 2.1), Rules, with the rule for Subway. Same day and build.
10. `own_role.png`: the Line Manager with the Subway lines. Same day and build. Only the names are used,
    and the crop stops before the tooltip on the right.
11. `via.png`: the Line Manager with IC-R-003, whose pattern has the Via block. Same day and build. Only the
    name is used.

Rebuild with `python3 tools/mod_images.py`.
