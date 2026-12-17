"""Pantry Safe kit (sheet `manor_pantry`, room 1:manor_r3): the Bellmaker's portrait that hides the safe and watches the
pantry, the open safe behind it, the butler's gloves (Clue #1), the high Dusk bell on its sprung bracket, and the
butler's pantry along the cupboard wall and the servants' passage behind it.

Night interior, Manor materials (plum/wine/dusk woods, gold for brass, night for iron), lit from above-left by the
picture lamp and the passage lamps. Last Light palette only.
Code draws on top of these sprites:
- mn_pantry_eye draws the live painted eye (world (78, 70): sprite (29, 21) of pantry_portrait) and the moon's phase in
  the bonnet's window while the eye sleeps, and the gaze, tell line and glare;
- mn_pantry_safe draws pantry_wheel in the bonnet's socket (world (80, 54)), lights the six tumbler studs on the rail and
  plays pantry_swing when the safe opens;
- mn_pantry_bell draws pantry_bracket and pantry_bell above its floor point.
Run (writes luxel/art/props/manor_pantry.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_manor_pantry [preview_dir]
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop


# ----------------------------------------------------------------------------------------------- the portrait-safe
# One contraption on the cupboard wall's face (D4M, Marwan 2026-12-05: "the painting is too large, the turn wheel is too
# large ... the character clips through the painting"): 44 x 31 sprites anchored at (31, 30) on world (80, 79), so the
# whole thing sits on the wall face (y 49..79) above the floor line (y 80) and draws under Wick (z -1). The right 21
# columns are the safe: the LOCK BONNET (rows 0..10: the moon window that marks the eye's sleep, the combination wheel's
# socket, the Bellmaker's bell), the TUMBLER RAIL (rows 11..12: six studs that light as the tumblers fall), and the
# PORTRAIT DOOR (rows 14..30: the Bellmaker in his gilt frame, the watcher's eye left as varnish for the eye toy). The
# left 21 columns hold the door once it has swung back flat against the wall. Everything a player must read while
# turning (moon, wheel, studs) sits above y 62, the top of Wick's head at the nearest spot he can turn from (y 84.x).
# Code draws on top: mn_pantry_safe the wheel (pantry_wheel at sprite (31, 5) = world (80, 54)), the studs and the seam;
# mn_pantry_eye the live eye (sprite (29, 21) = world (78, 70)) and the moon's phase on the painted moon (its 5 x 5 disc's
# top-left at sprite (20, 3) = world (69, 52)).
CW, CH, CX = 44, 31, 21          # canvas, and where the safe's own 21 columns start (the bonnet overhangs 2 each side)
# Round 2 (PANTRY_WHEEL, Marwan 2026-12-17: "the wheel should be next to the pantry feels more natural"): the wheel is
# no longer in the bonnet. It turns on an iron mount on the wall beside the frame, and a brass rod runs from the mount
# up and across to the lock barrel that sits where the wheel's socket was. mn_pantry_safe draws the wheel on the mount
# and walks a cream mark round the barrel with it.
# Jam fix (Marwan 2026-12-17, on the live build: "should be on other side and easier to click"): the mount moved to the
# frame's LEFT, its hinge side (columns 0..12, centre (6, 24) = world (55, 73)); the canvas is 44 wide again. Once the
# safe is open the door folds back flat over the mount (it hinges on that side), so the open frames hide the wheel.
MOUNT_C = (CX - 15, 24)          # the wheel's centre on its mount: low, at Wick's lantern hand
WHEEL_C = (CX + 10, 5)           # the wheel's centre in the canvas
STUD_COLS = (1, 4, 7, 12, 15, 18)  # local columns of the six 2 x 2 tumbler studs (rows 11..12)
DOOR_TOP = 14


def _bonnet(c: PCanvas) -> None:
    """The lock bonnet over the portrait, a cornice two columns wider than the frame each side: a carved walnut plate
    with a gold edge. Centre: the combination wheel's socket. Left: a painted moon (the eye toy lights its phase while the
    eye sleeps). Right: the Bellmaker's gold bell. Two dark columns keep the moon and the bell clear of the wheel."""
    o = CX
    c.rect(o - 1, 2, 23, 8, "plum")
    c.hline(o, o + 20, 1, "plum")
    c.hline(o + 1, o + 19, 0, "void")                     # top outline, the corners stepped round
    c.set(o, 0, None); c.set(o + 20, 0, None)
    c.set(o - 1, 1, "void"); c.set(o + 21, 1, "void"); c.set(o, 1, "void"); c.set(o + 20, 1, "void")
    c.vline(o - 2, 2, 9, "void"); c.vline(o + 22, 2, 9, "void")
    c.hline(o + 1, o + 19, 1, "wine")                     # lit top edge of the walnut
    c.hline(o - 1, o + 21, 9, "dusk")
    c.hline(o - 1, o + 21, 10, "void")                    # the bonnet's lower edge / shadow on the rail
    # the painted moon (dim until the eye sleeps): a 5 x 5 disc
    mx, my = o - 1, 3
    for (dx, w) in ((1, 3), (0, 5), (0, 5), (0, 5), (1, 3)):
        c.hline(mx + dx, mx + dx + w - 1, my, "dusk")
        my += 1
    c.set(o, 4, "mauve")                                  # a lamp glint on it
    # the Bellmaker's bell (right)
    bx = o + 19
    c.set(bx, 3, "gold")
    c.rect(bx - 1, 4, 3, 2, "gold")
    c.hline(bx - 2, bx + 2, 6, "gold")
    c.set(bx + 1, 5, "apricot"); c.set(bx + 1, 4, "apricot")
    c.set(bx, 7, "apricot")
    # the lock barrel the wheel's rod turns: a gold bezel round a dark drum with a brass hub (the code walks a cream
    # mark round it with the wheel)
    wx, wy = WHEEL_C
    c.ellipse(wx + 0.5, wy + 0.5, 3.7, 3.7, "gold")
    c.ellipse(wx + 0.5, wy + 0.5, 3.0, 3.0, "void")
    c.set(wx, wy, "apricot")
    c.set(wx - 2, wy - 2, "cream")
    c.set(wx + 2, wy + 3, "apricot")


def _mount(c: PCanvas) -> None:
    """The wheel's mount on the wall beside the frame (its left, hinge side): an iron plate with gold rivets, a dark
    bed the wheel turns in, and the brass rod from the plate up the wall and into the bonnet's left end (to the lock
    barrel). The picture lamp is to its right, so its right edges catch the light."""
    mx, my = MOUNT_C
    c.rect(mx - 6, my - 5, 13, 10, "night")              # the iron plate (its foot on the skirting)
    c.box(mx - 6, my - 5, 13, 10, "void")
    c.hline(mx - 5, mx + 5, my - 4, "dusk")              # its lamp-lit top edge
    c.vline(mx + 5, my - 3, my + 3, "dusk")              # and the edge toward the lamp
    for rx, ry in ((-5, -4), (5, -4), (-5, 3), (5, 3)):  # rivets
        c.set(mx + rx, my + ry, "gold")
    c.ellipse(mx + 0.5, my + 0.5, 4.9, 4.9, "void")      # the bed under the wheel
    c.hline(mx - 2, mx + 2, my + 6, "night")             # its shadow on the wall
    # the rod: up from the plate's top, then right into the bonnet's left end
    c.vline(mx, 4, my - 6, "plum")
    c.vline(mx + 1, 4, my - 6, "apricot")
    c.hline(mx, CX - 3, 4, "apricot")
    c.hline(mx, CX - 3, 5, "plum")
    c.set(mx + 1, 5, "apricot")
    for by in (9, 15):                                    # two brackets hold it to the wall
        c.hline(mx - 1, mx + 2, by, "night")
        c.set(mx - 1, by, "void")


def _rail(c: PCanvas) -> None:
    """The tumbler rail under the bonnet: a dark walnut bar with six dark stud sockets (code lights them gold as the
    tumblers fall), so a lit stud stands out against the bar, not into gilt."""
    o = CX
    c.rect(o + 0, 11, 21, 2, "dusk")
    c.set(o + 0, 11, "void"); c.set(o + 0, 12, "void"); c.set(o + 20, 11, "void"); c.set(o + 20, 12, "void")
    for sx in STUD_COLS:
        c.rect(o + sx, 11, 2, 2, "night")
        c.set(o + sx, 11, "void")
    for gx in (3, 6, 14, 17):                             # dark gaps between neighbouring studs, so six count
        c.vline(o + gx, 11, 12, "void")
    c.hline(o + 1, o + 19, 13, "void")                    # the rail's shadow on the door's top


def _door_front() -> PCanvas:
    """The portrait door, 21 x 17: the old Bellmaker in a gilt frame: bald crown, white side-whiskers, a heavy brow, a
    dark coat with his gold bell on the watch-chain. His left eye (viewer's left) is left as varnish: the eye toy paints
    it open, glaring or shut. The right eye is painted half-shut, as if he never quite sleeps."""
    W, H = 21, 17
    d = PCanvas(W, H)
    d.rect(0, 0, W, H, "gold")
    d.box(0, 0, W, H, "void")
    d.hline(1, W - 2, 1, "cream")                         # lit top of the gilt
    d.vline(1, 2, H - 2, "apricot")
    d.vline(W - 2, 2, H - 2, "plum")
    d.hline(2, W - 2, H - 2, "plum")
    d.rect(2, 2, W - 4, H - 4, "deep")                    # the canvas: deep blue night ground
    d.hline(2, W - 3, 2, "night")                         # dark varnish along the top
    d.set(2, 3, "night"); d.set(W - 3, 3, "night")
    # coat and shoulders
    d.rect(4, 11, 13, 4, "night")
    d.rect(4, 11, 2, 4, "dusk"); d.rect(15, 11, 2, 4, "dusk")
    d.vline(10, 11, 14, "stone")                          # shirt front
    d.set(11, 11, "cream")
    d.set(8, 13, "gold"); d.set(7, 12, "apricot")          # the bell on his watch-chain
    # head
    d.rect(7, 4, 7, 7, "apricot")
    d.hline(8, 12, 3, "apricot")
    d.hline(8, 11, 4, "rose")                             # bald crown, lit
    d.rect(6, 7, 1, 4, "cream"); d.rect(14, 7, 1, 4, "cream")  # whiskers
    d.set(7, 9, "cream"); d.set(13, 9, "cream")
    d.hline(7, 9, 6, "night")                             # brows
    d.hline(11, 13, 6, "night")
    d.hline(7, 9, 7, "plum")                              # the live eye's socket (the eye toy draws over it)
    d.set(12, 7, "night"); d.set(11, 7, "plum")            # the painted right eye, half-shut
    d.set(10, 8, "wine")                                  # nose
    d.hline(9, 11, 9, "wine")                             # set mouth
    d.hline(8, 12, 10, "stone")                           # whisker line to the chin
    return d


def _door_back() -> PCanvas:
    """The door's back, 21 x 17, once it has swung flat against the wall: oak planks, iron straps, gilt edge."""
    W, H = 21, 17
    d = PCanvas(W, H)
    d.rect(0, 0, W, H, "plum")
    d.box(0, 0, W, H, "void")
    for x in range(4, W - 1, 4):
        d.vline(x, 1, H - 2, "dusk")                      # plank seams
    for y in (3, H - 4):
        d.hline(1, W - 2, y, "night")                     # iron straps
        d.set(2, y, "stone"); d.set(W - 3, y, "stone")
    d.hline(1, W - 2, 1, "wine")
    d.vline(W - 2, 1, H - 2, "gold")                      # the gilt edge seen past the planks (the hinge side)
    d.hline(1, W - 2, 0, "gold"); d.hline(1, W - 2, H - 1, "gold")  # the frame's gilt lip, top and foot
    return d


def _recess(c: PCanvas) -> None:
    """The open safe in the wall behind the door: an iron body with a dark inside, two shelves (the ledger and a tin
    on the top one; the gloves and Key 1 are toys drawn on the lower one), its own door standing open on the right."""
    o = CX
    c.rect(o + 1, DOOR_TOP, 19, 17, "night")
    c.box(o + 1, DOOR_TOP, 19, 17, "void")
    c.rect(o + 3, DOOR_TOP + 2, 13, 13, "void")
    c.hline(o + 3, o + 15, DOOR_TOP + 7, "dusk")         # top shelf
    c.hline(o + 3, o + 15, DOOR_TOP + 13, "dusk")        # lower shelf (gloves, key)
    c.rect(o + 5, DOOR_TOP + 4, 2, 3, "wine")             # the lock-up ledger standing on the top shelf
    c.set(o + 7, DOOR_TOP + 4, "rose")
    c.rect(o + 10, DOOR_TOP + 5, 3, 2, "mauve")           # a tin
    c.set(o + 10, DOOR_TOP + 5, "stone")
    c.rect(o + 16, DOOR_TOP + 1, 3, 15, "dusk")           # the iron safe door, open toward the viewer
    c.vline(o + 16, DOOR_TOP + 1, DOOR_TOP + 15, "night")
    c.set(o + 18, DOOR_TOP + 5, "gold"); c.set(o + 18, DOOR_TOP + 11, "gold")
    for by in (DOOR_TOP + 4, DOOR_TOP + 10):              # its two bolts, drawn back, their ends showing
        c.hline(o + 14, o + 15, by, "stone")
        c.set(o + 14, by + 1, "mauve")
    c.hline(o + 3, o + 15, DOOR_TOP + 2, "night")        # the inside's top shadow


def _paste(c: PCanvas, d: PCanvas, x: int, y: int, w: int | None = None) -> None:
    im = d.im if w is None or w == d.w else d.im.resize((max(1, w), d.h), Image.NEAREST)
    for yy in range(im.height):
        for xx in range(im.width):
            px = im.getpixel((xx, yy))
            if px[3] > 0:
                c.px[x + xx, y + yy] = px


def portrait_safe(k: int = 0) -> Image.Image:
    """The contraption, 44 x 31 (the wheel's mount and rod in its left 13 columns, under the door once it is open). k = 0 shut (the portrait door over the safe); k = 1..3 the door swinging back on its
    left hinge (front narrowing, edge-on, back opening flat against the wall); k = 4 open (door flat on the wall to the
    left, the safe's inside showing)."""
    c = PCanvas(CW, CH)
    _bonnet(c)
    _rail(c)
    _mount(c)
    if k == 0:
        _paste(c, _door_front(), CX, DOOR_TOP)
        return c.im
    _recess(c)
    if k == 1:
        _paste(c, _door_front(), CX, DOOR_TOP, 13)        # turning toward the viewer
        c.vline(CX + 12, DOOR_TOP, CH - 1, "void")
    elif k == 2:
        c.rect(CX - 1, DOOR_TOP, 3, 17, "gold")           # edge-on at the hinge
        c.vline(CX - 1, DOOR_TOP, CH - 1, "void"); c.vline(CX + 1, DOOR_TOP, CH - 1, "plum")
    elif k == 3:
        _paste(c, _door_back(), CX - 13, DOOR_TOP, 13)    # its back opening onto the wall
    else:
        _paste(c, _door_back(), CX - 21, DOOR_TOP)
    return c.im


# The door creaking open (PANTRY_WHEEL, Marwan 2026-12-16: "there should be visual feedback of the painting creaking
# open with every turn"): one stage per seated tumbler. The portrait swings on its left hinge, so its latch side comes
# out from the wall a little more each time: the painted front loses columns on the right (it turns away), the door's
# own gilt side shows beside it (1 then 2 px: its thickness), a dark gap opens between that side and the safe's iron
# lip, and the lifted edge throws a shadow on the wall beside the frame (Wick turning the wheel hides most of the door,
# so the read must also show beside him: mn_pantry_safe leaks the safe's light along that edge). The eye's socket
# (door column 8) never moves. mn_pantry_safe lights the gap from inside (above the dark) and
# blows dust off the frame's top on each step.
#   (front columns kept, side px, gap px) for stages 0..6
CREAK = ((21, 0, 0), (20, 1, 0), (19, 1, 1), (18, 2, 1), (17, 2, 2), (16, 2, 3), (15, 2, 4))


def portrait_creak(stage: int) -> Image.Image:
    """The shut contraption with the portrait door ajar by `stage` (0 = flush, as pantry_portrait; 6 = the last stage
    before it swings)."""
    c = PCanvas(CW, CH)
    _bonnet(c)
    _rail(c)
    _mount(c)
    front, side, gap = CREAK[max(0, min(6, stage))]
    d = _door_front()
    for yy in range(d.h):                                 # the front, cut at the turned-away columns
        for xx in range(front):
            px = d.im.getpixel((xx, yy))
            if px[3] > 0:
                c.px[CX + xx, DOOR_TOP + yy] = px
    if side:
        sx = CX + front
        c.vline(sx, DOOR_TOP + 1, CH - 2, "apricot")      # the gilt side catching the lamp
        if side > 1:
            c.vline(sx + 1, DOOR_TOP + 1, CH - 2, "plum")  # and its shaded back edge
        c.vline(sx - 1, DOOR_TOP + 1, CH - 2, "void")     # the front's edge against its side
        c.hline(sx, sx + side - 1, DOOR_TOP, "void"); c.hline(sx, sx + side - 1, CH - 1, "void")
        c.set(sx, DOOR_TOP + 1, "cream")                  # the lifted corner glints
    if stage >= 2:                                        # the lifted latch edge's shadow on the wall beside it
        c.vline(CX + 22, DOOR_TOP + (3 if stage < 4 else 1), CH - 2, "night")
    if gap:
        gx = CX + front + side
        c.rect(gx, DOOR_TOP, gap, 17, "void")             # the dark of the safe behind the door
        c.vline(CX + 20, DOOR_TOP, CH - 1, "night")       # the safe's iron lip on the right
        if gap >= 3:
            c.set(CX + 20, DOOR_TOP + 5, "stone"); c.set(CX + 20, DOOR_TOP + 11, "stone")  # its bolts, drawn back
    return c.im


# The combination wheel (PANTRY_WHEEL, Marwan 2026-12-16: "make the turn wheel still small in size give it its own custom
# animation and more obvious but dont overdo it"): still 9 x 9 in the bonnet's socket, now a valve wheel: a round gilt
# rim lit from the picture lamp (gold upper left, apricot lower right: the light stays put while the wheel turns, so the
# turn reads), three gold spokes on a cream hub, and ONE cream grip on the rim at the end of the first spoke (the handle
# Wick turns). Twelve frames of 30 degrees make one full turn: one turn of the wheel per tumbler (mn_pantry_safe).
_WHEEL_RIM = ("..rrrrr..", ".r.....r.", "r.......r", "r.......r", "r.......r", "r.......r", "r.......r", ".r.....r.",
              "..rrrrr..")
WHEEL_FRAMES = 12


def _wheel_rim_col(x: int, y: int) -> str:
    """The rim's shade at (x, y): lamp-lit upper right (gold: the picture lamp is to the right of the mount), shaded
    lower left (apricot), a void notch at the foot."""
    d = (4 - x) + (y - 4)
    return "gold" if d < 0 else ("apricot" if d > 0 else ("gold" if y < 4 else "apricot"))


def pantry_wheel(f: int) -> Image.Image:
    """Frame f of the wheel's turn (f x 30 degrees clockwise). Spokes are traced from the hub to radius 3 and kept a
    pixel wide; the grip is the rim pixel nearest the first spoke's angle plus that spoke's tip, both cream."""
    c = PCanvas(9, 9)
    for y, row in enumerate(_WHEEL_RIM):
        for x, ch in enumerate(row):
            if ch == "r":
                c.set(x, y, _wheel_rim_col(x, y))
            elif 1 <= x <= 7 and 1 <= y <= 7 and (x - 4) ** 2 + (y - 4) ** 2 <= 10:
                c.set(x, y, "night")                      # the dark bed between the spokes
    a0 = math.radians(30.0 * (f % WHEEL_FRAMES))
    tips: list[tuple[int, int]] = []
    for i in range(3):
        a = a0 + i * 2.0 * math.pi / 3.0
        tx, ty = 4 + round(3.0 * math.sin(a)), 4 - round(3.0 * math.cos(a))
        tips.append((tx, ty))
        for k in range(1, 4):                             # hub -> tip, one pixel a step
            px, py = 4 + round(k * math.sin(a)), 4 - round(k * math.cos(a))
            if (px, py) != (4, 4):
                c.set(px, py, "gold" if k < 3 else "apricot")
    c.set(4, 4, "cream")                                  # the hub
    # the grip: the first spoke's tip and the rim pixel beyond it
    tx, ty = tips[0]
    c.set(tx, ty, "cream")
    rim = [(x, y) for y, row in enumerate(_WHEEL_RIM) for x, ch in enumerate(row) if ch == "r"]
    best = min(rim, key=lambda p: abs((math.atan2(p[0] - 4, -(p[1] - 4)) - a0 + math.pi) % (2.0 * math.pi) - math.pi))
    c.set(best[0], best[1], "cream")
    return c.im


def butler_gloves() -> Image.Image:
    """Clue #1, 11 x 6, sized to the safe's lower shelf: a pair of white gloves folded on a silver salver, spotless, and
    the pantry lock-up book standing beside them."""
    W, H = 11, 6
    c = PCanvas(W, H)
    c.hline(0, 7, 5, "mauve")                              # the salver
    c.hline(1, 6, 4, "stone")
    c.rect(1, 2, 3, 2, "cream")                            # gloves: cuffs and fingers
    c.rect(4, 1, 3, 3, "cream")
    c.hline(4, 6, 1, "ice")
    c.set(3, 3, "stone")
    c.rect(8, 1, 3, 5, "wine")                             # the lock-up book, its ribbon at the last entry
    c.vline(8, 1, 5, "plum")
    c.set(9, 2, "rose")
    c.set(10, 5, "gold")
    return c.im


def pantry_bell() -> Image.Image:
    """The Dusk bell, 11 x 11: a dark bronze servants' bell with an ice crescent cast on its shoulder; its clapper tied."""
    W, H = 11, 11
    c = PCanvas(W, H)
    c.rect(4, 0, 3, 2, "night")                            # crown loop
    c.rect(3, 2, 5, 3, "mauve")
    c.rect(2, 4, 7, 4, "mauve")
    c.rect(1, 7, 9, 2, "stone")
    c.hline(0, 10, 9, "mauve")
    c.vline(7, 3, 8, "plum")                               # shaded flank
    c.vline(8, 5, 8, "plum")
    c.vline(3, 2, 8, "stone")                              # lit flank
    c.set(4, 3, "cream")
    c.set(5, 5, "ice")                                     # the crescent
    c.set(6, 4, "ice")
    c.set(6, 6, "ice")
    c.hline(1, 9, 10, "dusk")
    c.set(5, 10, "cream")                                  # tied clapper peeping out
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def pantry_bracket() -> Image.Image:
    """The bell's sprung wall bracket, 9 x 14: an iron arm off the cupboard wall with a coil spring, the bell's hook at
    its foot (the anchor)."""
    W, H = 9, 14
    c = PCanvas(W, H)
    c.rect(0, 0, 9, 3, "dusk")                             # the wall plate
    c.hline(0, 8, 0, "mauve")
    c.set(1, 1, "gold")
    c.set(7, 1, "gold")
    c.vline(4, 3, 12, "night")                             # the arm
    for y in range(4, 10, 2):                              # the coil spring
        c.hline(3, 5, y, "stone")
    c.set(4, 13, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


# ----------------------------------------------------------------------------------------------- the pantry
def glass_dresser(variant: int = 0) -> Image.Image:
    """Glass-fronted crockery cupboard, 30 x 30: oak carcass, two glazed doors with plates and cups on three shelves,
    a cornice and brass knobs. Variant 1 keeps the silver: a tureen, jugs and a row of gold-rimmed cups."""
    W, H = 30, 30
    c = PCanvas(W, H)
    c.rect(0, 0, W, 3, "plum")                             # cornice
    c.hline(0, W - 1, 0, "wine")
    c.hline(0, W - 1, 2, "night")
    c.rect(1, 3, W - 2, H - 3, "dusk")
    for x0 in (3, 16):
        c.rect(x0, 5, 11, 15, "deep")                      # glazing
        c.box(x0, 5, 11, 15, "plum")
        for sy in (9, 14, 19):
            c.hline(x0 + 1, x0 + 9, sy, "plum")            # shelves
        if variant == 0:
            for (px, py) in ((x0 + 3, 7), (x0 + 7, 7), (x0 + 5, 12), (x0 + 3, 17), (x0 + 8, 17)):
                c.rect(px - 1, py - 1, 3, 2, "stone")      # plates on edge
                c.set(px, py - 1, "cream")
        else:
            c.rect(x0 + 2, 6, 6, 3, "stone")               # a silver tureen, its lid knob
            c.set(x0 + 5, 5, "cream")
            c.hline(x0 + 3, x0 + 6, 6, "ice")
            for px in (x0 + 2, x0 + 6):                    # two jugs
                c.rect(px, 11, 2, 3, "mauve")
                c.set(px, 11, "stone")
            for px in range(x0 + 2, x0 + 10, 3):           # gold-rimmed cups
                c.set(px, 18, "cream")
                c.set(px, 17, "gold")
        c.set(x0 + 1, 6, "ice")                            # glass glint
        c.set(x0 + 2, 6, "sky")
    c.rect(2, 21, W - 4, 7, "plum")                        # cupboard base
    c.vline(W // 2, 21, 27, "night")
    c.set(W // 2 - 2, 24, "gold")
    c.set(W // 2 + 2, 24, "gold")
    c.hline(1, W - 2, 28, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def copper_pans(f: int = 0) -> Image.Image:
    """Copper pans on a wall rail, 22 x 14. Frames 1-3 (motion pass M5): a lamp glint runs across the three pans."""
    W, H = 22, 14
    c = PCanvas(W, H)
    c.hline(0, 21, 1, "night")
    c.hline(0, 21, 0, "mauve")
    for (x, r) in ((3, 3), (10, 4), (18, 3)):
        c.vline(x, 2, 4, "night")                          # hooks and handles
        c.shaded_ellipse(x, 5 + r + 1, r, r, "wine", "coral", "apricot")
        c.set(x - 1, 5 + r, "gold")
    if f > 0:
        x, r = ((3, 3), (10, 4), (18, 3))[(f - 1) % 3]
        c.set(x - 1, 5 + r, "cream")
        c.set(x, 5 + r - 1, "gold")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def bell_board(f: int = 0) -> Image.Image:
    """The servants' bell board, 34 x 14: an oak board with five little sprung bells under gilt room plates; the
    pantry's own plate is empty (its bell hangs in the pantry). Frames 1-4 (motion pass M5): now and then one bell
    shivers on its spring, as if a room upstairs were calling."""
    W, H = 34, 14
    c = PCanvas(W, H)
    c.rect(0, 0, W, 6, "plum")
    c.box(0, 0, W, 6, "night")
    c.hline(1, W - 2, 1, "wine")
    shake = (0, 1, -1, 1, 0)[f % 5]
    for i, x in enumerate(range(3, 33, 6)):
        c.rect(x, 2, 4, 2, "gold" if i != 2 else "night")  # the plates
        c.vline(x + 1, 6, 8, "night")                      # springs
        if i != 2:
            bx = x + (shake if i == 3 else 0)
            c.rect(bx, 9, 3, 3, "apricot")                 # bells
            c.hline(bx - 1, bx + 3, 12, "wine")
            c.set(bx, 9, "gold")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def lamp_table() -> Image.Image:
    """The butler's lamp table, 22 x 16: glass chimneys, a trimmed wick, scissors and an oil can on a scrubbed top."""
    W, H = 22, 16
    c = PCanvas(W, H)
    c.rect(0, 7, W, 3, "plum")                             # top
    c.hline(0, W - 1, 7, "wine")
    c.hline(0, W - 1, 9, "night")
    c.vline(2, 10, 15, "dusk")
    c.vline(19, 10, 15, "dusk")
    c.hline(2, 19, 13, "dusk")
    for x in (3, 7):                                       # chimneys
        c.rect(x, 2, 3, 5, "ice")
        c.vline(x, 2, 6, "sky")
        c.hline(x, x + 2, 1, "cream")
    c.rect(12, 4, 4, 3, "gold")                            # the oil can
    c.set(16, 3, "gold")
    c.line(17, 6, 20, 5, "stone")                          # scissors
    c.set(18, 6, "stone")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def plate_rack() -> Image.Image:
    """Plate rack over the scullery shelf, 24 x 12."""
    W, H = 24, 12
    c = PCanvas(W, H)
    c.rect(0, 9, W, 3, "plum")
    c.hline(0, W - 1, 9, "wine")
    c.hline(0, W - 1, 11, "night")
    for x in range(2, 23, 4):
        c.rect(x, 2, 2, 7, "stone")
        c.vline(x, 2, 8, "cream")
    c.hline(0, W - 1, 4, "dusk")
    c.hline(0, W - 1, 8, "dusk")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def chute_hatch(open_: bool) -> Image.Image:
    """The coal-chute hatch in the servants' passage floor, 32 x 16: two oak leaves on iron strap hinges with a ring
    pull, shut; open, the leaves stand back against the north side and the dark throat of the chute shows, its sheet-iron
    lip worn bright. One house, one door language: a Manor door, not a ward."""
    W, H = 32, 16
    c = PCanvas(W, H)
    c.rect(0, 0, 32, 16, "night")                          # the frame in the floor
    c.hline(0, 31, 0, "mauve")
    if not open_:
        for x0 in (2, 17):
            c.rect(x0, 2, 13, 12, "plum")                  # the oak leaves
            for x in range(x0 + 3, x0 + 13, 3):
                c.vline(x, 2, 13, "dusk")                  # plank seams
            c.hline(x0, x0 + 12, 2, "wine")
            for y in (4, 11):                              # iron straps and their rivets
                c.hline(x0, x0 + 12, y, "night")
                c.set(x0 + 1, y, "stone")
                c.set(x0 + 11, y, "stone")
        c.vline(15, 2, 13, "void")                         # the seam between the leaves
        c.vline(16, 2, 13, "void")
        c.rect(14, 7, 4, 3, "gold")                        # the ring pull
        c.rect(15, 8, 2, 1, "night")
    else:
        c.rect(2, 5, 28, 10, "void")                       # the chute's throat
        c.hline(2, 29, 5, "dusk")
        for x in range(4, 29, 5):
            c.set(x, 7, "night")                           # coal dust down the throat
        c.hline(2, 29, 14, "apricot")                      # the bright worn lip
        for x0 in (2, 17):
            c.rect(x0, 0, 13, 4, "plum")                   # the leaves stood back against the wall
            c.hline(x0, x0 + 12, 0, "wine")
            c.hline(x0, x0 + 12, 2, "night")
    return c.im


def build_pantry() -> list[tuple[str, str, list[PropDef]]]:
    props: list[PropDef] = [
        static_prop("pantry_portrait", portrait_safe(0), anchor=(31, 30), role="landmark", placement="mn_pantry_safe sprite (shut)"),
        PropDef(key="pantry_creak", frames=[portrait_creak(k) for k in range(7)], anchor=(31, 30),
                ms=[100.0] * 7, placement="mn_pantry_safe: the door ajar a step per seated tumbler (code picks the frame)"),
        static_prop("pantry_safe_open", portrait_safe(4), anchor=(31, 30), role="landmark", placement="mn_pantry_safe sprite (open)"),
        PropDef(key="pantry_swing", frames=[portrait_safe(k) for k in (1, 2, 3)], anchor=(31, 30),
                ms=[120.0, 120.0, 120.0], placement="mn_pantry_safe: the door swinging back (code picks the frame)"),
        PropDef(key="pantry_wheel", frames=[pantry_wheel(f) for f in range(WHEEL_FRAMES)], anchor=(4, 4),
                ms=[42.0] * WHEEL_FRAMES, placement="mn_pantry_safe: the combination wheel (code picks the frame)"),
        static_prop("butler_gloves", butler_gloves(), anchor=(5, 5), role="landmark", placement="mn_butler_gloves sprite"),
        static_prop("pantry_bell", pantry_bell(), anchor=(6, 1), role="landmark", placement="mn_pantry_bell sprite (crown)"),
        static_prop("pantry_bracket", pantry_bracket(), anchor=(5, 15), placement="mn_pantry_bell bracket (foot)"),
        static_prop("glass_dresser", glass_dresser(), anchor=(16, 31), placement="cupboard wall"),
        PropDef(key="copper_pans", frames=[copper_pans(i) for i in range(4)], anchor=(12, 15),
                ms=[2200.0, 140.0, 140.0, 140.0], placement="cupboard wall"),
        PropDef(key="bell_board", frames=[bell_board(i) for i in range(5)], anchor=(18, 15),
                ms=[5600.0, 70.0, 70.0, 70.0, 70.0], placement="passage north wall"),
        static_prop("lamp_table", lamp_table(), anchor=(12, 16), placement="passage"),
        static_prop("plate_rack", plate_rack(), anchor=(13, 13), placement="cupboard wall"),
        static_prop("glass_dresser_silver", glass_dresser(1), anchor=(16, 31), placement="cupboard wall"),
        static_prop("chute_hatch_shut", chute_hatch(False), anchor=(16, 8), placement="mn_foyer_door look hatch (shut)"),
        static_prop("chute_hatch_open", chute_hatch(True), anchor=(16, 8), placement="mn_foyer_door look hatch (open)"),
    ]
    return [("manor_pantry", "Pantry Safe", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_pantry():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (300, 40), (61, 44, 92, 255))
            x = 4
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 37 - im.height))
                x += im.width + 3
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "pantry_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
