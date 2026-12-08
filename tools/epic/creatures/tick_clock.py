#!/usr/bin/env python3
"""Kind `tick_clock` (D4E, 2026-12-04): the Mantel Valet, one of the Clockwork Valet's spare clocks.

A black drum mantel clock set in its stepped plinth, walking on two spindly legs far too long for it on brass
ball-and-claw feet, a workshop repair tag tied to its plinth. Its dial is its face: the winding holes are its eyes
(cold glints; the key's light floods them when it is wound; dark when it runs down), its hands are its expression and
its weapon. The Valet's winding key, far too big for it, turns in its back: its one warm light. Everything it does
moves in ticks: holds and snaps, never a smooth loop. Drawing: tick_clock_parts.py; previews: tick_clock_preview.py.

The sheet (48x48 frames, anchor 24,43, front / back / side) keeps the brain's names (routine, tell, commit, recover,
stagger) and adds its own, picked by luxel/enemies/tick_clock/tick_clock_draw.gd and the bench clock toy
(luxel/islands/1/workshop/ws_bench_clock.gd):
  walk          the tick-tock waddle while it keeps its distance (the routine is the idle and its tic)
  notice        it starts: a hop, eyes wide, both hands thrown up to twelve
  bench_sleep   on the Valet's bench, run down: legs folded away, just a clock, stopped at ten past ten
  bench_wind    being wound by the Valet (scrubbed by the wind 0..1): the key turns, the eyes fill, the legs unfold
  bench_hop     the hop down off the bench
Frames are packed 12 to a row; every animation carries its rects.

  uv run --no-project --with pillow python tools/epic/creatures/tick_clock.py [--concepts DIR]
  uv run --no-project --with pillow --with numpy python tools/epic/creatures/tick_clock.py --preview [DIR]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, assert_palette_clean  # noqa: E402
from tick_clock_parts import AX, AY, FH, FW, Pose, draw, with_  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 12
REST = (232.0, 128.0)        # the hands at rest: a drooping moustache (twenty to eight, give or take)
STOPPED = (60.0, 300.0)      # ten past ten: a stopped shop clock
LOOPS = {"routine": True, "walk": True, "recover": True, "stagger": True, "bench_sleep": True}


def rest(d: str) -> Pose:
    return Pose(d=d, key=32.0, hands=REST)   # the key's bow at rest: one tab up past its right shoulder


# ------------------------------------------------------------------------------------------------------- schedule
def routine(d: str):
    """Idle: it ticks (the minute hand jumps a notch, the case jolts), the hands slip down into a long face, it
    twitches, snaps them back up and stands a little prouder. The key turns a notch at a time."""
    b = rest(d)
    mn, hr = REST
    ms = [520.0, 140.0, 160.0, 140.0, 380.0, 80.0, 220.0, 320.0]
    poses = [
        b,
        with_(b, hands=(mn + 6, hr), jy=1, key=38, tag=1),
        with_(b, hands=(mn + 6, hr), key=38, tag=0),
        with_(b, hands=(mn + 12, hr), jy=1, key=44, tag=1),
        with_(b, hands=(186.0, 174.0), eyes="dim", key=44, tag=0, bob=1),
        with_(b, hands=(186.0, 174.0), eyes="wide", jx=1, key=20, tag=-1, bob=1),
        with_(b, hands=(mn + 12, hr), hglow=0.3, bob=-1, key=26, tag=-1),
        with_(b, hands=(mn + 12, hr), key=32, tag=0),
    ]
    return ms, poses


def walk(d: str):
    """Tick-tock: it rocks onto one leg, snaps upright, rocks onto the other; the key clicks round a notch a step."""
    b = rest(d)
    mn, hr = REST
    ms = [120.0, 105.0, 120.0, 105.0]
    lean = 1.0 if d != "side" else 0.0
    poses = [with_(b, step=-1, lean=-lean, key=30, tag=1),
             with_(b, step=0, bob=-1, key=60, hands=(mn + 6, hr), tag=0),
             with_(b, step=1, lean=lean, key=90, hands=(mn + 6, hr), tag=-1),
             with_(b, step=0, bob=-1, key=120, hands=(mn + 12, hr), tag=0)]
    if d == "side":
        poses[0] = with_(poses[0], lean=-0.6)
        poses[2] = with_(poses[2], lean=0.6)
    return ms, poses


def notice(d: str):
    """It starts: a hop, the eyes wide, both hands thrown straight up to twelve (the alarm), then it lands squat."""
    b = rest(d)
    ms = [80.0, 80.0, 110.0]
    return ms, [with_(b, jy=-2, eyes="wide", hands=(0.0, 0.0), key=90, tag=-1),
                with_(b, jy=-1, eyes="wide", hands=(0.0, 0.0), key=100),
                with_(b, squash=1.0, eyes="cold", hands=REST, key=110, tag=1)]


def tell(d: str):
    """The wind-up (0.48 s, the part that will hurt you is the hands): it sinks back on bent legs, the key spins
    hard and heats, the key's light floods its eyes, the hands whirl round the dial and come out long and gold.
    Side: they end pointing forward along the aim; front: drawn up to ten past ten like two knives."""
    b = with_(rest(d), eyes="hot")
    ms = [70.0, 70.0, 80.0, 80.0, 90.0, 90.0]
    whirl = [(300.0, 90.0), (40.0, 200.0), (150.0, 300.0), (250.0, 40.0)]
    end = (90.0, 90.0) if d == "side" else ((60.0, 300.0) if d == "front" else (330.0, 30.0))
    poses = []
    for i in range(6):
        u = i / 5.0
        hands = whirl[i] if i < 4 else end
        poses.append(with_(b, bend=min(1.0, 0.4 + u), lean=-1.2 * u if d == "side" else 0.0, key=60 + 70 * (i + 1),
                           kheat=u, heat=0.25 + 0.75 * u, hglow=0.2 + 0.8 * u, hands=hands,
                           hlen=1.0 if i < 4 else (1.5 if i == 4 else (2.0 if d == "side" else 1.7)), jx=(1 if i % 2 else -1) if i >= 3 else 0,
                           tag=1 if i % 2 else -1))
    return ms, poses


def commit(d: str):
    """The throw (the brain throws at 0 s and 0.14 s): the minute hand leaves first, the hour hand cocks and goes,
    the empty face swings its glass door open, the case thrown forward and kicked back."""
    b = with_(rest(d), eyes="hot", heat=1.0, kheat=1.0, hglow=1.0, hlen=2.0 if d == "side" else 1.7)
    lk = 2.0 if d == "side" else 0.0
    aim_h = 90.0 if d == "side" else (300.0 if d == "front" else 30.0)
    ms = [70.0, 70.0, 60.0, 90.0]
    return ms, [with_(b, keep_h="hour", hands=(0.0, aim_h), streak=1, lean=lk, bob=1 if d != "side" else 0, key=500),
                with_(b, keep_h="hour", hands=(0.0, aim_h - (40 if d == "side" else 0)), lean=lk * 0.5, bend=0.5, key=530),
                with_(b, keep_h="none", hands=None, streak=2, lean=lk, bob=1 if d != "side" else 0, key=560, bezel=1.0,
                      dust=0.6),
                with_(b, keep_h="none", hands=None, lean=-lk * 0.5, eyes="hot", heat=0.4, kheat=0.5, bezel=1.0,
                      key=570, tag=1)]


def recover(d: str):
    """Run down (open): the face empty, the glass door hanging open, the eyes dark, the key easing round a notch
    at a time, the case sagging on bent legs; it gives one wound-down twitch."""
    b = with_(rest(d), hands=None, keep_h="none", eyes="dark", bezel=1.0, bend=0.8, bob=1, kheat=-1.0)
    ms = [220.0, 200.0, 180.0, 200.0]
    return ms, [with_(b, key=24, tag=1), with_(b, key=28, bob=2, tag=0), with_(b, key=28, bob=2, jx=1, tag=-1),
                with_(b, key=32, tag=0)]


def stagger(d: str):
    """Knocked silly: the glass cracked, a spring sprung out of its top seam, the eyes rolling, the hands swinging
    loose, the case rocking on its legs."""
    b = with_(rest(d), crack=True, eyes="roll", spring=1.0)
    ms = [110.0] * 6
    loose = [(200.0, 150.0), (150.0, 210.0), (230.0, 120.0), (170.0, 190.0), (210.0, 160.0), (180.0, 180.0)]
    poses = []
    for i in range(6):
        s = 1 if i % 2 == 0 else -1
        w = (2.0, 2.0, 1.0, 1.0, 1.0, 0.0)[i]
        poses.append(with_(b, lean=s * w, roll=i, hands=loose[i], spring=(1.0, 0.7, 1.0, 0.6, 0.8, 0.5)[i], key=60 + i * 9,
                           bend=0.3, tag=-s, jx=s if i < 2 else 0))
    return ms, poses


def bench_sleep(d: str):
    """On the bench: legs folded away, run down, stopped at ten past ten. Just a clock."""
    return [1000.0], [with_(rest(d), sit=1.0, eyes="dark", hands=STOPPED, key=32.0, kheat=-1.0)]


def bench_wind(d: str):
    """Being wound by the Valet (the toy scrubs it by the wind 0..1): the key turns, its glow climbs, the eyes go
    from dark to dim to cold to hot, the hands start to tick; at the end the legs unfold and it stands."""
    b = with_(rest(d), sit=1.0, eyes="dark", hands=STOPPED)
    ms = [150.0] * 8
    eyes = ["dark", "dark", "dim", "dim", "cold", "cold", "hot", "hot"]
    poses = []
    for i in range(8):
        u = i / 7.0
        hands = STOPPED if i < 4 else (STOPPED[0] + 6 * (i - 3), STOPPED[1])
        poses.append(with_(b, key=32.0 + 50.0 * i, kheat=-1.0 if i == 0 else u, eyes=eyes[i], heat=0.3 + 0.7 * u, hands=hands,
                           sit=1.0 if i < 6 else (0.5 if i == 6 else 0.0), jx=(1 if i % 2 else 0) if i >= 5 else 0,
                           bend=0.4 if i == 7 else 0.0))
    return ms, poses


def bench_hop(d: str):
    """Down off the bench: a crouch, airborne with its legs dangling and the tag flying, a squat landing."""
    b = rest(d)
    ms = [90.0, 170.0, 100.0]
    return ms, [with_(b, bend=1.0, eyes="wide", tag=1), with_(b, fly=1.0, jy=-2, eyes="wide", hands=(0.0, 0.0), tag=-1),
                with_(b, squash=1.0, bend=0.6, tag=1)]


SCHED = [("routine", routine), ("tell", tell), ("commit", commit), ("recover", recover), ("stagger", stagger),
         ("walk", walk), ("notice", notice), ("bench_sleep", bench_sleep), ("bench_wind", bench_wind),
         ("bench_hop", bench_hop)]


def all_anims():
    out = []
    for name, fn in SCHED:
        dirs = {}
        ms = None
        for d in DIRS:
            ms, poses = fn(d)
            dirs[d] = poses
        out.append((name, LOOPS.get(name, False), ms, dirs))
    return out


# --------------------------------------------------------------------------------------------------------- export
def export(out_dir: Path = ART_ENEMIES) -> dict:
    anims = all_anims()
    total = sum(len(ms) for (_, _, ms, _) in anims) * len(DIRS)
    rows = (total + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    slot = 0
    aj = {}
    frames = {}
    for (name, loop, ms, dirs) in anims:
        dj = {}
        for d in DIRS:
            rects = []
            for i, p in enumerate(dirs[d]):
                fr = draw(p)
                x0, y0 = (slot % COLS) * FW, (slot // COLS) * FH
                slot += 1
                sheet.alpha_composite(fr, (x0, y0))
                rects.append([x0, y0, FW, FH])
                frames[(name, d, i)] = fr
            dj[d] = {"row": rects[0][1] // FH, "frames": len(rects), "ms": ms, "rects": rects}
        aj[name] = {"loop": loop, "frame": [FW, FH], "anchor": [AX, AY], "dirs": dj}
    assert_palette_clean(sheet, "tick_clock")
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / "tick_clock.png")
    manifest = {
        "id": "tick_clock", "name": "The Mantel Valet (Tick Clock)", "version": 2, "palette": PAL,
        "sheet": "tick_clock.png", "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY],
        "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
        "animations": aj, "hit_radius": 10.0, "body_radius": 6.5, "body_centre": [24, 28],
    }
    (out_dir / "tick_clock.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"[tick_clock] {sheet.width}x{sheet.height} frames={slot} anims={len(aj)}")
    return frames


if __name__ == "__main__":
    if "--concepts" in sys.argv:
        from tick_clock_preview import concepts
        concepts(Path(sys.argv[sys.argv.index("--concepts") + 1]))
    elif "--preview" in sys.argv:
        from tick_clock_preview import deliver
        i = sys.argv.index("--preview")
        deliver(Path(sys.argv[i + 1]) if len(sys.argv) > i + 1 else None)
    else:
        export()
