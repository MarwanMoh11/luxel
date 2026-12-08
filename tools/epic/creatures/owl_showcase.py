#!/usr/bin/env python3
"""The D4E deliverables for the Watcher (kind `owl`): showcase.png (day | black | new at 6x in the lantern's light and
at night; the key poses at 4x; true size 1x and 2x beside Wick, the Doorman and the Curfew Keeper), idle_tell.gif
(perched with its tic, it wakes, circles, locks and dives, crashes), concepts.png. Uses owl_preview.py's night maths.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/owl_showcase.py [out_dir]
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from owl_preview import (ALT, BG, BLACK, DAY, FROG, KEEPER, ROOT, SHEET, WICK, _f, _owl, concepts, label,  # noqa: E402
                         scene, up)

W = 1920


def _panel(sprites, spot, mode, w, h, k, text, wick_at=None):
    return label(up(scene(sprites, spot, mode, w=w, h=h, wick_at=wick_at), k), text, (6, 4))


def showcase(out: Path) -> None:
    rows = []
    t = Image.new("RGB", (W, 54), BG)
    label(t, "THE WATCHER - the Hush Owl (D4E). Left to right: the storybook owl, the black owl you rejected, the new "
             "one (perched side and front).", (12, 8))
    label(t, "Top row: in Wick's lantern light. Second row: at night as the game draws it now (the darker 2026-12-04 "
             "night), outside the light. Cliff lawn.", (12, 30), (199, 229, 239))
    rows.append(t)
    for mode, txt in (("lit", "IN THE LANTERN'S LIGHT"), ("night", "AT NIGHT, OUTSIDE THE LIGHT")):
        r = Image.new("RGB", (W, 372), BG)
        x = 12
        for sheet, name in ((DAY, "BEFORE: STORYBOOK"), (BLACK, "REJECTED: JUST BLACK"), (SHEET, "NEW: THE WATCHER")):
            sp = [_owl("routine", "side", 0, (34, 46), sheet), _owl("routine", "front", 0, (72, 46), sheet)]
            p = _panel(sp, "cliff", mode, 104, 60, 6, f"{name} - {txt}", wick_at=(30, 72) if mode == "lit" else None)
            r.paste(p.crop((0, 0, 620, 360)), (x, 6))
            x += 634
        rows.append(r)
    poses = [("IDLE (ON WATCH)", "routine", "front", 0), ("THE TIC: HEAD SNAPS ROUND", "routine", "front", 2),
             ("CLICKS BACK, DRAWS, PUFFS", "routine", "side", 8), ("FLYING ITS CIRCLE", "cruise", "front", 0),
             ("TELL: LOCK (AT YOU)", "tell", "front", 3), ("TELL: LOCK (SIDE)", "tell", "side", 3),
             ("DIVE (SIDE)", "commit", "side", 1), ("DIVE (AT YOU)", "commit", "front", 0),
             ("RECOVER: CRASHED, DAZED", "recover", "front", 1), ("STAGGER: KNOCKED DOWN", "stagger", "side", 1),
             ("BACK", "routine", "back", 0), ("BACK TIC: HEAD SPINS ROUND", "routine", "back", 2)]
    pr = Image.new("RGB", (W, 54 + 2 * 236), BG)
    label(pr, "KEY POSES at 4x, in the lantern's light on the cliff lawn (flying poses at the brain's altitude over "
              "the round shadow the game draws).", (12, 10))
    for i, (txt, a, d, fi) in enumerate(poses):
        alt = ALT[a]
        gy = 50 if alt < 10 else 54
        p = _panel([_owl(a, d, fi, (25, gy))], "cliff", "lit", 50, 58, 4, txt, wick_at=(25, 52))
        pr.paste(p.crop((0, 0, 200, 232)), (12 + (i % 6) * 316, 44 + (i // 6) * 236))
    rows.append(pr)
    tr = Image.new("RGB", (W, 290), BG)
    label(tr, "TRUE GAME SIZE (1x, then 2x), at night: Wick, the owl (perched side, front, back; flying; locking), "
              "the Doorman, the Curfew Keeper. Cliff lawn, then the bridge.", (12, 8))
    x = 12
    for spot in ("cliff", "bridge"):
        wk, fg, kp = _f(WICK, "idle"), _f(FROG, "routine", "side"), _f(KEEPER, "routine", "side")
        sp = [(wk[0], (18, 72), wk[1], 0)]
        for i, (a, d, fi) in enumerate((("routine", "side", 0), ("routine", "front", 0), ("routine", "back", 0),
                                        ("cruise", "side", 0), ("tell", "front", 3))):
            sp.append(_owl(a, d, fi, (48 + i * 28, 72)))
        sp.append((fg[0], (196, 72), fg[1], 0))
        sp.append((kp[0], (226, 76), kp[1], 0))
        sc = scene(sp, spot, "night", w=244, h=86, wick_at=(18, 72))
        tr.paste(sc, (x, 40))
        tr.paste(up(sc, 2), (x + 252, 40))
        x += 252 + 488 + 18
    rows.append(tr)
    o = Image.new("RGB", (W, sum(r.height for r in rows)), BG)
    y = 0
    for r in rows:
        o.paste(r, (0, y))
        y += r.height
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "showcase.png")
    print("showcase ->", out / "showcase.png", o.size)


def motion_gif(out: Path) -> None:
    """Perched with its tic (twice), it wakes and circles, locks (the brain's 0.62 s, rearing back as the code does),
    dives across the lawn and crashes, at 4x on the night lawn with Wick's lantern to the right."""
    j = json.load(open(SHEET.with_suffix(".json")))
    an = j["animations"]
    seq = []

    def add(a, d, reps=1, hold_ms=None, x=40.0, alt=None, dx=0.0):
        dd = an[a]["dirs"][d]
        n = len(dd["ms"])
        for r in range(reps):
            for i in range(n):
                seq.append((a, d, i, dd["ms"][i], x + dx * (r * n + i) / max(1, reps * n - 1), alt))
        if hold_ms:
            seq.append((a, d, n - 1, hold_ms, x + dx, alt))

    add("routine", "front", 2, x=52.0)
    for k in range(5):      # wakes: climbing to its cruise height
        seq.append(("cruise", "side", k % 5, 70.0, 52.0 + k * 2, 4 + k * 4))
    add("cruise", "side", 3, x=62.0, alt=20, dx=8.0)
    add("tell", "side", 1, hold_ms=260.0, x=70.0, alt=18)
    add("commit", "side", 2, x=70.0, alt=6, dx=32.0)
    add("recover", "side", 2, x=102.0, alt=0)
    frames, durs = [], []
    wick = _f(WICK, "idle")
    lock_n = len(an["tell"]["dirs"]["side"]["ms"])
    li = 0
    for (a, d, i, ms, x, alt) in seq:
        fr, anc = _f(SHEET, a, d, i)
        a_alt = ALT[a] if alt is None else alt
        off = 0.0
        if a == "tell":       # LxOwlMotion: it rears back away from its line as the lock runs
            li += 1
            off = -round(4.0 * min(1.0, li / (lock_n + 1)))
        sc = scene([(fr, (x + off, 52), anc, a_alt + (2 if a == "tell" else 0)),
                    (wick[0], (128, 54), wick[1], 0)], "cliff", "night", w=150, h=66, wick_at=(128, 54))
        frames.append(up(sc, 4).convert("P", palette=Image.ADAPTIVE, colors=255))
        durs.append(int(ms))
    out.mkdir(parents=True, exist_ok=True)
    frames[0].save(out / "idle_tell.gif", save_all=True, append_images=frames[1:], duration=durs, loop=0, disposal=2)
    print("gif ->", out / "idle_tell.gif", len(frames))


def main(out: Path) -> None:
    showcase(out)
    motion_gif(out)
    concepts(out)


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "docs/fullgame/compete/work/d4e/owl")
