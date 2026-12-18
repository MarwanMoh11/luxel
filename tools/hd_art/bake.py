"""HD art bake (test switch `-- hd=1`): every sprite sheet and room ground under luxel/art doubled by a palette-exact
pixel-art scaler, written to hd_art/ (ignored by Godot's importer and never exported).

Marwan, 2026-12-18: "too pixelated ... keep it faithful"; he picked "4x KEEP" from the mock: Scale2x twice (or Scale3x /
Scale2x where a texture would pass Godot's 16384 px limit or the memory budget), sprite outlines thinned back to one
art pixel, one-pixel interior details (folds, buttons, highlights, eyes) kept crisp. Grounds are only scaled.

  uv run --no-project --with pillow --with numpy python tools/hd_art/bake.py [--only substr] [--jobs N]
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "luxel" / "art"
DST = ROOT / "hd_art"
MAX_DIM = 16384
MAX_PX = 64_000_000          # per texture (256 MB RGBA)
SKIP_DIRS = ("ui",)          # the HUD keeps its own pixels
T = -1


def codes(im: Image.Image) -> np.ndarray:
    a = np.asarray(im.convert("RGBA")).astype(np.int64)
    c = (a[..., 0] << 16) | (a[..., 1] << 8) | a[..., 2]
    c[a[..., 3] < 128] = T
    return c


def image(c: np.ndarray) -> Image.Image:
    h, w = c.shape
    out = np.zeros((h, w, 4), np.uint8)
    op = c >= 0
    out[..., 0] = (c >> 16) & 255
    out[..., 1] = (c >> 8) & 255
    out[..., 2] = c & 255
    out[..., 3] = np.where(op, 255, 0)
    out[~op, :3] = 0
    return Image.fromarray(out, "RGBA")


def lum(c: np.ndarray) -> np.ndarray:
    return 0.3 * ((c >> 16) & 255) + 0.59 * ((c >> 8) & 255) + 0.11 * (c & 255)


def nb(c: np.ndarray):
    p = np.pad(c, 1, constant_values=T)
    return {k: p[1 + dy:1 + dy + c.shape[0], 1 + dx:1 + dx + c.shape[1]]
            for k, (dx, dy) in {"A": (-1, -1), "B": (0, -1), "C": (1, -1), "D": (-1, 0), "F": (1, 0),
                                "G": (-1, 1), "H": (0, 1), "I": (1, 1)}.items()}


def scale2x(c: np.ndarray) -> np.ndarray:
    n = nb(c)
    up, right, left, down = n["B"], n["F"], n["D"], n["H"]
    P = c
    e0 = np.where((left == up) & (left != down) & (up != right), up, P)
    e1 = np.where((up == right) & (up != left) & (right != down), right, P)
    e2 = np.where((down == left) & (down != right) & (left != up), left, P)
    e3 = np.where((right == down) & (right != up) & (down != left), down, P)
    h, w = c.shape
    o = np.empty((h * 2, w * 2), np.int64)
    o[0::2, 0::2], o[0::2, 1::2], o[1::2, 0::2], o[1::2, 1::2] = e0, e1, e2, e3
    return o


def scale3x(c: np.ndarray) -> np.ndarray:
    n = nb(c)
    A, B, C, D, F, G, H, I = (n[k] for k in "ABCDFGHI")
    E = c
    db = (D == B) & (B != F) & (D != H)
    bf = (B == F) & (B != D) & (F != H)
    dh = (D == H) & (D != B) & (H != F)
    hf = (H == F) & (D != H) & (B != F)
    e = [np.where(db, D, E),
         np.where((db & (E != C)) | (bf & (E != A)), B, E),
         np.where(bf, F, E),
         np.where((db & (E != G)) | (dh & (E != A)), D, E),
         E,
         np.where((bf & (E != I)) | (hf & (E != C)), F, E),
         np.where(dh, D, E),
         np.where((dh & (E != I)) | (hf & (E != G)), H, E),
         np.where(hf, F, E)]
    h, w = c.shape
    o = np.empty((h * 3, w * 3), np.int64)
    for i in range(9):
        o[i // 3::3, i % 3::3] = e[i]
    return o


def upscale(c: np.ndarray, k: int) -> np.ndarray:
    return {2: scale2x, 3: scale3x, 4: lambda x: scale2x(scale2x(x))}[k](c)


def thin_outline(src: np.ndarray, o: np.ndarray, k: int) -> np.ndarray:
    """A silhouette edge pixel darker than its inward neighbour stays outline only on its outermost sub-row/col."""
    n = nb(src)
    L = lum(src)
    for dx, dy, out_n, in_n in ((1, 0, "F", "D"), (-1, 0, "D", "F"), (0, 1, "H", "B"), (0, -1, "B", "H")):
        inner = n[in_n]
        m = (src >= 0) & (n[out_n] == T) & (inner >= 0) & (lum(inner) > L)
        if not m.any():
            continue
        big_m = np.repeat(np.repeat(m, k, 0), k, 1)
        big_src = np.repeat(np.repeat(src, k, 0), k, 1)
        big_in = np.repeat(np.repeat(inner, k, 0), k, 1)
        sub = np.zeros(o.shape, bool)
        for j in range(k - 1):
            if dx:
                col = j if dx > 0 else k - 1 - j
                sub[:, col::k] = True
            else:
                row = j if dy > 0 else k - 1 - j
                sub[row::k, :] = True
        sel = big_m & sub & (o == big_src)
        o[sel] = big_in[sel]
    return o


def keep_detail(src: np.ndarray, o: np.ndarray, k: int, need: int = 3) -> np.ndarray:
    n = nb(src)
    four = [n["B"], n["F"], n["D"], n["H"]]
    inside = (src >= 0) & np.all([q >= 0 for q in four], axis=0)
    diff = np.sum([q != src for q in four], axis=0)
    m = inside & (diff >= need)
    big_m = np.repeat(np.repeat(m, k, 0), k, 1)
    big_src = np.repeat(np.repeat(src, k, 0), k, 1)
    o[big_m] = big_src[big_m]
    return o


def pick_k(w: int, h: int) -> int:
    for k in (4, 3, 2):
        if max(w, h) * k <= MAX_DIM and w * h * k * k <= MAX_PX:
            return k
    return 1


def is_ground(rel: str) -> bool:
    return rel.startswith("islands/")


def bake_one(rel: str) -> tuple[str, int, str]:
    src_p = SRC / rel
    dst_p = DST / rel
    meta_p = dst_p.with_suffix(".hd.json")
    try:
        if dst_p.exists() and meta_p.exists() and dst_p.stat().st_mtime >= src_p.stat().st_mtime:
            return rel, json.loads(meta_p.read_text())["k"], "fresh"
        im = Image.open(src_p)
        w, h = im.size
        k = pick_k(w, h)
        if k == 1:
            return rel, 1, "too big"
        c = codes(im)
        o = upscale(c, k)
        if not is_ground(rel):
            o = thin_outline(c, o, k)
            o = keep_detail(c, o, k)
        dst_p.parent.mkdir(parents=True, exist_ok=True)
        image(o).save(dst_p, optimize=False, compress_level=6)
        meta_p.write_text(json.dumps({"k": k, "src": [w, h]}))
        return rel, k, "baked"
    except Exception as e:  # a bad file stays 1x
        return rel, 0, f"error {e}"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", action="append", default=[])
    ap.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 4) - 2))
    a = ap.parse_args()
    rels = sorted(str(p.relative_to(SRC)) for p in SRC.rglob("*.png")
                  if p.relative_to(SRC).parts[0] not in SKIP_DIRS)
    if a.only:
        rels = [r for r in rels if any(s in r for s in a.only)]
    DST.mkdir(exist_ok=True)
    (DST / ".gdignore").write_text("")
    counts: dict[str, int] = {}
    with ProcessPoolExecutor(a.jobs) as ex:
        for rel, k, what in ex.map(bake_one, rels, chunksize=4):
            counts[what.split(" ")[0]] = counts.get(what.split(" ")[0], 0) + 1
            if what.startswith("error") or what == "too big":
                print(rel, what)
    print("HD BAKE", counts, "files", len(rels))


if __name__ == "__main__":
    sys.exit(main())
