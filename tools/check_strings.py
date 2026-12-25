#!/usr/bin/env python3
"""Checks the mod's translations (dev only, not shipped).

Collects every _("...") and tr("...") literal in the mod's Lua files, the English texts of the block,
role, type and color tables (name, help, detect, empty, label, tooltip fields and option choices), and every
param name, tooltip and value in mod.json, and reports each one that a locale of strings.json lacks. Also checks that every
translation keeps the {placeholders} of its key, and that the mod's text files are UTF-8 without BOM.
Exits 0 and prints OK when all is well.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
MOD = ROOT / "src" / "kesso247_line_name_studio"
sys.path.insert(0, str(ROOT / "tools" / "i18n"))
from partial import EN as _ROLE_TEXTS  # noqa: E402
PARTIAL_KEYS = set(_ROLE_TEXTS) | {"LNS_LANGUAGE_CODE", "LNS_LANGUAGE_NAME"}
FULL = {"en", "es"}  # the other locales carry only the language keys and the roles
LOCALES = ["en", "de", "fr", "it", "es", "nl", "ja", "ko", "pl", "pt_BR", "ru", "zh_CN", "zh_TW"]
# The game's own texts: translated by the game in every locale (base/strings/<locale>/LC_MESSAGES/
# base.mo, checked for build 40444).
GAME_STRINGS = set()
# fields of the data tables whose values are English keys the window translates
TABLE_FIELDS = re.compile(r'\b(?:name|help|detect|empty|label|tooltip)\s*=\s*"((?:[^"\\]|\\.)*)"')
CHOICE = re.compile(r'\{\s*(?:true|false|"[^"]*")\s*,\s*"((?:[^"\\]|\\.)*)"')
TABLE_FILES = {"blocks.lua", "roles.lua", "settings.lua", "tab_colors.lua", "studio.lua", "tab_short.lua", "tab_names.lua", "rules.lua"}
# texts in tables that aren't shown (ids, file names) and must not be asked for
NOT_TEXT = {"|", "1934", "34", "pax", "freight", "kesso247_line_name_studio", " | ", "key", "type", "cargo", "vehicle", "“"}
TEXT_SUFFIXES = {".lua", ".json", ".txt", ".md", ".html"}

LITERAL = re.compile(r'(?:(?<![\w.])(?:_|tr)|i18n\.tr)\(\s*"((?:[^"\\]|\\.)*)"\s*[,)]')
PLACEHOLDER = re.compile(r"\{\w+\}")


def own_keys():
    keys = []
    def unescape(raw):
        return raw.replace('\\"', '"').replace("\\n", "\n")
    for path in sorted(MOD.rglob("*.lua")):
        if path.name.endswith(".css.lua"):
            continue
        src = path.read_text(encoding="utf-8")
        for match in LITERAL.finditer(src):
            keys.append(unescape(match.group(1)))
        if path.name in TABLE_FILES:
            for rx in (TABLE_FIELDS, CHOICE):
                for match in rx.finditer(src):
                    keys.append(unescape(match.group(1)))
    mod = json.loads((MOD / "mod.json").read_text(encoding="utf-8"))
    for param in mod.get("params") or []:
        keys += [param["name"], param["tooltip"]] + list(param.get("values") or [])
    seen, result = set(), []
    for key in keys:
        if key not in seen and key not in GAME_STRINGS and key not in NOT_TEXT and key.strip():
            seen.add(key)
            result.append(key)
    return result


def main():
    problems = []
    for path in sorted(MOD.rglob("*")):
        if path.is_file() and path.suffix in TEXT_SUFFIXES:
            data = path.read_bytes()
            if data.startswith(b"\xef\xbb\xbf"):
                problems.append(f"{path.relative_to(ROOT)}: starts with a BOM")
            try:
                data.decode("utf-8")
            except UnicodeDecodeError as err:
                problems.append(f"{path.relative_to(ROOT)}: not UTF-8 ({err})")
    strings = json.loads((MOD / "strings.json").read_text(encoding="utf-8"))
    keys = own_keys()
    for locale in LOCALES:
        table = strings.get(locale)
        if table is None:
            problems.append(f"{locale}: locale missing")
            continue
        need = keys if locale in FULL else [k for k in keys if k in PARTIAL_KEYS]
        missing = [k for k in need if k not in table]
        for key in missing:
            problems.append(f"{locale}: missing {key!r}")
        for key in keys:
            value = table.get(key)
            if value is not None and sorted(PLACEHOLDER.findall(value)) != sorted(PLACEHOLDER.findall(key)):
                problems.append(f"{locale}: placeholders differ in {key!r} -> {value!r}")
            if value is not None and not value.strip():
                problems.append(f"{locale}: empty translation of {key!r}")
    unused = sorted(set(strings.get("en", {})) - set(keys))
    for key in unused:
        problems.append(f"en: unused key {key!r}")
    extra = sorted(set(strings) - set(LOCALES))
    for locale in extra:
        problems.append(f"{locale}: not a game locale")
    if problems:
        print("\n".join(problems))
        print(f"{len(problems)} problem(s), {len(keys)} own keys")
        return 1
    print(f"OK ({len(keys)} own keys, {len(LOCALES)} locales)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
