"""Wick in the Keeper's cloak, round 3 (FINALE3 session ENDING, 2026-12-18).

Marwan (screenshot 6): worn, the cloak "looks like I'm in a pose of holding a lantern without the lantern". The round 2
kcloak rows were cut from the Shutter Hood rows, whose body keeps his lantern arm out in front. This pass keeps each
frame's head (antennae through the cowl, his cream face in its opening) and redraws everything below the cowl as one
closed cloak: a clasp at the throat, a seam down the front, his arms folded under the cloth (a V of folds meeting over
his hands), the coral-rose hem; nothing sticks out of the silhouette. The walk sways the hem and shows a foot under
it; the dash leans and trails specks. Front / back / side (side faces right), 44 x 40 frames, anchor (22, 36).

It is a post-pass over luxel/art/wick/wick.png: it rewrites only the pixels of the kcloak_* rows in place (rows,
frame counts and timings unchanged), so every other row stays byte-identical. Idempotent. Run it after the generators
that build those rows (wick_hood.py, wick_fists.py, wick_chain.py, then any other row modules, then this):

  uv run --no-project --with pillow python tools/epic/creatures/wick_kcloak.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import wick_chain as WC  # noqa: E402  (helpers: bend, shifted, hop, specks, clip, palette)

PNG, JSON = WC.PNG, WC.JSON
FW, FH = WC.FW, WC.FH
NECK = 26          # first row below the cowl (the head above it is kept from the source frame)
HEM = 35           # last cloth row; ragged tips reach 36, the outline 37
CLEAR = WC.CLEAR


def c(n: str) -> tuple:
    return WC.rgba(n)


def _front_span(r: int, d: str) -> tuple:
    """Left / right cloth columns of body row r (0 = the neck row): a bell widening to the hem."""
    if d == "side":
        return 16 - (r * 5) // 10, 27 + (1 if r >= 7 else 0)
    w = (r + 1) // 3
    return 15 - w, 28 + w


def _body(im: Image.Image, d: str, sway: int = 0, flare: int = 0, foot: int = 0) -> Image.Image:
    """Clears everything from NECK down and draws the closed cloak. sway shifts the lower half a pixel; flare widens
    the hem (the cloak settling as it goes on); foot = -1 / 1 shows a foot under the hem's left / right edge."""
    out = im.copy()
    for y in range(NECK, FH):
        for x in range(FW):
            out.putpixel((x, y), CLEAR)
    rows = HEM - NECK + 1
    # the cowl's own width just above the neck: the cloak never starts narrower than the hood (no step at the shoulder)
    cw = [x for x in range(FW) if im.getpixel((x, NECK - 1))[3] > 0]
    for r in range(rows):
        y = NECK + r
        lx, rx = _front_span(r, d)
        if cw and r < 3:
            lx, rx = min(lx, cw[0]), max(rx, cw[-1] - 1)
        elif cw:
            lx = min(lx, cw[0] - (r - 2) // 3)
        s = sway if r >= rows // 2 else 0
        f = flare if r >= rows - 3 else 0
        lx, rx = lx + s - f, rx + s + f
        for x in range(lx, rx + 1):
            col = "dusk"
            if x == lx:
                col = "mauve"           # the lit (west) rim
            elif x == lx + 1:
                col = "plum"
            elif x >= rx - 1:
                col = "night"           # the shade side
            out.putpixel((x, y), c(col))
        out.putpixel((rx + 1, y), c("void"))  # the outline on the shade side
        # long folds, drifting with the sway
        if r >= 2:
            for fx in ((lx + 5, rx - 5) if d != "side" else (lx + 4, lx + 8)):
                if lx + 2 < fx < rx - 1 and (r + fx) % 5 != 0:
                    out.putpixel((fx, y), c("night"))
        # the hem: wine band, then coral / rose with ragged tips
        if r == rows - 2:
            for x in range(lx + 1, rx):
                out.putpixel((x, y), c("wine"))
        if r == rows - 1:
            for x in range(lx, rx + 1):
                out.putpixel((x, y), c("coral" if (x + sway) % 3 else "rose"))
            for x in range(lx, rx + 1):
                if (x + sway) % 3 == 1:
                    out.putpixel((x, y + 1), c("coral"))
                    out.putpixel((x, y + 2), c("void"))
                else:
                    out.putpixel((x, y + 1), c("void"))
    cx = 21 if d != "side" else 23
    if d == "front":
        for y in range(NECK + 1, HEM - 1):        # the seam where the cloak closes
            out.putpixel((cx + (1 if y >= NECK + 6 else 0) + (sway if y >= NECK + 5 else 0), y), c("night"))
        # his arms folded under the cloth: two folds slanting in to meet over his hands
        for i, (ax, ay) in enumerate(((16, 28), (17, 29), (18, 30), (19, 30), (20, 31))):
            out.putpixel((ax, ay), c("night"))
            out.putpixel((cx * 2 + 1 - ax, ay), c("night"))
            if i in (1, 2):                      # the forearms push the cloth out a little: a lit ridge above
                out.putpixel((ax, ay - 1), c("plum"))
        out.putpixel((cx, 32), c("plum"))         # the knuckles under the cloth
        out.putpixel((cx + 1, 32), c("plum"))
    elif d == "back":
        for y in range(NECK, HEM - 1):            # the back seam
            out.putpixel((cx + (sway if y >= NECK + 5 else 0), y), c("night"))
        for ax, ay in ((16, 29), (17, 29), (26, 29), (27, 29)):  # shoulder blades / elbows under the cloth
            out.putpixel((ax, ay), c("plum"))
    else:  # side, facing right: the near arm bent, its forearm resting across his front under the cloth
        for ax, ay in ((19, 27), (20, 28), (21, 29), (22, 30), (23, 31), (24, 31), (25, 31)):
            out.putpixel((ax, ay), c("night"))
        for ax, ay in ((20, 27), (21, 28), (22, 29), (23, 30), (24, 30)):
            out.putpixel((ax, ay), c("plum"))
    if foot:
        lx, rx = _front_span(rows - 1, d)
        fx = (lx + 3 if foot < 0 else rx - 4) + sway
        for x in (fx, fx + 1, fx + 2):
            out.putpixel((x, HEM + 1), c("night"))
            out.putpixel((x, HEM + 2), c("void"))
    return WC.clip(out)


IDLE_HEAD: dict = {}


def frames_for(name: str, d: str, src: list) -> list:
    if name == "kcloak_on":  # 0-2: the cowl drops over him (kept); 3-5: the cloak runs down and settles
        return src[:3] + [_body(src[3], d, flare=1), _body(src[4], d, sway=1), _body(src[5], d)]
    if name == "kcloak_idle":  # a slow breath in the hem; frame 3 keeps the source's blink (head only)
        return [_body(f, d, sway=(0, 0, 1, 0)[i]) for i, f in enumerate(src)]
    if name == "kcloak_walk":
        return [_body(f, d, sway=(1, 0, -1, 0)[i], foot=(-1, 0, 1, 0)[i]) for i, f in enumerate(src)]
    if name == "kcloak_dash":  # the idle body, leaning into the dash with a trail of specks
        head = IDLE_HEAD.get(d, src[0])  # the dash rows' own heads were cut and shifted: use the idle head
        base = _body(head, d)
        out = []
        for i, k in enumerate((1, 2, 2, 1)):
            if d == "side":
                im = WC.bend(base, k * 2)
                trail = [(8 - i, 26), (6 - i, 30), (9 - i, 33)]
            else:  # front / back: the hem flares out behind the push
                im = _body(head, d, flare=k - 1)
                trail = [(12, 37 - i), (31, 37 - i)]
            im = WC.hop(im, (0, 1, 2, 1)[i])
            out.append(WC.clip(WC.specks(im, trail, "mauve")))
        return out
    return src


def main() -> None:
    sheet = Image.open(PNG).convert("RGBA")
    meta = json.loads(JSON.read_text())
    before = sheet.copy()
    touched: list = []
    for name in ("kcloak_on", "kcloak_idle", "kcloak_walk", "kcloak_dash"):
        a = meta["animations"].get(name)
        assert a is not None, f"{name} missing: run wick_chain.py first"
        for d in ("front", "back", "side"):
            rects = a["dirs"][d]["rects"]
            src = [sheet.crop((r[0], r[1], r[0] + FW, r[1] + FH)) for r in rects]
            if name == "kcloak_idle":
                IDLE_HEAD[d] = src[0]
            new = frames_for(name, d, src)
            assert len(new) == len(rects)
            for r, fr in zip(rects, new):
                bb = fr.getbbox()
                assert bb and bb[0] > 0 and bb[1] > 0 and bb[2] < FW and bb[3] < FH, (name, d, bb)
                sheet.paste(Image.new("RGBA", (FW, FH), CLEAR), (r[0], r[1]))
                sheet.paste(fr, (r[0], r[1]))
                touched.append((r[0], r[1]))
    allowed = {tuple(bytes.fromhex(v[1:])) for v in meta["palette"].values()}
    for (x0, y0) in touched:
        for y in range(y0, y0 + FH):
            for x in range(x0, x0 + FW):
                p = sheet.getpixel((x, y))
                assert p[3] in (0, 255) and (p[3] == 0 or p[:3] in allowed), (x, y, p)
    # every pixel outside the kcloak cells is unchanged
    mask = Image.new("L", sheet.size, 255)
    for (x0, y0) in touched:
        mask.paste(0, (x0, y0, x0 + FW, y0 + FH))
    keep_a = Image.composite(before, Image.new("RGBA", sheet.size, CLEAR), mask)
    keep_b = Image.composite(sheet, Image.new("RGBA", sheet.size, CLEAR), mask)
    assert keep_a.tobytes() == keep_b.tobytes(), "a pixel outside the kcloak rows changed"
    sheet.save(PNG)
    if "wick_kcloak" not in meta.get("notes", ""):
        meta["notes"] = meta.get("notes", "") + "; kcloak_* bodies redrawn by wick_kcloak.py (arms under the cloak)"
        JSON.write_text(json.dumps(meta, indent=1) + "\n")
    print(f"wick_kcloak: {len(touched)} kcloak frames redrawn, every other pixel identical")


if __name__ == "__main__":
    main()
