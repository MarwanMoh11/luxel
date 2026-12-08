#!/usr/bin/env python3
"""The Clockwork Valet's walk (D4H BOSSMOTION): stills and GIFs that play the sheet the way the game does.

The game picks the walk frame by distance travelled (luxel/bosses/clockwork_valet/valet_art.gd: one cycle is
clockwork_valet.WALK_PX px), so these previews move him across the workshop floor and pick frames the same way.
`before` plays the old sheet as the game did: `routine` on a 150 ms clock while he slid along (the glide).

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/valet_walk_preview.py OUT_DIR [SHEET] [BEFORE_SHEET]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_preview import frame_of, label, up  # noqa: E402
from valet_preview import BG, NEW, scene  # noqa: E402
import clockwork_valet as V  # noqa: E402

FPS = 30


def _frames(sheet: Path, anim: str, d: str) -> int:
    return len(json.load(open(sheet.with_suffix(".json")))["animations"][anim]["dirs"][d]["rects"])


def strip(sheet: Path, out: Path) -> None:
    """Every walk frame at 4x in the lantern's light: walk side / front / back, the sidestep, the lured walk."""
    rows = []
    for (a, d, t) in (("walk", "side", "WALK, SIDE (12 frames = 24 px of travel)"), ("walk", "front", "WALK, FRONT"),
                      ("walk", "back", "WALK, BACK"), ("step", "front", "SIDESTEP, FRONT (to screen right)"),
                      ("step", "side", "SIDESTEP, SIDE"), ("attend_walk", "side", "LURED WALK, SIDE (key warm)"),
                      ("walk_p2", "front", "PHASE 2 WALK, FRONT (eye hot)")):
        n = _frames(sheet, a, d)
        tiles = []
        for i in range(n):
            fr, anc = frame_of(sheet, a, d, i)
            tiles.append(up(scene([(fr, (30, 70), anc)], "lit", 60, 80), 4))
        w = sum(t.width for t in tiles) + 6 * (len(tiles) - 1)
        row = Image.new("RGBA", (w, tiles[0].height + 30), BG + (255,))
        label(row, t, (4, 6))
        x = 0
        for tl in tiles:
            row.alpha_composite(tl, (x, 30))
            x += tl.width + 6
        rows.append(row)
    W = max(r.width for r in rows)
    o = Image.new("RGBA", (W + 24, sum(r.height + 12 for r in rows) + 12), BG + (255,))
    y = 12
    for r in rows:
        o.alpha_composite(r, (12, y))
        y += r.height + 12
    o.save(out)
    print("[valet walk] strip ->", out, o.size)


def _plan(speed: float = 40.0) -> list:
    """(seconds, anim, dir, velocity, flip): a walk across the floor and back, toward the camera, a sidestep, a stop."""
    return [(1.2, "walk", "side", (speed, 0.0), False), (0.5, "routine", "side", (0.0, 0.0), False),
            (1.2, "walk", "side", (-speed, 0.0), True), (1.2, "walk", "front", (0.0, speed * 0.6), False),
            (1.2, "step", "front", (speed, 0.0), False), (1.2, "step", "front", (-speed, 0.0), False),
            (1.0, "routine", "front", (0.0, 0.0), False)]


def gif(sheet: Path, out: Path, before: Path | None = None, k: int = 3) -> None:
    """He walks the floor (lantern light, 3x). With `before`, the old sheet on top: the same path, the old clock."""
    w, h = 150, 84
    frames, durs = [], []
    pos = [40.0, 66.0]
    t_all = 0.0
    dist = 0.0
    for (secs, anim, d, vel, flip) in _plan():
        n = int(secs * FPS)
        for _ in range(n):
            t_all += 1.0 / FPS
            pos[0] += vel[0] / FPS
            pos[1] += vel[1] / FPS
            sp = (vel[0] ** 2 + vel[1] ** 2) ** 0.5
            sgn = -1.0 if (anim == "step" and vel[0] < 0) else 1.0
            dist += sgn * sp / FPS
            tiles = []
            if before is not None:
                nb = _frames(before, "routine", d)
                fb, ab = frame_of(before, "routine", d, int(t_all / 0.15) % nb)
                if flip:
                    fb = fb.transpose(Image.FLIP_LEFT_RIGHT); ab = (fb.width - ab[0], ab[1])
                tiles.append(label(up(scene([(fb, (pos[0], pos[1]), ab)], "lit", w, h, wick_at=(w // 2, h // 2 + 30)), k),
                                   "BEFORE: THE SAME PATH (routine on a clock: he glides)", (6, 4)))
            if anim == "routine":
                fi = int(t_all / 0.15) % _frames(sheet, "routine", d)
            else:
                px = V.WALK_PX if anim == "walk" else V.STEP_PX
                fi = int((dist % px) / px * _frames(sheet, anim, d)) % _frames(sheet, anim, d)
            fr, anc = frame_of(sheet, anim, d, fi)
            if flip:
                fr = fr.transpose(Image.FLIP_LEFT_RIGHT); anc = (fr.width - anc[0], anc[1])
            tiles.append(label(up(scene([(fr, (pos[0], pos[1]), anc)], "lit", w, h, wick_at=(w // 2, h // 2 + 30)), k),
                               "AFTER: REAL STEPS (frames by distance)" if before is not None else "THE VALET WALKS", (6, 4)))
            im = Image.new("RGBA", (tiles[0].width, sum(t.height for t in tiles) + 4 * (len(tiles) - 1)), BG + (255,))
            y = 0
            for tl in tiles:
                im.alpha_composite(tl, (0, y))
                y += tl.height + 4
            frames.append(im.convert("P", palette=Image.ADAPTIVE, colors=255))
            durs.append(int(1000 / FPS))
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=durs, loop=0, disposal=2)
    print("[valet walk] gif ->", out, len(frames), "frames")


if __name__ == "__main__":
    o = Path(sys.argv[1])
    o.mkdir(parents=True, exist_ok=True)
    sh = Path(sys.argv[2]) if len(sys.argv) > 2 else NEW
    bf = Path(sys.argv[3]) if len(sys.argv) > 3 else None
    strip(sh, o / "valet_walk_strip.png")
    gif(sh, o / ("valet_walk_before_after.gif" if bf else "valet_walk.gif"), bf)
