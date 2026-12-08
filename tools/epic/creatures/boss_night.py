#!/usr/bin/env python3
"""The night look for bosses (D4C N4, 2026-12-04; docs/fullgame/compete/work/BRIEF_DEC4C.md, D4C_N4.md).

A boss is a piece of the night that steals light, like the Curfew Keeper (tools/epic/creatures/curfew_keeper.py, the
reference, not redrawn): a dark body drawn from the dark end of the palette, one thin cool rim on its lit (left/top)
side, one cold eye or a pair, and the light it took as the only bright thing. Same rim table as N1's foes
(tools/epic/night_theme.py RIM), so bosses and foes agree; kept here so a change there never re-colours a boss sheet.

`night_finalize` replaces creature.finalize_frame for the boss generators: squash/stretch -> despeckle (a lone pixel
inside a shape takes its neighbours' colour) -> cool rim -> the usual 1 px selective outline -> composite.
Pixels drawn with protect=True are the lit ones (eye, stolen light): never despeckled, never rimmed.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import PixelBuf, apply_selective_outline, squash_stretch  # noqa: E402

RIM: dict[str, str] = {"void": "deep", "night": "blue", "dusk": "blue", "deep": "blue", "plum": "mauve",
                       "wine": "mauve", "mauve": "mauve", "pine": "deep"}

# Body ramps (dark -> light). Three tones at most on a body part, two on anything under ~6 px.
COAT = ("void", "night", "night", "dusk")
IRON = ("void", "night", "dusk")
BRONZE = ("night", "dusk", "plum")
PEWTER = ("night", "dusk", "mauve")


def despeckle(buf: PixelBuf) -> PixelBuf:
    out = buf.copy()
    g, o, prot = buf.grid, out.grid, buf.protect
    for y in range(1, buf.h - 1):
        for x in range(1, buf.w - 1):
            c = g[y][x]
            if c is None or (x, y) in prot:
                continue
            nb = [g[y - 1][x], g[y + 1][x], g[y][x - 1], g[y][x + 1]]
            if None in nb or c in nb:
                continue
            best = max(set(nb), key=nb.count)
            if nb.count(best) >= 2:
                o[y][x] = best
    return out


def cool_rim(buf: PixelBuf, feet_y: float) -> PixelBuf:
    """One cool pixel on the lit (left/top) silhouette edge of the dark body, never at the feet (the baked shadow).
    Thin limbs (an arm, a brim) take deep instead of blue, so a lattice of arms stays dark."""
    out = buf.copy()
    g, o, prot = buf.grid, out.grid, buf.protect
    for y in range(min(buf.h, int(feet_y) - 1)):
        for x in range(buf.w):
            c = g[y][x]
            if c is None or (x, y) in prot or c not in RIM:
                continue
            if x == 0 or g[y][x - 1] is None or y == 0 or g[y - 1][x] is None:
                thin = y + 2 >= buf.h or g[y + 2][x] is None  # a 1-2 px limb: the quieter rim, or it turns blue
                o[y][x] = "deep" if thin and RIM[c] == "blue" else RIM[c]
    return out


def night_finalize(body: PixelBuf, fx_front: PixelBuf | None, fx_back: PixelBuf | None, shadow: PixelBuf | None,
                   anchor: tuple[float, float], sx: float = 1.0, sy: float = 1.0, rim: bool = True) -> Image.Image:
    work = squash_stretch(body, sx, sy, anchor[0], anchor[1]) if (abs(sx - 1.0) > 0.01 or abs(sy - 1.0) > 0.01) else body
    work = despeckle(work)
    if rim:
        work = cool_rim(work, anchor[1])
    outlined = apply_selective_outline(work, shadow_col="night")
    final = Image.new("RGBA", (body.w, body.h), (0, 0, 0, 0))
    for layer in (shadow, fx_back):
        if layer is not None:
            final.alpha_composite(layer.to_image())
    final.alpha_composite(outlined.to_image())
    if fx_front is not None:
        final.alpha_composite(fx_front.to_image())
    return final
