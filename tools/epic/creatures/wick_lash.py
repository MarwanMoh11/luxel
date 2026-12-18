"""Wick's chain combat rows, built by wick_chain.py. All coordinates in the 44x40 cell.
Head, scarf, moth wings and eyes are Wick's originals. Pose them separately over
planted boots. A bent elbow drives the gold cuff. Emit is the centre of that grip,
not the end of the chain (all loose iron, even at rest, lives in fists_chain.gd).
"""
import wick_fists as wf
from PIL import Image

# Duration, lean, crouch, jump, stride, antenna lag, grip by view (side / down / up).
# Grip positions are screen-relative to the feet before jump. A winds high and
# cuts down, B takes the same momentum back up, C leaves the floor and slams.
REST = ((9, -8), (-9, -6), (9, -7))
LOW = ((11, -4), (-6, -3), (9, -8))
HIGH = ((10, -17), (-12, -11), (9, -17))
EXTEND = ((15, -9), (-1, -3), (6, -19))
ROWS = {
    'chain_idle': [
        (180, 0, 0, 0, 0, 0, REST), (160, 0, 0, 0, 0, 1, ((9,-9),(-9,-7),(9,-8))),
        (160, 1, 0, 0, 0, 1, ((10,-9),(-10,-7),(10,-8))),
        (180, 1, 1, 0, 0, 0, ((10,-8),(-10,-6),(10,-7))),
        (170, 0, 1, 0, 0, -1, ((9,-7),(-9,-5),(9,-6))),
        (90, 0, 0, 0, 0, -1, REST), (170, 0, 0, 0, 0, 0, REST)],
    'chain_walk': [
        (60, 2, 2, 0, -3, 0, ((8,-6),(-9,-5),(9,-7))),
        (45, 3, 0, 1, -1, -2, ((7,-8),(-10,-6),(8,-8))),
        (50, 2, 0, 3, 1, -3, ((6,-9),(-11,-8),(8,-10))),
        (55, 1, 0, 4, 3, -2, ((7,-9),(-10,-7),(9,-9))),
        (55, 1, 0, 3, 4, -1, ((9,-9),(-9,-6),(10,-8))),
        (50, 1, 0, 1, 3, 0, ((11,-8),(-8,-5),(11,-7))),
        (55, 2, 2, 0, 1, 1, ((11,-6),(-8,-4),(11,-6))),
        (50, 2, 1, 0, -1, 0, REST)],
    'lash_a': [
        (28, -1, 1, 0, -1, 1, ((6,-10),(-11,-8),(10,-9))),
        (32, -3, 1, 0, -2, 2, ((4,-15),(-13,-13),(12,-14))),
        (32, 1, 0, 1, 1, -2, HIGH), (34, 4, 0, 0, 4, -4, EXTEND),
        (34, 4, 2, 0, 4, -2, ((14,-5),(4,-3),(1,-18))),
        (45, 3, 2, 0, 3, 0, LOW), (45, 1, 1, 0, 2, 2, LOW), (60, 0, 0, 0, 0, 1, REST)],
    'lash_b': [
        (24, 2, 2, 0, 2, 1, LOW), (26, 0, 3, 0, 2, 1, ((7,-3),(-2,-2),(12,-8))),
        (32, 3, 2, 0, 3, -2, ((14,-4),(9,-4),(-9,-11))),
        (34, 4, 0, 1, 4, -3, EXTEND), (34, 2, 0, 3, 2, -2, HIGH),
        (42, -1, 0, 2, 0, 2, ((8,-18),(-11,-10),(11,-14))),
        (48, -1, 1, 0, 0, 2, ((9,-12),(-10,-8),(10,-10))), (60, 0, 0, 0, 0, 0, REST)],
    'lash_c': [
        (65, -2, 3, 0, -3, 2, ((6,-9),(-11,-7),(12,-10))),
        (55, -3, 1, 1, -1, 3, ((-7,-15),(-13,-14),(11,-16))),
        (50, -2, 0, 4, 1, 1, ((-9,-19),(-10,-18),(8,-21))),
        (36, 1, 0, 5, 3, -4, HIGH), (37, 5, 0, 2, 5, -4, EXTEND),
        (37, 5, 3, 0, 5, -3, ((15,-3),(-1,-2),(6,-18))),
        (75, 5, 4, 0, 5, -1, ((14,-2),(0,-2),(7,-16))),
        (65, 4, 3, 0, 4, 1, LOW), (90, 2, 2, 0, 2, 2, ((10,-5),(-7,-4),(10,-9))),
        (90, 0, 0, 0, 0, 1, REST)],
    'wrap': [
        (35, -1, 2, 0, -2, 1, ((5,-7),(-11,-7),(11,-8))),
        (35, -4, 1, 0, -3, 3, ((-9,-9),(-14,-10),(14,-12))),
        (36, 1, 0, 1, 1, -2, ((10,-13),(-9,-8),(11,-14))),
        (52, 5, 0, 1, 5, -4, ((17,-10),(-2,-3),(6,-20))),
        (58, 5, 1, 0, 5, -3, EXTEND), (54, 4, 1, 0, 5, -2, EXTEND),
        (60, 2, 2, 0, 4, 0, LOW), (62, -3, 1, 0, 2, 3, ((5,-10),(-9,-9),(9,-12))),
        (58, -1, 0, 0, 1, 2, ((8,-12),(-10,-9),(10,-11))), (60, 0, 0, 0, 0, 0, REST)],
    'yank': [
        (35, 4, 1, 0, 4, -2, EXTEND), (50, 1, 2, 0, 3, 0, LOW),
        (55, -3, 3, 0, 3, 3, ((5,-6),(-7,-5),(11,-9))),
        (60, -5, 1, 0, 4, 4, ((2,-9),(-11,-8),(11,-12))),
        (36, 5, 0, 2, 5, -5, ((15,-11),(-2,-4),(6,-20))),
        (44, 5, 1, 0, 5, -3, EXTEND), (60, 4, 2, 0, 4, -1, LOW),
        (70, 2, 2, 0, 3, 0, ((10,-5),(-7,-5),(9,-9))),
        (80, 0, 1, 0, 1, 1, REST), (90, 0, 0, 0, 0, 0, REST)],
}
# Upper and lower grips split the chain into a crossbar. Both ends follow the
# hands during the snap. The span is mirrored by the game for the left view.
GUARD = ((11,-16),(-9,-5),(9,-19))
BRACE = ((9,-14),(-8,-4),(8,-17))
PUSH = ((14,-17),(-11,-3),(11,-20))
ROWS['parry'] = [
    (34, 1, 2, 0, 1, -1, ((9,-10),(-8,-6),(9,-11))),
    (50, -1, 2, 0, 3, 2, BRACE), (96, 0, 2, 0, 3, 0, GUARD),
    (58, 1, 2, 0, 3, -1, BRACE), (72, 1, 1, 0, 1, 0, LOW), (90, 0, 0, 0, 0, 1, REST)]
ROWS['parry_snap'] = [
    (42, -4, 3, 0, 4, 3, BRACE), (43, 2, 0, 1, 4, -2, GUARD),
    (55, 4, 0, 1, 5, -4, PUSH), (55, 2, 1, 0, 4, -2, HIGH),
    (65, 1, 2, 0, 2, 0, LOW), (60, 0, 0, 0, 0, 1, REST)]


def stamp(dst, src, box, dx, dy):
    piece = src.crop(box)
    dst.alpha_composite(piece, (box[0] + dx, box[1] + dy))


def ink(dst, pixels):
    for x, y in pixels:
        for p in ((x-1,y), (x+1,y), (x,y-1), (x,y+1)):
            if not wf.opaque(dst, *p):
                dst.putpixel(p, wf.rgba('night'))
    for p, tone in pixels.items():
        dst.putpixel(p, wf.rgba(tone))


def sleeve(dst, shoulder, palm, side, near):
    # Elbow down and trailing the wrist, then a cuff, then the lit knuckle.
    sx, sy = shoulder
    x, y = palm
    bend = (round((sx+x)*.5) - side, round((sy+y)*.5) + (1 if abs(y-sy) > 6 else 2))
    path = wf._line(sx, sy, *bend)[:-1] + wf._line(*bend, x, y)
    px = {}
    for j, (a,b) in enumerate(path):
        px[a,b+1] = 'plum' if near else 'dusk'
        px[a,b] = 'wine' if near else 'plum'
        if j == len(path)-3:
            px[a,b] = 'apricot' if near else 'stone'
    for dx, dy, tone in ((-1,0,'rose'),(0,-1,'cream'),(1,-1,'gold'),(0,0,'apricot'),
                         (1,0,'rose'),(0,1,'wine'),(1,1,'plum')):
        px[x+dx,y+dy] = tone if near else {'cream':'stone','gold':'mauve','apricot':'wine'}.get(tone,tone)
    ink(dst, px)


def pose(base, d, name, i, step):
    _, lean, down, jump, stride, lag, grips = step
    side = d == 'side'
    front = d == 'front'
    dx = lean if side else round(lean*.32) * (1 if front else -1)
    torso = round(dx*.55)
    head_y = down - jump
    coat_y = min(1, down) - jump
    x,y = grips[0 if side else (1 if front else 2)]
    hand = (22+x, 36+y-jump)
    guard = name in ('parry', 'parry_snap') and i < (4 if name == 'parry' else 3)
    if guard:
        off = (hand[0]-1,hand[1]+10) if side else (44-hand[0],hand[1])
    elif side:
        off = (17 + torso - max(lean,0), 29 + coat_y + min(1,stride))
    else:
        off = (32+torso, 30+coat_y-min(3,stride)) if front else (12+torso, 28+coat_y+min(3,stride))
    out = Image.new('RGBA', base.size)
    for k in (-1, 1):
        toe = 22 + k*(3 + abs(stride)) if side else 22 + 4*k
        lift = 2 if jump and k*stride < 0 else 0
        py = 35-jump-lift if side else 35-jump-max(0,k*stride//2)
        foot = {(toe,py):'plum', (toe+1,py):'mauve', (toe,py-1):'dusk', (toe-1,py-1):'plum'}
        for a,b in wf._line(22 + 2*k,32+coat_y,toe,py-1):
            foot[a,b] = 'dusk'
        ink(out, foot)
    far_sh = (22 + torso if side else (28 if front else 16)+torso, 28+coat_y)
    sleeve(out, far_sh, off, -1, False)
    near_sh = (24+torso if side else (16 if front else 28)+torso, 28+coat_y)
    far_grip = (side and x < 0) or d == 'back'
    if far_grip:
        sleeve(out, near_sh, hand, 1, True)
    # Wing hems drag one beat behind. The roots and collar stay joined.
    stamp(out, base, (9,28,34,35), torso, coat_y)
    stamp(out, base, (10,26,34,29), torso, coat_y)
    if down >= 2:
        stamp(out, base, (11,26,33,29), dx, head_y)
    stamp(out, base, (10,18,33,26), dx, head_y)
    for row in range(13,18):
        stamp(out, base, (9,row,35,row+1), dx + round(lag*(18-row)/5), head_y)
    if name == 'chain_idle' and i == 5 and d != 'back':
        for xx in ([25,26] if side else [19,20,25,26]):
            for yy in [22,23,24]:
                if out.getpixel((xx,yy)) in (wf.rgba('night'), wf.rgba('ice')):
                    out.putpixel((xx,yy),wf.rgba('night' if yy == 24 else 'stone'))
    if guard and d != 'back':
        sleeve(out, far_sh, off, -1, False)
    if not far_grip:
        sleeve(out, near_sh, hand, 1, True)
    return out, [hand[0]-22,hand[1]-36]


def rows(base, d):
    result = {}
    for name, steps in ROWS.items():
        frames, emit = zip(*(pose(base, d, name, i, step) for i,step in enumerate(steps)))
        result[name] = (frames, [s[0] for s in steps], name.startswith('chain_'), emit)
    return result
