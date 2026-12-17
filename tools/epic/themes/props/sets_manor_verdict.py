"""Whispering Balustrade kit (sheet `manor_verdict`, room 1:manor_r9): the three servants' portraits, the bell-pulls
that accuse them, the glass evidence cases that hold what Wick found, the cut rope on the newel, and the room's doors
(the Steward's vault door behind his portrait, the coal chute in the west wall).

Same house as r6/r7/r8: plum, wine and dusk woods, gold for brass and gilt, coral only for the Steward's coat, night
for iron. Light comes from the stair-head candles to the south, so south-facing edges take the warm rim.
The portraits' eyes are left as dark sockets: the toy draws the eyes (they follow Wick and slide to the servant each
portrait blames). The cases are drawn by luxel/islands/1/verdict/mv_evidence.gd, the cords by mv_bellpull.gd.
Run (writes luxel/art/props/manor_verdict.{png,json} and theme_verdict_balustrade_doors.{png,json}; a 4x preview to
argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_manor_verdict [preview_dir]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PROPS_OUT_DIR, PCanvas, PropDef, pack_atlas, static_prop

# Eye sockets of every portrait, relative to the sprite's top-left (the toy draws the eyes there).
EYE_L = (12, 14)
EYE_R = (18, 14)



# HANGFIX (2026-12-17): the 40-tall frames ran 7 px past the wainscot onto the landing's floor (the wall face is rows 0-32),
# so each painting is trimmed to 33 rows: the canvas's empty void band above the heads (rows 4-7), the empty void below
# the busts (34-35) and the middle row of the bottom rail (37) go; the frame still sits flat on the wall, foot on the base.
PORTRAIT_KEEP = [0, 1, 2, 3] + list(range(8, 34)) + [36, 38, 39]
BACK_KEEP = [y for y in range(40) if not 10 <= y <= 16]


def _keep_rows(im: Image.Image, rows: list[int]) -> Image.Image:
    out = Image.new("RGBA", (im.width, len(rows)), (0, 0, 0, 0))
    for i, y in enumerate(rows):
        out.paste(im.crop((0, y, im.width, y + 1)), (0, i))
    return out

# ----------------------------------------------------------------------------------------------- the portraits
def _frame(c: PCanvas) -> None:
    """Identical gilt frame for all three (no colour gives the culprit away): 32 x 40, canvas x 4..27, y 4..35."""
    c.rect(0, 0, 32, 40, "gold")
    c.box(0, 0, 32, 40, "night")
    c.box(1, 1, 30, 38, "apricot")
    c.hline(1, 30, 1, "gold")
    c.vline(1, 1, 38, "gold")
    c.box(2, 2, 28, 36, "gold")
    c.box(3, 3, 26, 34, "wine")
    for x in range(5, 27, 4):                              # egg-and-dart moulding on the top and bottom rails
        c.set(x, 1, "cream")
        c.set(x + 1, 38, "apricot")
    for (x, y) in ((1, 1), (29, 1), (1, 37), (29, 37)):    # corner rosettes
        c.rect(x, y, 2, 2, "cream")
        c.set(x + 1, y + 1, "apricot")
    # canvas: dark varnished ground, lighter round the sitter
    c.rect(4, 4, 24, 32, "night")
    c.rect(4, 4, 24, 3, "void")
    c.rect(6, 8, 20, 16, "dusk")
    c.rect(4, 30, 24, 6, "void")


def _head(c: PCanvas, skin: str = "apricot", shade: str = "coral") -> None:
    c.rect(12, 9, 8, 10, skin)
    c.vline(19, 10, 18, shade)
    c.hline(13, 18, 19, shade)
    c.rect(12, 14, 2, 2, "night")                         # eye sockets (the toy draws the eyes)
    c.rect(18, 14, 2, 2, "night")
    c.set(15, 16, shade)
    c.set(16, 16, shade)


def portrait_butler() -> Image.Image:
    """The Butler: bald dome, grey side-whiskers, black tails with grey edges and gold buttons, white gloves round a
    candlestick. D4M PUZZLE2: his coat was plum with wine, which read warm at 1x beside the Steward's coral; now black
    and grey, the one suspect in cold dark colours."""
    c = PCanvas(32, 40)
    _frame(c)
    _head(c)
    c.hline(12, 19, 9, "stone")                            # bald dome catching the light
    c.rect(11, 12, 1, 6, "stone")                          # whiskers
    c.rect(20, 12, 1, 6, "stone")
    c.hline(14, 17, 18, "wine")                            # thin pressed mouth
    # livery
    c.rect(8, 20, 16, 12, "void")                          # black tails (D4M: no warm coat beside the Steward's coral)
    c.vline(8, 20, 31, "stone")                            # grey edge on the lit side
    c.vline(9, 21, 31, "dusk")
    c.vline(23, 20, 31, "dusk")
    c.hline(9, 22, 20, "mauve")                            # shoulder line, so the black coat keeps its edge on the dark
    c.vline(13, 22, 27, "stone")                           # grey lapels down from the cravat
    c.vline(18, 22, 27, "stone")
    c.rect(14, 20, 4, 4, "cream")                          # cravat
    c.set(15, 21, "stone")
    for y in (25, 28):
        c.set(15, y, "gold")
        c.set(16, y, "gold")
    # white gloves holding a candlestick in front of him
    c.rect(11, 28, 4, 3, "cream")
    c.rect(17, 28, 4, 3, "cream")
    c.vline(16, 23, 30, "gold")
    c.vline(15, 24, 29, "apricot")
    c.set(15, 22, "gold")
    c.set(16, 21, "cream")
    c.set(15, 21, "apricot")
    return c.im


def portrait_choir() -> Image.Image:
    """The Choir master: a thin face over a white ruff, blue gown, a tuning fork held up like a baton."""
    c = PCanvas(32, 40)
    _frame(c)
    c.rect(13, 9, 6, 10, "apricot")                        # narrow face
    c.vline(18, 10, 18, "coral")
    c.rect(12, 14, 2, 2, "night")
    c.rect(18, 14, 2, 2, "night")
    c.set(12, 13, "apricot")
    c.set(19, 13, "apricot")
    c.hline(12, 19, 8, "mauve")                            # wispy hair
    c.set(11, 9, "mauve")
    c.set(20, 9, "mauve")
    c.set(11, 10, "stone")
    c.hline(14, 17, 18, "coral")
    # ruff and gown
    c.rect(10, 19, 12, 3, "cream")
    for x in range(10, 22, 2):
        c.set(x, 21, "stone")
    c.rect(9, 22, 14, 10, "blue")
    c.rect(9, 22, 2, 10, "sky")
    c.rect(21, 22, 2, 10, "deep")
    c.vline(16, 22, 31, "deep")
    # the tuning fork, whole, held up at his shoulder
    c.vline(24, 13, 26, "stone")
    c.vline(23, 13, 18, "stone")
    c.vline(25, 13, 18, "stone")
    c.set(24, 19, "cream")
    c.rect(23, 26, 2, 3, "apricot")                        # thin hand
    return c.im


def portrait_steward() -> Image.Image:
    """The Coral Steward: slicked hair, one brow up, a coral coat, hands behind his back, keys at his belt. D4I LEGIBLE
    (blind review 3.5: the hem clue was 2-3 px and close to the Butler's warm coat): the coat's hem shows at the foot of
    the painting, a bright coral band dusted with brass and torn at the front, the same torn swatch as in his case."""
    c = PCanvas(32, 40)
    _frame(c)
    _head(c)
    c.rect(12, 8, 8, 3, "night")                           # slicked hair, a lit parting
    c.hline(13, 18, 8, "dusk")
    c.set(15, 9, "mauve")
    c.set(18, 12, "night")                                 # the raised brow
    c.set(19, 12, "night")
    c.hline(14, 17, 18, "wine")
    c.set(17, 17, "wine")                                  # a sly half-smile
    # coral coat, shoulders squared, arms back
    c.rect(8, 20, 16, 13, "coral")
    c.rect(8, 20, 2, 13, "rose")
    c.rect(22, 20, 2, 13, "wine")
    c.rect(14, 20, 4, 6, "cream")                          # shirt front
    c.vline(16, 20, 25, "stone")
    c.set(14, 21, "gold")
    c.set(17, 21, "gold")
    c.hline(9, 22, 27, "wine")                             # belt
    c.rect(19, 25, 3, 3, "gold")                           # ring of keys
    c.set(20, 26, "night")
    # the hem: a lit fold over a bright band, brass dust on it, a piece torn from the front
    c.hline(8, 23, 31, "rose")
    c.hline(8, 23, 32, "coral")
    c.hline(8, 23, 33, "wine")
    for x in (9, 15, 18, 21):
        c.set(x, 32, "gold")
    c.set(12, 32, "void")                                  # the torn piece (in the case)
    c.set(13, 32, "void")
    c.set(12, 33, "void")
    c.set(13, 33, "void")
    c.set(14, 33, "void")
    return c.im


def portrait_back() -> Image.Image:
    """The Steward's portrait swung open on its hinge: the back of the canvas edge-on, 8 x 40 (stretcher, hinge pins)."""
    c = PCanvas(8, 40)
    c.rect(0, 0, 8, 40, "plum")
    c.box(0, 0, 8, 40, "night")
    c.vline(1, 1, 38, "wine")
    c.vline(6, 1, 38, "dusk")
    for y in (6, 20, 33):
        c.hline(1, 6, y, "dusk")
    for y in (5, 34):                                      # hinge pins on the wall side
        c.rect(0, y, 2, 3, "gold")
        c.set(0, y + 1, "apricot")
    return c.im


# ----------------------------------------------------------------------------------------------- bells and cords
def servant_bell(swing: int) -> Image.Image:
    """A house bell on a coiled spring and an L bracket, 14 x 16 (anchor: where the cord leaves the crank)."""
    c = PCanvas(14, 16)
    c.rect(0, 0, 3, 5, "mauve")                            # wall plate
    c.vline(0, 0, 4, "stone")
    c.set(1, 1, "night")
    c.set(1, 3, "night")
    c.hline(3, 9, 2, "mauve")                              # bracket arm
    c.hline(3, 9, 3, "dusk")
    for y in range(4, 9):                                  # coiled spring
        c.set(8 + (y % 2), y, "stone" if y % 2 == 0 else "mauve")
    off = (-1, 0, 1)[swing]
    bx = 8 + off
    c.rect(bx - 2, 9, 5, 4, "gold")
    c.hline(bx - 3, bx + 3, 13, "apricot")
    c.hline(bx - 3, bx + 3, 14, "coral")
    c.vline(bx - 2, 9, 12, "cream")
    c.set(bx, 15, "night")                                 # clapper
    c.set(3, 4, "gold")                                    # the crank the cord pulls
    c.set(3, 5, "apricot")
    return c.im


def cord_tassel() -> Image.Image:
    """The bell-pull's handle: a turned brass grip and a wine tassel, 6 x 10 (anchor top centre)."""
    c = PCanvas(6, 10)
    c.rect(2, 0, 2, 3, "gold")
    c.set(2, 0, "cream")
    c.rect(1, 3, 4, 2, "apricot")
    c.rect(1, 5, 4, 4, "wine")
    for x in (1, 3):
        c.vline(x, 5, 9, "coral")
    c.hline(1, 4, 9, "plum")
    return c.im


def trapdoor_open(f: int) -> Image.Image:
    """The boards in front of a cord dropping away, 24 x 24: two leaves hanging into the dark coal chute."""
    c = PCanvas(24, 24)
    c.rect(0, 0, 24, 24, "void")
    c.box(0, 0, 24, 24, "night")
    hang = (3, 6, 8)[min(2, f)]
    c.rect(1, 1, 22, hang, "dusk")                         # north leaf, swung down (we see its edge)
    c.hline(1, 22, 1, "mauve")
    c.rect(1, 23 - hang, 22, hang, "night")                # south leaf
    c.hline(1, 22, 23 - hang, "plum")
    c.rect(6, 10, 12, 4, "night")                          # the chute's throat
    for (x, y) in ((4, 12), (19, 11), (11, 15), (14, 9)):
        c.set(x, y, "dusk")
    return c.im


# ----------------------------------------------------------------------------------------------- evidence cases
def _case(c: PCanvas, glass: bool = True) -> None:
    """Pedestal (x 4..15, y 18..29) with a velvet top and a glass cloche (x 3..16, y 2..17)."""
    c.rect(6, 18, 8, 10, "plum")
    c.vline(6, 18, 27, "wine")
    c.vline(13, 18, 27, "dusk")
    c.hline(5, 14, 18, "gold")
    c.hline(5, 14, 22, "apricot")
    c.rect(4, 27, 12, 3, "dusk")                           # plinth
    c.hline(4, 15, 27, "mauve")
    c.hline(4, 15, 29, "night")
    c.rect(4, 15, 12, 3, "wine")                           # velvet cushion top
    c.hline(4, 15, 15, "rose")
    if glass:
        c.box(3, 3, 14, 13, "sky")
        c.hline(4, 15, 2, "ice")
        for (x, y) in ((3, 2), (16, 2)):
            c.set(x, y, None)
        c.vline(4, 4, 8, "ice")                            # the glass's highlight
        c.set(5, 4, "cream")
        c.set(9, 1, "gold")                                # knob
        c.set(10, 1, "gold")


def case_gloves() -> Image.Image:
    """The Butler's case: clean white gloves on a silver tray beside the pantry key."""
    c = PCanvas(20, 30)
    _case(c)
    c.rect(5, 12, 10, 3, "stone")                          # tray
    c.hline(5, 14, 12, "cream")
    c.rect(6, 9, 4, 4, "cream")                            # glove 1, fingers up
    for x in (6, 8):
        c.vline(x, 7, 8, "cream")
    c.rect(10, 10, 4, 3, "cream")                          # glove 2, lying
    c.set(13, 9, "cream")
    c.set(10, 12, "stone")
    c.set(13, 7, "gold")                                   # the pantry key
    c.vline(13, 8, 11, "apricot")
    c.set(12, 6, "gold")
    c.set(14, 6, "gold")
    return c.im


def case_fork() -> Image.Image:
    """The Choir master's case: the tuning fork snapped at its stem, the broken tine beside it on blue velvet."""
    c = PCanvas(20, 30)
    _case(c)
    c.rect(4, 13, 12, 2, "blue")
    c.hline(4, 15, 13, "sky")
    c.vline(8, 6, 12, "stone")                             # standing tine
    c.vline(10, 6, 9, "stone")                             # the other tine snapped short
    c.hline(8, 10, 10, "stone")
    c.vline(9, 10, 12, "mauve")
    c.set(10, 5, "cream")
    c.set(8, 5, "cream")
    c.line(11, 12, 15, 10, "stone")                        # the broken-off tine lying beside it
    c.set(15, 10, "cream")
    return c.im


def case_hem() -> Image.Image:
    """The Steward's case: a swatch of coral hem dusted with brass and a coil of the cut bell rope."""
    c = PCanvas(20, 30)
    _case(c)
    c.rect(4, 9, 8, 6, "coral")                            # the torn hem swatch (D4I: bigger, torn like the coat's)
    c.hline(4, 11, 9, "rose")
    c.hline(4, 11, 14, "wine")
    for (x, y) in ((5, 11), (7, 12), (9, 10), (6, 13), (10, 12), (8, 10)):
        c.set(x, y, "gold")
    c.set(11, 9, None)                                     # torn edge
    c.set(11, 10, "void")
    c.set(11, 13, "void")
    c.ellipse(13.0, 11.5, 3.4, 2.6, "apricot")            # rope coil (gold-and-coral braid)
    c.set(12, 10, "coral")
    c.set(14, 12, "coral")
    c.set(13, 11, "night")
    c.set(11, 12, "coral")
    c.set(16, 8, "apricot")                                # cut end, frayed
    c.set(16, 7, "stone")
    c.set(17, 7, "cream")
    return c.im


def case_sheet() -> Image.Image:
    """A case with nothing found: the dust sheet still over it, 20 x 30."""
    c = PCanvas(20, 30)
    _case(c, glass=False)
    c.ellipse(10.0, 8.0, 7.0, 7.0, "mauve")
    c.rect(2, 8, 16, 9, "mauve")
    c.ellipse(8.0, 6.0, 3.5, 3.0, "stone")
    for x in (4, 8, 12, 16):                               # folds
        c.vline(x, 10, 16, "dusk")
    c.hline(2, 17, 17, "dusk")
    c.set(3, 17, "mauve")
    c.set(16, 17, "mauve")
    return c.im


# ----------------------------------------------------------------------------------------------- the scene of the crime
def rope_stub() -> Image.Image:
    """The bell rope lashed round the newel and cut clean, 14 x 18 (anchor = the newel's centre on the rail cap)."""
    c = PCanvas(14, 18)
    for y in (4, 7):                                       # two turns round the post
        c.hline(3, 10, y, "apricot")
        c.hline(3, 10, y + 1, "coral")
        for x in range(3, 11, 2):
            c.set(x, y, "gold")
    c.vline(10, 9, 14, "apricot")                          # the tail hanging over the well
    c.vline(11, 9, 14, "coral")
    c.set(10, 15, "stone")                                 # cut clean, a few strands splayed
    c.set(11, 16, "cream")
    c.set(9, 16, "stone")
    return c.im


# ----------------------------------------------------------------------------------------------- the room's doors
def vault_door(f: int) -> Image.Image:
    """The Steward's velvet door behind his portrait, 32 x 18: buttoned wine leather in a dark frame, brass studs."""
    c = PCanvas(32, 18)
    c.rect(0, 0, 32, 18, "night")
    c.rect(2, 1, 28, 16, "wine")
    c.box(2, 1, 28, 16, "plum")
    c.vline(16, 1, 16, "night")
    for y in range(4, 15, 4):
        for x in range(5, 30, 4):
            if x == 17:
                continue
            c.set(x, y, "gold" if (x + y + f) % 8 else "cream")
    c.rect(13, 8, 2, 3, "gold")
    c.rect(18, 8, 2, 3, "gold")
    c.hline(0, 31, 17, "void")
    return c.im


def vault_passage() -> Image.Image:
    """The vault door open: a dark passage stepping up under a wine runner, 32 x 18 (replaces opened_jamb_h)."""
    c = PCanvas(32, 18)
    c.rect(0, 0, 32, 18, "void")
    c.rect(0, 0, 3, 18, "dusk")
    c.rect(29, 0, 3, 18, "dusk")
    c.vline(2, 0, 17, "night")
    c.vline(29, 0, 17, "night")
    for y in (4, 9, 14):                                   # steps up into the vault
        c.hline(3, 28, y, "night")
    c.rect(11, 0, 10, 18, "night")
    for y in (4, 9, 14):
        c.hline(11, 20, y, "plum")
        c.hline(11, 20, y + 1, "wine")
    c.vline(11, 0, 17, "gold")
    c.vline(20, 0, 17, "gold")
    return c.im


def chute_cap() -> Image.Image:
    """Coal chute frame top/bottom, 16 x 8: an iron lintel with rivets."""
    c = PCanvas(16, 8)
    c.rect(0, 1, 16, 6, "night")
    c.hline(0, 15, 1, "mauve")
    c.hline(0, 15, 6, "void")
    for x in (2, 7, 12):
        c.set(x, 3, "stone")
    return c.im


def chute_mid(f: int) -> Image.Image:
    """The coal chute's iron hatch, 16 x 16: a riveted plate with a drop latch and coal dust streaking it."""
    c = PCanvas(16, 16)
    c.rect(1, 0, 14, 16, "night")
    c.rect(3, 0, 10, 16, "dusk")
    c.vline(1, 0, 15, "void")
    c.vline(14, 0, 15, "void")
    for y in (2, 13):
        for x in (4, 8, 11):
            c.set(x, y, "mauve")
    c.rect(6, 7, 4, 2, "mauve")                            # latch
    c.set(6 + (f % 2), 7, "stone")
    for (x, y) in ((4, 10), (5, 11), (10, 4), (11, 5)):
        c.set(x, y, "void")
    return c.im


def build_verdict() -> list[tuple[str, str, list[PropDef]]]:
    props: list[PropDef] = [
        static_prop("portrait_butler", _keep_rows(portrait_butler(), PORTRAIT_KEEP), anchor=(16, 20), role="landmark", placement="lying_portrait look=verdict"),
        static_prop("portrait_choir", _keep_rows(portrait_choir(), PORTRAIT_KEEP), anchor=(16, 20), role="landmark", placement="lying_portrait look=verdict"),
        static_prop("portrait_steward", _keep_rows(portrait_steward(), PORTRAIT_KEEP), anchor=(16, 20), role="landmark", placement="lying_portrait look=verdict"),
        static_prop("portrait_back", _keep_rows(portrait_back(), BACK_KEEP), anchor=(0, 20), role="landmark", placement="the swung portrait"),
        PropDef(key="servant_bell", frames=[servant_bell(i) for i in (1, 0, 1, 2)], anchor=(3, 5), ms=[90.0] * 4),
        static_prop("cord_tassel", cord_tassel(), anchor=(3, 0), placement="mv_bellpull handle"),
        PropDef(key="trapdoor_open", frames=[trapdoor_open(i) for i in range(3)], anchor=(12, 12), ms=[70.0, 70.0, 1000.0], layer="ground"),
        static_prop("case_gloves", case_gloves(), anchor=(10, 29), role="landmark", placement="mv_evidence"),
        static_prop("case_fork", case_fork(), anchor=(10, 29), role="landmark", placement="mv_evidence"),
        static_prop("case_hem", case_hem(), anchor=(10, 29), role="landmark", placement="mv_evidence"),
        static_prop("case_sheet", case_sheet(), anchor=(10, 29), role="landmark", placement="mv_evidence (not found)"),
        static_prop("rope_stub", rope_stub(), anchor=(7, 6), role="landmark", placement="mv_rope_stub on the newel"),
    ]
    return [("manor_verdict", "Whispering Balustrade", props)]


def build_doors() -> None:
    """theme_verdict_balustrade_doors: the Manor's door atlas with this room's two doors painted in at the same rects
    (the door toy picks `theme_<room theme>_doors`)."""
    src = PROPS_OUT_DIR / "theme_manor_doors"
    meta = json.loads(src.with_suffix(".json").read_text())
    im = Image.open(src.with_suffix(".png")).convert("RGBA")
    pr = meta["props"]

    def paste(key: str, frames: list[Image.Image]) -> None:
        for i, r in enumerate(pr[key]["rects"]):
            x, y, w, h = r
            fr = frames[min(i, len(frames) - 1)]
            assert fr.size == (w, h), (key, fr.size, (w, h))
            im.paste(Image.new("RGBA", (w, h), (0, 0, 0, 0)), (x, y))
            im.alpha_composite(fr, (x, y))

    paste("switch_door_h", [vault_door(0), vault_door(1)])
    paste("opened_jamb_h", [vault_passage()])
    paste("ward_barrier_v_cap", [chute_cap()])
    paste("ward_barrier_v_mid", [chute_mid(i) for i in range(4)])
    out = PROPS_OUT_DIR / "theme_verdict_balustrade_doors"
    meta["id"] = "theme_verdict_balustrade_doors"
    meta["name"] = "Whispering Balustrade Doors (the Manor's, with the vault door and the coal chute)"
    meta["sheet"] = meta["image"] = out.name + ".png"
    im.save(out.with_suffix(".png"))
    out.with_suffix(".json").write_text(json.dumps(meta, indent=2) + "\n")


if __name__ == "__main__":
    for sheet_id, title, props in build_verdict():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            outd = Path(sys.argv[1])
            outd.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (300, 48), (61, 44, 92, 255))
            x = 4
            for p in props:
                fim = p.frames[0]
                bg.alpha_composite(fim, (x, 44 - fim.height))
                x += fim.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(outd / "verdict_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
    build_doors()
    print("theme_verdict_balustrade_doors written")
