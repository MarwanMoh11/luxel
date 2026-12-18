"""Wick bare-handed: new frames appended to luxel/art/wick/wick.png (FINALE session FISTS, 2026-12-17).

After the Curfew Keeper swallows the lantern, Wick fights the Hollow's brood with his fists (luxel/finale/fists).
Built from his own empty-handed pose (the last `throw` frame of each direction), as wick_hood.py did, so every new
pose keeps his exact silhouette, colours and face. 44 x 40 frames, anchor (22, 36), front / back / side:
  bare_idle (4)       breathing, the empty hand bobbing at the collar
  bare_walk (6)       the hop, hands swinging
  bare_dash (4)       leaning into the dash, fists tucked back, antennae swept
  jab_a / jab_b (4)   a straight punch with the near / far hand (front: the screen-left / screen-right hand)
  hook (5)            wound back, swung round across the front, follow-through
  heavy_wind (3)      crouched, the fist drawn far back
  heavy (5)           the haymaker: the whole body thrown into a long reach, a big fist
  float (6)           lantern in hand, drifting (for SKYFALL: the fight in the sky), from his idle frames
  pickup_lantern (8)  crouch, reach to the floor, grab, lift it high, settle with it in hand (for HOLLOW)
Rows 0-26 (the 18 original rows and the Hood's 9) are copied untouched, so every old frame stays byte-identical;
running the script again rebuilds only the appended rows. NOTE: wick_hood.py rebuilds the sheet from row 18 down and
would drop these rows: run this script after it, then wick_chain.py (the finale round 2 rows, appended below
these). 20-colour Last Light palette only.

Run from the repo root:  uv run --no-project --with pillow python tools/epic/creatures/wick_fists.py
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
PNG = ROOT / "luxel/art/wick/wick.png"
JSON = ROOT / "luxel/art/wick/wick.json"
FW, FH = 44, 40
KEEP_ROWS = 27
DIRS = ["front", "back", "side"]
THROW_ROW = {"front": 12, "back": 13, "side": 14}
IDLE_ROW = {"front": 0, "back": 1, "side": 2}
THROW_COL = 3
HEAD_CUT = 26          # rows above this are head and collar: a breath or a crouch moves them

PAL = {
    "void": (13, 11, 30), "night": (33, 26, 59), "dusk": (61, 44, 92), "plum": (106, 61, 111), "wine": (160, 70, 106),
    "coral": (226, 114, 91), "apricot": (245, 169, 106), "gold": (255, 217, 140), "cream": (255, 244, 220),
    "ice": (199, 229, 239), "sky": (120, 169, 218), "mauve": (138, 110, 145), "stone": (194, 167, 174),
    "rose": (236, 159, 168), "lime": (163, 207, 125),
}
CLEAR = (0, 0, 0, 0)


def rgba(n: str) -> tuple:
    return PAL[n] + (255,)


def opaque(im: Image.Image, x: int, y: int) -> bool:
    return 0 <= x < FW and 0 <= y < FH and im.getpixel((x, y))[3] > 0


def shifted(im: Image.Image, dx: int, dy: int, y_to: int = FH) -> Image.Image:
    """Pixels with y < y_to moved by (dx, dy) (the rest stay); later pixels win where they overlap."""
    out = Image.new("RGBA", (FW, FH), CLEAR)
    for y in range(y_to, FH):
        for x in range(FW):
            p = im.getpixel((x, y))
            if p[3] > 0:
                out.putpixel((x, y), p)
    for y in range(min(y_to, FH)):
        for x in range(FW):
            p = im.getpixel((x, y))
            tx, ty = x + dx, y + dy
            if p[3] > 0 and 0 <= tx < FW and 0 <= ty < FH:
                out.putpixel((tx, ty), p)
    return out


def lean(im: Image.Image, dx: int, dy: int = 0) -> Image.Image:
    """The upper body leaned (head and collar move dx, the hem stays): a body thrown into a blow."""
    if dx == 0 and dy == 0:
        return im.copy()
    a = shifted(im, dx, dy, HEAD_CUT)
    if abs(dx) >= 2:  # the waist between follows half way
        b = shifted(a, 0, 0)
        for y in range(HEAD_CUT, HEAD_CUT + 4):
            row = [im.getpixel((x, y)) for x in range(FW)]
            for x in range(FW):
                if row[x][3] > 0 and 0 <= x + dx // 2 < FW:
                    b.putpixel((x + dx // 2, y), row[x])
        a = b
    return a


def crouch(im: Image.Image, n: int = 1) -> Image.Image:
    """The head and collar pressed down n rows into the body (a breath, a wind-up)."""
    return shifted(im, 0, n, HEAD_CUT)


def hop(im: Image.Image, n: int) -> Image.Image:
    return shifted(im, 0, -n)


def no_stub(im: Image.Image, d: str) -> Image.Image:
    """The empty hand's stub at the collar taken off (side: right of the body; front: none to remove)."""
    out = im.copy()
    if d == "side":
        for y in range(24, 30):
            for x in range(29, FW):
                out.putpixel((x, y), CLEAR)
    return out


def _line(x0: int, y0: int, x1: int, y1: int) -> list:
    pts, dx, dy = [], abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        pts.append((x0, y0))
        if x0 == x1 and y0 == y1:
            return pts
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def arm(im: Image.Image, sh: tuple, tip: tuple, behind: bool = False, fist: int = 3, near: bool = True, hide_arm: bool = False) -> Image.Image:
    """An arm from the shoulder to a fist at `tip`. Far arms (behind) only fill empty pixels and are a shade darker.
    The fist: a void-outlined knob, wine with a rose knuckle on its lit (top-left) side and a coral front."""
    out = im.copy()
    add: dict = {}
    body = "plum" if behind else "wine"
    for (x, y) in _line(sh[0], sh[1], tip[0], tip[1]):
        if hide_arm:
            break
        add[(x, y)] = body
        add[(x, y + 1)] = "plum" if not behind else "dusk"
    r = fist
    fx0, fy0 = tip[0] - r // 2, tip[1] - r // 2
    for yy in range(r):
        for xx in range(r):
            if r >= 3 and (xx, yy) in ((0, 0), (r - 1, 0), (0, r - 1), (r - 1, r - 1)) and r >= 4:
                continue  # a rounded knob, not a box
            c = "rose" if near else "mauve"
            if yy == 0 or (xx == 0 and yy < r - 1):
                c = "cream" if near else "stone"  # the knuckles catch Pip's glow
            if yy == r - 1 or (xx == r - 1 and yy > 0):
                c = "coral" if near else "plum"
            add[(fx0 + xx, fy0 + yy)] = c
    for (x, y), c in add.items():
        if not (0 <= x < FW and 0 <= y < FH):
            continue
        if behind and opaque(im, x, y):
            continue
        out.putpixel((x, y), rgba(c))
    # outline the added pixels (void below/right, night above/left) where nothing is drawn
    keys = set(add.keys())
    for (x, y) in list(keys):
        for (nx, ny, col) in ((x + 1, y, "void"), (x, y + 1, "void"), (x - 1, y, "night"), (x, y - 1, "night")):
            if (nx, ny) in keys or not (0 <= nx < FW and 0 <= ny < FH):
                continue
            if out.getpixel((nx, ny))[3] == 0:
                out.putpixel((nx, ny), rgba(col))
    return out


# Shoulders and the reach axis per view (frame pixels). Side faces right; front faces the camera (down); back up.
SIDE_SH = (27, 27)
SIDE_SH_FAR = (24, 26)
FRONT_SH = {"a": (13, 29), "b": (30, 29)}
BACK_SH = {"a": (14, 25), "b": (30, 25)}


def punch(base: Image.Image, d: str, hand: str, ext: float, lift: int = 0, sweep: float = 0.0, fist: int = 4,
          body_dx: int = 0, crouch_n: int = 0) -> Image.Image:
    """One punch pose: `ext` 0 (cocked) .. 1 (full reach, ~8 px) .. 1.4 (the haymaker); `sweep` -1..1 swings the fist
    across the body (the hook), `lift` raises it."""
    im = no_stub(base, d)
    if crouch_n:
        im = crouch(im, crouch_n)
    if d == "side":
        im = lean(im, body_dx)
        far = hand == "b"
        sh = SIDE_SH_FAR if far else SIDE_SH
        sh = (sh[0] + body_dx, sh[1] + crouch_n)
        reach = round(-2 + ext * 7)
        tip = (sh[0] + reach, sh[1] - lift - round(sweep * 4))
        return arm(im, sh, tip, behind=far, fist=fist, near=not far)
    if d == "front":
        im = shifted(im, 0, body_dx, HEAD_CUT) if body_dx else im
        sh = FRONT_SH[hand]
        sgn = -1 if hand == "a" else 1
        # toward the camera: down and in toward the middle, growing; the hook swings it across
        tip = (sh[0] - sgn * round(ext * 6) - sgn * round(sweep * 7), sh[1] + round(ext * 3) - lift)
        return arm(im, sh, tip, behind=False, fist=fist + (1 if ext > 0.9 else 0), hide_arm=ext > 0.6)
    # back: away from the camera, up past the head, shrinking
    im = shifted(im, 0, -body_dx, HEAD_CUT) if body_dx else im
    sh = BACK_SH[hand]
    sgn = -1 if hand == "a" else 1
    tip = (sh[0] - sgn * round(ext * 2) - sgn * round(sweep * 6), sh[1] - round(ext * 9) - lift)
    return arm(im, sh, tip, behind=ext < 0.5, fist=max(2, fist - (1 if ext > 0.9 else 0)))


def rest(base: Image.Image, d: str, n: int = 0) -> Image.Image:
    """The idle hands up in a little boxer's guard at the collar: side the near fist forward; front/back both."""
    if d == "side":
        return arm(no_stub(base, d), (SIDE_SH[0], SIDE_SH[1] + n), (SIDE_SH[0] + 2, SIDE_SH[1] - 1 + n), fist=3)
    im = base
    for h in ("a", "b"):
        sh = (FRONT_SH if d == "front" else BACK_SH)[h]
        sgn = -1 if h == "a" else 1
        im = arm(im, (sh[0], sh[1] + n), (sh[0] - sgn, sh[1] - 2 + n), behind=d == "back", fist=3, hide_arm=True)
    return im


def lantern_sprite(sheet: Image.Image) -> Image.Image:
    """The lantern alone (cut from his side idle frame: its gold/apricot/cream glass and dark frame right of him)."""
    r = IDLE_ROW["side"] * FH
    f = sheet.crop((0, r, FW, r + FH))
    out = Image.new("RGBA", (12, 14), CLEAR)
    for y in range(24, 38):
        for x in range(28, 40):
            p = f.getpixel((x, y))
            if p[3] == 0:
                continue
            if p[:3] in (PAL["wine"], PAL["plum"], PAL["stone"], PAL["ice"], PAL["dusk"]) and x < 31:
                continue
            out.putpixel((x - 28, y - 24), p)
    return out


def with_lantern(im: Image.Image, lan: Image.Image, x: int, y: int) -> Image.Image:
    out = im.copy()
    out.alpha_composite(lan, (x, y))
    return out


# ------------------------------------------------------------------------------------------------- the animations
def anims(sheet: Image.Image) -> dict:
    lan = lantern_sprite(sheet)
    out: dict = {}
    for d in DIRS:
        r0 = THROW_ROW[d] * FH
        base = sheet.crop((THROW_COL * FW, r0, THROW_COL * FW + FW, r0 + FH))
        idl = [sheet.crop((c * FW, IDLE_ROW[d] * FH, c * FW + FW, IDLE_ROW[d] * FH + FH)) for c in range(12)]
        fwd = 1 if d == "side" else 0
        a = {}
        a["bare_idle"] = ([rest(base, d), rest(base, d), rest(crouch(base), d, 1), rest(crouch(base), d, 1)], [220.0] * 4, True)
        a["bare_walk"] = ([rest(hop(base, h), d, -h) for h in (0, 1, 3, 4, 3, 1)], [70.0] * 6, True)
        dash_f = []
        for i, k in enumerate((1, 2, 2, 1)):
            im = lean(no_stub(base, d), k * fwd, 0 if d == "side" else (k if d == "front" else -k))
            if d == "side":
                im = arm(im, SIDE_SH, (SIDE_SH[0] - 3, SIDE_SH[1] + 1), fist=2)
            dash_f.append(hop(im, (0, 1, 2, 1)[i]))
        a["bare_dash"] = (dash_f, [40.0, 45.0, 45.0, 45.0], False)
        for hand, nm in (("a", "jab_a"), ("b", "jab_b")):
            a[nm] = ([punch(base, d, hand, 0.0, body_dx=-fwd), punch(base, d, hand, 1.0, body_dx=fwd),
                      punch(base, d, hand, 0.87, lift=1, body_dx=fwd), punch(base, d, hand, 0.5)], [45.0, 60.0, 60.0, 70.0], False)
        a["hook"] = ([punch(base, d, "a", 0.2, lift=3, sweep=-0.8, body_dx=-fwd),
                      punch(base, d, "a", 0.8, lift=2, sweep=-0.3),
                      punch(base, d, "a", 1.1, lift=0, sweep=0.2, fist=4, body_dx=2 * fwd),
                      punch(base, d, "a", 0.9, lift=-1, sweep=0.8, body_dx=fwd),
                      punch(base, d, "a", 0.4, sweep=0.4)], [85.0, 40.0, 40.0, 110.0, 150.0], False)
        a["heavy_wind"] = ([punch(base, d, "a", -0.2, lift=1, body_dx=-fwd, crouch_n=1),
                            punch(base, d, "a", -0.5, lift=2, body_dx=-2 * fwd, crouch_n=1),
                            punch(base, d, "a", -0.7, lift=2, body_dx=-2 * fwd, crouch_n=2)], [90.0, 90.0, 120.0], False)
        a["heavy"] = ([punch(base, d, "a", 1.4, fist=5, body_dx=2 * fwd), punch(base, d, "a", 1.5, fist=5, body_dx=3 * fwd),
                       punch(base, d, "a", 1.4, fist=5, body_dx=2 * fwd), punch(base, d, "a", 0.8, body_dx=fwd),
                       punch(base, d, "a", 0.3)], [50.0, 50.0, 80.0, 120.0, 120.0], False)
        a["float"] = ([hop(idl[c], h) for c, h in ((0, 0), (2, 1), (4, 2), (6, 2), (8, 1), (10, 0))], [150.0] * 6, True)
        # Hollow's prop flies up from 0.45 s to 0.85 s. Reach for that *one* lantern.
        # At the catch its drawing passes to this row, then back to the regular idle.
        sh = {"side": SIDE_SH, "front": FRONT_SH["a"], "back": BACK_SH["a"]}[d]
        floor = {"side": (31, 34), "front": (17, 35), "back": (16, 33)}[d]
        bare = no_stub(base, d)
        reach = arm(crouch(bare, 2), sh, floor, fist=3)
        grab = arm(crouch(bare, 2), sh, (floor[0], floor[1] - 2), fist=3)
        catch = arm(crouch(bare), sh, (23, 23), fist=3)
        lit = with_lantern(arm(bare, sh, (23, 21), fist=3), lan, 18, 20)
        raise_x = 29 if d == "side" else 16
        high = with_lantern(arm(hop(bare, 1), sh, (raise_x, 16), fist=3), lan, raise_x - 4, 14)
        a["pickup_lantern"] = ([rest(base, d), punch(base, d, "a", 0, crouch_n=1), reach, grab,
                                catch, lit, high, idl[0]], [110., 140., 200., 240., 160., 65., 110., 75.], False)
        out[d] = a
    return out


def main() -> None:
    sheet = Image.open(PNG).convert("RGBA")
    old = sheet.crop((0, 0, sheet.width, KEEP_ROWS * FH))
    per = anims(old)
    names = list(per["side"].keys())
    rows_needed = KEEP_ROWS + len(names) * len(DIRS)
    new = Image.new("RGBA", (old.width, rows_needed * FH), CLEAR)
    new.paste(old, (0, 0))
    meta = json.loads(JSON.read_text())
    for k in list(meta["animations"].keys()):
        if k in names:
            del meta["animations"][k]
    row = KEEP_ROWS
    for name in names:
        dirs: dict = {}
        loop = per["side"][name][2]
        for d in DIRS:
            frames, ms, _ = per[d][name]
            assert len(frames) <= old.width // FW, (name, len(frames))
            rects = []
            for i, fr in enumerate(frames):
                x0, y0, x1, y1 = fr.getbbox()
                assert x0 > 0 and y0 > 0 and x1 < FW and y1 < FH, (name, d, i, fr.getbbox())
                new.paste(fr, (i * FW, row * FH))
                rects.append([i * FW, row * FH, FW, FH])
            dirs[d] = {"row": row, "frames": len(frames), "ms": ms, "rects": rects, "emit": [[6.5, -4.5]] * len(frames)}
            row += 1
        meta["animations"][name] = {"loop": loop, "frame": [FW, FH], "anchor": [22, 36], "dirs": dirs}
    meta["sheet_size"] = [new.width, new.height]
    meta["notes"] = ("Includes idle, walk (hop), shoot, dash, throw, zip in front/back/side; hood_on / hood_idle / "
                     "hood_walk (tools/epic/creatures/wick_hood.py); the bare-handed rows, float and pickup_lantern "
                     "(tools/epic/creatures/wick_fists.py) appended below them")
    allowed = {tuple(bytes.fromhex(v[1:])) for v in meta["palette"].values()}
    for y in range(KEEP_ROWS * FH, new.height):
        for x in range(new.width):
            p = new.getpixel((x, y))
            if p[3] > 0:
                assert p[:3] in allowed and p[3] == 255, (x, y, p)
    assert new.crop((0, 0, old.width, old.height)).tobytes() == old.tobytes()
    new.save(PNG)
    JSON.write_text(json.dumps(meta, indent=1) + "\n")
    print(f"wick_fists: sheet {new.width}x{new.height}, rows {KEEP_ROWS}-{row - 1} added ({', '.join(names)}), old rows identical")


if __name__ == "__main__":
    main()
