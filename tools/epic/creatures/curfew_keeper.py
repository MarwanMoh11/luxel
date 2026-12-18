#!/usr/bin/env python3
"""Island 1 road guardian: The Curfew Keeper (docs/fullgame/epic/FRONTIER_GUARDIAN.md section 7).

A too-tall hunched lamp-snuffer: a cracked bronze curfew bell for a head with one cold eye in its dark mouth,
a long tattered night-blue coat (coral lining, hem dripping darkness), backward-bending iron stilt legs and an
iron pole taller than itself ending in a brass candle-snuffer cone. Six snuffed lamp-cages hang from its belt.

Frame 112x128, anchor (56, 92) at the feet (36 px of room below the feet for the front cap slam).
Standing height 64 px. Sheet wrapped with export_creature(max_sheet_w=3360).

Run from the repo root:
  uv run --no-project --with pillow python tools/epic/creatures/curfew_keeper.py
"""
from __future__ import annotations

import json
import math
import sys
from dataclasses import dataclass, field, replace
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import (  # noqa: E402
    ART_ENEMIES, REPO_ROOT, RGBA, CreatureSpec, FrameCtx, KeyframeTrack, PixelBuf,
    export_creature, finalize_frame, rot_pt, rotate_buf,
)

FW, FH = 112, 128
AX, AY = 56, 92
PREVIEW_DIR = REPO_ROOT / "docs" / "fullgame" / "epic" / "showcase" / "curfew_keeper"

# v2 palette roles (2026-11-28): the brightest, most saturated thing on it is the menace (the cold eye, and in
# phase 2 the split bell's ember glow). Coat, bell and snuffer are dark; the snuffer is black iron with an ember rim.
COAT = ("void", "night", "night", "deep")
SLEEVE = ("void", "night", "deep")
LINING = ("night", "plum", "wine")
BRONZE = ("night", "dusk", "plum", "mauve")     # tarnished black bronze
CONE = ("void", "night", "dusk")                # black iron snuffer
COLLAR = COAT                                   # the high torn collar round the bell (his cowl)
BELL_BAND = "wine"                              # the bell's sound-bow band
BELL_LIP = "night"                              # the lip line (back view)
BELL_MOUTH = "plum"                             # the rim round the bell's dark mouth (front, side)
BELL_MOUTH_LIT = "plum"                         # its lit (left) arc
FOLD_LIT = None                                 # a lit edge beside two cloak folds (None = no edge)
FOLD_SOFT = None                                # a second, softer px left of that edge (None = 1 px edge)
FOLD_LEN = 0.7                                  # how far down the coat the lit edge runs

# D11 KEEPART (2026-12-08, Marwan "yeah sure"; docs/fullgame/compete/work/D11_KEEPART.md): every blind trailer read said
# his dark body blends into the floor, and sinking it darker lost 9/9 (D11_KEEPREAD2.md). So lighter shading IN his art
# was tried: levels a-e below recolour existing pixels only (silhouette, frames, json and hurt shapes identical). NOT
# shipped: on a clean blind A/B (agy, stills + a 30 s hunt clip) the subtle level e was invisible at 1x (SAME 19 of 20)
# and the visible level d read paler and less scary (old 7, same 3, d 0; scary 8.7 -> 6.8). False = the shipped sheet,
# byte-identical; a level name ("a".."e") builds that candidate (build_candidate.py in the notes' work folder).
KEEPART: bool | str = False
KEEPART_LEVELS: dict[str, dict] = {
    # a: one step everywhere it already read
    "a": {"BRONZE": ("dusk", "plum", "plum", "mauve"), "COLLAR": ("void", "night", "dusk", "plum"),
          "BELL_LIP": "plum", "BELL_MOUTH": "wine", "BELL_MOUTH_LIT": "wine", "FOLD_LIT": "dusk"},
    # b: two steps on the bell's lit side, a warm cowl, a copper glint on the mouth's lit arc
    "b": {"BRONZE": ("dusk", "plum", "mauve", "stone"), "COLLAR": ("night", "dusk", "plum", "wine"),
          "BELL_LIP": "wine", "BELL_MOUTH": "wine", "BELL_MOUTH_LIT": "coral", "FOLD_LIT": "dusk"},
    # c: b's bell with its dark side lifted too, plum folds (the night multiplies his art down: the bell must sit near the
    # floor's own art value to read in the game)
    "c": {"BRONZE": ("plum", "plum", "mauve", "stone"), "COLLAR": ("night", "dusk", "plum", "wine"),
          "BELL_LIP": "wine", "BELL_MOUTH": "wine", "BELL_MOUTH_LIT": "coral", "FOLD_LIT": "plum"},
    # d: c's bell, the two cloak folds a 2 px lit edge (mauve on a plum softener) down most of the coat
    "d": {"BRONZE": ("plum", "plum", "mauve", "stone"), "COLLAR": ("night", "dusk", "plum", "wine"),
          "BELL_LIP": "wine", "BELL_MOUTH": "wine", "BELL_MOUTH_LIT": "coral", "FOLD_LIT": "mauve",
          "FOLD_SOFT": "plum", "FOLD_LEN": 0.85},
    # e: d lost a blind read 10/10 (its pale stone crown read "washed out"): the crown keeps its old values; only the
    # bell's shadow flank, the hood folds, the mouth's lit arc and the two cloak folds go one step up
    "e": {"BRONZE": ("dusk", "dusk", "plum", "mauve"), "COLLAR": ("void", "night", "dusk", "plum"),
          "BELL_LIP": "plum", "BELL_MOUTH": "plum", "BELL_MOUTH_LIT": "wine", "FOLD_LIT": "plum",
          "FOLD_SOFT": "dusk", "FOLD_LEN": 0.85},
}


def _apply_keepart() -> None:
    """Sets the colour roles for KEEPART (True = level "a"; False = the pre-D11 look)."""
    g = globals()
    base = {"BRONZE": ("night", "dusk", "plum", "mauve"), "COLLAR": COAT, "BELL_BAND": "wine", "BELL_LIP": "night",
            "BELL_MOUTH": "plum", "BELL_MOUTH_LIT": "plum", "FOLD_LIT": None, "FOLD_SOFT": None, "FOLD_LEN": 0.7}
    g.update(base)
    if KEEPART:
        g.update(KEEPART_LEVELS["a" if KEEPART is True else str(KEEPART)])


def _lift(buf: PixelBuf, x0: float, y0: float, x1: float, y1: float, col: str,
          only: tuple[str, ...] = ("void", "night", "deep")) -> None:
    """A line that only recolours pixels already drawn in `only` (never adds one: the silhouette can't change)."""
    ix0, iy0, ix1, iy1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
    n = max(abs(ix1 - ix0), abs(iy1 - iy0), 1)
    for i in range(n + 1):
        x = int(round(ix0 + (ix1 - ix0) * i / n))
        y = int(round(iy0 + (iy1 - iy0) * i / n))
        if 0 <= x < buf.w and 0 <= y < buf.h and buf.grid[y][x] in only and (x, y) not in buf.protect:
            buf.grid[y][x] = col

# KEEPRISE: how far each rise frame is still sunk below the ground (px), and how long each frame holds
RISE_KEY_SINK: list[float] = [62.0, 55.0, 47.0, 38.0, 29.0, 21.0, 13.0, 6.0, 2.0, 0.0]  # the 10 key poses
# V20B KEEPFIX (Marwan: "when he comes out make an animation for it"): 18 frames, ~2.5 s. Frames 0-15 climb through
# the 10 key poses with the sink eased between them (no 8 px pops), each pull a hold then a heave; 16-17 he stands
# and the tar sheds off him (sink 0, drips falling, snapped strands).
RISE_N: int = 18
RISE_CLIMB: int = 16
RISE_SINK: list[float] = []
for _i in range(RISE_N):
    _k = min(9.0, _i * 9.0 / (RISE_CLIMB - 1))
    _a = int(_k)
    _f = _k - _a
    RISE_SINK.append(RISE_KEY_SINK[_a] + (RISE_KEY_SINK[min(9, _a + 1)] - RISE_KEY_SINK[_a]) * _f)
RISE_MS: list[float] = [170.0, 150.0, 130.0, 130.0, 130.0, 130.0, 130.0, 130.0, 140.0, 140.0, 140.0, 140.0, 150.0,
                        150.0, 160.0, 170.0, 150.0, 150.0]

# KEEPFIX2 (Marwan on trailer v20c 0:58: "make it more animated as if he is going out of a pit"): `climb`, a real climb
# out of the tar: the crown breaks the surface, one claw slaps onto the pool's rim and grips, the second, two heaves
# with a straining hold between, a leg over the edge, he stands, pulls the snuffer up out of the pool, sheds the tar.
# Per frame: sink px, ms, near claw, far claw, leg over the edge, tremble px, lean, head_dy, head_dz, roll.
# Claw states: "" in the tar | reach (raised over the rim) | slap (flat, splash) | grip | heave (elbow up) |
# strain (elbow up, shaking) | press (pushing down on the rim). Frames 18-21 reuse the rise's last poses (sink 0).
CLIMB: list[tuple] = [
    (62.0, 170.0, "", "", 0, 0, 4.0, -4.0, 2.0, 30.0),
    (54.0, 140.0, "", "", 0, 0, 4.0, -4.0, 2.0, 28.0),
    (48.0, 110.0, "reach", "", 0, 0, 4.0, -3.0, 2.0, 24.0),
    (47.0, 90.0, "slap", "", 0, 0, 4.0, -3.0, 2.5, 20.0),
    (46.0, 160.0, "grip", "", 0, 0, 4.0, -3.0, 2.5, 20.0),
    (45.0, 110.0, "grip", "reach", 0, 0, 5.0, -3.0, 2.5, 18.0),
    (44.0, 90.0, "grip", "slap", 0, 0, 5.0, -3.0, 3.0, 16.0),
    (43.0, 170.0, "grip", "grip", 0, 0, 5.0, -2.0, 3.0, 14.0),
    (36.0, 110.0, "heave", "heave", 0, 0, 8.0, -1.0, 4.0, 8.0),
    (30.0, 110.0, "heave", "heave", 0, 0, 9.0, 0.0, 4.5, 4.0),
    (29.0, 170.0, "strain", "strain", 0, 1, 9.0, 0.0, 4.5, 6.0),
    (29.0, 170.0, "strain", "strain", 0, -1, 9.0, 0.0, 4.5, 2.0),
    (28.0, 200.0, "strain", "strain", 0, 1, 9.0, 1.0, 4.5, 5.0),
    (19.0, 110.0, "heave", "heave", 0, 0, 11.0, 1.0, 5.0, -4.0),
    (12.0, 130.0, "press", "press", 0, 0, 12.0, 2.0, 4.0, -8.0),
    (9.0, 180.0, "press", "press", 1, 0, 10.0, 2.0, 3.5, -10.0),
    (5.0, 150.0, "press", "", 1, 0, 8.0, 1.0, 3.0, -12.0),
    (2.0, 150.0, "", "", 0, 0, 6.0, 0.0, 2.0, -14.0),
    (0.0, 150.0, "", "", 0, 0, 3.0, 0.0, 1.5, -14.0),
    (0.0, 150.0, "", "", 0, 0, 3.0, 0.0, 1.5, -14.0),
    (0.0, 170.0, "", "", 0, 0, 3.0, 0.0, 1.5, -14.0),
    (0.0, 200.0, "", "", 0, 0, 3.0, 0.0, 1.5, -14.0),
]
CLIMB_MS: list[float] = [c[1] for c in CLIMB]
# KEEPFIX2 (Marwan: "he should eat the lantern properly"): `eat`, the steal's swallow, side-on to the light: he rears
# back and his bell's maw gapes wide (bone fangs round its rim), holds wide while the light is pulled in, the maw lit
# from inside, the jaws snap shut, his head thrown back for the gulp and the glow sinking down his body, dimming.
# Per frame: roll, lean, head_dz, head_dy, maw (0 shut .. ~3 wide), maw_lit, gulp (-1 none, 0 throat .. 1 belly),
# gulp strength, dip. The steal (luxel/core/demo_steal.gd) sets the frame time itself.
EAT: list[tuple] = [
    (-5.0, 6.0, 3.0, 0.0, 0.8, 0.0, -1.0, 0.0, 2.0),
    (-12.0, 7.0, 4.0, 1.0, 1.8, 0.0, -1.0, 0.0, 2.5),
    (-16.0, 8.0, 5.0, 1.0, 2.6, 0.0, -1.0, 0.0, 3.0),
    (-18.0, 8.0, 5.0, 2.0, 2.8, 0.0, -1.0, 0.0, 3.0),
    (-16.0, 8.0, 5.0, 1.0, 2.6, 1.0, -1.0, 0.0, 3.0),
    (-30.0, 5.0, 3.0, -1.0, 0.5, 0.6, -1.0, 0.0, 1.5),
    (-45.0, 2.0, 1.0, -3.0, 0.0, 0.0, 0.0, 1.0, 0.0),
    (-35.0, 2.0, 1.0, -2.0, 0.0, 0.0, 0.35, 1.0, 0.0),
    (-20.0, 3.0, 1.5, 0.0, 0.0, 0.0, 0.7, 1.0, 0.5),
    (-14.0, 3.0, 1.5, 0.0, 0.0, 0.0, 1.0, 0.85, 0.5),
    (-14.0, 3.0, 1.5, 0.0, 0.0, 0.0, 1.0, 0.4, 0.3),
    (-14.0, 3.0, 1.5, 0.0, 0.0, 0.0, 1.0, 0.15, 0.3),
]

# MAWFIX rows: (maw, maw_lit, head_dy, wings, mouthglow 0..1)
MAW_OPEN: list[tuple] = [(0.5, 0.0, 0.0, 0.62, 0.0), (1.1, 0.1, -1.0, 0.7, 0.0), (1.8, 0.3, -2.0, 0.8, 0.0),
                         (2.5, 0.6, -3.0, 0.9, 0.2), (3.0, 0.9, -3.0, 0.95, 0.4), (3.2, 1.0, -3.0, 1.0, 0.5)]
MAW_HOLD: list[tuple] = [(3.2, 1.0, -3.0, 1.0, 0.5), (3.3, 1.0, -2.5, 0.97, 0.6), (3.2, 1.0, -2.0, 0.95, 0.5),
                         (3.1, 1.0, -2.5, 0.97, 0.4)]
MAW_STRAIN: list[tuple] = [(2.8, 1.0, -2.0, 0.95, 0.6), (2.3, 1.0, -1.0, 0.9, 0.7), (1.9, 1.0, -0.5, 0.88, 0.8),
                           (1.7, 1.0, 0.0, 0.86, 0.9)]
MAW_BURST: list[tuple] = [(3.4, 1.0, -4.0, 1.0, 0.8), (3.6, 1.0, -5.0, 1.05, 1.0), (3.6, 1.0, -5.0, 1.1, 1.0),
                          (3.4, 1.0, -4.0, 1.1, 1.0)]
MAW_ROWS: dict = {"maw_open": MAW_OPEN, "maw_hold": MAW_HOLD, "maw_strain": MAW_STRAIN, "maw_burst": MAW_BURST}

# name, loop, ms per frame (spec section 7)
ANIMS: list[tuple[str, bool, list[float]]] = [
    ("routine", True, [170.0] * 6),
    ("wake", False, [160.0] * 10),
    ("guard", True, [140.0] * 4),
    ("walk", True, [110.0] * 6),
    ("sweep_tell", False, [100.0] * 6),
    ("sweep_commit", False, [50.0] * 4),
    ("sweep_recover", True, [190.0] * 4),
    ("toll_tell", False, [100.0] * 3),
    ("toll_commit", False, [55.0] * 3),
    ("cap_tell", False, [92.0] * 6),
    ("cap_commit", False, [60.0] * 3),
    ("cap_recover", True, [190.0] * 4),
    ("vault_tell", False, [117.0] * 6),
    ("vault_air", True, [125.0] * 4),
    ("vault_land", False, [60.0] * 3),
    ("vault_recover", True, [190.0] * 4),
    ("volley_tell", False, [100.0] * 5),
    ("volley_commit", False, [50.0] * 2),
    ("snuff_tell", False, [140.0] * 5),
    ("snuff_hold", True, [150.0] * 4),
    ("lightsout_tell", False, [150.0] * 6),
    ("stagger", True, [120.0] * 6),
    ("phase2", False, [175.0] * 8),
    ("death", False, [160.0] * 10),
    ("guard_p2", True, [140.0] * 4),
    ("walk_p2", True, [110.0] * 6),
    ("sweep_tell_p2", False, [100.0] * 6),
    ("stagger_p2", True, [120.0] * 6),
    ("run", True, [60.0] * 6),          # the rush: a flat-out sprint, the body pitched forward over its stride
    ("run_p2", True, [60.0] * 6),
    ("devour", False, [100.0] * 8),     # staged scenes: a lunge, the bell mouth gaping over a light, the gulp
    ("devour_p2", False, [100.0] * 8),
    ("grip", False, [80.0] * 6),        # staged (D6 PIPKEEP): the stolen lantern held in a clawed hand, raised to the mouth
    ("grip_p2", False, [80.0] * 6),
    # D10 POUNCE (the Snuffer's Pounce, phase 2 of the demo hunt only; appended so every older frame keeps its place)
    ("pounce_tell_p2", False, [150.0] * 6),  # crouched, the snuffer raised overhead mouth-down, the free claw pointing
    ("pounce_air_p2", True, [90.0] * 4),     # the cone leading downward, the coat streaming
    ("snuff_hold_p2", True, [150.0] * 4),    # the pin: the cone pressed down on the light at his feet, its rim glowing
    ("snuff_torn_p2", False, [90.0, 90.0, 110.0, 110.0, 220.0, 220.0]),  # the light torn out: flung, two steps, slumped
    # KEEPRISE (2026-12-08, the Curfew Bell cutscene): he rises out of a pool of tar, crown first, the eye still dark;
    # the pool itself is code-drawn (luxel/enemies/curfew_keeper/rise_fx.gd); appended so every older frame keeps its place
    ("rise", False, RISE_MS),
    ("rise_p2", False, RISE_MS),
    # KEEPFIX2: the pit climb (the Curfew Bell plays this; `rise` stays for older captures); appended likewise
    ("climb", False, CLIMB_MS),
    ("climb_p2", False, CLIMB_MS),
    # KEEPFIX2: the steal's swallow (replaces `devour` in the steal; `devour` stays for older captures)
    ("eat", False, [100.0] * len(EAT)),
    ("eat_p2", False, [100.0] * len(EAT)),
    # SKYFALL: last 36 cells of the wrapped sheet, including the six spare cells on row 31.
    ("float", True, [150.0] * 8),
    ("rupture", False, [600.0, 500.0, 400.0, 300.0]),
    # MAWFIX (Marwan: "the keeper should have the mouth open ... fire the beam into the hood cap"): the sky's maw is his
    # bell's own mouth gaping into the fanged maw of `eat`, front-on, the stolen light blazing in his throat. Appended
    # so every older frame keeps its place. Per frame: maw (0 shut .. ~3.4 wide), maw_lit, head_dy, wings, mouthglow.
    ("maw_open", False, [120.0] * len(MAW_OPEN)),
    ("maw_hold", True, [140.0] * len(MAW_HOLD)),
    ("maw_strain", False, [90.0] * len(MAW_STRAIN)),
    ("maw_burst", False, [110.0] * len(MAW_BURST)),
]

V3 = tuple[float, float, float]


@dataclass
class Pose:
    dip: float = 0.0            # whole body lowered (knees bend), px
    lean: float = 0.0           # upper body forward lean, px
    head_dy: float = 0.0        # head offset (+ down / droop)
    head_dz: float = 0.0        # head forward snap
    roll: float = -14.0         # the wrong tilt of the bell (deg)
    eye: str = "ice"            # dim | ice | flare | pin | coral | coral_flare | out
    eye_dx: float = 0.0
    mouth: float = 0.0          # 0..1 bell mouth opening
    hem: float = 1.0            # hem half-width factor (tight < 1 < flared)
    sway: float = 0.0           # hem sway px
    butt: V3 = (-12.0, 14.0, 2.0)
    tip: V3 = (22.0, 44.0, 24.0)
    cone: V3 = (0.0, -0.55, 0.85)  # cone mouth direction (3D, normalised in draw)
    grips: tuple[float, ...] = (0.3, 0.64)   # left hand, right hand along the pole (None-like: <0 = free)
    lhand: V3 | None = None     # free left hand position
    rhand: V3 | None = None     # free right hand position
    feet: tuple[V3, V3] = ((-5.0, 0.0, 0.0), (5.0, 0.0, 0.0))
    kneel: float = 0.0          # 0..1 right knee to ground
    crack: float = 0.0          # 0..1 phase-2 crack
    seam: float = 0.0           # 0..1 ember seam on the coat
    p2: bool = False
    sx: float = 1.0
    sy: float = 1.0
    shadow: bool = True
    fx: tuple[str, ...] = ()
    fx_t: float = 0.0
    smear: tuple[float, float] | None = None  # sweep smear angles (deg, around vertical axis)
    collapse: float = 0.0       # death: 0..1 coat drains
    bell_off: float = 0.0       # death: 0..1 bell falls to ground
    breath: float = 0.0
    drip_phase: int = 0
    pole_on: bool = True
    split: float = 0.0          # 0..1 phase-2 bell split open (halves part, ember glow inside)
    wings: float = 0.0          # 0..1 cloak flared out between the arms (lights out)
    bell_down: bool = False     # bell hanging limp, crown towards the viewer (stagger)
    feet_w: float = 0.0         # extra stance width, px each side (braced)
    clang: bool = False         # toll ring vibration marks
    cone_hot: bool = False      # ember rim of the snuffer flares
    pitch: float = 0.0          # side view: the whole upper body pitched forward about the hips (deg); legs stay
    grip: float = 0.0           # 0..1 the free left claw holds the stolen lantern (staged steal); the squeeze tightens
    sink: float = -1.0          # KEEPRISE: px still sunk in the tar (>= 0 only for the rise); clipped at the ground
    sink_prev: float = -1.0     # the previous frame's sink (the part that just came up is the wettest)
    shed: int = 0               # V20B: rise settle frames (1, 2): standing, the tar sheds off him
    climb_fi: int = -1          # KEEPFIX2: the climb frame (CLIMB row): claws on the rim drawn after the clip
    arms_off: bool = False      # KEEPFIX2: the body's own arms aren't drawn (the climb draws them on the rim)
    tremble: int = 0            # KEEPFIX2: the whole body shaken this many px (the straining hold)
    maw: float = 0.0            # KEEPFIX2 eat: the bell's maw gaping (0 = not drawn), bone fangs round its rim
    maw_lit: float = 0.0        # KEEPFIX2 eat: the light inside the maw (0..1)
    gulp: float = -1.0          # KEEPFIX2 eat: the swallowed light's place down his body (0 throat .. 1 belly)
    gulp_k: float = 0.0         # KEEPFIX2 eat: its strength (dims at the end)
    jaws: bool = False          # MAWFIX: the sky maw's jaws: big bone fangs top and bottom, the blaze deep in the throat


def kf(u: float, keys: list[tuple[float, float]]) -> float:
    return KeyframeTrack(keys).sample(u)


def lerp3(a: V3, b: V3, t: float) -> V3:
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def ease(u: float) -> float:
    u = max(0.0, min(1.0, u))
    return u * u * (3.0 - 2.0 * u)


# Reference poles (3D: x = its right, y = up, z = forward)
REST_BUTT: V3 = (14.0, 0.0, 18.0)
REST_TIP: V3 = (24.0, 70.0, 24.0)
GUARD_BUTT: V3 = (-12.0, 16.0, 0.0)
GUARD_TIP: V3 = (27.0, 56.0, 22.0)
GUARD_CONE: V3 = (0.15, -0.9, 0.4)
CAP_GROUND: V3 = (10.0, 0.0, 36.0)   # where the cone mouth lands
BRACE_TIP: V3 = (17.0, 13.0, 14.0)   # toll: the snuffer planted mouth-down on the ground
BRACE_BUTT: V3 = (13.0, 66.0, 10.0)
PIN_TIP: V3 = (8.0, 13.0, 10.0)      # D10 POUNCE: the pin, the cone mouth planted on the light just in front of his feet


def _sweep_pole(phi: float, height: float) -> tuple[V3, V3]:
    """Pole held at the hands, pointing horizontally along phi (0 = forward, + = towards its left)."""
    hx, hy, hz = 0.0, 44.0, 4.0
    dx, dz = -math.sin(math.radians(phi)), math.cos(math.radians(phi))
    tip = (hx + dx * 31.0, height, hz + dz * 31.0)
    butt = (hx - dx * 12.0, hy + 2.0, hz - dz * 12.0)
    return butt, tip


def _unpitch(v: V3, hip: V3, pitch: float) -> V3:
    """Where a point must sit before the pitch so it lands at v (x right, y up, z forward) once the body is pitched."""
    r = math.radians(pitch)
    dy, dz = v[1] - hip[1], v[2] - hip[2]
    return (v[0], hip[1] + dy * math.cos(r) + dz * math.sin(r), hip[2] + dz * math.cos(r) - dy * math.sin(r))


def _unpitch_dir(v: V3, pitch: float) -> V3:
    r = math.radians(pitch)
    return (v[0], v[1] * math.cos(r) + v[2] * math.sin(r), v[2] * math.cos(r) - v[1] * math.sin(r))


def pose_for(anim: str, fi: int, nf: int) -> Pose:
    u = fi / max(1, nf - 1) if nf > 1 else 0.0
    ph = (fi / max(1, nf)) * math.tau
    base = anim[:-3] if anim.endswith("_p2") else anim
    p2 = anim.endswith("_p2") or anim in ("float", "rupture")
    eye_c = "coral" if p2 else "ice"
    p = Pose(p2=p2, crack=1.0 if p2 else 0.0, seam=1.0 if p2 else 0.0, eye=eye_c, drip_phase=fi,
             split=1.0 if p2 else 0.0, tip=GUARD_TIP, butt=GUARD_BUTT, cone=GUARD_CONE, lean=3.0, head_dz=1.5)

    if base == "float":
        # The first upstroke lifts his shoulders. The heavy feet and the torn train trail it by a quarter turn.
        s, lag = math.sin(ph), -math.cos(ph)
        return replace(p, shadow=False, pole_on=False, grips=(-1.0, -1.0), wings=0.62 + 0.19 * s,
                       dip=-1.5 * s, head_dy=lag, roll=-8.0 + lag * 6.0, breath=s, hem=1.2 + lag * 0.12,
                       sway=lag * 3.0, feet=((-6, 2 - lag, -3), (6, 4 + lag, 2)),
                       lhand=(-27 + lag * 2, 30 + s * 7, 9), rhand=(29 - lag * 2, 34 + s * 7, 12))
    if base in MAW_ROWS:
        mw, lit, hdy, wg, glow = MAW_ROWS[base][fi]
        sp = 26.0 + 6.0 * wg
        return replace(p, p2=True, crack=1.0, seam=1.0, split=0.0, eye="out", shadow=False, pole_on=False,
                       grips=(-1.0, -1.0), wings=wg, maw=mw, maw_lit=lit, head_dy=hdy, roll=0.0, dip=0.0, lean=0.0,
                       head_dz=1.5, breath=0.5, hem=1.2, mouth=0.0, lhand=(-sp, 28.0, 9.0), rhand=(sp, 28.0, 9.0),
                       feet=((-6, 2, -3), (6, 3, 2)), fx=("mouthglow",) if glow > 0.0 else (), fx_t=glow, jaws=True)
    if base == "rupture":
        span = 16 + 22 * u
        return replace(p, shadow=False, pole_on=False, grips=(-1.0, -1.0), wings=u, hem=1.0 + 0.35 * u,
                       dip=4 - 8 * u, head_dy=4 - 9 * u, lean=6 - 12 * u, roll=10 - 22 * u,
                       eye="coral_flare", split=0.55 + 0.45 * u, mouth=u, breath=u, sx=1.0 + 0.12 * u,
                       lhand=(-span, 22 + 25 * u, 9), rhand=(span, 22 + 25 * u, 9),
                       feet=((-6 - 3 * u, 2, -2), (6 + 3 * u, 3, 3)))
    if base == "routine":
        br = math.sin(ph)
        return replace(p, dip=1.0, lean=4.0, head_dy=4.0, head_dz=1.0, roll=20.0, eye="dim",
                       eye_dx=[-1, -1, 0, 1, 1, 0][fi % 6], breath=br, butt=REST_BUTT, tip=REST_TIP,
                       cone=(0.0, -1.0, 0.1), grips=(-1.0, 0.62), lhand=(-15.0, 14.0, 4.0),
                       sway=math.sin(ph) * 0.6)
    if base == "wake":
        lift = kf(u, [(0.0, 4.0), (0.35, -2.0), (1.0, 0.0)])
        roll = kf(u, [(0.0, 20.0), (0.25, 18.0), (0.5, -30.0), (0.75, -30.0), (1.0, -14.0)])
        eye = "dim" if u < 0.4 else ("flare" if u < 0.62 else "ice")
        dip = kf(u, [(0.0, 1.0), (0.45, 3.0), (0.8, -2.0), (1.0, 0.0)])
        t = ease((u - 0.55) / 0.45)
        butt = lerp3(REST_BUTT, GUARD_BUTT, t)
        tip = lerp3(REST_TIP, GUARD_TIP, t)
        lhand = None if t > 0.5 else (-14.0 + 6 * t, 20.0 + 10 * t, 4.0 + 4 * t)
        grips = (0.3, 0.64) if t > 0.5 else (-1.0, 0.62)
        fx = ("eyeflare",) if 0.4 <= u < 0.75 else ()
        return replace(p, dip=dip, lean=kf(u, [(0, 4.0), (0.6, 0.0), (1, 3.0)]), head_dy=lift, roll=roll, eye=eye,
                       butt=butt, tip=tip, grips=grips, lhand=lhand, head_dz=1.5 * t,
                       cone=lerp3((0.0, -1.0, 0.1), GUARD_CONE, t), fx=fx, fx_t=u)
    if base == "guard":
        # hunched, the snuffer hung forward over the target at head height
        br = math.sin(ph)
        return replace(p, breath=br, sway=math.sin(ph) * 0.8, dip=0.3 + 0.3 * br,
                       tip=(GUARD_TIP[0], GUARD_TIP[1] - 0.6 * br, GUARD_TIP[2]))
    if base == "walk":
        # a stalk: the snuffer shouldered, hanging behind its head like a gallows lamp, the free claw reaching ahead
        s = math.sin(ph)
        lift_l = max(0.0, math.sin(ph)) * 4.0
        lift_r = max(0.0, -math.sin(ph)) * 4.0
        dip = 2.0 if fi % 3 == 0 else (0.5 if fi % 3 == 1 else 0.0)
        feet = ((-5.0, lift_l, s * 7.0), (5.0, lift_r, -s * 7.0))
        return replace(p, dip=dip, feet=feet, sway=-s * 2.0, lean=6.0, head_dz=3.0, head_dy=1.0, roll=-20.0,
                       butt=(10.0, 38.0 - dip, 12.0), tip=(21.0, 72.0 - dip, -20.0), cone=(0.1, -1.0, -0.1 + 0.1 * s),
                       grips=(-1.0, 0.06), lhand=(-12.0, 30.0 - dip + s, 20.0 + s * 2.0), hem=1.05)
    if base == "run":
        # a sprint: the body thrown flat over its stride, the bell thrust out ahead, the coat and the snuffer
        # streaming behind, one claw reaching for the light
        s = math.sin(ph)
        c2 = abs(math.cos(ph))
        pitch = 54.0 + 4.0 * c2
        dip = 5.0 + 3.0 * c2
        lift_l = max(0.0, math.cos(ph)) * 8.0
        lift_r = max(0.0, -math.cos(ph)) * 8.0
        feet = ((-4.0, lift_l, s * 17.0), (4.0, lift_r, -s * 17.0))
        hip: V3 = (0.0, 29.0 - dip * 0.9, 0.6)
        butt = _unpitch((6.0, 31.0 - dip, 14.0), hip, pitch)
        tip = _unpitch((10.0, 46.0 - dip + s * 1.5, -30.0), hip, pitch)
        claw = _unpitch((-8.0, 27.0 - dip - s * 1.5, 31.0 + s * 2.0), hip, pitch)
        return replace(p, pitch=pitch, dip=dip, feet=feet, lean=4.0, sway=-5.0 + s * 1.5, hem=1.22 + 0.06 * s,
                       head_dz=5.0, head_dy=0.0, roll=-20.0 - pitch / 0.7 * 0.45, butt=butt, tip=tip,
                       cone=_unpitch_dir((0.1, -0.35, -0.95), pitch), grips=(-1.0, 0.1), lhand=claw,
                       cone_hot=True, eye=("coral_flare" if p2 else "flare") if fi % 3 == 0 else eye_c,
                       shadow=False)  # V20B KEEPFIX: no baked shadow (the runtime rim traced its top between his legs)
    if base == "devour":
        # frames 0-1 the lunge; 2-3 the bell mouth gapes down over the light; 4-5 it rears up, the light inside;
        # 6-7 the mouth shuts on it, the eye flares
        pitch = kf(u, [(0.0, 56.0), (0.3, 64.0), (0.45, 60.0), (0.72, 6.0), (1.0, -8.0)])
        dip = kf(u, [(0.0, 8.0), (0.4, 11.0), (0.72, 1.0), (1.0, 0.0)])
        mouth = kf(u, [(0.0, 0.35), (0.25, 1.0), (0.6, 1.0), (0.85, 0.25), (1.0, 0.0)])
        glow = kf(u, [(0.0, 0.0), (0.28, 0.2), (0.45, 1.0), (0.7, 0.8), (0.86, 0.25), (1.0, 0.0)])
        down = kf(u, [(0.0, 3.0), (0.4, 9.0), (0.72, -3.0), (1.0, -2.0)])
        hip2: V3 = (0.0, 29.0 - dip * 0.9, 0.6)
        butt = _unpitch((6.0, 30.0 - dip * 0.5, 10.0), hip2, pitch)
        tip = _unpitch((10.0, 48.0 - dip * 0.5, -30.0), hip2, pitch)
        claw = _unpitch((-8.0, 16.0 + 12.0 * ease((u - 0.45) / 0.4), 30.0 - 10.0 * ease((u - 0.45) / 0.4)), hip2, pitch)
        stance = 12.0 - 6.0 * ease((u - 0.5) / 0.5)
        return replace(p, pitch=pitch, dip=dip, feet=((-4.0, 0.0, stance), (4.0, 0.0, -stance)), lean=4.0,
                       sway=-4.0 * (1.0 - u), hem=1.2 - 0.15 * u, head_dz=3.0 + 2.0 * (1.0 - u), head_dy=down,
                       roll=-20.0 + pitch / 0.7 * kf(u, [(0.0, -0.45), (0.2, -0.2), (0.4, 0.5), (0.72, 0.9), (1.0, 1.0)]),
                       mouth=mouth, butt=butt, tip=tip, cone=_unpitch_dir((0.1, -0.35, -0.95), pitch),
                       grips=(-1.0, 0.1), lhand=claw, eye="pin", shadow=False,  # V20B KEEPFIX: no white eye cross
                       fx=(("mouthglow",) if glow > 0.05 else ()), fx_t=glow)  # after the gulp, no baked shadow (rim)
    if base == "grip":
        # the demo's steal (D6 PIPKEEP): the light caught in his free claw; he rears up out of the lunge, the bell
        # gaping, and lifts it to the mouth in a hand that squeezes tighter frame by frame (the lantern itself is
        # drawn above the night by luxel/core/demo_steal.gd at the measured "grip_lamp" point)
        pitch = kf(u, [(0.0, 30.0), (0.4, 6.0), (1.0, -4.0)])
        dip = kf(u, [(0.0, 5.0), (0.5, 1.0), (1.0, 0.0)])
        hip3: V3 = (0.0, 29.0 - dip * 0.9, 0.6)
        butt = _unpitch((6.0, 30.0 - dip * 0.5, 10.0), hip3, pitch)
        tip = _unpitch((10.0, 48.0 - dip * 0.5, -30.0), hip3, pitch)
        return replace(p, pitch=pitch, dip=dip, feet=((-4.0, 0.0, 7.0), (4.0, 0.0, -7.0)), lean=4.0, sway=-1.0,
                       hem=1.08, head_dz=3.0, head_dy=kf(u, [(0.0, 1.0), (1.0, -3.0)]), roll=-20.0 + pitch / 0.7 * 0.9,
                       mouth=1.0, butt=butt, tip=tip, cone=_unpitch_dir((0.1, -0.35, -0.95), pitch), grips=(-1.0, 0.1),
                       lhand=(-8.0, 40.0, 26.0), eye="pin", fx=("mouthglow",), fx_t=0.3 + 0.4 * u, grip=0.35 + 0.65 * u,
                       shadow=False)
    if base == "sweep_tell":
        t = ease(u)
        b, tp = _sweep_pole(-130.0, 68.0)
        butt = lerp3(GUARD_BUTT, (b[0], 54.0, b[2]), t)
        tip = lerp3(GUARD_TIP, tp, t)
        return replace(p, butt=butt, tip=tip, lean=3.0 - 6.0 * t, dip=1.5 * t, roll=-14.0 + 10.0 * t,
                       eye=("coral_flare" if p2 else "flare") if u > 0.6 else eye_c, sway=-2.0 * t,
                       cone=(0.7, -0.3, -0.5), fx=("eyeflare",) if u > 0.6 else (), fx_t=u, hem=1.0 + 0.1 * t,
                       head_dz=1.5 - 2.5 * t)
    if base == "sweep_commit":
        phis = [-60.0, 10.0, 70.0, 105.0]
        prev = [-130.0, -60.0, 10.0, 70.0]
        hts = [46.0, 34.0, 26.0, 22.0]
        b, tp = _sweep_pole(phis[fi], hts[fi])
        return replace(p, butt=b, tip=tp, lean=[1.0, 5.0, 6.0, 5.0][fi], dip=[1.5, 2.5, 3.0, 3.0][fi],
                       roll=[-6.0, -20.0, -26.0, -24.0][fi], sway=[0.0, 2.5, 4.0, 3.0][fi], hem=1.15,
                       cone=(-math.sin(math.radians(phis[fi])), -0.7, math.cos(math.radians(phis[fi]))),
                       smear=(prev[fi], phis[fi]), sx=[1.0, 1.02, 1.03, 1.02][fi], sy=[1.0, 0.97, 0.96, 0.98][fi])
    if base == "sweep_recover":
        k = math.sin(ph)
        return replace(p, butt=(-2.0, 32.0 - k * 0.5, 10.0), tip=(-24.0, 3.0, 22.0 + k), lean=5.0,
                       dip=2.5 + 0.5 * k, head_dy=5.0, head_dz=1.0, roll=24.0, eye="pin" if not p2 else "coral",
                       grips=(0.15, 0.32), cone=(-0.8, -0.4, 0.3), sway=1.0 + k * 0.5)
    if base in ("toll_tell", "toll_commit"):
        # braced: feet wide, the snuffer planted mouth-down beside it, both claws stacked on the pole top
        if base == "toll_tell":
            snap = [0.3, 1.0, 1.0][fi]
            return replace(p, butt=BRACE_BUTT, tip=BRACE_TIP, cone=(0.0, -1.0, 0.0), grips=(0.04, 0.16),
                           feet=((-6.0, 0.0, -2.0), (6.0, 0.0, 2.0)), feet_w=4.0 * snap, dip=1.5 + 3.0 * snap,
                           head_dz=1.5 + 3.5 * snap, head_dy=-1.0 * snap, lean=3.0 + 2.0 * snap,
                           roll=-14.0 - 10.0 * snap, eye="coral_flare" if p2 else "flare", fx=("eyeflare",),
                           fx_t=snap, hem=1.0 + 0.12 * snap, cone_hot=fi >= 1)
        j = [1.0, -1.0, 0.5][fi]
        return replace(p, butt=BRACE_BUTT, tip=BRACE_TIP, cone=(0.0, -1.0, 0.0), grips=(0.04, 0.16),
                       feet=((-6.0, 0.0, -2.0), (6.0, 0.0, 2.0)), feet_w=4.0, dip=4.5, head_dz=5.0,
                       head_dy=j, lean=5.0, roll=-24.0 + j * 10.0, eye="coral" if p2 else "ice", clang=True,
                       fx_t=fi / 2.0, cone_hot=True, hem=1.12, sway=j * 1.5,
                       sx=[1.08, 0.96, 1.03][fi], sy=[0.94, 1.04, 0.98][fi])
    if base == "cap_tell":
        t = ease(u)
        up_tip: V3 = (14.0, 81.0, 6.0)
        up_butt: V3 = (4.0, 44.0, -6.0)
        return replace(p, butt=lerp3(GUARD_BUTT, up_butt, t), tip=lerp3(GUARD_TIP, up_tip, t),
                       cone=lerp3(GUARD_CONE, (0.0, -1.0, 0.25), t), lean=3.0 - 5.0 * t, dip=-1.0 * t,
                       roll=-14.0 - 8.0 * t, grips=(0.18, 0.42), eye=("coral_flare" if p2 else "flare") if u > 0.5 else eye_c,
                       fx=("eyeflare",) if u > 0.5 else (), fx_t=u, head_dy=-1.0 * t)
    if base == "cap_commit":
        g = CAP_GROUND
        tips = [(12.0, 54.0, 32.0), (g[0], 12.0, g[2]), (g[0], 12.0, g[2])]
        butts = [(2.0, 48.0, 2.0), (0.0, 42.0, 10.0), (0.0, 41.0, 10.0)]
        return replace(p, tip=tips[fi], butt=butts[fi], cone=(0.0, -1.0, 0.0 if fi else 0.6), grips=(0.1, 0.3),
                       lean=[4.0, 7.0, 7.0][fi], dip=[2.0, 4.0, 4.5][fi], roll=[-24.0, -30.0, -28.0][fi],
                       fx=("dust",) if fi >= 1 else (), fx_t=fi / 2.0, sway=[2.0, 3.0, 2.0][fi], cone_hot=fi >= 1,
                       head_dz=3.0, sx=[1.0, 1.06, 1.03][fi], sy=[1.0, 0.95, 0.97][fi])
    if base == "cap_recover":
        k = math.sin(ph)
        g = CAP_GROUND
        return replace(p, tip=(g[0], 12.0, g[2]), butt=(0.0, 38.0 - k, 8.0 - 2 * k), cone=(0.0, -1.0, 0.0),
                       grips=(0.1, 0.3), lean=6.0 - 2.0 * k, dip=3.5, head_dy=3.0, roll=22.0,
                       eye="pin" if not p2 else "coral", sway=-k)
    if base == "vault_tell":
        t = ease(u)
        return replace(p, butt=lerp3(GUARD_BUTT, (4.0, 0.0, 24.0), t), tip=lerp3(GUARD_TIP, (-2.0, 66.0, 0.0), t),
                       cone=lerp3(GUARD_CONE, (0.0, -1.0, 0.2), t), grips=(0.55, 0.72), dip=6.0 * t, lean=3.0 + 1.0 * t,
                       head_dy=2.0 * t, hem=1.0 - 0.28 * t, roll=-14.0 + 4.0 * t,
                       eye=("coral_flare" if p2 else "flare") if u > 0.6 else eye_c,
                       fx=("eyeflare",) if u > 0.6 else (), fx_t=u, sx=1.0 + 0.05 * t, sy=1.0 - 0.06 * t)
    if base == "vault_air":
        k = math.sin(ph)
        return replace(p, butt=(4.0, 8.0, -28.0), tip=(0.0, 46.0, 8.0), cone=(0.0, -0.6, -0.8),
                       grips=(0.75, 0.9), feet=((-6.0, 12.0 + k, -6.0), (6.0, 14.0 - k, -2.0)),
                       hem=1.45 + 0.08 * k, sway=-3.0 + k, lean=4.0, dip=-2.0, roll=-30.0, shadow=False,
                       head_dz=2.0)
    if base == "vault_land":
        return replace(p, butt=(13.0, 0.0, 10.0), tip=(17.0, 72.0, 6.0), cone=(0.0, -1.0, 0.1),
                       grips=(-1.0, 0.55), lhand=(-16.0, 10.0, 8.0), dip=[7.0, 4.0, 2.0][fi],
                       sx=[1.16, 1.06, 1.0][fi], sy=[0.84, 0.94, 1.0][fi], hem=[1.35, 1.2, 1.05][fi],
                       fx=("dust_feet",), fx_t=fi / 2.0, lean=3.0, roll=-20.0)
    if base == "vault_recover":
        k = math.sin(ph)
        tilt = 3.0 * k
        return replace(p, butt=(13.0, 0.0, 10.0), tip=(17.0 + tilt, 72.0, 6.0 - tilt), cone=(0.0, -1.0, 0.1),
                       grips=(0.4, 0.52), dip=2.5, lean=-1.0 - k, head_dy=3.0, roll=20.0, head_dz=0.0,
                       eye="pin" if not p2 else "coral", sway=k)
    if base == "volley_tell":
        # the head thrown back, the bell mouth gaping and filling with light; the pole held low across the hips
        t = ease(u)
        return replace(p, mouth=t, head_dy=-3.0 * t, head_dz=1.5 - 4.0 * t, lean=3.0 - 7.0 * t, roll=-14.0 + 14.0 * t,
                       eye="pin", hem=1.0 + 0.2 * t, butt=lerp3(GUARD_BUTT, (-18.0, 22.0, 8.0), t),
                       tip=lerp3(GUARD_TIP, (24.0, 22.0, 10.0), t), cone=lerp3(GUARD_CONE, (0.3, -0.9, 0.2), t),
                       grips=(0.12, 0.62), feet_w=2.0 * t, fx=("mouthglow",) if u > 0.2 else (), fx_t=u)
    if base == "volley_commit":
        return replace(p, mouth=1.0, head_dy=-4.0 + fi, head_dz=-3.5, lean=-5.0 + fi, roll=0.0, eye="pin",
                       butt=(-18.0, 22.0, 8.0), tip=(24.0, 22.0, 10.0), cone=(0.3, -0.9, 0.2), grips=(0.12, 0.62),
                       feet_w=2.0, hem=1.2, fx=("mouthflash", "mouthglow") if fi == 0 else ("mouthglow",), fx_t=1.0,
                       sx=[0.94, 1.0][fi], sy=[1.05, 1.0][fi])
    if base == "snuff_tell":
        t = ease(u)
        return replace(p, butt=lerp3(GUARD_BUTT, (-2.0, 34.0, -6.0), t), tip=lerp3(GUARD_TIP, (2.0, 60.0, 34.0), t),
                       cone=lerp3(GUARD_CONE, (0.0, -1.0, 0.3), t), grips=(-1.0, 0.25),
                       lhand=lerp3((-12.0, 28.0, 8.0), (-8.0, 40.0, 32.0), t),
                       lean=3.0 + 4.0 * t, dip=-1.5 * t, head_dz=1.5 + 2.0 * t, head_dy=1.0 * t, roll=-14.0 - 12.0 * t,
                       eye="pin", hem=1.0 - 0.1 * t)
    if base == "snuff_hold" and p2:
        # D10 POUNCE pin: crouched over the light, both hands driving the pole straight down, the cone's rim hot
        k = math.sin(ph)
        return replace(p, tip=PIN_TIP, butt=(5.0, 68.0 - k, -3.0), cone=(0.0, -1.0, 0.0), grips=(0.32, 0.5),
                       lean=10.0 + k * 0.8, dip=6.0 + k, head_dy=4.0, head_dz=4.0, roll=16.0 + 2.0 * k, eye="coral",
                       hem=1.15, feet_w=2.0, sway=k * 0.6, cone_hot=True)
    if base == "pounce_tell":
        # crouched and coiled, the snuffer lifted high overhead mouth-down, the free claw pointing at the light
        t = ease(min(1.0, u / 0.6))
        tr = math.sin(fi * 2.7) * 0.6 if u > 0.6 else 0.0
        return replace(p, butt=lerp3(GUARD_BUTT, (8.0, 58.0, -16.0), t), tip=lerp3(GUARD_TIP, (-18.0, 86.0, 30.0), t),
                       cone=lerp3(GUARD_CONE, (0.0, -1.0, 0.25), t), grips=(-1.0, 0.25),
                       lhand=lerp3((-12.0, 28.0, 8.0), (-8.0, 34.0, 34.0), t),
                       dip=5.0 * t + tr, lean=3.0 + 5.0 * t, head_dz=1.5 + 2.5 * t, head_dy=1.5 * t, roll=-14.0 - 8.0 * t,
                       eye="coral_flare" if u > 0.25 else eye_c, fx=("eyeflare",) if u > 0.25 else (), fx_t=u,
                       hem=1.0 - 0.15 * t, feet_w=2.0 * t, sx=1.0 + 0.04 * t, sy=1.0 - 0.05 * t)
    if base == "pounce_air":
        k = math.sin(ph)
        return replace(p, butt=(6.0, 52.0, -22.0), tip=(-10.0, 30.0, 34.0), cone=(0.0, -0.75, 0.65), grips=(0.3, 0.55),
                       feet=((-6.0, 14.0 + k, -8.0), (6.0, 16.0 - k, -4.0)), hem=1.5 + 0.08 * k, sway=-4.0 + k,
                       lean=9.0, dip=-3.0, roll=-26.0, shadow=False, head_dz=3.0, eye="coral_flare",
                       fx=("eyeflare",), fx_t=0.9)
    if base == "eat":
        rl, ln, hdz, hdy, maw, lit, gp, gk, dp = EAT[fi]
        return replace(p, roll=rl, lean=ln, head_dz=hdz, head_dy=hdy, maw=maw, maw_lit=lit, gulp=gp, gulp_k=gk, dip=dp,
                       mouth=0.0, eye="out" if maw > 0.0 else "pin", shadow=False, split=0.0, butt=(-8.0, 2.0, -16.0),
                       tip=(-10.0, 62.0, -24.0), cone=(0.0, -1.0, -0.1), grips=(-1.0, 0.62), lhand=(-10.0, 30.0, 14.0) if gp < 0.0 else (-6.0, 30.0, 8.0),
                       sway=-2.0 if fi < 5 else 0.0, hem=1.1)
    if base == "climb":
        sk, _ms, cr, cl, _leg, trem, ln, hdy, hdz, rl = CLIMB[fi]
        skp = CLIMB[fi - 1][0] if fi > 0 else sk + 6.0
        q = replace(p, sink=sk, sink_prev=skp, eye="out", shadow=False, lean=ln, head_dy=hdy, head_dz=hdz, roll=rl,
                    hem=1.1, breath=0.0, drip_phase=fi, climb_fi=fi, tremble=trem, dip=-1.0 if cr in ("heave", "press") else 0.5,
                    shed=max(0, fi - 19))
        if fi <= 17:
            return replace(q, pole_on=False, arms_off=True, grips=(-1.0, -1.0))
        if fi == 18:  # the snuffer comes up out of the pool, cone first trailing tar (the rise's frame 7)
            return replace(q, grips=(-1.0, 0.75), lhand=(-15.0, 6.0, 10.0), butt=(16.0, -14.0, 14.0),
                           tip=(18.0, 34.0, 20.0), cone=(0.0, -1.0, 0.15))
        if fi == 19:
            return replace(q, grips=(-1.0, 0.55), lhand=(-13.0, 22.0, 9.0), butt=(-2.0, 14.0, 4.0),
                           tip=(24.0, 52.0, 22.0), cone=(0.1, -0.8, 0.35))
        return replace(q, butt=GUARD_BUTT, tip=GUARD_TIP, cone=GUARD_CONE, grips=(0.3, 0.64))
    if base == "rise":
        # KEEPRISE: up out of the tar, crown first with the head bowed, a claw slapped on the surface to drag the rest
        # out, the snuffer pulled up last; he straightens to his guard; the eye stays dark (the cutscene lights it)
        sk = RISE_SINK[fi]
        skp = RISE_SINK[fi - 1] if fi > 0 else sk + 6.0
        kp = min(9.0, fi * 9.0 / (RISE_CLIMB - 1))  # V20B: the key pose this frame stands at
        u = kp / 9.0
        fi_raw = fi
        fi = int(round(kp))
        t = ease(kf(u, [(0.0, 0.0), (0.55, 0.25), (1.0, 1.0)]))
        q = replace(p, sink=sk, sink_prev=skp, eye="out", shadow=False, dip=3.0 * (1.0 - t), lean=9.0 - 6.0 * t,
                    head_dy=kf(u, [(0.0, -4.0), (0.35, -2.0), (0.7, 2.0), (1.0, 0.0)]), head_dz=2.0 - 0.5 * t, roll=kf(u, [(0.0, 30.0), (0.5, 10.0), (0.85, -10.0), (1.0, -14.0)]),
                    hem=1.12 - 0.12 * t, sway=1.5 * math.sin(kp * 1.7) * (1.0 - t), breath=0.0, drip_phase=fi_raw,
                    shed=max(0, fi_raw - RISE_CLIMB + 1))
        if fi <= 6:
            # the snuffer is still under: the right arm reaches down into the tar for it
            lh: V3 = (-17.0, sk + 1.0, 9.0) if fi >= 3 else (-12.0, sk - 10.0, 6.0)
            return replace(q, pole_on=False, grips=(-1.0, -1.0), lhand=lh, rhand=(13.0, sk - 12.0, 5.0))
        if fi == 7:  # the pole comes up out of the pool, cone first trailing tar
            return replace(q, grips=(-1.0, 0.75), lhand=(-15.0, 6.0, 10.0), butt=(16.0, 2.0 + sk - 16.0, 14.0),
                           tip=(18.0, 34.0 + sk, 20.0), cone=(0.0, -1.0, 0.15))
        if fi == 8:
            return replace(q, grips=(-1.0, 0.55), lhand=(-13.0, 22.0, 9.0), butt=(-2.0, 14.0 + sk, 4.0),
                           tip=(24.0, 52.0 + sk, 22.0), cone=(0.1, -0.8, 0.35))
        return replace(q, butt=GUARD_BUTT, tip=GUARD_TIP, cone=GUARD_CONE, grips=(0.3, 0.64))
    if base == "snuff_torn":
        # the light torn out through him: cone flung up and back, bell knocked back, eye blown to a point; two
        # staggering steps; slumped (the last two frames loop through the 1.4 s reel)
        if fi <= 1:
            return replace(p, tip=(-6.0, 84.0 - 4.0 * fi, -18.0), butt=(8.0, 30.0, 14.0), cone=(-0.1, 0.2, -1.0),
                           grips=(0.4, 0.6), head_dy=-4.0 + 2.0 * fi, head_dz=-3.0, lean=-8.0 + 2.0 * fi, roll=24.0,
                           eye="pin" if fi == 0 else "dim", hem=1.25, sway=3.0, fx=("crackflash",) if fi == 0 else (),
                           fx_t=0.5, sx=0.96, sy=1.04)
        if fi <= 3:
            st = 1.0 if fi == 2 else -1.0
            return replace(p, tip=(10.0, 50.0, -6.0), butt=(4.0, 18.0, 12.0), cone=(0.3, -0.6, -0.5),
                           grips=(0.4, 0.6), feet=((-5.0, 2.0 + 2.0 * st, -6.0 * st), (5.0, 2.0 - 2.0 * st, 5.0 * st)),
                           lean=-4.0 + 3.0 * (fi - 2), head_dy=2.0, head_dz=0.0, roll=14.0, eye="dim", hem=1.15,
                           sway=2.0 * st)
        k = 1.0 if fi == 5 else 0.0
        return replace(p, kneel=0.0, dip=8.0 + k, lean=10.0, head_dy=8.0 + k, head_dz=3.0, roll=8.0 + 2.0 * k,
                       tip=(20.0, 2.0, 22.0), butt=(6.0, 30.0 - k, 4.0), cone=(0.6, -0.2, 0.7), grips=(-1.0, 0.6),
                       lhand=(-12.0, 12.0 - k, 8.0), eye="dim", hem=1.2, sway=0.5 * k)
    if base == "snuff_hold":
        k = math.sin(ph)
        g: V3 = (0.0, 0.0, 28.0)
        return replace(p, tip=(g[0], 12.0, g[2]), butt=(0.0, 54.0 - k, 6.0), cone=(0.0, -1.0, 0.0),
                       grips=(0.82, 0.92), lean=8.0 + k * 0.8, dip=2.0 + k * 0.6, head_dy=3.0, head_dz=2.0,
                       roll=12.0, eye="pin" if not p2 else "coral", cone_hot=True)
    if base == "lightsout_tell":
        # arms flung wide, the cloak spread between them like wings; the head tolls twice
        toll = 1.0 if fi in (1, 4) else (0.4 if fi in (2, 5) else 0.0)
        t = ease(min(1.0, u * 2.0))
        return replace(p, butt=lerp3(GUARD_BUTT, (14.0, 50.0, 2.0), t), tip=lerp3(GUARD_TIP, (36.0, 60.0, 2.0), t),
                       cone=lerp3(GUARD_CONE, (0.2, -1.0, 0.0), t), grips=(-1.0, 0.12 + 0.5 * t),
                       lhand=lerp3((-13.0, 28.0, 8.0), (-33.0, 58.0, 2.0), t), wings=t,
                       hem=1.0 + 0.35 * t, dip=-2.0 * t, lean=3.0 - 3.0 * t, head_dz=1.5 - 1.5 * t,
                       roll=-14.0 + toll * 16.0, head_dy=-toll, feet_w=2.0 * t,
                       eye=("coral_flare" if p2 else "flare") if toll >= 1.0 else eye_c,
                       fx=("eyeflare",) if toll >= 1.0 else (), fx_t=0.9)
    if base == "stagger":
        # Toll Break: slumped on one knee, the bell hanging limp and tipped (crown to us), the pole dropped, claws on the ground
        k = math.sin(ph)
        return replace(p, kneel=1.0, dip=12.0, lean=8.0, head_dy=12.0, head_dz=4.0, roll=10.0 * k,
                       mouth=0.0, eye="out", butt=(-22.0, 1.0, -16.0), tip=(18.0, 1.0, 20.0), cone=(0.6, -0.2, 0.7),
                       grips=(-1.0, -1.0), lhand=(-12.0, 3.0, 10.0), rhand=(11.0, 2.0 + 0.6 * k, 9.0),
                       hem=1.25, sway=k * 0.5, bell_down=True, fx=("drool",), fx_t=fi / 6.0)
    if base == "phase2":
        crack = ease(kf(u, [(0.0, 0.0), (0.15, 0.25), (0.5, 1.0)]))
        rear = kf(u, [(0.0, 0.0), (0.3, 1.0), (0.6, 1.0), (1.0, 0.0)])
        eye = "ice" if u < 0.45 else ("coral_flare" if u < 0.7 else "coral")
        up_tip: V3 = (16.0, 80.0, 4.0)
        return replace(p, crack=crack, split=ease((u - 0.3) / 0.35), seam=ease((u - 0.45) / 0.5),
                       roll=-14.0 - 16.0 * rear + 6.0 * math.sin(fi * 2.1),
                       head_dy=-3.0 * rear, lean=3.0 - 6.0 * rear, dip=-1.5 * rear, eye=eye,
                       tip=lerp3(GUARD_TIP, up_tip, rear), butt=lerp3(GUARD_BUTT, (-8.0, 34.0, 4.0), rear),
                       cone=lerp3(GUARD_CONE, (0.0, -1.0, 0.1), rear),
                       hem=1.0 + 0.2 * rear, fx=("crackflash",) if 0.3 <= u <= 0.7 else (), fx_t=u,
                       p2=u > 0.45, sx=1.0 - 0.03 * rear, sy=1.0 + 0.03 * rear)
    if base == "death":
        kneel = ease(u / 0.3)
        bell_off = ease((u - 0.3) / 0.35)
        collapse = ease((u - 0.45) / 0.55)
        eye = "coral" if u < 0.15 else ("pin" if u < 0.25 else "out")
        return replace(p, kneel=kneel, dip=10.0 * kneel, lean=6.0 * kneel, head_dy=6.0 * kneel, roll=14.0 + 20.0 * kneel,
                       eye=eye, crack=1.0, seam=1.0 - collapse, p2=True, bell_off=bell_off, collapse=collapse,
                       split=max(0.0, 1.0 - 2.0 * bell_off),
                       butt=lerp3(GUARD_BUTT, (9.0, 0.0, -10.0), kneel), tip=lerp3(GUARD_TIP, (24.0, 0.0, 4.0), kneel),
                       cone=(0.6, -0.2, 0.7), grips=(-1.0, 0.06 if kneel > 0.6 else 0.6),
                       lhand=(-8.0, 14.0 - 8.0 * collapse, 8.0), hem=1.0 + 0.35 * kneel, fx=("drain",) if u > 0.4 else (),
                       fx_t=u)
    return p


# =============================================================================
# Projection (per facing direction) and drawing helpers
# =============================================================================
def proj(d: str, v: V3) -> tuple[float, float]:
    x, y, z = v
    if d == "front":
        return AX - x, AY - y + z * 0.7
    if d == "back":
        return AX + x, AY - y - z * 0.7
    return AX + z, AY - y + x * 0.35


def depth(d: str, v: V3) -> float:
    if d == "front":
        return v[2]
    if d == "back":
        return -v[2]
    return v[0]


def norm3(v: V3) -> V3:
    m = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]) or 1.0
    return (v[0] / m, v[1] / m, v[2] / m)


def ell_pts(cx: float, cy: float, rx: float, ry: float, deg: float, n: int = 28) -> list[tuple[float, float]]:
    out = []
    for i in range(n):
        a = i / n * math.tau
        out.append(rot_pt(cx + math.cos(a) * rx, cy + math.sin(a) * ry, cx, cy, deg))
    return out


def draw_pole(buf: PixelBuf, d: str, butt: V3, tip: V3) -> None:
    x0, y0 = proj(d, butt)
    x1, y1 = proj(d, tip)
    n = max(1, int(math.hypot(x1 - x0, y1 - y0)))
    # lit edge on the WNW side of the shaft
    ox, oy = (-1.0, 0.0) if abs(y1 - y0) >= abs(x1 - x0) else (0.0, -1.0)
    buf.line(x0 + ox, y0 + oy, x1 + ox, y1 + oy, "dusk")
    buf.line(x0, y0, x1, y1, "void")
    for i in range(3, n + 1, 7):
        t = i / n
        buf.set(x0 + (x1 - x0) * t + ox, y0 + (y1 - y0) * t + oy, "mauve")
    buf.set(x0, y0, "night")


def draw_cone(buf: PixelBuf, d: str, tip: V3, cdir: V3, ground: bool = False,
              pole_dir: tuple[float, float] | None = None, hot: bool = False) -> tuple[float, float]:
    """Black iron candle-snuffer: apex on the pole tip, a flared mouth along cdir, a thin ember rim.
    It always draws as a cone: when cdir points along the view axis it leans along the pole instead."""
    c = norm3(cdir)
    ln = 15.0
    apex = proj(d, tip)
    m = proj(d, (tip[0] + c[0] * ln, tip[1] + c[1] * ln, tip[2] + c[2] * ln))
    vx, vy = m[0] - apex[0], m[1] - apex[1]
    sl = math.hypot(vx, vy)
    if sl < 10.0:
        px_, py_ = pole_dir if pole_dir is not None else (0.0, 1.0)
        # lean along the pole sideways, but always hang mouth-down (gravity), never point up
        vx, vy = vx + px_ * 6.0, vy + 11.0
        k = 12.0 / max(0.5, math.hypot(vx, vy))
        vx, vy = vx * k, vy * k
        m = (apex[0] + vx, apex[1] + vy)
        sl = 12.0
    ux, uy = vx / sl, vy / sl
    nx, ny = -uy, ux
    hw = 6.8
    # concave flare: a narrow neck that bells out at the mouth (not a straight party-hat triangle)
    left, right = [], []
    for i in range(7):
        t = i / 6
        w = 1.1 + (hw - 1.1) * (t ** 1.8)
        bx, by = apex[0] + vx * t, apex[1] + vy * t
        left.append((bx + nx * w, by + ny * w))
        right.append((bx - nx * w, by - ny * w))
    lip = (apex[0] + vx * 1.06, apex[1] + vy * 1.06)
    pts = left + [(lip[0] + nx * (hw + 0.6), lip[1] + ny * (hw + 0.6)), (lip[0] - nx * (hw + 0.6), lip[1] - ny * (hw + 0.6))] + right[::-1]
    buf.shaded_poly(pts, CONE)
    # finial knob and hook where the pole meets it
    buf.set(apex[0] - ux * 1.5, apex[1] - uy * 1.5, "dusk")
    buf.set(apex[0] - ux * 2.5, apex[1] - uy * 2.5, "mauve")
    # a cold iron glint along the lit flank
    lit = 1.0 if (nx * -0.7 + ny * -0.7) > 0 else -1.0
    for t in (0.3, 0.45, 0.6):
        w = 1.1 + (hw - 1.1) * (t ** 1.8) - 1.0
        buf.set(apex[0] + vx * t + nx * w * lit, apex[1] + vy * t + ny * w * lit, "mauve")
    # riveted band
    t = 0.5
    w = 1.1 + (hw - 1.1) * (t ** 1.8)
    bx, by = apex[0] + vx * t, apex[1] + vy * t
    buf.line(bx - nx * w, by - ny * w, bx + nx * w, by + ny * w, "night")
    buf.set(bx, by, "mauve")
    # mouth: black inside when it faces the viewer
    facing = c[2] if d == "front" else (-c[2] if d == "back" else c[0] * 0.4)
    facing += -c[1] * 0.35
    if facing > 0.15 or ground:
        depth_px = 1.5 if ground else 1.0 + 2.0 * min(1.0, facing)
        buf.shaded_poly([(lip[0] - nx * hw, lip[1] - ny * hw), (lip[0] + nx * hw, lip[1] + ny * hw),
                         (lip[0] + nx * (hw - 1.5) - ux * depth_px, lip[1] + ny * (hw - 1.5) - uy * depth_px),
                         (lip[0] - nx * (hw - 1.5) - ux * depth_px, lip[1] - ny * (hw - 1.5) - uy * depth_px)],
                        ("void", "void"), protect=True)
    # thin ember rim: the last of every flame it has eaten
    rim = "apricot" if hot else "coral"
    buf.line(lip[0] - nx * (hw + 0.4), lip[1] - ny * (hw + 0.4), lip[0] + nx * (hw + 0.4), lip[1] + ny * (hw + 0.4), rim, protect=True)
    buf.set(lip[0] + nx * 1.0 * lit, lip[1] + ny * 1.0 * lit, "gold" if hot else "apricot", protect=True)
    if hot:
        buf.set(lip[0] - nx * 3.0 * lit, lip[1] - ny * 3.0 * lit, "gold", protect=True)
    return lip


def draw_arm(buf: PixelBuf, d: str, sh: V3, hand: V3, free: bool) -> None:
    x0, y0 = proj(d, sh)
    x1, y1 = proj(d, hand)
    # elbow sags down and out: long, thin, wrong
    mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5 + 3.0
    buf.bezier_limb((x0, y0), (mx, my), (x1, y1), 2.8, 1.1, SLEEVE)
    # a torn cuff hanging off the forearm
    cx_, cy_ = x0 + (x1 - x0) * 0.62, y0 + (y1 - y0) * 0.62 + 2.0
    buf.set(cx_, cy_ + 1, "night")
    buf.set(cx_ + 1, cy_ + 2, "void")
    buf.circle(x1, y1, 1.3, "void")
    dx, dy = x1 - mx, y1 - my
    dl = math.hypot(dx, dy) or 1.0
    dx, dy = dx / dl, dy / dl
    if free:
        # long bone claws, splayed
        for a in (-38.0, 0.0, 38.0):
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            cx2, cy2 = dx * ca - dy * sa, dx * sa + dy * ca
            ln = 4.5 if a == 0.0 else 3.5
            buf.line(x1 + cx2, y1 + cy2, x1 + cx2 * (ln - 1), y1 + cy2 * (ln - 1), "mauve", protect=True)
            buf.set(x1 + cx2 * ln, y1 + cy2 * ln, "stone", protect=True)
    else:
        # claws hooked over the pole
        buf.set(x1 + dx * 1.5 - dy, y1 + dy * 1.5 + dx, "stone", protect=True)
        buf.set(x1 + dx * 1.5 + dy, y1 + dy * 1.5 - dx, "mauve", protect=True)


def draw_grip_arm(buf: PixelBuf, d: str, sh: tuple[float, float], mouth: tuple[float, float], clench: float,
                  u: float) -> tuple[float, float, float, float]:
    """The staged steal's claw (screen space, facing right): a long sleeve thrust up from the shoulder, a dark palm at
    the lantern's back and bottom, three thick hooked fingers wrapped over its front and a thumb under it. Returns the
    lantern's centre (where demo_steal.gd draws the 2x lantern: x -5..+4, y -10..+5 round it) and the elbow."""
    e = ease(u)
    lx = mouth[0] + 12.0 - 7.0 * e
    ly = mouth[1] + 26.0 - 17.0 * e
    pxm, pym = lx - 8.0, ly + 4.0             # the palm: behind and below the lantern
    wx, wy = pxm - 3.0, pym + 3.0             # the wrist
    ex, ey = (sh[0] + wx) * 0.5 - 4.0, max(sh[1], wy) + 6.0  # the elbow sags down and back: long, wrong
    buf.bezier_limb((sh[0], sh[1]), (ex, ey), (wx, wy), 3.4, 2.0, SLEEVE)
    buf.set(ex - 1, ey + 2, "night")          # the torn cuff
    buf.set(ex, ey + 3, "void")
    buf.ellipse(pxm, pym, 4.0, 3.5, "void")   # the palm
    buf.line(pxm - 3, pym - 3, pxm + 2, pym - 3, "stone", protect=True)  # lit by the light it holds
    # the back of the hand up the lantern's back edge
    buf.rect(lx - 10.0, ly - 10.0, 4.0, pym - ly + 10.0, "void")
    buf.line(lx - 7.0, ly - 9.0, lx - 7.0, pym - 2.0, "apricot", protect=True)  # the knuckles' warm inner edge
    # the knuckles over the cap, three dark talons down the front of the glass (silhouettes on its glow) with bone
    # tips, the thumb under the base (demo_steal_orb.gd redraws these same pixels above the night)
    sq = 1.0 if clench >= 0.68 else 0.0
    for x, y, w, h, c in ((-10, -13, 4, 17, "void"), (-7, -12, 1, 15, "apricot"), (-9, -14, 16, 3, "void"), (-8, -14, 14, 1, "mauve"), (-1, -12, 2, 14, "void"), (2, -12, 2, 16, "void"), (5, -12, 2, 13, "void"), (0, 2, 2, 2, "cream"), (1, 3, 1, 1, "stone"), (3, 4, 2, 2, "cream"), (4, 5, 1, 1, "stone"), (6, 1, 2, 2, "cream"), (7, 2, 1, 1, "stone"), (-9, 6, 12, 2, "void"), (-8, 7, 10, 1, "mauve"), (3, 5, 2, 2, "cream")):
        hh = h + (sq if x >= -1 and h > 10 else 0.0)
        buf.rect(lx + x, ly + y, w, hh, c, protect=c != "void")
    return (lx, ly, ex, ey)


def draw_legs(buf: PixelBuf, d: str, pose: Pose) -> None:
    hip_y = 29.0 - pose.dip * 0.9
    for side, foot in ((-1, pose.feet[0]), (1, pose.feet[1])):
        hip: V3 = (side * 4.0, hip_y, pose.lean * 0.15)
        f = (foot[0] + side * pose.feet_w, foot[1], foot[2])
        if pose.kneel > 0.0 and side == 1:
            knee = lerp3((side * 4.5, 14.0, -3.0), (side * 4.5, 1.0, 6.0), pose.kneel)
            f = lerp3(f, (side * 4.5, 1.0, -9.0), pose.kneel)
        elif pose.kneel > 0.0:
            knee = lerp3((side * 4.5, 14.0, -3.0), (side * 6.0, 12.0, 11.0), pose.kneel)
            f = lerp3(f, (side * 6.0, 0.0, 10.0), pose.kneel)
        else:
            # backward-bending (heron) knee from simple 2-bone IK
            hx, hy, hz = hip
            dy, dz = f[1] - hy, f[2] - hz
            dist = max(0.1, math.hypot(dy, dz))
            l1 = 15.5
            bend = math.sqrt(max(0.0, l1 * l1 - (dist * 0.5) ** 2))
            my, mz = hy + dy * 0.5, hz + dz * 0.5
            py, pz = -dz / dist, dy / dist
            if pz > 0:
                py, pz = -py, -pz
            knee = ((hx + f[0]) * 0.5, my + py * bend, mz + pz * bend)
        for a, b in ((hip, knee), (knee, f)):
            x0, y0 = proj(d, a)
            x1, y1 = proj(d, b)
            buf.line(x0, y0, x1, y1, "night")
            if d != "side":
                buf.line(x0 + 1, y0, x1 + 1, y1, "void")
        kx, ky = proj(d, knee)
        buf.set(kx, ky, "mauve")
        buf.set(kx, ky - 1, "dusk")
        fx_, fy_ = proj(d, f)
        for t in (0.35, 0.7):
            buf.set(kx + (fx_ - kx) * t, ky + (fy_ - ky) * t, "dusk")
        # pointed iron foot with a talon
        if d == "side":
            buf.line(fx_ - 2, fy_, fx_ + 3, fy_, "void")
            buf.set(fx_ + 4, fy_, "mauve")
        else:
            buf.rect(fx_ - 1, fy_ - 1, 3, 2, "void")
            buf.set(fx_, fy_ + 1, "mauve")


def coat_poly(d: str, pose: Pose, cx: float, sh: float, hem: float) -> tuple[list, list, list]:
    """Returns (coat polygon, lining polygon, opening polygon) in screen space."""
    hw = 19.0 * pose.hem
    sw = pose.sway
    deep_a, deep_b = (5.0, -4.0) if pose.p2 else (4.0, -2.0)
    longs = (2, 7) if pose.p2 else (3, 8)
    tat = []
    n = 11
    for i in range(n + 1):
        t = i / n
        x = cx - hw + 2 * hw * t + sw * (0.4 + 0.6 * abs(t - 0.5) * 2)
        y = hem + (deep_a if i % 2 == 0 else deep_b) + (3.0 if i in longs else 0.0)
        tat.append((x, y))
    if d == "side":
        L = pose.lean
        back = [(cx - 7 + L, sh - 8), (cx + 2 + L, sh - 5), (cx + 7 + L, sh + 1), (cx + 8 + L * 0.6, sh + 15)]
        front_hem = [(cx + 10 + sw, hem + 1)]
        tat_side = []
        for i in range(n + 1):
            t = i / n
            x = cx + 9 + sw - (9 + 15 * pose.hem) * t + sw * t
            y = hem + (deep_a if i % 2 == 0 else deep_b) + 1.5 * t * (pose.hem - 0.8) + (3.0 if i in longs else 0.0)
            tat_side.append((x, y))
        rear = [(cx - 13 * pose.hem - 1, sh + 17), (cx - 12 + L * 0.5, sh + 2)]
        poly = back + front_hem + tat_side + rear
        lining = [(cx - 13 * pose.hem + sw, hem + 1), (cx - 10 + sw * 0.5, hem - 4), (cx - 7 + sw, hem + 1)]
        return poly, lining, []
    top = [(cx - 6, sh - 8), (cx - 10, sh - 6), (cx - 13, sh - 1), (cx - 12, sh + 10), (cx - 14, sh + 16)]
    topr = [(cx + 14, sh + 16), (cx + 12, sh + 10), (cx + 13, sh - 1), (cx + 10, sh - 6), (cx + 6, sh - 8)]
    poly = top + tat + topr
    if d == "front":
        ow = 5.0 * pose.hem
        opening = [(cx, sh + 18), (cx - ow + sw * 0.5, hem), (cx + ow + sw * 0.5, hem)]
        lining = [(cx, sh + 16), (cx - ow - 2 + sw * 0.5, hem + 1), (cx + ow + 2 + sw * 0.5, hem + 1)]
        return poly, lining, opening
    lining = [(cx + sw * 0.5, hem - 7), (cx - 2.5 + sw * 0.5, hem + 1), (cx + 2.5 + sw * 0.5, hem + 1)]
    return poly, lining, []


def draw_collar(buf: PixelBuf, d: str, cx: float, sh: float, pose: Pose) -> None:
    """A high torn collar: rags rising either side of the bell, higher than its mouth."""
    if d == "side":
        L = pose.lean
        buf.shaded_poly([(cx - 4 + L, sh + 3), (cx - 12 + L, sh - 11), (cx - 7 + L, sh - 7), (cx - 6 + L, sh - 13),
                         (cx + 1 + L, sh - 4)], COLLAR)
        return
    torn = pose.p2
    for s in (-1, 1):
        tall = 12.0 if not (torn and s == -1) else 6.0
        buf.shaded_poly([(cx + s * 6, sh - 4), (cx + s * 8, sh - tall), (cx + s * 10, sh - 6), (cx + s * 13, sh - tall + 3),
                         (cx + s * 13, sh - 3), (cx + s * 15, sh - tall + 7), (cx + s * 14, sh + 1), (cx + s * 8, sh + 1)], COLLAR)


def draw_wings(buf: PixelBuf, d: str, pose: Pose, sh_l: V3, sh_r: V3, lh: V3, rh: V3, cx: float, hem: float) -> None:
    """Lights Out: the cloak flung open between the outstretched arms."""
    w = pose.wings
    if w <= 0.05:
        return
    ramp = LINING if d == "front" else COAT
    if d == "side":
        x0, y0 = proj(d, sh_l)
        buf.shaded_poly([(x0, y0), (cx - 20 * w - 4, y0 - 10 * w), (cx - 26 * w - 4, hem - 2),
                         (cx - 18 * w - 4, hem + 4), (cx - 12 * w - 4, hem - 1), (cx - 6, hem + 3)], COAT)
        return
    for shp, hand in ((sh_l, lh), (sh_r, rh)):
        sx_, sy_ = proj(d, shp)
        hx_, hy_ = proj(d, hand)
        s = 1.0 if hx_ > cx else -1.0
        ex = cx + s * 16.0
        pts = [(sx_, sy_ - 1), (hx_, hy_ - 1), (hx_ + s * 1.0, hy_ + 6)]
        # ragged edge from the hand down to the hem
        for i in range(1, 5):
            t = i / 5
            x = hx_ + (ex - hx_) * t
            y = hy_ + 6 + (hem - hy_ - 6) * t + (4.0 if i % 2 else -1.0) * w
            pts.append((x, y))
        pts.append((ex, hem))
        buf.shaded_poly(pts, ramp)
        # ribs of the cloak (the inside seams)
        buf.line(sx_, sy_ + 2, hx_ + (ex - hx_) * 0.5, hy_ + (hem - hy_) * 0.5, "night")


def draw_belt(buf: PixelBuf, d: str, cx: float, y: float) -> None:
    if d == "side":
        xs = [cx - 5, cx, cx + 5]
        buf.line(cx - 9, y, cx + 8, y + 1, "dusk")
    elif d == "front":
        xs = [cx - 11, cx - 6, cx - 2, cx + 2, cx + 6, cx + 11]
        for i in range(-13, 14):
            buf.set(cx + i, y + (1 if abs(i) < 6 else 0), "dusk" if i % 2 else "mauve")
    else:
        xs = [cx - 13, cx - 8, cx + 8, cx + 13]
        for i in range(-14, 15):
            buf.set(cx + i, y + (1 if abs(i) < 7 else 0), "dusk" if i % 2 else "night")
    for x in xs:
        yy = y + 2 + (1 if abs(x - cx) < 6 else 0)
        buf.rect(x - 1, yy, 3, 4, "night")
        buf.set(x, yy + 1, "dusk")
        buf.set(x, yy + 2, "void")
        buf.set(x, yy - 1, "mauve")


def draw_bell(buf: PixelBuf, fx: PixelBuf, d: str, hx: float, hy: float, pose: Pose
              ) -> tuple[tuple[float, float] | None, float, tuple[float, float] | None]:
    """The cracked curfew bell, black bronze. Returns (eye pos or None, bell axis deg, mouth centre or None)."""
    roll = pose.roll
    op = pose.mouth
    eye_pos: tuple[float, float] | None = None
    inner_glow = ("wine", "coral") if pose.p2 else ("deep", "blue")

    def R(x: float, y: float) -> tuple[float, float]:
        return rot_pt(hx + x, hy + y, hx, hy, roll)

    prof = [(0, -11.0), (4.0, -10.5), (6.0, -8.0), (6.6, -3.0), (7.4, 1.0), (9.2, 4.0), (10.8, 6.0),
            (-10.8, 6.0), (-9.2, 4.0), (-7.4, 1.0), (-6.6, -3.0), (-6.0, -8.0), (-4.0, -10.5)]
    if pose.bell_down and d == "front":
        # hanging limp and tipped towards us: the crown and the shoulder show, the mouth hangs down out of sight
        def T(x: float, y: float) -> tuple[float, float]:
            return rot_pt(hx + x, hy + y * 0.78, hx, hy, roll)
        cx_, cy_ = T(0, -12.5)
        buf.ring(cx_, cy_, 1.8, "dusk", 1.0)
        buf.shaded_poly([T(x, y) for x, y in prof], BRONZE)
        buf.line(*T(-6.6, -3.0), *T(6.6, -3.0), "night")
        buf.line(*T(-8.8, 3.0), *T(8.8, 3.0), BELL_BAND)
        buf.line(*T(-10, 6), *T(10, 6), BELL_LIP)
        buf.line(*T(3, -9), *T(4, -3), "teal")
        if pose.crack > 0.0:
            _bell_crack(buf, fx, T, pose.crack, front=False)
        return None, roll, T(0, 6.6)
    if d == "front" or (pose.bell_down and d == "back"):
        my = 6.0
        cx_, cy_ = R(0, -12.5)
        buf.ring(cx_, cy_, 1.8, "dusk", 1.0)
        buf.shaded_poly([R(x, y) for x, y in prof], BRONZE)
        buf.line(*R(-6.6, -3.0), *R(6.6, -3.0), "night")
        buf.line(*R(-8.8, 3.0), *R(8.8, 3.0), BELL_BAND)
        buf.poly(ell_pts(*R(0, my), 10.8 + 1.4 * op, 4.6 + 3.0 * op, roll), BELL_MOUTH)
        if BELL_MOUTH_LIT != BELL_MOUTH:  # the lit (left) arc of the rim catches the light
            for a in range(120, 241, 8):
                _lift(buf, *R(10.4 * math.cos(math.radians(a)), my + 4.2 * math.sin(math.radians(a))),
                      *R(10.4 * math.cos(math.radians(a)), my + 4.2 * math.sin(math.radians(a))),
                      BELL_MOUTH_LIT, only=(BELL_MOUTH,))
        buf.poly(ell_pts(*R(0, my + 0.6), 9.0 + 1.4 * op, 3.4 + 3.0 * op, roll), "void", protect=True)
        # the eye's cold light caught on the far inner wall of the bell
        for a in range(196, 345, 9):
            ex = (8.6 + 1.4 * op) * math.cos(math.radians(a))
            ey = my + 0.6 + (3.1 + 3.0 * op) * math.sin(math.radians(a))
            near = abs(a - 270) < 40
            if pose.eye != "out" and not pose.bell_down:
                buf.set(*R(ex, ey), inner_glow[1] if near else inner_glow[0], protect=True)
        # verdigris streaks and an old crack on the crown
        buf.line(*R(3, -10), *R(5, -6), "teal")
        buf.line(*R(5, -6), *R(4, -2), "night")
        buf.set(*R(-4, -6), "teal")
        if pose.crack > 0.0:
            _bell_crack(buf, fx, R, pose.crack, front=True)
        if op > 0.0:
            buf.poly(ell_pts(*R(0, my + 0.6), 5.5 * op + 0.5, 2.0 * op + 0.5, roll, 20), "void", protect=True)
        eye_pos = None if pose.bell_down else R(pose.eye_dx - 0.5, my - 0.5 - op * 0.8)
        if pose.maw > 0.0:  # KEEPFIX2: the maw gapes wide
            return eye_pos, roll, _draw_maw(buf, R, pose, 10.8, my)
        return eye_pos, roll, R(0, my + 0.6)
    if d == "side":
        ang = (15.0 + roll * 0.5) if pose.bell_down else (-62.0 + roll * 0.7)

        def S(x: float, y: float) -> tuple[float, float]:
            return rot_pt(hx + x, hy + y, hx, hy, ang)
        sprof = [(0, -10.5), (4.5, -9.5), (6.2, -6), (6.4, -1), (8.2, 4), (10.0, 7.5),
                 (-10.0, 7.5), (-8.2, 4), (-6.4, -1), (-6.2, -6), (-4.5, -9.5)]
        buf.shaded_poly([S(x, y) for x, y in sprof], BRONZE)
        buf.line(*S(-6.4, -3.0), *S(6.4, -3.0), "night")
        buf.line(*S(-8.6, 3.0), *S(8.6, 3.0), BELL_BAND)
        cr = S(0, -12.0)
        buf.ring(cr[0], cr[1], 1.8, "dusk", 1.0)
        mouth = [S(10.0 * math.cos(a), 7.5 + (2.4 + 2.2 * op) * math.sin(a)) for a in
                 [i / 20 * math.tau for i in range(20)]]
        buf.poly(mouth, BELL_MOUTH)
        if BELL_MOUTH_LIT != BELL_MOUTH:
            for a in range(150, 211, 10):
                pt = S(9.6 * math.cos(math.radians(a)), 7.5 + 2.2 * math.sin(math.radians(a)))
                _lift(buf, *pt, *pt, BELL_MOUTH_LIT, only=(BELL_MOUTH,))
        inner = [S(8.4 * math.cos(a), 7.6 + (1.5 + 2.2 * op) * math.sin(a)) for a in
                 [i / 20 * math.tau for i in range(20)]]
        buf.poly(inner, "void", protect=True)
        if pose.eye != "out" and not pose.bell_down:
            for a in range(200, 341, 12):
                buf.set(*S(7.8 * math.cos(math.radians(a)), 7.6 + (1.2 + 2.2 * op) * math.sin(math.radians(a))),
                        inner_glow[1] if abs(a - 270) < 40 else inner_glow[0], protect=True)
        buf.line(*S(-3, -8), *S(-1, -3), "teal")
        buf.line(*S(-1, -3), *S(-2, 1), "night")
        if pose.crack > 0.0:
            _bell_crack(buf, fx, S, pose.crack, front=False)
        eye_pos = None if pose.bell_down else S(0.5 + pose.eye_dx * 0.6, 7.6)
        if pose.maw > 0.0:  # KEEPFIX2: the maw gapes wide
            return eye_pos, ang, _draw_maw(buf, S, pose, 10.0, 7.5)
        return eye_pos, ang, S(0.0, 7.6)
    cx_, cy_ = R(0, -12.5)
    buf.ring(cx_, cy_, 1.8, "dusk", 1.0)
    buf.shaded_poly([R(x, y) for x, y in prof], BRONZE)
    buf.line(*R(-6.6, -3.0), *R(6.6, -3.0), "night")
    buf.line(*R(-8.8, 3.0), *R(8.8, 3.0), BELL_BAND)
    buf.line(*R(-10, 6), *R(10, 6), BELL_LIP)
    buf.line(*R(-4, -9), *R(-5, -4), "teal")
    buf.line(*R(-5, -4), *R(-4, 0), "night")
    buf.line(*R(3, -8), *R(4, -2), "teal")
    if pose.crack > 0.0:
        _bell_crack(buf, fx, R, pose.crack, front=False)
    return None, roll, R(0, 6.6)


def _draw_maw(buf: PixelBuf, T, pose: Pose, half: float, lip: float) -> tuple[float, float]:
    """KEEPFIX2: the bell's mouth opened into a maw: a wide dark hole reaching back into the bell, the plum rim, bone
    fangs round it pointing in, and (maw_lit) the swallowed light glowing inside. Returns the maw's centre."""
    m = pose.maw
    a = half + 0.8 * m                 # across the mouth
    b = 2.4 + 2.4 * m                  # along the bell's axis: the depth that shows
    c = lip - 0.9 * max(0.0, m - 1.0)  # its centre sinks back into the bell as it opens
    n = 24
    rim = [T(a * math.cos(i / n * math.tau), c + b * math.sin(i / n * math.tau)) for i in range(n)]
    hole = [T((a - 1.6) * math.cos(i / n * math.tau), c + (b - 1.2) * math.sin(i / n * math.tau)) for i in range(n)]
    buf.poly(rim, BELL_MOUTH)
    buf.poly(hole, "void", protect=True)
    if pose.jaws:  # MAWFIX: the throat is deep (a dark ring left round the blaze), the jaws carry real fangs
        return _draw_jaws(buf, T, pose, a, b, c)
    if pose.maw_lit > 0.0:
        k = pose.maw_lit
        for rr, col in ((0.75, "coral"), (0.55, "apricot"), (0.35, "gold"), (0.15, "cream")):
            buf.poly([T((a - 1.6) * rr * math.cos(i / 16 * math.tau), c + (b - 1.2) * rr * k * math.sin(i / 16 * math.tau))
                      for i in range(16)], col, protect=True)
    if m >= 1.2:  # bone fangs on the rim, pointing into the dark
        for i in range(10):
            an = (i + 0.5) / 10 * math.tau
            ox, oy = a * math.cos(an), b * math.sin(an)
            ix, iy = (a - 2.6) * math.cos(an), (b - 2.2) * math.sin(an)
            buf.set(*T(ox * 0.93, c + oy * 0.93), "stone", protect=True)
            buf.set(*T(ix, c + iy), "mauve", protect=True)
    elif m < 1.0 and pose.maw_lit > 0.0:  # snapping shut on it: a seam of light leaking between the lips
        buf.line(*T(-a + 2.0, c), *T(a - 2.0, c), "gold", protect=True)
    return T(0.0, c)


def _draw_jaws(buf: PixelBuf, T, pose: Pose, a: float, b: float, c: float) -> tuple[float, float]:
    """MAWFIX: the sky maw. The stolen light burns deep in the throat (dark round it), and the open cap shows two jaws:
    stepped bone fangs hanging from the upper rim and rising from the lower, longer at the front of the mouth."""
    k = pose.maw_lit
    cy = c + 0.8
    if k > 0.0:
        for rr, col in ((0.6, "wine"), (0.48, "coral"), (0.36, "apricot"), (0.24, "gold"), (0.1, "cream")):
            buf.poly([T((a - 1.6) * rr * math.cos(i / 16 * math.tau), cy + (b - 1.2) * rr * k * math.sin(i / 16 * math.tau))
                      for i in range(16)], col, protect=True)
    n = 5
    for jaw in (-1.0, 1.0):  # -1 upper jaw (fangs point down), +1 lower jaw (fangs point up)
        for i in range(n):
            u = (i + 0.5) / n                      # across the mouth
            x = (u * 2.0 - 1.0) * (a - 2.2)
            rim = (b - 0.6) * math.sqrt(max(0.0, 1.0 - (x / a) ** 2))
            ln = (2.0 + 2.2 * (1.0 - abs(u * 2.0 - 1.0))) * min(1.0, pose.maw / 2.5)  # front fangs longest
            if ln < 1.0:
                continue
            y0 = c + jaw * rim
            steps = int(round(ln))
            for j in range(steps):
                y = y0 - jaw * j
                half = max(0.0, 1.0 - j / max(1.0, steps - 1.0)) * 1.2
                col = "cream" if j >= steps - 1 else "stone"
                buf.line(*T(x - half, y), *T(x + half, y), col, protect=True)
            buf.set(*T(x + 1.0, y0 - jaw * 0.0), "mauve", protect=True)  # the gum's shadow beside each fang
    rim_pts = [T(a * math.cos(i / 24 * math.tau), c + b * math.sin(i / 24 * math.tau)) for i in range(24)]
    for i in range(24):  # the cap's lip, a hard plum edge so the open jaws read against his dark coat
        buf.line(*rim_pts[i], *rim_pts[(i + 1) % 24], BELL_MOUTH if i % 2 else "mauve", protect=True)
    return T(0.0, cy)


def _bell_crack(buf: PixelBuf, fx: PixelBuf, R, amt: float, front: bool) -> None:
    pts = [(-1.5, -11.0), (1.0, -7.5), (-1.0, -4.5), (2.5, -1.0), (1.0, 2.5)]
    n = max(2, int(round(1 + amt * (len(pts) - 1))))
    for i in range(n - 1):
        a, b = pts[i], pts[i + 1]
        buf.line(*R(a[0] - 1, a[1]), *R(b[0] - 1, b[1]), "void", protect=True)
        buf.line(*R(*a), *R(*b), "coral", protect=True)
        buf.line(*R(a[0] + 1, a[1]), *R(b[0] + 1, b[1]), "wine", protect=True)
        mx, my = R((a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5)
        buf.set(mx, my, "apricot", protect=True)
    if amt >= 0.9:
        if front:
            for x, y in ((3.5, 6.5), (4.5, 6.5), (4.0, 7.5)):
                buf.set(*R(x, y), None)
        buf.line(*R(-1.0, -4.5), *R(-5.0, -2.0), "void", protect=True)
        buf.line(*R(-1.0, -3.5), *R(-4.5, -1.0), "coral", protect=True)
        buf.line(*R(4.0, -6.0), *R(7.0, -1.0), "void", protect=True)
        buf.set(*R(5.5, -3.5), "coral", protect=True)


def split_bell(src: PixelBuf, hx: float, hy: float, deg: float, amt: float) -> PixelBuf:
    """Phase 2: the bell split down its axis, the halves parted (a V, widest at the crown) with ember light
    pouring out of the gap and a tongue of flame rising from the crown."""
    if amt <= 0.01:
        return src
    out = PixelBuf(src.w, src.h)
    r = math.radians(deg)
    ca, sa = math.cos(r), math.sin(r)
    xs = [x for y in range(src.h) for x in range(src.w) if src.grid[y][x] is not None]
    ys = [y for y in range(src.h) for x in range(src.w) if src.grid[y][x] is not None]
    if not xs:
        return src

    def gap(ly: float) -> float:
        return amt * (0.7 + 2.1 * max(0.0, min(1.0, (8.0 - ly) / 20.0)))

    def to_screen(lx: float, ly: float) -> tuple[float, float]:
        return hx + lx * ca - ly * sa, hy + lx * sa + ly * ca

    for Y in range(max(0, min(ys) - 6), min(src.h, max(ys) + 6)):
        for X in range(max(0, min(xs) - 6), min(src.w, max(xs) + 6)):
            dx, dy = X - hx, Y - hy
            lx, ly = dx * ca + dy * sa, -dx * sa + dy * ca
            g = gap(ly)
            if lx < -g or lx > g:
                slx = lx + g if lx < 0 else lx - g
                sxp, syp = to_screen(slx, ly)
                col = src.get(sxp, syp)
                if col is not None:
                    out.set(X, Y, col, protect=(int(round(sxp)), int(round(syp))) in src.protect)
            else:
                sxp, syp = to_screen(0.0, ly)
                if src.get(sxp, syp) is not None and ly > -11.5:
                    rel = abs(lx) / max(0.6, g)
                    col = "cream" if (rel < 0.35 and ly < -2) else ("gold" if rel < 0.55 else ("apricot" if rel < 0.85 else "coral"))
                    out.set(X, Y, col, protect=True)
    if amt > 0.6:
        # the crown burns: a forked tongue of flame out of the split
        for i, (lx, ly, col) in enumerate(((0, -12, "gold"), (-1, -12, "apricot"), (1, -12, "apricot"),
                                            (0, -13, "gold"), (-1, -14, "coral"), (1, -14, "apricot"),
                                            (0, -15, "coral"), (2, -15, "coral"), (-2, -13, "coral"), (2, -13, "coral"))):
            out.set(*to_screen(lx, ly), col, protect=True)
    return out


def draw_eye(fx: PixelBuf, pos: tuple[float, float], state: str) -> None:
    """The menace: the brightest, coldest thing on the sprite."""
    x, y = int(round(pos[0])), int(round(pos[1]))
    if state == "out":
        return
    if state == "dim":
        # dormant, but still watching you
        fx.set(x, y, "blue", protect=True)
        fx.set(x + 1, y, "deep", protect=True)
        return
    if state == "pin":
        fx.set(x, y, "cream", protect=True)
        fx.set(x + 1, y, "ice", protect=True)
        fx.set(x - 1, y, "sky", protect=True)
        fx.set(x + 2, y, "blue", protect=True)
        return
    if state.startswith("coral"):
        fx.rect(x, y, 2, 2, "coral", protect=True)
        fx.set(x, y, "cream", protect=True)
        fx.set(x + 1, y, "gold", protect=True)
        fx.set(x - 1, y + 1, "wine", protect=True)
        fx.set(x + 2, y + 1, "wine", protect=True)
        if state.endswith("flare"):
            fx.set(x - 1, y, "coral", protect=True)
            fx.set(x + 2, y, "coral", protect=True)
        return
    fx.rect(x, y, 2, 2, "ice", protect=True)
    fx.set(x, y, "cream", protect=True)
    fx.set(x + 1, y, "cream", protect=True)
    for px_, py_, c in ((-1, 0, "sky"), (2, 0, "sky"), (-1, 1, "blue"), (2, 1, "blue"), (0, 2, "blue"), (1, 2, "blue")):
        fx.set(x + px_, y + py_, c, protect=True)
    if state.endswith("flare"):
        fx.set(x - 2, y, "ice", protect=True)
        fx.set(x + 3, y, "ice", protect=True)
        fx.set(x + 1, y - 1, "cream", protect=True)


def draw_smear(fx_f: PixelBuf, fx_b: PixelBuf, d: str, a0: float, a1: float) -> None:
    cols = ("coral", "apricot", "cream")
    steps = 26
    for i in range(steps + 1):
        u = i / steps
        phi = a0 + (a1 - a0) * u
        r = 40.0
        th = 3.2 * math.sin(u * math.pi * 0.9 + 0.1) * (0.35 + 0.65 * u)
        hx, hy, hz = 0.0, 40.0 - 14.0 * u, 4.0
        x = hx - math.sin(math.radians(phi)) * r
        z = hz + math.cos(math.radians(phi)) * r
        sx, sy = proj(d, (x, hy, z))
        tgt = fx_f if depth(d, (x, hy, z)) >= 0 else fx_b
        if th < 0.5:
            continue
        tgt.circle(sx, sy, th * 0.6, cols[0], protect=True)
        if u > 0.35:
            tgt.circle(sx, sy, th * 0.35, cols[1], protect=True)
        if u > 0.6:
            tgt.set(sx, sy, cols[2], protect=True)


def draw_keeper(ctx: FrameCtx) -> Image.Image:
    d = ctx.direction
    pose = pose_for(ctx.anim, ctx.fi, ctx.nf)
    if d == "back":
        # seen from behind, a pole end planted on the ground ahead would hide behind the coat:
        # swing it out to the Keeper's right (screen right) so the slam stays readable
        def _out(v: V3) -> V3:
            return (v[0] + 14.0, v[1], v[2]) if v[1] < 14.0 and v[2] > 4.0 else v
        pose = replace(pose, butt=_out(pose.butt), tip=_out(pose.tip))
    if d != "side" and abs(pose.pitch) > 0.05:
        # towards or away from the viewer the pitch shows as a deep hunch: the pole and claw pitched in 3D,
        # the shoulders dropped, the head low
        hp: V3 = (0.0, 29.0 - pose.dip * 0.9, pose.lean * 0.15)
        k = pose.pitch / 60.0
        pose = replace(pose, butt=_unpitch(pose.butt, hp, -pose.pitch), tip=_unpitch(pose.tip, hp, -pose.pitch),
                       lhand=None if pose.lhand is None else _unpitch(pose.lhand, hp, -pose.pitch),
                       cone=_unpitch_dir(pose.cone, -pose.pitch), lean=pose.lean + 14.0 * k,
                       head_dy=pose.head_dy + 5.0 * k, roll=-20.0,
                       hem=pose.hem * (1.0 + 0.1 * k), sy=pose.sy * (1.0 - 0.07 * k), sx=pose.sx * (1.0 + 0.04 * k))
    body = PixelBuf(FW, FH)
    fx_back = PixelBuf(FW, FH)
    fx_front = PixelBuf(FW, FH)
    shadow = PixelBuf(FW, FH)

    dip = pose.dip
    cx = AX + (pose.lean if d == "side" else 0.0)
    hunch = pose.lean * 0.35 if d != "side" else 0.0
    sh = AY - 49.0 + dip + hunch - pose.breath * 0.5          # shoulder line (screen y)
    torn = 5.0 if pose.p2 else 0.0                             # phase 2: the coat is torn shorter
    hem = AY - 19.0 + dip * 0.55 - torn
    collapse = pose.collapse
    if collapse > 0.0:
        sh += collapse * 32.0
        hem = AY - 19.0 + dip * 0.55 + collapse * 17.0

    # --- shadows ---
    if pose.shadow:
        shadow.contact_shadow(AX + 1, AY + 1, 12.0 + 4.0 * pose.kneel + pose.feet_w, 2.2, "night")
        shadow.poly([(AX - 4, AY + 1), (AX + 5, AY + 1), (AX + 29, AY + 14), (AX + 22, AY + 15)], "night")
    if collapse > 0.0 or "drain" in pose.fx:
        r = 6.0 + 14.0 * max(collapse, 0.2)
        shadow.ellipse(AX, AY + 1, r, r * 0.3, "void", protect=True)

    # --- 3D anchors ---
    sh_y = 49.0 - dip - hunch + pose.breath * 0.5
    shoulder_r: V3 = (13.0, sh_y, pose.lean * 0.6)
    shoulder_l: V3 = (-13.0, sh_y, pose.lean * 0.6)
    if d == "side":
        shoulder_r = (5.0, sh_y, pose.lean + 2.0)
        shoulder_l = (-5.0, sh_y + 1.0, pose.lean - 3.0)

    def on_pole(t: float) -> V3:
        return lerp3(pose.butt, pose.tip, t)

    l_free = pose.grips[0] < 0
    r_free = pose.grips[1] < 0
    lh = pose.lhand if l_free else on_pole(pose.grips[0])
    rh = pose.rhand if r_free else on_pole(pose.grips[1])
    if lh is None:
        lh = (-14.0, 18.0, 4.0)
    if rh is None:
        rh = (14.0, 18.0, 4.0)

    pole_d = (depth(d, pose.butt) + depth(d, pose.tip)) * 0.5
    cone_ground = pose.tip[1] <= 13.0 and pose.cone[1] < -0.9
    bx_, by_ = proj(d, pose.butt)
    tx_, ty_ = proj(d, pose.tip)
    pl = math.hypot(tx_ - bx_, ty_ - by_) or 1.0
    pole_dir = ((tx_ - bx_) / pl, (ty_ - by_) / pl)

    def draw_pole_and_cone(target: PixelBuf) -> None:
        if not pose.pole_on:
            return
        draw_pole(target, d, pose.butt, pose.tip)
        draw_cone(target, d, pose.tip, pose.cone, ground=cone_ground, pole_dir=pole_dir, hot=pose.cone_hot)

    behind: list = []
    front: list = []
    (behind if pole_d < -1.0 else front).append(("pole", None))
    if pose.grip <= 0.0:  # a gripping claw is drawn last, in screen space, round the stolen lantern (draw_grip_arm)
        (behind if depth(d, lh) < -2.0 or (d == "side") else front).append(("arm", (shoulder_l, lh, l_free)))
    (behind if depth(d, rh) < -2.0 and d != "side" else front).append(("arm", (shoulder_r, rh, r_free)))
    if d == "back":
        # from behind, arms reaching forward are hidden by the coat
        behind = [e for e in behind] + [e for e in front if e[0] == "arm" and depth(d, e[1][1]) < 4.0]
        front = [e for e in front if not (e[0] == "arm" and depth(d, e[1][1]) < 4.0)]

    def draw_list(items: list) -> None:
        for kind, data in items:
            if kind == "pole":
                draw_pole_and_cone(body)
            elif collapse < 0.6 and not pose.arms_off:
                draw_arm(body, d, data[0], data[1], data[2])

    draw_list(behind)

    # --- legs --- (a pitched body turns about the hips: the legs stay under it)
    pitched = d == "side" and abs(pose.pitch) > 0.05
    legs = PixelBuf(FW, FH) if pitched else body
    if collapse < 0.5:
        draw_legs(legs, d, pose)

    # --- cloak wings (lights out) ---
    if collapse < 0.5:
        draw_wings(body, d, pose, shoulder_l, shoulder_r, lh, rh, cx if d == "side" else AX, hem)

    # --- coat ---
    poly, lining, opening = coat_poly(d, pose, cx if d == "side" else AX + pose.sway * 0.2, sh, hem)
    if collapse > 0.0:
        k = collapse
        poly = [(x + (x - AX) * 0.5 * k, y) for x, y in poly]
        lining = [(x + (x - AX) * 0.5 * k, y) for x, y in lining]
        opening = [(x + (x - AX) * 0.5 * k, y) for x, y in opening]
    body.shaded_poly(lining, LINING)
    body.shaded_poly(poly, COAT)
    if opening and collapse < 0.8:
        body.poly(opening, "void", protect=True)
        body.line(opening[0][0], opening[0][1], opening[1][0], opening[1][1], "wine")
        body.line(opening[0][0], opening[0][1], opening[2][0], opening[2][1], "plum")
    elif lining:
        body.shaded_poly(lining, LINING)
    if collapse < 0.9:
        fold_x = [-11.0, -5.0, 5.0, 11.0] if d != "side" else [-3.0, -8.0]
        base_x = cx if d == "side" else AX
        for fxo in fold_x:
            body.line(base_x + fxo, sh + 6, base_x + fxo * pose.hem * 1.15 + pose.sway * 0.6, hem - 2, "void")
        if FOLD_LIT:  # D11 KEEPART: the lit edge of two folds (left of the fold's shadow line), from the chest down
            for fxo in ((-11.0, -5.0) if d != "side" else (-3.0,)):
                x0f, x1f = base_x + fxo - 1, base_x + fxo * pose.hem * 1.15 + pose.sway * 0.6 - 1
                ex, ey = x0f + (x1f - x0f) * FOLD_LEN, sh + 8 + (hem - 2 - sh - 8) * FOLD_LEN
                _lift(body, x0f, sh + 8, ex, ey, FOLD_LIT)
                if FOLD_SOFT:
                    _lift(body, x0f - 1, sh + 9, ex - 1, ey, FOLD_SOFT)
        if d == "back":
            body.line(AX, sh - 2, AX + pose.sway * 0.5, hem - 6, "void")
        if d != "side":
            body.line(AX - 5, sh - 3, AX + 5, sh - 3, "deep")
    # phase 2: rents torn through the coat (the ground shows through)
    if pose.p2 and collapse < 0.5:
        base_x = cx if d == "side" else AX
        holes = ((-10, -5), (7, -8), (-3, -3)) if d != "side" else ((-6, -5), (3, -7))
        for hx_o, hy_o in holes:
            for px_, py_ in ((0, 0), (1, 0), (0, 1), (1, -1)):
                body.set(base_x + hx_o + px_ + pose.sway * 0.4, hem + hy_o + py_, None)
    # ember seam (phase 2)
    if pose.seam > 0.0 and collapse < 0.9 and d != "back":
        sx0 = AX - 2 if d == "front" else cx - 1
        top = sh + 4
        bot = top + 22.0 * pose.seam
        pts = [(sx0, top), (sx0 + 2, top + 5), (sx0 - 1, top + 10), (sx0 + 1, top + 15), (sx0 - 1, top + 20)]
        for i in range(len(pts) - 1):
            if pts[i][1] >= bot:
                break
            body.line(pts[i][0] - 1, pts[i][1], pts[i + 1][0] - 1, pts[i + 1][1], "wine", protect=True)
            body.line(*pts[i], *pts[i + 1], "coral", protect=True)
            body.line(pts[i][0] + 1, pts[i][1], pts[i + 1][0] + 1, pts[i + 1][1], "wine", protect=True)
        if pose.seam > 0.4:
            body.set(sx0 + 2, top + 5, "gold", protect=True)
            body.set(sx0, top + 11, "apricot", protect=True)
    if d == "back" and pose.seam > 0.0 and collapse < 0.9:
        body.line(AX - 6, sh + 6, AX - 3, sh + 18, "wine", protect=True)
        body.line(AX - 5, sh + 6, AX - 2, sh + 18, "coral", protect=True)
        body.set(AX - 4, sh + 11, "apricot", protect=True)

    # --- belt of snuffed lamp-cages ---
    if collapse < 0.7:
        draw_belt(body, d, (cx if d == "side" else AX), sh + 17)

    # --- high torn collar ---
    if collapse < 0.6:
        draw_collar(body, d, cx if d == "side" else AX, sh, pose)

    # --- bell head ---
    if d == "side":
        hx = cx + 8.0 + pose.head_dz * 1.4
        hy = sh - 6.0 + pose.head_dy
    else:
        hx = AX
        hy = sh - 6.0 + pose.head_dy + (pose.head_dz * 0.2 if d == "front" else -pose.head_dz * 0.5)
    if pose.bell_off > 0.0:
        gx, gy = proj(d, (2.0, 7.0, 16.0))
        if d == "side":
            gx, gy = AX + 18.0, AY - 6.0
        hx = hx + (gx - hx) * pose.bell_off
        hy = hy + (gy - hy) * pose.bell_off
    if pose.bell_off < 0.3 and collapse < 0.5:
        body.ellipse(hx if d != "side" else hx - 2, sh - 2, 7.0, 3.5, "void")
    bpose = replace(pose, roll=pose.roll + (70.0 * pose.bell_off if d != "side" else 40.0 * pose.bell_off))
    bb = PixelBuf(FW, FH)
    eye, axis, mouth_c = draw_bell(bb, fx_front, d, hx, hy, bpose)
    _LAST["head"] = (hx, hy, cx if d == "side" else AX, sh)
    _LAST["maw"] = mouth_c
    split = pose.split if pose.bell_off < 0.3 else 0.0
    if split > 0.0:
        bb = split_bell(bb, hx, hy, axis, split)
    body.composite(bb)
    if ctx.fi == 0 and ctx.anim in ("guard", "routine") or (ctx.fi == 0 and ctx.anim == "run" and d != "side"):
        _MEASURED[(ctx.anim, d)] = {"eye": eye, "head": (hx, hy)}
    if pose.bell_off >= 0.95 and ctx.fi == ctx.nf - 1 or (pose.bell_off >= 0.95 and pose.collapse > 0.7):
        body.line(hx - 1, hy - 9, hx + 1, hy + 6, "void", protect=True)
        body.line(hx, hy - 9, hx + 2, hy + 6, "void", protect=True)

    # front-layer arms and pole
    draw_list(front)

    # --- fx ---
    if "mouthglow" in pose.fx and mouth_c is not None:
        k = max(0.0, min(1.0, pose.fx_t))
        mx, my = mouth_c
        if d == "back":
            # light spilling out round the bell from the far side
            fx_back.ellipse(mx, my + 1, 10.0 + 5.0 * k, 4.0 + 2.0 * k, "apricot", protect=True)
            fx_back.ellipse(mx, my + 1, 7.0 + 4.0 * k, 2.5 + 1.5 * k, "gold", protect=True)
        else:
            ang = axis
            fx_front.poly(ell_pts(mx, my, 1.5 + 6.0 * k, 0.8 + 3.2 * k, ang, 20), "apricot", protect=True)
            fx_front.poly(ell_pts(mx, my, 0.8 + 4.0 * k, 0.5 + 2.0 * k, ang, 16), "gold", protect=True)
            if k > 0.5:
                fx_front.poly(ell_pts(mx, my, 2.0 * k, 1.0 * k, ang, 12), "cream", protect=True)
    if eye is not None and pose.bell_off < 0.3:
        if split > 0.6 and pose.eye.startswith("coral"):
            # phase 2: two eyes, one in each half of the split bell
            r = math.radians(axis)
            off = 1.4 + 2.6 * split
            for s in (-1.0, 1.0):
                draw_eye(fx_front, (eye[0] + s * off * math.cos(r), eye[1] + s * off * math.sin(r)), pose.eye)
        else:
            draw_eye(fx_front, eye, pose.eye)
        if "eyeflare" in pose.fx and pose.eye.endswith("flare"):
            col = "coral" if pose.eye.startswith("coral") else "ice"
            r = 2 if pose.fx_t < 0.8 else 3
            fx_front.star4(eye[0] + 0.5, eye[1] + 0.5, r, "cream", col)
    if pose.clang:
        # the toll: the bell shudders (vibration brackets either side), not the old tick marks
        rr = 13.0 + 3.0 * pose.fx_t
        for a0, a1 in ((150, 210), (-30, 30)):
            fx_front.ring(hx, hy - 1, rr, "ice", 1.0, a0, a1, protect=True)
            fx_front.ring(hx, hy - 1, rr + 3.0, "sky", 1.0, a0 + 8, a1 - 8, protect=True)
    if "mouthflash" in pose.fx and mouth_c is not None and d != "back":
        fx_front.star4(mouth_c[0], mouth_c[1], 4, "cream", "gold")
    if "crackflash" in pose.fx:
        gx, gy = rot_pt(hx - 1.0, hy - 5.0, hx, hy, axis)
        fx_front.star4(gx, gy, 2 if pose.fx_t < 0.5 else 3, "cream", "coral")
    if "drool" in pose.fx:
        # darkness dripping out of the hanging bell
        for i, xo in enumerate((-4.0, 1.0, 5.0)):
            ln = 2 + (ctx.fi + i * 2) % 4
            y0 = hy + 8.0
            fx_front.line(hx + xo, y0, hx + xo, y0 + ln, "void", protect=True)
    if "dust" in pose.fx:
        gx, gy = proj(d, (CAP_GROUND[0] + (14.0 if d == "back" else 0.0), 0.0, CAP_GROUND[2]))
        spread = 6.0 + 6.0 * pose.fx_t
        for k in range(7):
            a = math.pi + k * (math.pi / 6)
            fx_front.rect(gx + math.cos(a) * spread, gy + math.sin(a) * spread * 0.35 - 1, 2, 1,
                          "stone" if k % 2 else "mauve", protect=True)
        if pose.fx_t < 0.6:
            fx_front.star4(gx, gy - 2, 2, "cream", "coral")
    if "dust_feet" in pose.fx:
        spread = 10.0 + 8.0 * pose.fx_t
        for k in range(8):
            a = math.pi + k * (math.pi / 7)
            fx_front.rect(AX + math.cos(a) * spread, AY + math.sin(a) * spread * 0.3, 2, 1,
                          "stone" if k % 2 else "mauve", protect=True)
    # hem drips of darkness (post-outline so they stay 1 px)
    if collapse < 0.95 and not pose.kneel and pose.shadow and not pitched:
        hw = 18.0 * pose.hem
        xs = [-hw + 3, -hw * 0.4, hw * 0.3, hw - 2] if d != "side" else [-11.0 * pose.hem, -4.0, 3.0]
        base_x = cx if d == "side" else AX
        for i, xo in enumerate(xs):
            ln = 1 + (pose.drip_phase + i * 2) % 3
            x = base_x + xo + pose.sway * 0.5
            y0 = hem + 4
            fx_front.line(x, y0, x, y0 + ln, "void", protect=True)
            if (pose.drip_phase + i) % 3 == 2:
                fx_front.set(x, y0 + ln + 2, "void", protect=True)

    if pitched:
        px, py = proj(d, (0.0, 29.0 - pose.dip * 0.9, pose.lean * 0.15))
        if ctx.fi == 0 and ctx.anim == "run" and eye is not None:  # where the eye lands once the body is pitched
            r = math.radians(pose.pitch)
            ex, ey = eye[0] - px, eye[1] - py
            _MEASURED[("run", d)] = {"eye": (px + ex * math.cos(r) - ey * math.sin(r), py + ex * math.sin(r) + ey * math.cos(r))}
        body = rotate_buf(body, px, py, pose.pitch)
        fx_front = rotate_buf(fx_front, px, py, pose.pitch)
        fx_back = rotate_buf(fx_back, px, py, pose.pitch)
        legs.composite(body)
        body = legs
    if pose.grip > 0.0:
        def _rot(pt: tuple[float, float]) -> tuple[float, float]:
            if not pitched:
                return pt
            r = math.radians(pose.pitch)
            qx, qy = pt[0] - px, pt[1] - py
            return (px + qx * math.cos(r) - qy * math.sin(r), py + qx * math.sin(r) + qy * math.cos(r))
        m = mouth_c if mouth_c is not None else (hx, hy + 8.0)
        lamp = draw_grip_arm(body, d, _rot(proj(d, shoulder_l)), _rot(m), pose.grip, ctx.fi / max(1, ctx.nf - 1))
        _MEASURED[(ctx.anim, d, ctx.fi)] = lamp
    return finalize_frame(body, fx_front, fx_back, shadow, cool_rim=False, outline_col="night",
                          sx=pose.sx, sy=pose.sy, anchor=(AX, AY))


def _draw_smear_layer(ctx: FrameCtx) -> None:  # kept for clarity of the sweep path
    return None


# Wrap draw_keeper so the sweep smear lands on the fx layers (needs the pose before finalize)
_MEASURED: dict = {}


def _hash(a: int, b: int) -> int:
    return (a * 73856093 ^ b * 19349663) & 0xFFFF


def tar_rise(img: Image.Image, pose: Pose, fi: int) -> Image.Image:
    """KEEPRISE: the frame sunk `pose.sink` px into a pool of tar at the ground line: clipped there, the part that just
    came up coated black with a ragged, dripping top edge and a wet plum sheen on its lit (left) side, a tar collar
    pulled up round every part that breaks the surface, and strands stretched from the hem back down to the pool."""
    from creature import PAL as _PAL  # noqa: E402
    col = {k: (int(_PAL[k][1:3], 16), int(_PAL[k][3:5], 16), int(_PAL[k][5:7], 16), 255) for k in ("void", "night", "plum")}
    sk = int(round(pose.sink))
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.alpha_composite(img, (pose.tremble, sk))
    px = out.load()
    gy = AY  # the pool surface: nothing below this row
    for y in range(gy + 1, FH):
        for x in range(FW):
            px[x, y] = (0, 0, 0, 0)
    op = lambda x, y: 0 <= x < FW and 0 <= y < FH and px[x, y][3] > 0  # noqa: E731
    # the wet band: what came up since the last frame, with a ragged top (drips)
    wet = int(max(3.0, min(9.0, 0.55 * (pose.sink_prev - pose.sink) + 3.0))) if pose.sink > 0.5 else 3
    for x in range(FW):
        top = gy - wet - _hash(x, fi) % 4 - (2 if _hash(x * 3, fi) % 7 == 0 else 0)
        first = True
        for y in range(max(0, top), gy + 1):
            if op(x, y):
                lit = first and not op(x - 1, y) and (y - top) % 3 == 1
                px[x, y] = col["plum"] if lit else col["void"]
                first = False
    # strands: the hem lifted clear of the pool, tar stretched between (whole while rising, snapped once up)
    runs = []
    for x in range(FW):
        yb = next((y for y in range(gy, -1, -1) if op(x, y)), None)
        runs.append(yb)
    if pose.sink <= 8.0 and pose.climb_fi < 0:  # KEEPFIX2: no 1 px strands on the climb (the edge traced them as a glitch)
        n = 0
        for x in range(2, FW - 2):
            yb = runs[x]
            if yb is None or yb > gy - 3 or yb < gy - 22 or _hash(x, 7) % 11 != 0 or not op(x, yb - 2):
                continue
            n += 1
            if pose.sink > 1.0:
                for y in range(yb + 1, gy + 1):
                    px[x, y] = col["void"]
            else:  # snapped: a drip still hanging, a stub on the pool
                ln = 1 + _hash(x, fi) % 3
                for y in range(yb + 1, min(gy, yb + 1 + ln)):
                    px[x, y] = col["void"]
                if yb + ln + 2 < gy:
                    px[x, yb + ln + 2] = col["void"]
    # V20B: standing (settle frames), the tar sheds off him: dark runs slide down the coat and drops fall from the hem
    if pose.shed > 0:
        for x in range(2, FW - 2):
            if _hash(x, 13) % 5 != 0:
                continue
            yt = next((y for y in range(0, gy) if op(x, y)), None)
            yb = runs[x]
            if yt is None or yb is None or yb - yt < 14:
                continue
            y0 = yt + 4 + _hash(x, 5) % 12 + 7 * pose.shed  # the run has slid this far down
            for y in range(y0, min(yb, y0 + 3 + _hash(x, 9) % 3)):
                if op(x, y):
                    px[x, y] = col["void"]
            if yb < gy - 2 and _hash(x, 17) % 2 == 0:  # a drop falling clear of the hem
                yd = yb + 1 + 3 * pose.shed + _hash(x, 3) % 2
                if yd < gy and pose.climb_fi < 0:
                    px[x, yd] = col["void"]
                    if yd + 1 < gy:
                        px[x, yd + 1] = col["void"]
    # the collar: tar dragged up round every part that breaks the surface
    x = 0
    row = gy - 1
    segs = []
    while x < FW:
        if op(x, row) or op(x, gy):
            x0 = x
            while x < FW and (op(x, row) or op(x, gy)):
                x += 1
            segs.append((x0, x - 1))
        x += 1
    for x0, x1 in segs:
        w = x1 - x0 + 1
        pad = 1 if w <= 4 else 2
        for xx in range(x0 - pad - 1, x1 + pad + 2):
            if 0 <= xx < FW:
                px[xx, gy] = col["night"] if xx in (x0 - pad - 1, x1 + pad + 1) else col["void"]
        for xx in range(x0 - pad + 1, x1 + pad):
            if 0 <= xx < FW:
                px[xx, gy - 1] = col["void"]
        if w > 4 and 0 <= x0 - pad + 1 < FW:
            px[x0 - pad + 1, gy - 1] = col["plum"]  # the wet glint on the collar's lit lip
    return out


_LAST: dict = {}  # KEEPFIX2: the last drawn frame's head/shoulder and maw centre (the eat glow, the steal's maw table)


def draw_frame(ctx: FrameCtx) -> Image.Image:
    pose = pose_for(ctx.anim, ctx.fi, ctx.nf)
    img = draw_keeper(ctx)
    if pose.sink >= 0.0:
        img = tar_rise(img, pose, ctx.fi)
    if pose.climb_fi >= 0:
        from curfew_keeper_climb import climb_overlay  # noqa: E402
        img = climb_overlay(img, pose, ctx.direction, CLIMB[pose.climb_fi])
    if pose.gulp >= 0.0:
        from curfew_keeper_climb import gulp_glow  # noqa: E402
        img = gulp_glow(img, pose, ctx.direction, _LAST["head"])
    if ctx.anim == "eat" or ctx.anim in MAW_ROWS:
        _MEASURED[(ctx.anim + "_maw" if ctx.anim != "eat" else "eat_maw", ctx.direction, ctx.fi)] = _LAST.get("maw")
    if pose.smear is None:
        return img
    fx_f = PixelBuf(FW, FH)
    fx_b = PixelBuf(FW, FH)
    draw_smear(fx_f, fx_b, ctx.direction, pose.smear[0], pose.smear[1])
    under = fx_b.to_image()
    under.alpha_composite(img)
    under.alpha_composite(fx_f.to_image())
    return under


_apply_keepart()

SPEC = CreatureSpec(
    id="curfew_keeper", name="The Curfew Keeper", out_dir=ART_ENEMIES,
    frame=(FW, FH), anchor=(AX, AY),
    body_radius=11.0, hit_radius=11.0, body_centre=(AX, AY - 24),
    anims=ANIMS, cool_rim=False, biome_bg="pine",
    draw_frame=draw_frame,
)

# FX anchor points relative to the anchor (side faces right). Builder B: mirror x for left.
POINTS = {
    "eye": {"front": [0, -56], "side": [6, -56], "back": None},
    "head_top": {"front": [0, -66], "side": [0, -66], "back": [0, -66]},
    "body_centre": {"front": [0, -24], "side": [0, -24], "back": [0, -24]},
}


# =============================================================================
# Previews
# =============================================================================
def _label(img: Image.Image, xy: tuple[int, int], text: str, col: str = "gold") -> None:
    ImageDraw.Draw(img).text(xy, text, fill=RGBA[col])


def save_contact_pages(rendered: dict, out_dir: Path, per_page: int = 4, scale: int = 2) -> list[Path]:
    names = [a[0] for a in ANIMS]
    pages = [names[i:i + per_page] for i in range(0, len(names), per_page)]
    out: list[Path] = []
    max_f = max(len(ms) for _, _, ms in ANIMS)
    lab_w = 70
    for pi, page in enumerate(pages):
        rows = len(page) * 3
        im = Image.new("RGBA", (lab_w + max_f * (FW + 2), rows * (FH + 2) + 2), RGBA["void"])
        for ai, an in enumerate(page):
            for di, d in enumerate(("front", "side", "back")):
                r = ai * 3 + di
                y = r * (FH + 2) + 2
                ImageDraw.Draw(im).rectangle([0, y, im.width, y + FH - 1], fill=RGBA["pine" if ai % 2 == 0 else "teal"])
                _label(im, (3, y + 4), an if di == 0 else "", "gold")
                _label(im, (3, y + 16), d, "ice")
                for fi, fr in enumerate(rendered[(an, d)]):
                    im.alpha_composite(fr, (lab_w + fi * (FW + 2), y))
        big = im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)
        p = out_dir / f"curfew_keeper_contact_{pi + 1}_v2.png"
        big.save(p)
        out.append(p)
    return out


KEY_FRAME = {"routine": 0, "wake": 6, "guard": 0, "walk": 0, "sweep_tell": 5, "sweep_commit": 2, "sweep_recover": 0,
             "toll_tell": 2, "toll_commit": 0, "cap_tell": 5, "cap_commit": 2, "cap_recover": 0, "vault_tell": 5,
             "vault_air": 0, "vault_land": 0, "vault_recover": 0, "volley_tell": 4, "volley_commit": 0,
             "snuff_tell": 4, "snuff_hold": 0, "lightsout_tell": 4, "stagger": 0, "phase2": 5, "death": 9,
             "guard_p2": 0, "walk_p2": 0, "sweep_tell_p2": 5, "stagger_p2": 0}


def save_keyposes(rendered: dict, out_path: Path, direction: str, scale: int = 2) -> None:
    names = [a[0] for a in ANIMS]
    cols = 7
    rows = (len(names) + cols - 1) // cols
    im = Image.new("RGBA", (cols * (FW + 2), rows * (FH + 12)), RGBA["void"])
    for i, an in enumerate(names):
        x, y = (i % cols) * (FW + 2), (i // cols) * (FH + 12)
        ImageDraw.Draw(im).rectangle([x, y + 10, x + FW - 1, y + 10 + FH - 1], fill=RGBA["pine"])
        _label(im, (x + 2, y), an, "gold")
        frs = rendered[(an, direction)]
        im.alpha_composite(frs[min(KEY_FRAME.get(an, 0), len(frs) - 1)], (x, y + 10))
    im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST).save(out_path)


def save_mock(rendered: dict, out_path: Path, frame_set: list[tuple[str, str, int, int]]) -> None:
    """320x180 in-game mock: bell_yard ground crop, the Keeper on its post, Wick at the arrival point."""
    ground = REPO_ROOT / "luxel" / "art" / "islands" / "1" / "bell_yard_ground.png"
    bg = Image.open(ground).convert("RGBA")
    # camera centred on (384, 412) -> keeper post (384, 400), Wick arrival (384, 464)
    cam_x, cam_y = 384 - 160, 412 - 90
    cam_y = max(0, min(bg.height - 180, cam_y))
    shot = bg.crop((cam_x, cam_y, cam_x + 320, cam_y + 180))
    wick_js = json.loads((REPO_ROOT / "luxel" / "art" / "wick" / "wick.json").read_text())
    wick_png = Image.open(REPO_ROOT / "luxel" / "art" / "wick" / "wick.png").convert("RGBA")
    an = wick_js["animations"]["idle"]
    dirs = an["dirs"]
    wd = "back" if "back" in dirs else next(iter(dirs))
    r = dirs[wd]["rects"][0]
    wfr = wick_png.crop((r[0], r[1], r[0] + r[2], r[1] + r[3]))
    wa = an.get("anchor", wick_js.get("anchor"))
    for an_name, d, fi, wx in frame_set:
        fr = rendered[(an_name, d)][fi]
        shot.alpha_composite(fr, (wx - cam_x - AX, 400 - cam_y - AY))
    shot.alpha_composite(wfr, (384 - cam_x - int(wa[0]), 464 - cam_y - int(wa[1])))
    shot.save(out_path)
    shot.resize((960, 540), Image.Resampling.NEAREST).save(out_path.with_name(out_path.stem + "_3x.png"))


def save_gif(rendered: dict, out_path: Path, scale: int = 3) -> None:
    frames: list[Image.Image] = []
    durs: list[int] = []
    for an, _loop, ms in ANIMS:
        reps = 2 if _loop else 1
        for _ in range(reps):
            for fi, m in enumerate(ms):
                canvas = Image.new("RGBA", (FW * 3 + 8, FH + 4), RGBA["pine"])
                for di, d in enumerate(("front", "side", "back")):
                    canvas.alpha_composite(rendered[(an, d)][fi], (2 + di * (FW + 2), 2))
                frames.append(canvas.resize((canvas.width * scale, canvas.height * scale), Image.Resampling.NEAREST)
                              .convert("P", palette=Image.Palette.ADAPTIVE, colors=32))
                durs.append(max(40, int(m)))
        # a beat between anims
        durs[-1] += 240
    frames[0].save(out_path, save_all=True, append_images=frames[1:], duration=durs, loop=0, disposal=2)


def save_compare(rendered: dict, out_path: Path, direction: str, names: list[str], scale: int = 2) -> None:
    """Before (v1 sheet saved by the caller in V1_SHEET) above after (this build), same key frames."""
    v1_png, v1_json = V1_SHEET, V1_SHEET.with_suffix(".json")
    if not v1_png.exists():
        return
    sheet = Image.open(v1_png).convert("RGBA")
    js = json.loads(v1_json.read_text())
    im = Image.new("RGBA", (len(names) * (FW + 2) + 30, 2 * (FH + 12)), RGBA["void"])
    for row, tag in enumerate(("v1", "v2")):
        _label(im, (2, row * (FH + 12) + 12), tag, "gold")
        for i, an in enumerate(names):
            x, y = 30 + i * (FW + 2), row * (FH + 12)
            ImageDraw.Draw(im).rectangle([x, y + 10, x + FW - 1, y + 10 + FH - 1], fill=RGBA["pine"])
            if row == 0:
                _label(im, (x + 2, y), an, "gold")
                fi = KEY_FRAME.get(an, 0)
                r = js["animations"][an]["dirs"][direction]["rects"][fi]
                fr = sheet.crop((r[0], r[1], r[0] + r[2], r[1] + r[3]))
            else:
                frs = rendered[(an, direction)]
                fr = frs[min(KEY_FRAME.get(an, 0), len(frs) - 1)]
            im.alpha_composite(fr, (x, y + 10))
    im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST).save(out_path)


V1_SHEET = Path("/nonexistent")


def main() -> None:
    global V1_SHEET
    if len(sys.argv) > 1:
        V1_SHEET = Path(sys.argv[1])
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    rendered = export_creature(SPEC, preview_dir=None, make_gif=False, max_sheet_w=3360)
    # add the FX anchor points for the brain (relative to the anchor; side faces right)
    jp = ART_ENEMIES / "curfew_keeper.json"
    data = json.loads(jp.read_text())
    pts = json.loads(json.dumps(POINTS))
    for d in ("front", "side", "back"):
        m = _MEASURED.get(("guard", d), {})
        e = m.get("eye")
        pts["eye"][d] = None if e is None else [int(round(e[0])) - AX, int(round(e[1])) - AY]
        # bell top in guard frame 0: the topmost opaque pixel within 8 px of the head column
        fr = rendered[("guard", d)][0]
        hx = int(round(m["head"][0])) if m else AX
        top = None
        for y in range(FH):
            if any(fr.getpixel((x, y))[3] > 0 for x in range(max(0, hx - 8), min(FW, hx + 9))):
                top = y
                break
        if top is not None:
            pts["head_top"][d] = [hx - AX, top - AY]
        g = (CAP_GROUND[0] + (14.0 if d == "back" else 0.0), 0.0, CAP_GROUND[2])
        cx_, cy_ = proj(d, g)
        pts.setdefault("cone_tip_cap", {})[d] = [int(round(cx_)) - AX, int(round(cy_)) - AY]
    pts["eye_run"] = {}
    for d in ("front", "side", "back"):  # the eye while it sprints (run frame 0): the rush's eye trail starts here
        e = _MEASURED.get(("run", d), {}).get("eye")
        pts["eye_run"][d] = None if e is None else [int(round(e[0])) - AX, int(round(e[1])) - AY]
    for an in ("grip", "grip_p2"):  # D6 PIPKEEP: the held lantern's centre and the elbow per frame (demo_steal.gd)
        nf = next(len(ms) for a, _l, ms in ANIMS if a == an)
        for key, o in (("grip_lamp" + an[4:], 0), ("grip_elbow" + an[4:], 2)):
            pts[key] = {}
            for d in ("front", "side", "back"):
                pts[key][d] = [[int(round(_MEASURED[(an, d, i)][o])) - AX, int(round(_MEASURED[(an, d, i)][o + 1])) - AY]
                               for i in range(nf)]
    pts["cone_pin"] = {}  # D10 POUNCE: where the pinned light sits under the cone (snuff_hold_p2's planted mouth)
    for d in ("front", "side", "back"):
        cx_, cy_ = proj(d, (PIN_TIP[0], 0.0, PIN_TIP[2]))
        pts["cone_pin"][d] = [int(round(cx_)) - AX, int(round(cy_)) - AY]
    for an, rows in MAW_ROWS.items():  # MAWFIX: the maw's centre per frame, front (the sky beam aims into it)
        mm = [_MEASURED.get((an + "_maw", "front", i)) for i in range(len(rows))]
        pts.setdefault("maw_mouth", {})[an] = [None if q is None else [int(round(q[0])) - AX, int(round(q[1])) - AY]
                                               for q in mm]
    pts["note"] = "pixels relative to the anim anchor; side faces right (mirror x for left); measured on guard frame 0"
    data["points"] = pts
    print("[curfew_keeper] points:", json.dumps(pts))
    jp.write_text(json.dumps(data, indent=1) + "\n")
    pages = save_contact_pages(rendered, PREVIEW_DIR)
    for d in ("front", "side", "back"):
        save_keyposes(rendered, PREVIEW_DIR / f"curfew_keeper_keyposes_{d}_v2.png", d)
        save_compare(rendered, PREVIEW_DIR / f"curfew_keeper_compare_{d}_v2.png", d,
                     ["guard", "walk", "toll_tell", "toll_commit", "volley_tell", "lightsout_tell", "stagger",
                      "phase2", "guard_p2", "walk_p2", "stagger_p2"])
    save_mock(rendered, PREVIEW_DIR / "curfew_keeper_mock_320x180_v2.png",
              [("guard", "front", 0, 384)])
    save_mock(rendered, PREVIEW_DIR / "curfew_keeper_mock_lineup_v2.png",
              [("walk", "side", 2, 250), ("toll_tell", "front", 2, 320), ("guard", "front", 0, 384),
               ("volley_tell", "front", 4, 448), ("guard_p2", "front", 0, 518)])
    save_gif(rendered, PREVIEW_DIR / "curfew_keeper_preview_v2.gif")
    print(f"[curfew_keeper] previews: {len(pages)} contact pages, keyposes x3, compare x3, mocks, gif -> {PREVIEW_DIR.relative_to(REPO_ROOT)}")


if __name__ == "__main__":
    main()
