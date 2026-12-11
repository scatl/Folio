# -*- coding: utf-8 -*-
"""Fail if t()/folioT() named args miss pack placeholders.

Run: python agent-tools/_check_i18n_placeholders.py
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACK = ROOT / "Folio-Server/common/src/main/resources/i18n/zh-CN.json"

WEB_CALL = re.compile(
    r"""(?<![A-Za-z0-9_])t\(\s*['\"]([^'\"]+)['\"]\s*,\s*\{([^}]*)\}"""
)
DART_CALL = re.compile(
    r"""(?:folioT\([^,]+,\s*|folioTranslate\()\s*['\"]([^'\"]+)['\"]\s*,\s*\{([^}]*)\}"""
)
PLACEHOLDER = re.compile(r"\{([A-Za-z_][A-Za-z0-9_]*)\}")
ARG = re.compile(r"""(?:['\"]([A-Za-z_][A-Za-z0-9_]*)['\"]|([A-Za-z_][A-Za-z0-9_]*))\s*:""")
SHORTHAND = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


def flatten(obj, prefix=""):
    out = {}
    if isinstance(obj, dict):
        for k, v in obj.items():
            path = f"{prefix}.{k}" if prefix else k
            if isinstance(v, dict):
                out.update(flatten(v, path))
            else:
                out[path] = v
    return out


def given_args(body: str) -> set[str]:
    found = {a or b for a, b in ARG.findall(body) if a or b}
    for part in body.split(","):
        token = part.strip()
        if token and ":" not in token and SHORTHAND.fullmatch(token):
            found.add(token)
    return found


def scan(paths: list[Path], pattern: re.Pattern[str], flat: dict[str, str]):
    issues = []
    for path in paths:
        text = path.read_text(encoding="utf-8")
        rel = str(path.relative_to(ROOT)).replace("\\", "/")
        for match in pattern.finditer(text):
            key, body = match.group(1), match.group(2)
            tmpl = flat.get(key)
            if not isinstance(tmpl, str):
                continue
            needed = set(PLACEHOLDER.findall(tmpl))
            if not needed:
                continue
            given = given_args(body)
            missing = needed - given
            if missing:
                issues.append((rel, key, sorted(missing), sorted(given), tmpl))
    return issues


def main() -> int:
    flat = flatten(json.loads(PACK.read_text(encoding="utf-8")))
    web_files = list((ROOT / "Folio-Web/src").rglob("*.vue")) + list(
        (ROOT / "Folio-Web/src").rglob("*.ts")
    )
    dart_files = [
        p
        for p in (ROOT / "Folio-Client/lib").rglob("*.dart")
        if "i18n/packs" not in str(p).replace("\\", "/")
    ]
    web = scan(web_files, WEB_CALL, flat)
    dart = scan(dart_files, DART_CALL, flat)
    print(f"web placeholder mismatches: {len(web)}")
    for item in web:
        print(f"  {item[0]}")
        print(f"    {item[1]}: need {item[2]}, got {item[3]} | {item[4]!r}")
    print(f"client placeholder mismatches: {len(dart)}")
    for item in dart:
        print(f"  {item[0]}")
        print(f"    {item[1]}: need {item[2]}, got {item[3]} | {item[4]!r}")
    return 1 if web or dart else 0


if __name__ == "__main__":
    sys.exit(main())
