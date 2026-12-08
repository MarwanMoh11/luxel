#!/usr/bin/env python3
"""The night look for the bosses without hand care (D4C N4, 2026-12-04; docs/fullgame/compete/work/D4C_N4.md).

The Clockwork Valet and the Chandelier are redrawn in their generators. Every other boss sheet in luxel/art/bosses is
re-coloured frame by frame with N1's shared foe rule (tools/epic/night_theme.py: auto_cfg + night_frame, read only), so
bosses and foes agree: the body drops into the dark end of the palette (LUT picked by how bright the day sheet is), tiny
bright clusters (eye glints, a held glow) stay lit, lone pixels inside a shape are merged, one cool rim on the lit edge.
Only colours change: every pixel keeps its alpha, so silhouettes, hurt shapes (luxel/art/hurt) and fight numbers can't
move, and the JSON is untouched.

Repeatable: the first run copies each day sheet to docs/fullgame/compete/work/d4c_n4/day/ and every run reads from there.

  uv run --no-project --with pillow python tools/epic/creatures/boss_night_remap.py [ids...|all] [--contact out.png]
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
sys.path.insert(0, str(HERE.parent))
import night_theme as NT  # noqa: E402  (N1's; read only)
from creature import assert_palette_clean  # noqa: E402

BOSSES = REPO / "luxel" / "art" / "bosses"
DAY = REPO / "docs" / "fullgame" / "compete" / "work" / "d4c_n4" / "day"
HAND = ("clockwork_valet", "chandelier")   # redrawn in their own generators
BELL_ISLE = ["bellkeeper", "bell_warden", "brass_metronome", "sexton", "toll_hound", "silent_bell"]


def all_ids() -> list[str]:
    out = []
    for jp in sorted(BOSSES.glob("*.json")):
        k = jp.stem
        if k.startswith(HAND) or k.endswith("_impact"):
            continue
        out.append(k)
    return out


def remap(kind: str) -> None:
    if kind.startswith(HAND) or kind in NT.HAND_DRAWN:  # D9 INTEGRATE: never remap a hand-drawn boss sheet, even by name
        raise SystemExit(f"boss_night_remap: {kind} is hand-drawn (its own generator); not remapped")
    jp = BOSSES / f"{kind}.json"
    j = json.loads(jp.read_text())
    png = BOSSES / j.get("sheet", f"{kind}.png")
    DAY.mkdir(parents=True, exist_ok=True)
    day_png = DAY / png.name
    if not day_png.exists():
        shutil.copy2(png, day_png)
    cfg = NT.auto_cfg(day_png, kind)
    day = Image.open(day_png).convert("RGBA")
    out = Image.new("RGBA", day.size, (0, 0, 0, 0))
    done: set[tuple[int, int]] = set()
    for a in j["animations"].values():
        fw, fh = a.get("frame", j["frame"])
        ay = a.get("anchor", j["anchor"])[1]
        for dd in a["dirs"].values():
            rects = dd.get("rects") or [[i * fw, dd["row"] * fh, fw, fh] for i in range(dd["frames"])]
            for x, y, w, h in rects:
                if (x, y) in done:
                    continue
                done.add((x, y))
                out.alpha_composite(NT.night_frame(day.crop((x, y, x + w, y + h)), anchor_y=ay, **cfg), (x, y))
    # anything outside the listed rects (none expected) is kept as it was
    assert_palette_clean(out, kind)
    a_day, a_out = day.getchannel("A"), out.getchannel("A")
    assert a_day.tobytes() == a_out.tobytes() or len(done) == 0, f"{kind}: alpha changed (silhouette moved)"
    out.save(png)
    print(f"[night] {kind}: lut={cfg.get('lut')} frames={len(done)}")


def contact(ids: list[str], out: Path, scale: int = 2, cols: int = 6) -> None:
    """Each boss: day | night, the routine front frame on the manor parquet, 2x."""
    floor = Image.open(REPO / "luxel" / "art" / "islands" / "1" / "manor_r1_ground.png").convert("RGBA")
    cells = []
    for k in ids:
        j = json.loads((BOSSES / f"{k}.json").read_text())
        a = j["animations"].get("routine") or next(iter(j["animations"].values()))
        dd = a["dirs"].get("front") or next(iter(a["dirs"].values()))
        fw, fh = a.get("frame", j["frame"])
        x, y, w, h = (dd.get("rects") or [[0, dd["row"] * fh, fw, fh]])[0]
        pair = Image.new("RGBA", (w * 2 + 2, h), (24, 22, 36, 255))
        for i, src in enumerate((DAY / f"{k}.png", BOSSES / f"{k}.png")):
            bg = floor.crop((200, 120, 200 + w, 120 + h))
            bg.alpha_composite(Image.open(src).convert("RGBA").crop((x, y, x + w, y + h)))
            pair.alpha_composite(bg, (i * (w + 2), 0))
        cells.append(pair.resize((pair.width * scale, pair.height * scale), Image.NEAREST))
    cw = max(c.width for c in cells) + 8
    ch = max(c.height for c in cells) + 8
    rows = (len(cells) + cols - 1) // cols
    sheet = Image.new("RGBA", (cw * min(cols, len(cells)), ch * rows), (24, 22, 36, 255))
    for i, c in enumerate(cells):
        sheet.alpha_composite(c, ((i % cols) * cw + 4, (i // cols) * ch + 4))
    sheet.save(out)
    print(f"wrote {out} ({len(cells)} bosses)")


if __name__ == "__main__":
    args = sys.argv[1:]
    out_c = None
    if "--contact" in args:
        i = args.index("--contact")
        out_c = Path(args[i + 1])
        args = args[:i] + args[i + 2:]
    ids = all_ids() if (not args or args == ["all"]) else (BELL_ISLE if args == ["bell_isle"] else args)
    for k in ids:
        remap(k)
    if out_c is not None:
        contact(ids, out_c)
