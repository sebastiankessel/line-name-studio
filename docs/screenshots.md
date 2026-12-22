# Mod images

`tools/mod_images.py` builds the cards in `src/kesso247_line_name_studio/_metadata/` (Pillow, dev
only). Same look as Line Manager Stats and Warehouse Transfer. A missing shot shows as a dark
placeholder with its file name.

| Card | Title | Shots |
| --- | --- | --- |
| `0.png`, `1.png` | Line Name Studio (cover) | `studio.png`, `manager.png` |
| `2.png` | Line names | `studio.png`; tiles `roles.png`, `blocks.png`, `preview.png` |
| `3.png` | Short names | `short.png` |
| `4.png` | Vehicles and colors | `vehicles.png`; tile `colors.png` |
| `5.png` | Your lines, your call | `settings.png`; tile `panel.png` |

`roles.png`, `blocks.png` and `preview.png` are crops of the Line names shot, not separate shots.

## Shots to take (Argentina save, English, medium font, ⌘⇧3)

1. `manager.png`: the Line Manager with a long list of renamed lines.
2. `studio.png`: the studio, Line names tab, a passenger role selected, with changes in the preview.
3. `short.png`: Short names tab.
4. `vehicles.png`: Vehicle names tab, switched on, with Model and Year in the pattern.
5. `colors.png`: Colors tab, By role.
6. `settings.png`: Settings tab.
7. `panel.png`: a line's window, with the role chips and locks under the name.

Put them in `assets/screenshots/`, set each crop in `SHOTS`, and run `python3 tools/mod_images.py`.
