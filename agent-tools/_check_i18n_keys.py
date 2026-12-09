# -*- coding: utf-8 -*-
"""Report t()/folioT()/folioTranslate() keys missing from zh-CN pack."""
from __future__ import annotations

import json
import re
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACK = ROOT / "Folio-Server/common/src/main/resources/i18n/zh-CN.json"

WEB_PAT = re.compile(r"""(?<![A-Za-z0-9_])t\(\s*['\"]([^'\"]+)['\"]""")
DART_PAT = re.compile(
    r"""(?:folioT\([^,]+,\s*|folioTranslate\()\s*['\"]([^'\"]+)['\"]"""
)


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


def scan(paths: list[Path], pattern: re.Pattern[str]) -> dict[str, set[str]]:
    hits: dict[str, set[str]] = defaultdict(set)
    for path in paths:
        text = path.read_text(encoding="utf-8")
        for key in pattern.findall(text):
            if "." not in key:
                continue  # skip single-segment noise
            hits[key].add(str(path.relative_to(ROOT)).replace("\\", "/"))
    return hits


def main() -> None:
    flat = flatten(json.loads(PACK.read_text(encoding="utf-8")))
    web_files = list((ROOT / "Folio-Web/src").rglob("*.vue")) + list(
        (ROOT / "Folio-Web/src").rglob("*.ts")
    )
    dart_files = [
        p
        for p in (ROOT / "Folio-Client/lib").rglob("*.dart")
        if "i18n/packs" not in str(p).replace("\\", "/")
    ]
    web = scan(web_files, WEB_PAT)
    dart = scan(dart_files, DART_PAT)

    missing_web = sorted(k for k in web if k not in flat)
    missing_dart = sorted(k for k in dart if k not in flat)

    print(f"pack keys: {len(flat)}")
    print(f"web usages: {len(web)} unique, missing {len(missing_web)}")
    for k in missing_web:
        files = ", ".join(sorted(web[k])[:4])
        more = f" (+{len(web[k]) - 4})" if len(web[k]) > 4 else ""
        print(f"  WEB  {k}  <- {files}{more}")
    print(f"client usages: {len(dart)} unique, missing {len(missing_dart)}")
    for k in missing_dart:
        files = ", ".join(sorted(dart[k])[:4])
        more = f" (+{len(dart[k]) - 4})" if len(dart[k]) > 4 else ""
        print(f"  APP  {k}  <- {files}{more}")


if __name__ == "__main__":
    main()
