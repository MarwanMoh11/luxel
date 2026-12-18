"""Wick for the finale's beam clash (BEAM2, 2026-12-18): one row appended to luxel/art/wick/wick.png.

  clash_hold (6)   seen from behind, both arms straight up holding the super lantern by its handle over his head,
                   moth wings beating behind him (the lantern and its bail are drawn by the game, ABOVE his hands:
                   luxel/finale/sky/beam_clash.gd LAMP / CAP, never over his sprite)

Built from his own frames: the `brace` back pose (arms up on the chain, the chain above his hands erased) over the
`fly` back pose (its beating wings), shifted a pixel so the wings sit at his shoulders. 44 x 40 frames, anchor
(22, 36). The same frames fill front / back / side (only the back is used: he faces the Keeper). Every existing row
is copied untouched, so every old frame stays byte-identical. Re-running replaces only this row (and drops the rows
below it: then run wick_side.py and wick_wings.py again). The back pads are cleared (wick_wings.pads_open): they are
the wings, open behind him.

Run from the repo root:  uv run --no-project --with pillow python tools/epic/creatures/wick_clash.py
"""
from __future__ import annotations

import json
from pathlib import Path

import sys

from PIL import Image

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

ROOT = Path(__file__).resolve().parents[3]
PNG = ROOT / "luxel/art/wick/wick.png"
JSON = ROOT / "luxel/art/wick/wick.json"
FW, FH = 44, 40
ANIM = "clash_hold"
HAND_Y = 14  # the hands' top row in the brace back frames: everything above it is the old chain


def frames(sheet: Image.Image, anims: dict, anim: str) -> list:
    return [sheet.crop((r[0], r[1], r[0] + r[2], r[1] + r[3])) for r in anims[anim]["dirs"]["back"]["rects"]]


def main() -> None:
    meta = json.loads(JSON.read_text())
    anims = meta["animations"]
    sheet = Image.open(PNG).convert("RGBA")
    row0 = anims[ANIM]["dirs"]["front"]["row"] if ANIM in anims else sheet.height // FH
    keep = sheet.crop((0, 0, sheet.width, row0 * FH))
    brace = frames(sheet, anims, "brace")
    fly = frames(sheet, anims, "fly")
    out_frames = []
    for i in range(6):
        import wick_wings  # the pads on his back are the wings: open in flight (Marwan 2026-12-18)
        b = wick_wings.pads_open(brace[i % len(brace)])
        px = b.load()
        for y in range(HAND_Y):                       # the chain above his hands
            for x in range(FW):
                px[x, y] = (0, 0, 0, 0)
        f = Image.new("RGBA", (FW, FH))
        f.alpha_composite(fly[i % len(fly)], (0, 1))  # wings at his shoulders, behind him
        f.alpha_composite(b)
        out_frames.append(f)
    new = Image.new("RGBA", (sheet.width, (row0 + 3) * FH))
    new.alpha_composite(keep)
    dirs = {}
    for d, di in (("front", 0), ("back", 1), ("side", 2)):
        rects = []
        for i, f in enumerate(out_frames):
            new.alpha_composite(f, (i * FW, (row0 + di) * FH))
            rects.append([i * FW, (row0 + di) * FH, FW, FH])
        dirs[d] = {"row": row0 + di, "frames": 6, "ms": [60.0] * 6, "rects": rects,
                   "emit": [[0.5, float(HAND_Y - 36)]] * 6}
    anims[ANIM] = {"loop": True, "frame": [FW, FH], "anchor": [22, 36], "dirs": dirs}
    meta["sheet_size"] = [new.width, new.height]
    new.save(PNG)
    JSON.write_text(json.dumps(meta, indent=1))
    print("clash_hold rows", row0, "-", row0 + 2, "sheet", new.size)


if __name__ == "__main__":
    main()
