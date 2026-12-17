"""Wick in the Shutter Hood: new frames appended to luxel/art/wick/wick.png (session HOOD, 2026-12-17).

Marwan (2026-12-17): "when you let go of the lantern you wear the cloak and become invisible". With the Hood, the
moment the lantern leaves Wick's hand the cowl drops over his head like a shutter and a night cloak wraps him; when
he takes the lantern back the same frames play backwards.

Built from Wick's own empty-handed pose (the last `throw` frame of each direction), so the cloak follows his exact
silhouette. Three new animations, all 44 x 40, anchor (22, 36), front / back / side like the rest of the sheet:
  hood_on    6 frames x 60 ms (rows 18-20): the cowl falls from above, the antennae fold under, the cloak runs down
             to the hem behind a 1 px sky "shutter" edge, the eyes catch in the dark.
  hood_idle  4 frames x 220 ms (rows 21-23): the cloak breathes at the hem, the eye glints blink once.
  hood_walk  4 frames x 90 ms (rows 24-26): the hem swings.
The first 720 rows (the 18 original rows) are copied untouched, so every old frame stays byte-identical; running the
script again rebuilds only the appended rows. 20-colour Last Light palette only.

Run from the repo root:  uv run --no-project --with pillow python tools/epic/creatures/wick_hood.py
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
PNG = ROOT / "luxel/art/wick/wick.png"
JSON = ROOT / "luxel/art/wick/wick.json"
FW, FH = 44, 40
BASE_ROWS = 18
DIRS = ["front", "back", "side"]
THROW_ROW = {"front": 12, "back": 13, "side": 14}
THROW_COL = 3

PAL = {
    "void": (13, 11, 30), "night": (33, 26, 59), "dusk": (61, 44, 92), "deep": (38, 56, 115),
    "blue": (62, 109, 176), "sky": (120, 169, 218), "ice": (199, 229, 239), "cream": (255, 244, 220),
    "stone": (194, 167, 174), "rose": (236, 159, 168), "mauve": (138, 110, 145),
}
HEAD_TOP = 18      # first row of the head dome in every base frame (rows above are the antennae)
COLLAR = 26        # cowl / cloak seam


def rgba(name: str) -> tuple[int, int, int, int]:
    return PAL[name] + (255,)


def opaque(im: Image.Image, x: int, y: int) -> bool:
    return 0 <= x < FW and 0 <= y < FH and im.getpixel((x, y))[3] > 0


def cloak_frame(base: Image.Image, d: str) -> Image.Image:
    """Wick fully hooded: the body silhouette (no antennae), 1 px wider below the cowl, with a peak on the cowl."""
    mask: set[tuple[int, int]] = set()
    for y in range(HEAD_TOP, FH):
        xs = [x for x in range(FW) if opaque(base, x, y)]
        if not xs:
            continue
        x0, x1 = min(xs), max(xs)
        widen = 1 if y >= COLLAR else 0
        for x in range(x0 - widen, x1 + 1 + widen):
            mask.add((x, y))
    head_xs = [x for (x, y) in mask if y == HEAD_TOP]
    cx = (min(head_xs) + max(head_xs)) // 2 if head_xs else FW // 2
    # the cowl's peak: straight up from the front and back, swept back (west, the side faces east) from the side
    peak = [(cx - 1, HEAD_TOP - 1), (cx, HEAD_TOP - 1), (cx + 1, HEAD_TOP - 1), (cx, HEAD_TOP - 2)]
    if d == "side":
        peak = [(cx - 3, HEAD_TOP - 1), (cx - 2, HEAD_TOP - 1), (cx - 1, HEAD_TOP - 1), (cx - 4, HEAD_TOP - 2),
                (cx - 3, HEAD_TOP - 2), (cx - 5, HEAD_TOP - 3)]
    mask.update(p for p in peak if 0 <= p[0] < FW)

    # the face window: Wick's stone face plate (front and side) goes dark, his eyes become two glints in it
    face: set[tuple[int, int]] = set()
    eyes: list[tuple[int, int]] = []
    if d != "back":
        for y in range(HEAD_TOP + 2, COLLAR):
            for x in range(FW):
                if not opaque(base, x, y):
                    continue
                c = base.getpixel((x, y))[:3]
                if c in (PAL["stone"], PAL["rose"]):
                    face.add((x, y))
        # eyes: night pixels enclosed left and right by the face plate on the same row
        for y in range(HEAD_TOP + 2, COLLAR):
            row_face = [x for (x, yy) in face if yy == y]
            if not row_face:
                continue
            for x in range(min(row_face), max(row_face) + 1):
                if base.getpixel((x, y))[:3] == PAL["night"]:
                    face.add((x, y))
                    if (x, y - 1) not in face or base.getpixel((x, y - 1))[:3] != PAL["night"]:
                        eyes.append((x, y))
    out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    for (x, y) in mask:
        if not (0 <= x < FW and 0 <= y < FH):
            continue
        inside = lambda a, b: (a, b) in mask
        edge = not (inside(x - 1, y) and inside(x + 1, y) and inside(x, y - 1) and inside(x, y + 1))
        if edge:
            lit = not inside(x - 1, y) and y < FH - 2 and (d != "back" or y >= HEAD_TOP)
            col = "sky" if lit and y > HEAD_TOP - 1 else "void"
        else:
            col = "night"
            if not inside(x - 2, y):
                col = "deep"         # the moonlit side, inside the rim
            elif y >= COLLAR + 2 and (x - cx) % 4 == 0:
                col = "dusk"         # the cloak's folds
            elif d == "back" and x == cx and y < COLLAR:
                col = "dusk"         # the cowl's back seam
        out.putpixel((x, y), rgba(col))
    for (x, y) in face:
        if (x, y) in mask:
            out.putpixel((x, y), rgba("void"))
    # the cowl's rim round the face: a thin ice line on its lit (west) and top edges
    for (x, y) in face:
        for (nx, ny) in ((x - 1, y), (x, y - 1)):
            if (nx, ny) in mask and (nx, ny) not in face:
                out.putpixel((nx, ny), rgba("blue"))
    for (x, y) in eyes:
        out.putpixel((x, y), rgba("ice"))
    return out


def no_antennae(base: Image.Image) -> Image.Image:
    im = base.copy()
    for y in range(0, HEAD_TOP):
        for x in range(FW):
            im.putpixel((x, y), (0, 0, 0, 0))
    return im


def paste_rows(dst: Image.Image, src: Image.Image, y_to: int, dy: int) -> None:
    """Paste src's opaque pixels with y < y_to, shifted dy rows."""
    for y in range(FH):
        if y >= y_to:
            break
        ty = y + dy
        if not 0 <= ty < FH:
            continue
        for x in range(FW):
            p = src.getpixel((x, y))
            if p[3] > 0:
                dst.putpixel((x, ty), p)


def shutter_edge(dst: Image.Image, y: int) -> None:
    """A 1 px sky line where the cloak is still running down: the shutter closing."""
    if not 0 <= y < FH:
        return
    for x in range(FW):
        if dst.getpixel((x, y))[3] > 0 and dst.getpixel((x, y))[:3] != PAL["void"]:
            dst.putpixel((x, y), rgba("sky"))


def hood_on_frames(base: Image.Image, full: Image.Image) -> list[Image.Image]:
    bare = no_antennae(base)
    frames: list[Image.Image] = []
    # 0: the cowl rises behind his head, held above it
    f = base.copy(); paste_rows(f, full, COLLAR, -6); frames.append(f)
    # 1: it falls, the antennae fold under it
    f = bare.copy(); paste_rows(f, full, COLLAR, -2); frames.append(f)
    # 2: the cowl seats; 3-4: the cloak runs down behind a shutter edge; 5: done, the eyes catch
    f = bare.copy(); paste_rows(f, full, COLLAR, 0); shutter_edge(f, COLLAR - 1); frames.append(f)
    f = bare.copy(); paste_rows(f, full, 31, 0); shutter_edge(f, 30); frames.append(f)
    f = bare.copy(); paste_rows(f, full, 35, 0); shutter_edge(f, 34); frames.append(f)
    f = full.copy()
    for y in range(FH):
        for x in range(FW):
            if f.getpixel((x, y))[:3] == PAL["ice"] and f.getpixel((x, y))[3] > 0 and y < COLLAR:
                f.putpixel((x, y), rgba("cream"))
    frames.append(f)
    return frames


def hem_shift(full: Image.Image, rows: int, dx: int) -> Image.Image:
    """The bottom `rows` opaque rows shifted dx: the hem swinging."""
    ys = [y for y in range(FH) if any(full.getpixel((x, y))[3] > 0 for x in range(FW))]
    if not ys or dx == 0:
        return full.copy()
    bot = max(ys)
    out = full.copy()
    for y in range(bot - rows + 1, bot + 1):
        line = [full.getpixel((x, y)) for x in range(FW)]
        for x in range(FW):
            out.putpixel((x, y), (0, 0, 0, 0))
        for x in range(FW):
            if line[x][3] > 0 and 0 <= x + dx < FW:
                out.putpixel((x + dx, y), line[x])
    return out


def idle_frames(full: Image.Image) -> list[Image.Image]:
    a = full.copy()
    b = hem_shift(full, 2, 1)
    c = full.copy()
    d = full.copy()   # the blink: eye glints go dark
    for y in range(COLLAR):
        for x in range(FW):
            p = d.getpixel((x, y))
            if p[3] > 0 and p[:3] == PAL["ice"]:
                d.putpixel((x, y), rgba("void"))
    return [a, b, c, d]


def walk_frames(full: Image.Image) -> list[Image.Image]:
    return [hem_shift(full, 3, 1), full.copy(), hem_shift(full, 3, -1), full.copy()]


def main() -> None:
    sheet = Image.open(PNG).convert("RGBA")
    old = sheet.crop((0, 0, sheet.width, BASE_ROWS * FH))
    anims = {"hood_on": (6, 60.0, False), "hood_idle": (4, 220.0, True), "hood_walk": (4, 90.0, True)}
    rows_needed = BASE_ROWS + len(anims) * len(DIRS)
    new = Image.new("RGBA", (old.width, rows_needed * FH), (0, 0, 0, 0))
    new.paste(old, (0, 0))
    meta = json.loads(JSON.read_text())
    row = BASE_ROWS
    for name, (n, ms, loop) in anims.items():
        dirs: dict = {}
        for d in DIRS:
            r0 = THROW_ROW[d] * FH
            base = old.crop((THROW_COL * FW, r0, THROW_COL * FW + FW, r0 + FH))
            full = cloak_frame(base, d)
            frames = {"hood_on": hood_on_frames, "hood_idle": lambda b, f: idle_frames(f),
                      "hood_walk": lambda b, f: walk_frames(f)}[name](base, full)
            assert len(frames) == n
            rects = []
            for i, fr in enumerate(frames):
                new.paste(fr, (i * FW, row * FH))
                rects.append([i * FW, row * FH, FW, FH])
            dirs[d] = {"row": row, "frames": n, "ms": [ms] * n, "rects": rects, "emit": [[0.0, -4.5]] * n}
            row += 1
        meta["animations"][name] = {"loop": loop, "frame": [FW, FH], "anchor": [22, 36], "dirs": dirs}
    meta["sheet_size"] = [new.width, new.height]
    meta["notes"] = ("Includes idle, walk (hop), shoot, dash, throw, zip in front/back/side; hood_on / hood_idle / "
                     "hood_walk (the Shutter Hood, tools/epic/creatures/wick_hood.py) appended below them")
    # palette guard: every opaque pixel of the new rows is a Last Light colour
    allowed = {tuple(bytes.fromhex(v[1:])) for v in meta["palette"].values()}
    for y in range(BASE_ROWS * FH, new.height):
        for x in range(new.width):
            p = new.getpixel((x, y))
            if p[3] > 0:
                assert p[:3] in allowed, (x, y, p)
    assert new.crop((0, 0, old.width, old.height)).tobytes() == old.tobytes()
    new.save(PNG)
    JSON.write_text(json.dumps(meta, indent=1) + "\n")
    print(f"wick_hood: sheet {new.width}x{new.height}, rows {BASE_ROWS}-{row - 1} added, old rows identical")


if __name__ == "__main__":
    main()
