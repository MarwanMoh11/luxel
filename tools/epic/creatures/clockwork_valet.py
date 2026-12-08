#!/usr/bin/env python3
"""Island 1 boss: the Clockwork Valet (manor_r5). D4E, 2026-12-04 (docs/fullgame/compete/work/D4E_VALET.md).

A servant slightly wrong: too stiff (the chest held out, the back never bends), shoulders too broad for the small
black-brass head on its neck of brass collars, so the head ticks round like a clock hand; every move is a hold and a
snap. Livery tailcoat, waistcoat, wing collar and bow tie, striped trousers in spats, a napkin over his left wrist, two
pewter trays for shields, a painted moustache and one cold monocle on a chain. The light he stole is the winding key
in his back (his one warm light): banked while he serves, warm when he turns to a light, burning while he unwinds.
Colours: the Curfew Keeper's (warden_parts.rim / outline, the frog's rim). No baked shadow. Drawing: valet_parts.py,
valet_body.py; previews and the showcase: valet_preview.py.

Frame 80x82, anchor (40, 68), front / back / side (faces right), the brain's ten animation names, plus `attend`
(he turns to a light, key turning: picked by luxel/bosses/clockwork_valet/valet_art.gd while a lure or the intro
holds him) and D4H's steps: `walk`, `walk_p2`, `step`, `step_p2`, `attend_walk` (valet_art.gd plays them by the
distance he walks; `routine` / `phase2` are now his stand). One sheet per damage state: clockwork_valet.png, _d1, _d2,
_d3 (valet_art.gd swaps them). Walk previews: valet_walk_preview.py.

  uv run --no-project --with pillow python tools/epic/creatures/clockwork_valet.py [--concepts DIR]
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_BOSSES, PAL, assert_palette_clean  # noqa: E402
from valet_parts import AX, AY, FH, FW, Pose, with_  # noqa: E402
from valet_body import frame  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 12


def rest(d: str, dmg: int) -> Pose:
    return Pose(d=d, dmg=dmg)


# ------------------------------------------------------------------------------------------------------- schedule
def routine(d: str, dmg: int, p2: bool = False):
    """On duty, standing (D4H: he no longer tips foot to foot on the spot; the walk has its own steps): stiff as a
    post, feet together, the trays never moving on him; every fourth beat the head ticks round a notch (and the key
    with it), holds, and snaps back. Phase 2 (the lamps out): faster, the eye hot, the head ticking both ways, the
    trays trembling a pixel and the whole toy shivering on its spring now and then."""
    b = with_(rest(d, dmg), eye="flare" if p2 else "cold")
    ticks = (0, 0, 0, 0, 1, 1, 1, 0, 0, 0, -1, 0) if not p2 else (0, 1, 1, 0, -1, -1, 0, 1, 0, -1, 0, 0)
    poses = []
    for i in range(12):
        tw = (-1.0 if (p2 and i % 2 == 0) else 0.0) + (-1.0 if (not p2 and i == 7) else 0.0)  # the tray twitch
        poses.append(with_(b, head_turn=ticks[i], head_tilt=(6.0 if d == "side" else 8.0) * ticks[i],
                           key_spin=30.0 * (i // 4), tray_dy=tw, bob=1.0 if (p2 and i % 4 == 3) else 0.0))
    ms = [100.0] * 12 if p2 else [150.0] * 12
    return ms, poses


# ---------------------------------------------------------------------------------------------------- the walk (D4H)
# The review: "the Valet glides". He walks now: real steps, each stiff leg swung from the hip like a tin soldier's,
# the whole toy rising over the planted foot and dropping onto the next (a compass gait, a pixel or two), tipping
# onto the planted foot (front, back), the coat tails lifting, the key notching round a step at a time.
# The game plays these by DISTANCE, not time (luxel/bosses/clockwork_valet/valet_art.gd): one cycle is WALK_PX px of
# travel, so a planted foot stays put on the floor whatever his speed. `walk` is along his facing (played backwards
# when he backs away), `step` a sidestep across it (he faces Wick and circles him), `attend_walk` the lured walk to a
# light (trays lowered, key warm).
WALK_FR = 12
WALK_MS = 50.0                   # 12 x 50 ms = 0.6 s a cycle at 40 px/s = WALK_PX
WALK_PX = 24.0                   # two steps of 12 px: the side view's foot plants 6 px ahead of the hip, leaves 6 behind
STEP_FR = 8
STEP_MS = 75.0                   # 8 x 75 ms = 0.6 s at 20 px/s of sidestep... by distance: STEP_PX a cycle
STEP_PX = 12.0                   # a sidestep of 6 px out, then the other foot closes
_DROP = (2.0, 1.0, 0.0, 0.0, 0.0, 1.0)      # the hip over the planted foot (a stiff leg: lowest with legs apart)
_LIFT = (0.0, 1.5, 3.0, 3.0, 2.0, 0.5)      # the swinging foot's arc


def _walk_pose(b: Pose, d: str, i: int, p2: bool, k_spin: float = 30.0) -> Pose:
    half, j = divmod(i, 6)
    plant = 6.0 - 2.0 * j                      # the planted foot slides back under him (it stays put on the floor)
    swing = -6.0 + 2.0 * j                     # the other swings from behind to the front, lifted
    lift = _LIFT[j]
    sl = -1 if half == 0 else 1                # which foot is in the air: 0 = far/left (-1), 1 = near/right (+1)
    if d == "side":
        f_sw, f_pl = (swing, 0.0, lift), (plant, 0.0, 0.0)
    else:
        sgn = 1.0 if d == "front" else -1.0    # nearer the camera is lower on screen: the leading foot (front view)
        f_sw = (0.0, sgn * swing / 2.5, lift)
        f_pl = (0.0, sgn * plant / 2.5, 0.0)
    feet = (f_sw, f_pl) if sl < 0 else (f_pl, f_sw)
    rk = 0.0 if d == "side" else 2.5 * sl * math.sin(math.pi * j / 6.0) * (1.3 if p2 else 1.0)
    return with_(b, feet=feet, bob=_DROP[j] - 1.0, rock=rk, pitch=(3.0 + (1.0 if j == 1 else 0.0)) if d == "side" else 0.0,
                 tails=2.0 + (1.0 if j in (1, 2) else 0.0), key_spin=k_spin * (i // 3),
                 head_dy=-1.0 if j == 1 else 0.0, tray_dy=(-1.0 if (p2 and i % 2 == 0) else 0.0) + (1.0 if j == 1 else 0.0))


def walk(d: str, dmg: int, p2: bool = False):
    """Walking along his facing: two stiff steps a cycle, the planted foot sliding back under him as he goes."""
    b = with_(rest(d, dmg), eye="flare" if p2 else "cold")
    return [WALK_MS] * WALK_FR, [_walk_pose(b, d, i, p2) for i in range(WALK_FR)]


def attend_walk(d: str, dmg: int):
    """Lured: he walks to the light he is turned to (the thrown lantern to fetch, a lamp to trim), trays lowered,
    the key warm and notching round faster: the target, walking."""
    b = with_(rest(d, dmg), trays="low", key_heat=1, eye="cold", bow=0.2)
    return [WALK_MS] * WALK_FR, [_walk_pose(b, d, i, False, 45.0) for i in range(WALK_FR)]


def step(d: str, dmg: int, p2: bool = False):
    """A sidestep across his facing (he keeps his trays on Wick while he circles him): one foot goes out, lifted,
    the toy tips onto the other, then that one closes in. Front and back: moving to screen right (the game plays it
    backwards to go left); side: in place, the feet lifting in turn."""
    b = with_(rest(d, dmg), eye="flare" if p2 else "cold")
    poses = []
    for i in range(STEP_FR):
        half, j = divmod(i, 4)
        lift = (0.0, 2.5, 3.5, 1.5)[j]
        if d == "side":
            pl, sw = (0.0, 1.0 - 0.75 * j, 0.0), (0.0, -1.0 + 0.75 * j, lift)
            feet = (sw, pl) if half == 0 else (pl, sw)
        elif half == 0:   # the right foot steps out, the left (planted) is left behind
            feet = ((-1.5 * j, 0.0, 0.0), (1.5 * j, 0.0, lift))
        else:             # the left foot closes in, the right (planted) comes back under him
            feet = ((-6.0 + 1.5 * j, 0.0, lift), (6.0 - 1.5 * j, 0.0, 0.0))
        sl = 1 if half == 0 else -1
        rk = 4.0 * sl * math.sin(math.pi * j / 4.0) * (1.3 if p2 else 1.0)   # agy: the toy must tip onto the planted foot
        poses.append(with_(b, feet=feet, rock=rk, bob=(0.0, -1.0, -2.0, -1.0)[j], tails=1.0 if j in (1, 2) else 0.0,
                           key_spin=30.0 * (i // 2), tray_dy=-1.0 if (p2 and i % 2 == 0) else 0.0))
    return [STEP_MS] * STEP_FR, poses


def tell(d: str, dmg: int):
    """The trays are what hurt: his right tray snaps up in two steps and cocks (side: raised flat on his fingertips like
    a waiter's), the left keeps guard, the toy tips back onto its heel, the monocle flares and the key, winding him
    for the throw, flares with it."""
    b = with_(rest(d, dmg), eye="flare", trays_l="guard")   # the left tray keeps guard: a cocked, lopsided wind-up
    ms = [85.0, 85.0, 85.0, 90.0, 95.0, 110.0]
    sl = d == "side"
    poses = [with_(b, trays="guard", tray_dy=-2, glint=0),
             with_(b, trays="up", bob=-1, glint=1, lean=-1.0 if sl else 0.0, rock=0.0 if sl else -2.0),
             with_(b, trays="up", bob=-1, glint=1, lean=-1.5 if sl else 0.0, tray_dy=-1, rock=0.0 if sl else -2.0),
             with_(b, trays="high", bob=-2, glint=2, lean=-2.5 if sl else 0.0, key_spin=30.0, key_flare=True,
                   rock=0.0 if sl else -3.0),
             with_(b, trays="high", bob=-2, glint=2, lean=-3.0 if sl else 0.0, key_spin=60.0, key_flare=True,
                   rock=0.0 if sl else -3.0),
             with_(b, trays="high", bob=-2, glint=2, lean=-3.0 if sl else 0.0, key_spin=60.0, tray_dy=-1,
                   key_flare=True, rock=0.0 if sl else -3.0)]
    return ms, poses


def commit(d: str, dmg: int):
    """A generic sweep (the moves have their own poses): the trays chop down and across in front."""
    b = with_(rest(d, dmg), eye="flare")
    ms = [60.0, 65.0, 70.0, 75.0, 85.0, 95.0]
    k = (("high", 0.0, 0, 0.0), ("out", 4.0, 3, 0.5), ("swept", 6.0, 4, 1.0), ("swept", 6.0, 4, 1.0),
         ("out", 3.0, 2, 0.0), ("guard", 1.0, 1, 0.0))
    return ms, [with_(b, trays=t, lean=ln if d == "side" else 0.0, pitch=pt if d == "side" else 0.0,
                      smear="commit" if sm > 0 else "", smear_k=sm) for (t, ln, pt, sm) in k]


def recover(d: str, dmg: int):
    """A servant's bow after the move: down in one snap, held, a tick lower, held, the key notching round."""
    b = with_(rest(d, dmg), trays="low", eye="cold")
    ms = [190.0, 190.0, 190.0, 190.0]
    return ms, [with_(b, bow=0.55, key_spin=0.0), with_(b, bow=0.55, key_spin=30.0),
                with_(b, bow=0.7, key_spin=60.0, head_turn=0), with_(b, bow=0.7, key_spin=90.0)]


def stagger(d: str, dmg: int):
    """Unwinding: the key spins backwards and burns, the knees give, the head lolls a notch at a time, one tray
    droops; he flicks the feather duster at himself as if he could tidy it away."""
    b = with_(rest(d, dmg), trays="down", key_heat=2, eye="cold", knees=1.0, bob=2.0)
    ms = [110.0] * 6
    loll = (0, 1, 1, 0, -1, -1) if d != "side" else (0, 0, 1, 1, 0, 0)
    return ms, [with_(b, key_spin=-60.0 * i, head_turn=loll[i], head_tilt=(10.0 * loll[i] if d != "side" else 12.0 * loll[i]),
                      duster=(-30.0, 25.0, -20.0, 30.0, -25.0, 20.0)[i], bow=0.25 if d == "side" else 0.0,
                      bob=2.0 + (1.0 if i in (2, 3) else 0.0)) for i in range(6)]


def lunge(d: str, dmg: int):
    """The tray lunge: thrown flat behind the front tray in one long stride (side), the coat tails streaming."""
    b = with_(rest(d, dmg), eye="flare", trays="out")
    ms = [62.0] * 6
    out = []
    for i, k in enumerate((0.3, 0.8, 1.0, 1.0, 1.0, 0.85)):
        if d == "side":
            out.append(with_(b, pitch=46.0 * k, lean=-7.0 * k, reach=13.0 * k, tails=6.0 * k, bob=5.0 * k,
                             tray_ang=14.0 * k, smear="lunge" if i >= 1 else "", smear_k=1.0, key_spin=60.0 * i))
        else:
            out.append(with_(b, bow=0.35 * k, reach=4.0 * k, bob=3.0 * k, trays="out", key_spin=60.0 * i))
    return ms, out


def _throw(d: str, dmg: int, serve: bool):
    b = with_(rest(d, dmg), eye="flare")
    ms = [50.0] * 6 if serve else [66.0] * 6
    out = []
    for i in range(6):
        u = i / 5.0
        wind = max(0.0, 1.0 - u * 3.0)
        thr = min(1.0, max(0.0, (u - 0.2) / 0.45))
        thr = 1.0 if thr > 0.5 else (0.0 if thr < 0.05 else 0.6)        # snapped, not eased
        if serve:
            trays = "high" if wind > 0.4 else ("swept" if thr >= 1.0 else "out")
            pitch = (30.0 * thr - 8.0 * wind) if d == "side" else (5.0 * thr)
        else:
            trays = "low" if wind > 0.4 else ("high" if thr >= 1.0 else "up")
            pitch = (9.0 * thr - 4.0 * wind) if d == "side" else 0.0
        out.append(with_(b, trays=trays, pitch=pitch, lean=(-5.0 * wind + 3.0 * thr) if d == "side" else 0.0,
                         reach=6.0 * thr, bob=1.5 * thr, key_spin=45.0 * i,
                         smear=("serve" if serve else "salute") if 2 <= i <= 4 else "", smear_k=min(1.0, (i - 1) / 3.0)))
    return ms, out


def serve(d: str, dmg: int):
    """Return Service: the polished bolts served back, the tray swept through over a planted stride."""
    return _throw(d, dmg, True)


def salute(d: str, dmg: int):
    """The spotlight salute: the tray flung up past his face as the bolts fan out."""
    return _throw(d, dmg, False)


def hurt(d: str, dmg: int):
    """A real blow: jolted back, the head snapped up, both trays flung out and down (never the tell's raised tray),
    the hat hopping; then he resets."""
    b = with_(rest(d, dmg), eye="wince")
    ms = [40.0, 45.0, 55.0, 60.0, 70.0]
    out = []
    for i, j in enumerate((1.0, 1.0, 0.6, 0.3, 0.0)):
        out.append(with_(b, trays="flung" if j > 0.5 else ("low" if j > 0.2 else "guard"), tray_dy=-1.0 * j,
                         head_dy=-2.0 * j, hat_lift=4.0 * j, hat_tilt=(-10.0 if d == "side" else 6.0) * j,
                         pitch=(-14.0 if d == "side" else (6.0 if d == "front" else -6.0)) * j,
                         lean=-3.0 * j if d == "side" else 0.0, eye="wince" if j > 0.5 else "cold",
                         key_spin=34.0 * (1 if i % 2 else -1) * j))
    return ms, out


def attend(d: str, dmg: int):
    """Turned to a light (the thrown lantern, a lamp to trim, the intro's lamp): the trays lowered, head cocked to it,
    the key turning warm a notch at a time: the target. His back is the open side."""
    b = with_(rest(d, dmg), trays="low", key_heat=1, eye="cold", bow=0.2)
    ms = [200.0, 200.0, 200.0, 200.0]
    return ms, [with_(b, key_spin=45.0 * i, head_turn=(0, 1, 1, 0)[i],
                      head_tilt=(0.0, 8.0, 8.0, 0.0)[i] if d == "side" else 0.0) for i in range(4)]


# ------------------------------------------------------------------------------------- D4J: the clock-face fight
# ART_CONTRACT A (docs/fullgame/compete/work/D4J_VALET.md): self_wind, kneel_fix, stumble, strike_tell, strike.
def self_wind(d: str, dmg: int):
    """He winds himself (0.6 s before the rings reverse): the near tray clamped under the arm, his hand over his own
    shoulder onto the key, one full turn in six notches (the key warm, flaring at the top of the turn), the head
    cocked toward the shoulder; holds on the last notch."""
    b = with_(rest(d, dmg), trays="low", eye="cold", key_heat=1)
    ms = [100.0] * 6
    reach = (0.4, 1.0, 1.0, 1.0, 1.0, 0.85)
    tilt = 7.0 if d != "back" else -7.0
    return ms, [with_(b, key_spin=60.0 * i, key_flare=i in (2, 3), head_turn=1 if i in (1, 2, 3, 4) else 0,
                      head_tilt=tilt if i in (1, 2, 3, 4) else 0.0, bob=-1.0 if i in (2, 3) else 0.0,
                      tray_dy=-1.0 if i == 3 else 0.0, extra={"wind": reach[i]}) for i in range(6)]


def kneel_fix(d: str, dmg: int):
    """The jam: down on one knee at the well, trays laid on the floor, both hands in the floor heaving at the lantern
    lodged in his works (a loop: heave, slip, heave); the key on his back notching (the code adds its glow).
    D11 DEATHWAIT: the key is drawn spent (body metal, not warm): these frames are also his death beat's kneel, where
    the key must fade with him; in the fight the code's key overlay (valet_draw.gd, key exposed) draws the warm key."""
    b = with_(rest(d, dmg), eye="cold", key_heat=3, bob=8.0, pitch=30.0 if d == "side" else 0.0,
              bow=0.0 if d == "side" else 0.8)
    ms = [120.0] * 6
    pry = (0.0, 0.5, 1.0, 1.0, 0.3, 0.0)
    return ms, [with_(b, key_spin=30.0 * i, head_turn=(0, 0, 1, 1, 0, -1)[i] if d != "side" else 0,
                      head_tilt=(0.0, 0.0, 6.0, 6.0, 0.0, -4.0)[i], bob=8.0 - (1.0 if pry[i] > 0.9 else 0.0),
                      extra={"kneel": 1, "pry": pry[i]}) for i in range(6)]


def stumble(d: str, dmg: int):
    """A perfect dash went through him: he overshoots, pitched forward off balance with the trays flung out, a foot
    shot out to catch himself; holds bent over, his back (and the key) open. D11 DEATHWAIT: the key spent (colours
    only), as in kneel_fix: also his death beat's stagger; the code's overlay draws the open key in the fight."""
    b = with_(rest(d, dmg), eye="wince", trays="flung", key_heat=3)
    ms = [80.0] * 6
    out = []
    for i, k in enumerate((0.5, 1.0, 1.0, 0.8, 0.7, 0.7)):
        if d == "side":
            out.append(with_(b, pitch=(38.0 if i < 3 else 30.0) * k + (6.0 if i == 1 else 0.0), lean=4.0 * k,
                             reach=(3.0 + 5.0 * k) if i >= 2 else 2.0, bob=2.0 * k, tails=5.0 * k,
                             hat_lift=3.0 if i in (1, 2) else 0.0, hat_tilt=12.0 if i in (1, 2, 3) else 0.0,
                             key_spin=-20.0 * i, tray_dy=-2.0 if i in (1, 2) else 0.0))
        else:   # agy: off balance, not a balanced waiter: one tray dropped low, the toy tipped, the hat askew
            out.append(with_(b, bow=0.6 * k, rock=(7.0 if i >= 3 else (5.0 if i % 2 else -4.0)) * k, bob=2.0 * k,
                             reach=3.0 * k, trays_l="down" if i >= 2 else "", hat_lift=3.0 if i in (1, 2) else 1.0,
                             hat_tilt=14.0 if i >= 2 else 0.0, key_spin=-20.0 * i,
                             tray_dy=-2.0 if i in (1, 2) else 0.0))
    return ms, out


def strike_tell(d: str, dmg: int):
    """The Hour Strike's tell: crouched low on the hub, one tray thrust forward like a lance, the other drawn back,
    the eye flaring; holds."""
    b = with_(rest(d, dmg), eye="flare", trays="out", trays_l="high", knees=1.0)
    ms = [110.0] * 4
    out = []
    for i, k in enumerate((0.4, 0.8, 1.0, 1.0)):
        if d == "side":   # agy: a real sprinter's crouch, the torso pitched down behind the lance
            out.append(with_(b, bob=9.0 * k, pitch=28.0 * k, lean=-1.0 * k, tray_dx=5.0 * k, tray_ang=60.0 * k,
                             tray_dy=5.0 * k, glint=2 if i >= 2 else 1, key_spin=30.0 * i, extra={"tray_back": 1}))
        else:
            out.append(with_(b, bob=9.0 * k, bow=0.7 * k, glint=2 if i >= 2 else 1, key_spin=30.0 * i,
                             rock=-3.0 * k if d == "front" else 3.0 * k, tray_dy=-1.0 if i == 3 else 0.0))
    return ms, out


def strike(d: str, dmg: int):
    """The Hour Strike: the lunge's body, flatter and longer, a real run: both feet leave the floor on two frames."""
    b = with_(rest(d, dmg), eye="flare", trays="out")
    ms = [55.0] * 6
    out = []
    for i, k in enumerate((0.6, 1.0, 1.0, 1.0, 1.0, 0.9)):
        hop = 3.0 if i in (2, 4) else 0.0
        if d == "side":
            out.append(with_(b, pitch=58.0 * k, lean=-9.0 * k, reach=(15.0 if i % 2 else 9.0) * k, tails=8.0 * k,
                             bob=6.0 * k, tray_ang=18.0 * k, smear="lunge", smear_k=1.0, key_spin=60.0 * i,
                             extra={"hop": hop}))
        else:
            out.append(with_(b, bow=0.45 * k, reach=5.0 * k, bob=3.0 * k, trays="out", key_spin=60.0 * i,
                             rock=(3.0 if i % 2 else -3.0), extra={"hop": hop}))
    return ms, out


SCHED = [("routine", True, routine), ("tell", False, tell), ("commit", False, commit), ("recover", True, recover),
         ("stagger", True, stagger), ("phase2", True, lambda d, dmg: routine(d, dmg, True)), ("lunge", False, lunge),
         ("salute", False, salute), ("serve", False, serve), ("hurt", False, hurt), ("attend", True, attend),
         ("walk", True, walk), ("walk_p2", True, lambda d, dmg: walk(d, dmg, True)), ("step", True, step),
         ("step_p2", True, lambda d, dmg: step(d, dmg, True)), ("attend_walk", True, attend_walk),
         ("self_wind", False, self_wind), ("kneel_fix", True, kneel_fix), ("stumble", False, stumble),
         ("strike_tell", False, strike_tell), ("strike", False, strike)]


# ------------------------------------------------------------------------- CUT VALET: his intro at his bench
# docs/fullgame/compete/work/CUT_VALET.md (luxel/bosses/clockwork_valet/valet_intro.gd). Added at the end of SCHED, so
# every older frame keeps its place and its pixels.
def bench_work(d: str, dmg: int):
    """Standing at his workbench, bent a little over the work (the back never bends much: the stiff servant), both
    trays down at the bench, the hands working in small quick turns (one tray up a pixel, then the other), the head
    ticking down to the work and back, the key in his back warm and notching round slowly. From behind (the intro's
    view) the key is the brightest thing on him."""
    b = with_(rest(d, dmg), eye="cold", key_heat=1, trays="low", bow=0.35)
    ms = [140.0] * 8
    work = (0.0, -1.0, 0.0, -1.0, 0.0, 0.0, -1.0, 0.0)  # the near hand's tray lifts a pixel: a turn of the screwdriver
    other = (0.0, 0.0, -1.0, 0.0, 0.0, -1.0, 0.0, 0.0)
    tilt = (4.0, 6.0, 6.0, 4.0, 2.0, 6.0, 4.0, 2.0)
    turn = (0, 0, 1, 0, 0, 0, -1, 0) if d != "side" else (0,) * 8
    return ms, [with_(b, key_spin=15.0 * i, head_turn=turn[i], head_tilt=tilt[i], head_dy=1.0 if i in (1, 5) else 0.0,
                      tray_dy=work[i] + other[i], bow=0.35 + (0.05 if i in (2, 6) else 0.0),
                      bob=1.0 if i == 4 else 0.0) for i in range(8)]


SCHED += [("bench_work", True, bench_work)]


# --------------------------------------------------------------------------------------------------------- export
def export_state(dmg: int, out_dir: Path = ART_BOSSES) -> dict:
    sid = "clockwork_valet" if dmg == 0 else f"clockwork_valet_d{dmg}"
    plan = []
    for (name, loop, fn) in SCHED:
        per = {d: fn(d, dmg) for d in DIRS}
        plan.append((name, loop, per))
    total = sum(len(per["front"][0]) for (_, _, per) in plan) * len(DIRS)
    rows = (total + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    slot = 0
    aj = {}
    frames = {}
    for (name, loop, per) in plan:
        dj = {}
        for d in DIRS:
            ms, poses = per[d]
            rects = []
            for i, p in enumerate(poses):
                fr = frame(p)
                x0, y0 = (slot % COLS) * FW, (slot // COLS) * FH
                slot += 1
                sheet.alpha_composite(fr, (x0, y0))
                rects.append([x0, y0, FW, FH])
                frames[(name, d, i)] = fr
            dj[d] = {"row": rects[0][1] // FH, "frames": len(rects), "ms": ms, "rects": rects}
        aj[name] = {"loop": loop, "frame": [FW, FH], "anchor": [AX, AY], "dirs": dj}
    assert_palette_clean(sheet, sid)
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / f"{sid}.png")
    name = "The Clockwork Valet" + ("" if dmg == 0 else f" (damage {dmg})")
    manifest = {
        "id": sid, "name": name, "version": 2, "palette": PAL, "sheet": f"{sid}.png",
        "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY], "directions": list(DIRS),
        "mirror_left": "side faces right; flip horizontally on anchor x for left", "animations": aj,
        "hit_radius": 14.0, "body_radius": 10.5, "body_centre": [40, 44],
    }
    (out_dir / f"{sid}.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"[valet] {sid}: {sheet.width}x{sheet.height} frames={slot} anims={len(aj)}")
    return frames


def export_all() -> None:
    for n in range(4):
        export_state(n)


if __name__ == "__main__":
    if "--concepts" in sys.argv:
        from valet_preview import concepts
        concepts(Path(sys.argv[sys.argv.index("--concepts") + 1]))
    else:
        export_all()
