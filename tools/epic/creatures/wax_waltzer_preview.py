#!/usr/bin/env python3
"""Previews for the wax waltzers (D4J): every animation at 4x on the ballroom floor (lit and at night), the game-size
lineup beside Wick, the chandelet and the Doorman, and a motion GIF. Night maths: chandelier_preview.darken.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/wax_waltzer_preview.py [sheet|gif|concept] [out_dir]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import chandelier_preview as V  # noqa: E402
import wax_waltzer as WW  # noqa: E402
from wax_waltzer_parts import draw  # noqa: E402

ROOT = V.ROOT
OUT = ROOT / "docs/fullgame/compete/work/d4j/chandelier"
WICK = ROOT / "luxel/art/wick/wick.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
CHANDELET = ROOT / "luxel/art/enemies/chandelet.png"
SPOT = (200, 236)   # open dance floor south-west of the rose


def frames_of(name: str, d: str):
    fn = dict((a, f) for a, _, f in WW.ANIMS)[name]
    ms, poses = fn(d)
    return ms, [draw(p)[0] for p in poses]


def sheet(out: Path) -> None:
    rows = []
    for name, _, _ in WW.ANIMS:
        for mode in ("lit", "night"):
            cells = []
            for d in WW.DIRS:
                ms, frs = frames_of(name, d)
                for i, fr in enumerate(frs):
                    sc = V.scene([(fr, (20, 32), (WW.AX, WW.AY))], mode, w=40, h=36, at=SPOT, wick_at=(-10, 30))
                    cells.append(V.up(sc, 4))
            rows.append(V.label(V.row(cells, gap=2), f"{name} ({mode}) front | back | side", (4, 2)))
    o = V.col(rows, gap=4)
    out.mkdir(parents=True, exist_ok=True)
    o.convert("RGB").save(out / "waltzer_all_4x.png")
    print("->", out / "waltzer_all_4x.png", o.size)


def lineup(out: Path) -> None:
    """Game size: Wick, the chandelet, the waltzers (front, side, back, tell, twirl), the Doorman, lit and at night."""
    def f(path, anim, d, i=0):
        return V.frame_of(path, anim, d, i)
    tr = []
    for mode in ("lit", "night"):
        wk = f(WICK, "idle" if "idle" in json.load(open(WICK.with_suffix(".json")))["animations"] else "routine", "front")
        sp = [(wk[0], (16, 70), wk[1]), (f(CHANDELET, "routine", "side")[0], (40, 70), f(CHANDELET, "routine", "side")[1])]
        for k, (a, d, i) in enumerate((("routine", "front", 0), ("routine", "side", 0), ("routine", "back", 0),
                                       ("tell", "side", 3), ("commit", "front", 1), ("recover", "front", 1))):
            fr = frames_of(a, d)[1][i]
            sp.append((fr, (72 + k * 30, 70), (WW.AX, WW.AY)))
        fg = f(FROG, "routine", "side")
        sp.append((fg[0], (262, 70), fg[1]))
        sc = V.scene(sp, mode, w=290, h=80, at=(272, 200), wick_at=(16, 68))
        tr.append(V.row([sc, V.up(sc, 3)], gap=6))
    o = V.col(tr, gap=6)
    out.mkdir(parents=True, exist_ok=True)
    o.convert("RGB").save(out / "waltzer_lineup.png")
    print("->", out / "waltzer_lineup.png", o.size)


def gif(out: Path) -> None:
    seq = []
    for a, d, reps in (("rise", "front", 1), ("routine", "front", 2), ("tic", "side", 1), ("routine", "side", 1),
                       ("tell", "side", 1), ("commit", "side", 4), ("recover", "side", 2), ("melt", "side", 1)):
        ms, frs = frames_of(a, d)
        for _ in range(reps):
            for fr, m in zip(frs, ms):
                seq.append((fr, m))
    ims, durs = [], []
    for fr, m in seq:
        sc = V.scene([(fr, (32, 40), (WW.AX, WW.AY))], "lit", w=64, h=48, at=SPOT, wick_at=(-10, 40))
        ims.append(V.up(sc, 5).convert("RGB").convert("P", palette=Image.ADAPTIVE, colors=255))
        durs.append(int(m))
    out.mkdir(parents=True, exist_ok=True)
    ims[0].save(out / "waltzer.gif", save_all=True, append_images=ims[1:], duration=durs, loop=0, disposal=2)
    print("->", out / "waltzer.gif", len(ims))


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "sheet"
    o = Path(sys.argv[2]) if len(sys.argv) > 2 else OUT
    {"sheet": sheet, "lineup": lineup, "gif": gif}[cmd](o)
