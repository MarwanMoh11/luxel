"""KEEPFIX2: the Curfew Keeper's pit climb, the parts drawn after the tar clip (curfew_keeper.py `climb`).

The body is drawn sunk in the pool and clipped at the ground line (tar_rise); his arms and the leg that comes over the
edge are drawn here on top, so a claw can grip the pool's rim even where the rim lies below the clip line (the front
view). Tar-black limbs with a wet plum edge, bone claws (mauve, stone tips), a splash where a claw slaps down, tar
dripping off the elbows while he heaves. Palette colours only; no detached single pixels (the runtime edge pass would
trace them as a dotted outline).
"""
from __future__ import annotations

import math

from PIL import Image

from creature import PAL

AX, AY = 56, 92  # curfew_keeper.py's anchor (the pool's centre)
FW, FH = 112, 128
COLS = {k: (int(PAL[k][1:3], 16), int(PAL[k][3:5], 16), int(PAL[k][5:7], 16), 255)
        for k in ("void", "night", "deep", "plum", "mauve", "stone", "dusk", "wine", "coral", "apricot", "gold", "cream")}

# where each claw grips the rim and where the leg's foot lands, per facing (screen px; side faces right).
# near = the arm toward the viewer (drawn over the body), far = behind it (only where the body isn't).
RIM = {
    "side": {"near": (31.0, 1.0), "far": (35.0, -2.0), "foot": (24.0, 0.0), "knee": (21.0, -15.0)},
    "front": {"near": (-14.0, 10.0), "far": (14.0, 10.0), "foot": (-7.0, 7.0), "knee": (-8.0, -6.0)},
    "back": {"near": (14.0, -9.0), "far": (-14.0, -9.0), "foot": (7.0, -7.0), "knee": (8.0, -18.0)},
}


def _shoulders(pose, d: str) -> tuple[tuple[float, float], tuple[float, float]]:
    """(near, far) shoulder in screen px, after the sink shift (mirrors draw_keeper's anchors and proj)."""
    hunch = pose.lean * 0.35 if d != "side" else 0.0
    sh_y = 49.0 - pose.dip - hunch
    sk = pose.sink
    tx = float(pose.tremble)
    if d == "side":
        near = (AX + pose.lean + 2.0 + tx, AY - sh_y + 5.0 * 0.35 + sk)
        far = (AX + pose.lean - 3.0 + tx, AY - sh_y - 1.0 - 5.0 * 0.35 + sk)
    elif d == "front":
        near = (AX - 13.0 + tx, AY - sh_y + pose.lean * 0.42 + sk)
        far = (AX + 13.0 + tx, AY - sh_y + pose.lean * 0.42 + sk)
    else:
        near = (AX + 13.0 + tx, AY - sh_y - pose.lean * 0.42 + sk)
        far = (AX - 13.0 + tx, AY - sh_y - pose.lean * 0.42 + sk)
    return near, far


class _Canvas:
    def __init__(self, img: Image.Image) -> None:
        self.img = img
        self.px = img.load()
        self.base = img.copy().load()  # the body as clipped: "behind" strokes stay off it

    def set(self, x: float, y: float, col: str, behind: bool = False) -> None:
        ix, iy = int(round(x)), int(round(y))
        if not (0 <= ix < FW and 0 <= iy < FH):
            return
        if behind and self.base[ix, iy][3] > 0:
            return
        self.px[ix, iy] = COLS[col]

    def disc(self, x: float, y: float, r: float, col: str, behind: bool = False) -> None:
        n = int(math.ceil(r))
        for yy in range(-n, n + 1):
            for xx in range(-n, n + 1):
                if xx * xx + yy * yy <= r * r + 0.25:
                    self.set(x + xx, y + yy, col, behind)

    def limb(self, a: tuple[float, float], b: tuple[float, float], r: float, col: str, behind: bool = False) -> None:
        n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) * 2.0))
        for i in range(n + 1):
            t = i / n
            self.disc(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, r, col, behind)

    def line(self, a: tuple[float, float], b: tuple[float, float], col: str, behind: bool = False) -> None:
        n = max(1, int(max(abs(b[0] - a[0]), abs(b[1] - a[1]))))
        for i in range(n + 1):
            t = i / n
            self.set(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, col, behind)


def _elbow(sh: tuple[float, float], cl: tuple[float, float], state: str, out: float) -> tuple[float, float]:
    mx, my = (sh[0] + cl[0]) * 0.5, (sh[1] + cl[1]) * 0.5
    if state in ("heave", "strain", "press"):
        # pushing down on the rim: the elbow juts up and out, like a body hauled over a ledge
        up = 10.0 if state == "strain" else (8.0 if state == "heave" else 9.0)
        return mx + out * 4.0, my - up
    if state == "reach":
        return mx + out * 1.5, my - 3.0
    return mx + out * 2.5, my + 2.0  # gripping: the elbow sags


def _arm(cv: _Canvas, sh: tuple[float, float], cl: tuple[float, float], state: str, d: str, out: float,
         behind: bool, fi: int) -> None:
    if state == "reach":  # raised over the rim, about to come down
        cl = (cl[0] - out * 2.0 * (1.0 if d != "side" else 0.0) - (3.0 if d == "side" else 0.0), cl[1] - 7.0)
    el = _elbow(sh, cl, state, out)
    # the limb: tar-black, a mid tone down its middle, the wet plum sheen on its lit (upper-left) edge
    cv.limb(sh, el, 1.5, "void", behind)
    cv.limb(el, cl, 1.2, "void", behind)
    cv.line(sh, el, "night", behind)
    cv.line(el, cl, "night", behind)
    cv.line((sh[0], sh[1] - 2.0), (el[0], el[1] - 2.0), "mauve", behind)  # the wet sheen catching the light
    cv.line((el[0], el[1] - 2.0), (cl[0] - 1.0, cl[1] - 2.0), "mauve", behind)
    cv.set(el[0], el[1] - 1.0, "dusk", behind)  # the elbow's bony point
    if state in ("heave", "strain"):  # tar running off the elbow: a hanging drip joined to the arm
        ln = 2 + (fi % 2)
        for k in range(1, ln + 1):
            cv.set(el[0], el[1] + 1.0 + k, "void", behind)
    # the knuckles and the claws
    cv.disc(cl[0], cl[1], 1.8, "void", behind)
    fwd = 1.0 if d == "side" else (out if d != "back" else out)
    if state in ("slap", "press"):
        # splayed flat on the ground: three bone talons fanned out
        if d == "side":
            tips = [(cl[0] + 6.0, cl[1] + 1.0), (cl[0] + 5.0, cl[1] - 2.0), (cl[0] + 3.0, cl[1] + 3.0)]
        else:
            vy = 1.0 if d == "front" else -1.0
            tips = [(cl[0] + out * 5.0, cl[1]), (cl[0] + out * 2.0, cl[1] + 4.0 * vy), (cl[0] - out * 1.0, cl[1] + 4.0 * vy)]
        for t in tips:
            cv.line(cl, t, "mauve", behind)
            cv.set(t[0], t[1], "stone", behind)
    elif state == "reach":
        # splayed open in the air
        for dx, dy in ((-2.0, -3.0), (0.0, -4.0), (2.0, -3.0)):
            cv.line(cl, (cl[0] + dx + fwd, cl[1] + dy), "mauve", behind)
            cv.set(cl[0] + dx + fwd, cl[1] + dy, "stone", behind)
    else:
        # hooked over the rim's edge and down into the ground: grip, heave, strain
        if d == "side":
            hooks = [((cl[0] + 3.0, cl[1] - 2.0), (cl[0] + 4.0, cl[1] + 1.0)), ((cl[0] + 2.0, cl[1]), (cl[0] + 3.0, cl[1] + 3.0)),
                     ((cl[0] + 1.0, cl[1] + 1.0), (cl[0] + 1.0, cl[1] + 3.0))]
        else:
            vy = 1.0 if d == "front" else -1.0
            hooks = [((cl[0] + o, cl[1] + 1.5 * vy), (cl[0] + o, cl[1] + 3.0 * vy)) for o in (-1.5, 0.0, 1.5)]
        for a, b in hooks:
            cv.line(cl, a, "mauve", behind)
            cv.line(a, b, "mauve", behind)
            cv.set(b[0], b[1], "stone", behind)
    if state == "slap":  # the splash: tar thrown up round the claw, each drop 2 px so it reads as a drop, not a speck
        for i, (dx, dy) in enumerate(((-5.0, -4.0), (-2.0, -7.0), (2.0, -6.0), (5.0, -3.0), (7.0, -1.0))):
            x, y = cl[0] + dx, cl[1] + dy
            cv.set(x, y, "void", behind)
            cv.set(x, y + 1.0, "night" if i % 2 else "void", behind)
            if i % 2 == 0:
                cv.set(x - 1.0, y, "plum", behind)


def _leg(cv: _Canvas, pose, d: str) -> None:
    r = RIM[d]
    tx = float(pose.tremble)
    hip_y = 29.0 - pose.dip * 0.9
    lean = pose.lean if d == "side" else 0.0
    hip = (AX + lean * 0.8 + tx, AY - hip_y + pose.sink)
    knee = (AX + r["knee"][0], AY + r["knee"][1])
    foot = (AX + r["foot"][0], AY + r["foot"][1])
    behind = d == "back"
    cv.limb(hip, knee, 1.8, "void", behind)  # the thigh hauled up over the edge, the coat's hem riding up it
    cv.limb(knee, foot, 1.3, "void", behind)
    cv.line(hip, knee, "night", behind)
    cv.line(knee, foot, "night", behind)
    cv.line((hip[0], hip[1] - 2.0), (knee[0], knee[1] - 2.0), "mauve", behind)
    cv.line((knee[0] + 1.0, knee[1] - 1.0), (foot[0] + 1.0, foot[1] - 1.0), "plum", behind)
    cv.disc(knee[0], knee[1], 1.2, "void", behind)
    cv.set(knee[0], knee[1] - 1.0, "mauve", behind)
    cv.set(knee[0] + 1.0, knee[1] - 1.0, "stone", behind)
    # the pointed iron foot planted on the rim, its talon dug in
    if d == "side":
        cv.line((foot[0] - 2.0, foot[1]), (foot[0] + 3.0, foot[1]), "void", behind)
        cv.set(foot[0] + 4.0, foot[1], "mauve", behind)
    else:
        for xx in (-1, 0, 1):
            cv.set(foot[0] + xx, foot[1], "void", behind)
            cv.set(foot[0] + xx, foot[1] - 1.0, "void", behind)
        cv.set(foot[0], foot[1] + 1.0, "mauve", behind)


def climb_overlay(img: Image.Image, pose, d: str, row: tuple) -> Image.Image:
    _sk, _ms, near_s, far_s, leg, _trem, *_rest = row
    if not near_s and not far_s and not leg:
        return img
    out = img.copy()
    cv = _Canvas(out)
    near_sh, far_sh = _shoulders(pose, d)
    r = RIM[d]
    near_cl = (AX + r["near"][0], AY + r["near"][1])
    far_cl = (AX + r["far"][0], AY + r["far"][1])
    # outward = away from the body's centre line, for the elbows
    o_near = 1.0 if d == "side" else (-1.0 if near_cl[0] < AX else 1.0)
    o_far = 1.0 if d == "side" else (-1.0 if far_cl[0] < AX else 1.0)
    if far_s:
        _arm(cv, far_sh, far_cl, far_s, d, o_far, d in ("side", "back"), pose.climb_fi)
    if leg:
        _leg(cv, pose, d)
    if near_s:
        _arm(cv, near_sh, near_cl, near_s, d, o_near, d == "back", pose.climb_fi)
    return out


def gulp_glow(img: Image.Image, pose, d: str, head: tuple) -> Image.Image:
    """KEEPFIX2 eat: the swallowed light seen through his coat, sinking from the throat (gulp 0) to the belly (1): a
    warm core with rings that only colour the body's own pixels, so it reads as inside him; gulp_k dims it."""
    hx, hy, cx, sh = head
    throat = (hx - (2.0 if d == "side" else 0.0), sh + 3.0)
    belly = (cx - (1.0 if d == "side" else 0.0), AY - 30.0)
    g = max(0.0, min(1.0, pose.gulp))
    px_, py_ = throat[0] + (belly[0] - throat[0]) * g, throat[1] + (belly[1] - throat[1]) * g
    k = pose.gulp_k * (0.55 if d == "back" else 1.0)
    rings = [(6.0, "wine"), (4.5, "coral"), (3.0, "apricot"), (1.8, "gold"), (0.8, "cream")]
    keep = max(1, int(round(len(rings) * k)))  # dimmer = fewer, cooler rings
    out = img.copy()
    px = out.load()
    for rr, col in rings[:keep]:
        r = rr * (0.7 + 0.3 * k)
        n = int(math.ceil(r))
        for yy in range(-n, n + 1):
            for xx in range(-n, n + 1):
                if xx * xx + (yy * 1.2) ** 2 > r * r:
                    continue
                x, y = int(round(px_ + xx)), int(round(py_ + yy))
                if 0 <= x < FW and 0 <= y < FH and px[x, y][3] > 0:
                    px[x, y] = COLS[col]
    return out
