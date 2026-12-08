#!/usr/bin/env python3
"""The Chandelier's pendulum (D4H BOSSMOTION): a GIF that runs the game's swing (a port of
luxel/bosses/chandelier/chandelier_pendulum.gd) over the ballroom floor in the sconces' light, before and after.

Before: the old sheet as the game drew it (`routine` on its 150 ms clock: the bob; the baked swing and settle).
After: the same hook path with the pendulum frames (`pend`): she hangs from her tiara, lags the hook, overshoots and
settles, the cage lagging her bodice and the flames trailing.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/chandelier_pendulum_preview.py OUT_DIR [BEFORE_SHEET]
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from chandelier_preview import BG, ROOT, frame_of, label, scene, up  # noqa: E402
import chandelier as CH  # noqa: E402

NEW = ROOT / "luxel/art/bosses/chandelier.png"
FPS = 30
W0, DAMP, L_PX, MAX_W, DRIVE, MAX_RAD = math.tau / 2.1, 0.85, 60.0, 2.6, 0.20, math.radians(15.0)
HEM_PX, LAG_V, Y_ROLL = 33.0, 14.0, 0.35


def _smooth(u: float) -> float:
    u = min(1.0, max(0.0, u))
    return u * u * (3 - 2 * u)


def plan() -> list:
    """Per frame: (t, hook x, state, dir, flip, baked anim or None, baked frame t). x in px from the start."""
    out = []
    t = 0.0
    x = 0.0
    dt = 1.0 / FPS

    def add(n_s, fx, state, d, flip, anim=None):
        nonlocal t
        n = int(n_s * FPS)
        for i in range(n):
            out.append((t, fx(i / max(1, n - 1)), state, d, flip, anim, i * dt))
            t += dt
    add(2.0, lambda u: x, "idle", "front", False)
    add(1.6, lambda u: 50.0 * _smooth(u), "idle", "front", False)
    x = 50.0
    add(2.4, lambda u: x, "idle", "front", False)
    add(0.75, lambda u: x + 7.0 * _smooth(u), "tell", "side", True, "tell")       # draws back from the swing
    add(0.22, lambda u: x + 7.0 - 77.0 * u, "commit", "side", True, "swing")       # the sweep, to screen left
    x = -20.0
    add(1.1, lambda u: x, "recover", "side", True, "recover")
    add(2.5, lambda u: x, "idle", "front", False)
    return out


def run(before: Path | None, out: Path) -> None:
    pl = plan()
    theta, omega, prev_x, vel, hem_v = 0.0, 0.0, None, 0.0, 0.0
    frames, durs = [], []
    w, h = 150, 104
    dt = 1.0 / FPS
    for (t, hx, state, d, flip, anim, at) in pl:
        v = 0.0 if prev_x is None else (hx - prev_x) / dt
        acc = (v - vel) / dt
        vel, prev_x = v, hx
        a = -W0 * W0 * math.sin(theta) - DAMP * omega + acc / L_PX * math.cos(theta) + DRIVE * math.sin(W0 * t)
        omega = max(-MAX_W, min(MAX_W, omega + a * dt))
        theta += omega * dt
        if abs(theta) > MAX_RAD:
            theta = math.copysign(MAX_RAD, theta)
            omega *= -0.25
        hem_v = vel - HEM_PX * math.cos(theta) * omega
        pos = (w // 2 + hx * 0.6, 92)    # her feet's place (she hangs 44 px above it)
        tiles = []
        sheets = [(before, "BEFORE: THE BOB (routine on a clock)"), (NEW, "AFTER: A PENDULUM FROM HER TIARA")] if before else [(NEW, "THE CHANDELIER SWINGS")]
        for (sh, cap) in sheets:
            is_after = sh == NEW
            if state in ("tell", "commit") or (state == "recover" and not is_after):
                nm = anim
                nf = len(CH.MOTION.get(nm, {}).get("tilt", [0] * 6)) if nm != "tell" else 6
                ms = 170.0 if nm == "recover" else (85.0 if nm == "tell" else 40.0)
                fi = int(at * 1000 / ms)
                fi = fi % nf if nm == "recover" else min(fi, nf - 1)
                fr, anc = frame_of(sh, nm, d, fi)
            elif not is_after:
                fr, anc = frame_of(sh, "routine", d, int(t / 0.15) % 6)
            else:
                mir = -1.0 if flip else 1.0
                ai = max(0, min(10, round(math.degrees(theta * mir) / 3.0) + 5))
                hv = hem_v * mir
                li = 2 if hv > LAG_V else (0 if hv < -LAG_V else 1)
                if (li == 2 and ai >= 8) or (li == 0 and ai <= 2):
                    li = 1   # no lag past ~20 degrees combined (chandelier_pendulum.gd frame_index)
                fr, anc = frame_of(sh, "pend", d, ai * 3 + li)
            if flip:
                fr = fr.transpose(Image.FLIP_LEFT_RIGHT)
                anc = (fr.width - anc[0], anc[1])
            sway = math.sin(t * 1.7) * 1.5   # Motion.offset's slow sway of the hook (kept)
            px = (pos[0] + sway, pos[1])
            im = scene([(fr, px, anc)], "lit", w, h, wick_at=(w // 2, h - 4))
            dr = ImageDraw.Draw(im)
            hook = (round(px[0]), round(px[1] - 44))
            for (ex, ey) in ((-60, -60), (60, -60)):           # two of her chains, up to the pillars
                dr.line([hook, (hook[0] + ex, hook[1] + ey)], fill=(13, 11, 30), width=1)
            tiles.append(label(up(im, 3), cap, (6, 4)))
        o = Image.new("RGBA", (tiles[0].width, sum(t_.height for t_ in tiles) + 4 * (len(tiles) - 1)), BG + (255,))
        y = 0
        for t_ in tiles:
            o.alpha_composite(t_, (0, y))
            y += t_.height + 4
        frames.append(o.convert("P", palette=Image.ADAPTIVE, colors=255))
        durs.append(int(1000 / FPS))
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=durs, loop=0, disposal=2)
    print("[chandelier pendulum] gif ->", out, len(frames), "frames")


def angles_still(out: Path) -> None:
    """Her swing at 4x in the light: the angle frames (lag 0) and the three lags at 12 degrees, front and side."""
    tiles = []
    for d in ("front", "side"):
        for ai in (0, 3, 5, 7, 10):
            fr, anc = frame_of(NEW, "pend", d, ai * 3 + 1)
            tiles.append(label(up(scene([(fr, (45, 92), anc)], "lit", 90, 104, wick_at=(45, 100)), 4),
                               f"{d.upper()} {CH.PEND_ANG[ai]:+.0f} DEG", (6, 4)))
        for li, tx in ((0, "SWINGING LEFT"), (2, "SWINGING RIGHT")):
            fr, anc = frame_of(NEW, "pend", d, 8 * 3 + li)
            tiles.append(label(up(scene([(fr, (45, 92), anc)], "lit", 90, 104, wick_at=(45, 100)), 4),
                               f"{d.upper()} +9: {tx} (CAGE LAGS)", (6, 4)))
    cols = 7
    tw, th = tiles[0].width, tiles[0].height
    rows = (len(tiles) + cols - 1) // cols
    o = Image.new("RGBA", (cols * (tw + 8), rows * (th + 8)), BG + (255,))
    for i, tl in enumerate(tiles):
        o.alpha_composite(tl, ((i % cols) * (tw + 8), (i // cols) * (th + 8)))
    o.save(out)
    print("[chandelier pendulum] still ->", out, o.size)


if __name__ == "__main__":
    o = Path(sys.argv[1])
    o.mkdir(parents=True, exist_ok=True)
    bf = Path(sys.argv[2]) if len(sys.argv) > 2 else None
    angles_still(o / "chandelier_pendulum_angles.png")
    run(bf, o / ("chandelier_pendulum_before_after.gif" if bf else "chandelier_pendulum.gif"))
