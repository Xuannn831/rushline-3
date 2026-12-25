#!/usr/bin/env python3
"""Rebuild the subsetted CJK UI font rush/assets/ui.otf from NotoSansCJK-Regular.ttc.

Scans all .gd files under rush/ for every character used in code and UI strings,
adds printable ASCII and common CJK/racing punctuation & symbols, subsets
Noto Sans CJK SC (TTC index 2) using fontTools.subset, and verifies 100%
character coverage in the resulting OTF cmap.
"""

from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path

DEFAULT_FONT = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
DEFAULT_OUTPUT = "rush/assets/ui.otf"
DEFAULT_SCAN_DIR = "rush"
DEFAULT_FONT_NUMBER = 2  # Noto Sans CJK SC

EXTRA_CHARS = (
    # Printable ASCII 0x20..0x7E
    "".join(chr(c) for c in range(0x20, 0x7F))
    # Common CJK punctuation, symbols & HUD icons
    + "，。、；：？！“”‘’（）【】《》「」『』—…·•×÷±°‰℃"
    + "→←↑↓★☆▲▼◆◇●○■□▶◀"
    + "＋－／％：，．！？　"
)


def collect_chars(scan_dir: Path) -> tuple[set[str], set[str], list[Path]]:
    gd_files = sorted(scan_dir.rglob("*.gd"))
    all_gd_chars: set[str] = set()
    non_ascii_gd: set[str] = set()
    for path in gd_files:
        text = path.read_text(encoding="utf-8")
        for ch in text:
            if ch in ("\n", "\r", "\t"):
                continue
            all_gd_chars.add(ch)
            if ord(ch) >= 0x80:
                non_ascii_gd.add(ch)
    return all_gd_chars, non_ascii_gd, gd_files


def main() -> int:
    parser = argparse.ArgumentParser(description="Subset Noto Sans CJK SC for Rushline 3 UI.")
    parser.add_argument("--source", default=DEFAULT_FONT, help="Path to NotoSansCJK-Regular.ttc")
    parser.add_argument("--output", default=DEFAULT_OUTPUT, help="Output OTF file path")
    parser.add_argument("--scan-dir", default=DEFAULT_SCAN_DIR, help="Directory of .gd files to scan")
    parser.add_argument("--font-number", type=int, default=DEFAULT_FONT_NUMBER, help="TTC font index (2 = SC)")
    args = parser.parse_args()

    from fontTools import subset
    from fontTools.ttLib import TTCollection, TTFont

    repo_root = Path(__file__).resolve().parent.parent
    scan_dir = Path(args.scan_dir)
    if not scan_dir.is_absolute():
        scan_dir = repo_root / scan_dir
    out_path = Path(args.output)
    if not out_path.is_absolute():
        out_path = repo_root / out_path
    src_path = Path(args.source)

    if not src_path.is_file():
        print(f"ERROR: Source font not found: {src_path}", file=sys.stderr)
        return 1

    # Verify TTC index matches Noto Sans CJK SC
    ttc = TTCollection(str(src_path))
    if args.font_number < 0 or args.font_number >= len(ttc.fonts):
        print(f"ERROR: Invalid font-number {args.font_number} (TTC has {len(ttc.fonts)} fonts)", file=sys.stderr)
        return 1
    chosen_font = ttc.fonts[args.font_number]
    chosen_name = chosen_font["name"].getDebugName(4) or ""
    src_cmap = chosen_font.getBestCmap()
    print(f"Source font [{args.font_number}]: {chosen_name} ({len(src_cmap)} cmap entries)")

    gd_chars, non_ascii_gd, gd_files = collect_chars(scan_dir)
    target_chars = set(gd_chars) | set(EXTRA_CHARS)

    # Filter to codepoints present in source font, reporting any missing non-ASCII from .gd
    missing_in_src = sorted(ch for ch in non_ascii_gd if ord(ch) not in src_cmap)
    if missing_in_src:
        print(
            "WARNING: Characters in rush/*.gd missing from source font: "
            + "".join(missing_in_src),
            file=sys.stderr,
        )

    unicodes = sorted(ord(ch) for ch in target_chars if ord(ch) in src_cmap)
    unicodes_arg = ",".join(f"U+{cp:04X}" for cp in unicodes)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    subset_args = [
        str(src_path),
        f"--font-number={args.font_number}",
        f"--unicodes={unicodes_arg}",
        f"--output-file={out_path}",
        "--layout-features=*",
        "--notdef-glyph",
        "--notdef-outline",
        "--recommended-glyphs",
        "--no-hinting",
    ]
    subset.main(subset_args)

    # Verify 100% coverage of all non-ASCII chars from rush/*.gd in output OTF
    out_font = TTFont(str(out_path))
    out_cmap = out_font.getBestCmap()
    missing_out = sorted(ch for ch in non_ascii_gd if ord(ch) not in out_cmap)
    missing_ascii = sorted(ch for ch in (chr(c) for c in range(0x20, 0x7F)) if ord(ch) not in out_cmap)

    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"Scanned {len(gd_files)} .gd files in {scan_dir}")
    print(f"Output: {out_path} ({size_kb:.1f} KiB, {len(out_font.getGlyphOrder())} glyphs, {len(out_cmap)} cmap chars)")
    print(f"Non-ASCII chars in rush/*.gd: {len(non_ascii_gd)} total, {len(non_ascii_gd) - len(missing_out)} covered")
    if missing_out:
        print("ERROR: Missing non-ASCII glyphs in output: " + "".join(missing_out), file=sys.stderr)
        return 2
    if missing_ascii:
        print("ERROR: Missing ASCII glyphs in output: " + "".join(missing_ascii), file=sys.stderr)
        return 2
    print("VERIFIED: 100% of ASCII and rush/*.gd non-ASCII characters present in ui.otf cmap.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
