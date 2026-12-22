#!/usr/bin/env python3
"""Writes src/<mod>/strings.json from tools/i18n/<locale>.py (dev only, not shipped).

English is the key itself. A full locale file (es.py) covers every key; the other game languages
get the language code, language name and roles from partial.py and fall back to English.
"""
import importlib.util
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import check_strings  # noqa: E402
sys.path.insert(0, str(ROOT / "tools" / "i18n"))
import partial  # noqa: E402

OUT = check_strings.MOD / "strings.json"
LANG_NAMES = {"en": "English"}


def load(locale):
    path = ROOT / "tools" / "i18n" / f"{locale}.py"
    if not path.exists():
        return partial.table(locale)
    spec = importlib.util.spec_from_file_location(locale, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module.T


def main():
    keys = check_strings.own_keys()
    result = {}
    for locale in check_strings.LOCALES:
        if locale == "en":
            table = {k: k for k in keys}
            table["LNS_LANGUAGE_CODE"] = "en"
            table["LNS_LANGUAGE_NAME"] = "English"
        else:
            source = load(locale)
            if source is None:
                continue
            table = {k: source[k] for k in keys if k in source}
        result[locale] = table
    OUT.write_text(json.dumps(result, ensure_ascii=False, indent=4) + "\n", encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)}: {', '.join(result)}")


if __name__ == "__main__":
    main()
