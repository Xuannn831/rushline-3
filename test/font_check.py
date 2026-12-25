#!/usr/bin/env python3
"""Verify 100% font glyph coverage for Rushline 3 Evolution.

Checks:
1. Every non-ASCII character appearing in rush/*.gd exists in rush/assets/ui.otf.
2. Every printable ASCII character (0x20..0x7E) exists in rush/assets/ui.otf.
3. Every string literal rendered via display.ttf (D) or body.ttf (B) in rush/hud.gd
   exists in that font's cmap.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

FALLBACK_FONTTOOLS = (
    "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/"
    "5784607b-a261-443f-b563-fe8f21e5fa58/scratch/tools/fonttools/Lib"
)


def _import_ttfont():
    try:
        from fontTools.ttLib import TTFont
        return TTFont
    except ImportError:
        if Path(FALLBACK_FONTTOOLS).is_dir() and FALLBACK_FONTTOOLS not in sys.path:
            sys.path.insert(0, FALLBACK_FONTTOOLS)
        from fontTools.ttLib import TTFont
        return TTFont


def main() -> int:
    TTFont = _import_ttfont()
    repo_root = Path(__file__).resolve().parent.parent
    rush_dir = repo_root / "rush"
    ui_font_path = rush_dir / "assets" / "ui.otf"
    display_font_path = rush_dir / "assets" / "display.ttf"
    body_font_path = rush_dir / "assets" / "body.ttf"

    for fp in (ui_font_path, display_font_path, body_font_path):
        if not fp.is_file():
            print(f"FAIL: missing font file {fp}", file=sys.stderr)
            return 1

    ui_cmap = TTFont(str(ui_font_path)).getBestCmap() or {}
    d_cmap = TTFont(str(display_font_path)).getBestCmap() or {}
    b_cmap = TTFont(str(body_font_path)).getBestCmap() or {}

    gd_files = sorted(rush_dir.rglob("*.gd"))
    if not gd_files:
        print(f"FAIL: no .gd files found in {rush_dir}", file=sys.stderr)
        return 1

    non_ascii: set[str] = set()
    for path in gd_files:
        for ch in path.read_text(encoding="utf-8"):
            if ord(ch) >= 0x80:
                non_ascii.add(ch)

    missing_non_ascii = sorted(ch for ch in non_ascii if ord(ch) not in ui_cmap)
    missing_ascii = sorted(
        chr(cp) for cp in range(0x20, 0x7F) if cp not in ui_cmap
    )

    fail = 0
    print(f"Scanned {len(gd_files)} GDScript files in {rush_dir}")
    print(f"ui.otf cmap entries: {len(ui_cmap)}")
    print(
        f"Non-ASCII chars in rush/*.gd: {len(non_ascii)} total, "
        f"{len(non_ascii) - len(missing_non_ascii)} covered"
    )

    if missing_non_ascii:
        print(
            "FAIL: Non-ASCII chars missing from ui.otf: "
            + "".join(missing_non_ascii),
            file=sys.stderr,
        )
        fail += 1
    else:
        print("OK: 100% of non-ASCII chars in rush/*.gd exist in rush/assets/ui.otf")

    if missing_ascii:
        print(
            "FAIL: Printable ASCII chars missing from ui.otf: "
            + "".join(missing_ascii),
            file=sys.stderr,
        )
        fail += 1
    else:
        print("OK: 100% of printable ASCII chars exist in rush/assets/ui.otf")

    # Verify Latin-font txt(..., D/B) string literals in hud.gd
    hud_path = rush_dir / "hud.gd"
    if hud_path.is_file():
        hud_missing = []
        for lineno, line in enumerate(
            hud_path.read_text(encoding="utf-8").splitlines(), 1
        ):
            m = re.search(r"txt\((.+)\)", line)
            if not m:
                continue
            args = m.group(1)
            font_tag = None
            if re.search(r",\s*D\b", args):
                font_tag = "D"
            elif re.search(r",\s*B\b", args):
                font_tag = "B"
            if font_tag is None:
                continue
            cmap = d_cmap if font_tag == "D" else b_cmap
            cleaned = re.sub(r'Color\("[^"]*"\)', "", args)
            for lit in re.findall(r'"([^"]*)"', cleaned):
                miss = [ch for ch in lit if ord(ch) not in cmap]
                if miss:
                    hud_missing.append((lineno, font_tag, lit, miss))
        if hud_missing:
            for lineno, font_tag, lit, miss in hud_missing:
                print(
                    f"FAIL: hud.gd:{lineno} font={font_tag} literal={lit!r} "
                    f"missing glyphs={miss}",
                    file=sys.stderr,
                )
            fail += 1
        else:
            print("OK: All display.ttf (D) and body.ttf (B) string literals in hud.gd covered")

    return 1 if fail else 0


if __name__ == "__main__":
    raise SystemExit(main())
