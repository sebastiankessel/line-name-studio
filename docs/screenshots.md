# Mod images

- `0.png` and `1.png`: the title card, without a screenshot:

  ```bash
  python3 ~/Development/kesso247-brand/title/make_title.py src/kesso247_line_name_studio/_metadata/0.png --title "Line Name|Studio" --summary "Name and color your lines with roles and patterns you click together."
  cp src/kesso247_line_name_studio/_metadata/0.png src/kesso247_line_name_studio/_metadata/1.png
  ```

- Feature cards (studio, Short names, line window) come after the first in-game test, from
  screenshots of the Argentina save (⌘⇧3, medium font). Keep source shots in `assets/screenshots/`.
