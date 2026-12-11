# -*- coding: utf-8 -*-
"""Fail if Web/Client/Server static i18n keys are missing from zh-CN pack.

Run: python agent-tools/_check_i18n_keys.py
"""
from __future__ import annotations

import json
import re
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACK = ROOT / "Folio-Server/common/src/main/resources/i18n/zh-CN.json"

WEB_PAT = re.compile(r"""(?<![A-Za-z0-9_])t\(\s*['\"]([^'\"]+)['\"]""")
DART_PAT = re.compile(
    r"""(?:folioT\([^,]+,\s*|folioTranslate\()\s*['\"]([^'\"]+)['\"]"""
)
# Message keys in Kotlin throws / Bean Validation / explicit message= assignments.
KT_PATS = [
    re.compile(
        r"""ResponseStatusException\([^"']*["']([a-z][A-Za-z0-9]*(?:\.[A-Za-z0-9]+)+)["']"""
    ),
    re.compile(
        r"""(?:IllegalArgumentException|IllegalStateException|ProviderException)\(\s*["']([a-z][A-Za-z0-9]*(?:\.[A-Za-z0-9]+)+)["']"""
    ),
    re.compile(
        r"""message\s*=\s*["']([a-z][A-Za-z0-9]*(?:\.[A-Za-z0-9]+)+)["']"""
    ),
]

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


def allowed(key: str) -> bool:
    # Dynamic interpolations (e.g. folioTranslate('geo.$key')).
    return "$" in key or "{" in key


def scan(paths: list[Path], patterns: list[re.Pattern[str]]) -> dict[str, set[str]]:
    hits: dict[str, set[str]] = defaultdict(set)
    for path in paths:
        text = path.read_text(encoding="utf-8")
        for pattern in patterns:
            for key in pattern.findall(text):
                if "." not in key or allowed(key):
                    continue
                hits[key].add(str(path.relative_to(ROOT)).replace("\\", "/"))
    return hits


def report(label: str, missing: list[str], hits: dict[str, set[str]]) -> None:
    print(f"{label}: {len(hits)} unique, missing {len(missing)}")
    for key in missing:
        files = ", ".join(sorted(hits[key])[:4])
        more = f" (+{len(hits[key]) - 4})" if len(hits[key]) > 4 else ""
        print(f"  MISSING {key}  <- {files}{more}")


def main() -> int:
    pack_root = json.loads(PACK.read_text(encoding="utf-8"))
    flat = flatten(pack_root)
    namespaces = set(pack_root.keys())
    web_files = list((ROOT / "Folio-Web/src").rglob("*.vue")) + list(
        (ROOT / "Folio-Web/src").rglob("*.ts")
    )
    dart_files = [
        p
        for p in (ROOT / "Folio-Client/lib").rglob("*.dart")
        if "i18n/packs" not in str(p).replace("\\", "/")
        and not p.name.endswith("keys.generated.dart")
    ]
    kt_files = [
        p
        for p in (ROOT / "Folio-Server").rglob("*.kt")
        if p.name != "I18nKeys.kt"
    ]

    web = scan(web_files, [WEB_PAT])
    dart = scan(dart_files, [DART_PAT])
    kotlin_raw = scan(kt_files, KT_PATS)
    # Keep only pack namespaces (drop package names etc. if any slip through).
    kotlin = {
        key: files
        for key, files in kotlin_raw.items()
        if key.split(".", 1)[0] in namespaces
    }

    missing_web = sorted(k for k in web if k not in flat and not allowed(k))
    missing_dart = sorted(k for k in dart if k not in flat and not allowed(k))
    missing_kt = sorted(k for k in kotlin if k not in flat and not allowed(k))

    print(f"pack keys: {len(flat)}")
    report("web", missing_web, web)
    report("client", missing_dart, dart)
    report("server", missing_kt, kotlin)

    if missing_web or missing_dart or missing_kt:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
