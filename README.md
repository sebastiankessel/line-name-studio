# Line Names

A Transport Fever 3 mod by Kesso247: name and color your lines by role, with patterns you
build from blocks and a live preview of your own lines.

Status: version 2.0.0 (revision 7), not uploaded yet; called Line Name Studio before. First uploaded to mod.io on 2026-12-21. See `docs/testing.md`.

## Layout

```
src/kesso247_line_name_studio/   the mod (folder name == modId)
  content/line_name_studio/      engine, roles, blocks, studio tabs, line window panel
docs/testing.md                  the in-game checklist
docs/screenshots.md              how the mod images are made
spec/                            specs (npm test): engine, model, game, package rules
tools/deploy.sh                  copy the mod into the staging area (--remove takes it out)
tools/build_strings.py           writes strings.json from tools/i18n/
tools/check_strings.py           checks strings.json against the texts in the code
tools/lua/                       spec runner on fengari
```

## Commands

- `npm install` once, then `npm test`.
- `python3 tools/build_strings.py && python3 tools/check_strings.py` after a text change.
- `tools/deploy.sh` stages the mod for the game.

## Languages

All 13 game languages. The texts are in `tools/i18n/<locale>.py`, with the English text as the key; all but
Spanish are translated with AI and share the role names in `partial.py`.

## Role codes

Each game language that uses the Latin or Cyrillic alphabet has its own two-letter codes
(`roles.lua`, `CODES`). Japanese, Korean and Chinese use the English codes. Players can change any
code, name or color on Short names → Roles; edits are kept per language.

## License

MIT, see `LICENSE`. The spec tooling comes from UI Overhaul by maxblan (MIT), see
`THIRD_PARTY_NOTICES.md`.
