class_name LxDeathDraw
extends RefCounted
## D10 DEATHS: draws LxDeathKinds' pieces. Palette colours only (no alpha): a piece fades by stepping down its own
## palette ramp towards the night, then it is gone. Positions snap to whole pixels.

const PAL: Dictionary = LxPalette.PAL
## colour -> the steps it fades through (to the dark)
const RAMP: Dictionary = {
	"cream": ["stone", "mauve", "dusk"], "gold": ["apricot", "coral", "wine", "plum", "dusk"],
	"apricot": ["coral", "wine", "plum", "dusk"], "ice": ["sky", "blue", "deep", "night"], "sky": ["blue", "deep", "night"],
	"stone": ["mauve", "plum", "dusk"], "rose": ["wine", "plum", "dusk"], "coral": ["wine", "plum", "dusk"],
	"mauve": ["plum", "dusk", "night"], "plum": ["dusk", "night"], "wine": ["plum", "dusk"], "blue": ["deep", "night"],
	"deep": ["night"], "dusk": ["night"], "night": ["void"], "lime": ["jade", "teal", "pine"],
}


static func col(name: String) -> Color:
	return PAL.get(name, PAL["cream"]) as Color


## The piece's colour now: its own until `fade` of its life, then down its ramp.
static func faded(p: Dictionary, name: String = "") -> Color:
	var nm: String = name if not name.is_empty() else str(p["c"])
	var k: float = (float(p["t"]) - float(p["t0"])) / maxf(0.01, float(p["life"]))
	var f0: float = float(p["fade"])
	if k <= f0: return col(nm)
	var ramp: Array = RAMP.get(nm, ["dusk"]) as Array
	var i: int = clampi(int(floor((k - f0) / maxf(0.01, 1.0 - f0) * float(ramp.size() + 1))) - 1, -1, ramp.size() - 1)
	return col(nm) if i < 0 else col(str(ramp[i]))


static func piece(cv: CanvasItem, p: Dictionary, off: Vector2) -> void:
	if float(p["t"]) < float(p["t0"]): return
	var at: Vector2 = ((p["p"] as Vector2) + Vector2(0.0, -float(p["h"])) + off).round()
	match str(p["k"]):
		"chunk": _chunk(cv, p, at)
		"mote": cv.draw_rect(Rect2(at, Vector2.ONE * maxf(1.0, float(p["s"]))), faded(p))
		"smoke": cv.draw_rect(Rect2(at, Vector2.ONE * (2.0 if float(p["t"]) < 0.25 else 1.0)), faded(p))
		"ring": _ring(cv, p, at)
		"umbrella": _umbrella(cv, p, at)
		"cap": _cap(cv, p, at)
		"hat": _hat(cv, p, at)
		"pipe": _pipe(cv, p, at)
		"feather": _feather(cv, p, at)
		"glass": _glass(cv, p, at)
		"pin": _pin(cv, p, at)
		"thimble": _thimble(cv, p, at)
		"book": _book(cv, p, at)
		"page": _page(cv, p, at)
		"bar": _bar(cv, p, at)
		"coal": _coal(cv, p, at)
		"flame": _flame(cv, p, at)
		"lampcap": _lampcap(cv, p, at)
		"gear": _gear(cv, p, at)
		"spring": _spring(cv, p, at)
		"key": _key(cv, p, at)
		"face": _face(cv, p, at)
		"candle": _candle(cv, p, at)
		"plate": _plate(cv, p, at)
		"puddle": _puddle(cv, p, at)
		"anim": _anim(cv, p, at)


## A line of `n` px from `at` along `ang` with a lighter tip pixel.
static func _stroke(cv: CanvasItem, at: Vector2, ang: float, n: float, c: Color, tip: Color) -> void:
	var d := Vector2.from_angle(ang)
	for i: int in int(n):
		var q: Vector2 = (at + d * (float(i) - n * 0.5)).round()
		cv.draw_rect(Rect2(q, Vector2.ONE), tip if i == int(n) - 1 else c)


## A feather: a 2 px wide quill of its colour with a pale edge, turning as it drifts.
static func _feather(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var d := Vector2.from_angle(snappedf(float(p["r"]), PI * 0.25))
	var n := d.orthogonal()
	var s: float = float(p["s"])
	cv.draw_line((at - d * s * 0.5).round(), (at + d * s * 0.5).round(), faded(p), 1.0)
	cv.draw_line((at - d * s * 0.4 + n).round(), (at + d * s * 0.3 + n).round(), faded(p, "cream") if str(p["c"]) == "stone" else faded(p, "stone"), 1.0)


static func _chunk(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var src: Rect2 = p["src"] as Rect2
	var r: float = snappedf(float(p["r"]), PI * 0.5) # quarter turns only: rotated pixel art stays pixel art
	cv.draw_set_transform(at, r, Vector2(float(p["sx"]), 1.0))
	cv.draw_texture_rect_region(p["tex"] as Texture2D, Rect2((-src.size * 0.5).round(), src.size), src)
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _ring(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var k: float = clampf((float(p["t"]) - float(p["t0"])) / float(p["life"]), 0.0, 1.0)
	var r: float = roundf(lerpf(float(p.get("s0", 2.0)), float(p["s"]), 1.0 - pow(1.0 - k, 2.0)))
	cv.draw_arc(at, r, 0.0, TAU, maxi(12, int(r * 2.0)), faded(p), 1.0)


## The Doorman's black umbrella: open canopy that folds shut over `fold_s`, then lies furled.
static func _umbrella(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var t: float = float(p["t"]) - float(p["t0"])
	var fold: float = clampf(t / float(p.get("fold_s", 0.4)), 0.0, 1.0)
	var ang: float = float(p["r"]) - PI * 0.5 # the shaft's direction (up when r = 0)
	var d := Vector2.from_angle(ang)
	var n := d.orthogonal()
	var body: Color = faded(p)
	var rib: Color = faded(p, "mauve")
	var edge: Color = faded(p, "stone")
	var k: float = float(p["s"]) / 16.0
	var tip: Vector2 = at + d * 8.0 * k
	var base: Vector2 = at - d * 1.0 * k
	var half: float = lerpf(9.0 * k, 2.0, fold * fold)
	var bulge: float = lerpf(4.0 * k, 0.0, fold) # the open dome's curve
	var poly := PackedVector2Array([tip.round()])
	var nrim: int = 7 if fold < 0.7 else 2 # furled: a plain spindle (no degenerate scallops)
	for i: int in nrim: # the canopy's rim, scalloped between its ribs
		var u: float = -1.0 + 2.0 * float(i) / float(nrim - 1)
		var dome: float = (1.0 - u * u) * bulge
		poly.append((base + n * half * u + d * (dome * 0.5 - (1.0 if i % 2 == 1 and fold < 0.5 else 0.0))).round())
	cv.draw_colored_polygon(poly, body)
	for i: int in range(1, poly.size(), 2): cv.draw_line(poly[0], poly[i], rib, 1.0) # ribs
	for i: int in range(1, poly.size() - 1): cv.draw_line(poly[i], poly[i + 1], edge if fold < 0.7 else rib, 1.0) # a bone-pale lit rim
	cv.draw_line(poly[0], poly[1], edge, 1.0)
	cv.draw_rect(Rect2((tip + d).round(), Vector2.ONE), edge)
	var hd: Vector2 = at - d * 8.0 * k
	cv.draw_line(base.round(), hd.round(), faded(p, "stone"), 1.0) # the shaft, 2 px: it reads lying in the dark
	cv.draw_line((base + n).round(), (hd + n).round(), faded(p, "mauve"), 1.0)
	cv.draw_rect(Rect2((hd + n).round() - Vector2.ONE * 0.0, Vector2(2.0, 2.0)), faded(p, "gold")) # the crook


static func _cap(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var w: float = float(p["s"])
	var r: Rect2 = Rect2(at + Vector2(-floorf(w * 0.5), -3.0), Vector2(w, 4.0))
	cv.draw_rect(r, faded(p))
	cv.draw_rect(Rect2(r.position + Vector2(0.0, 3.0), Vector2(w, 1.0)), faded(p, "gold"))
	cv.draw_rect(Rect2(r.position + Vector2(1.0, 0.0), Vector2(w - 3.0, 1.0)), faded(p, "rose"))


## The tin footman's top hat: a crown with a lit side and a pale brim.
static func _hat(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var lie: bool = bool(p["rest"]) and absf(float(p.get("lie", 0.0))) > 0.5
	if lie: # on its side
		cv.draw_rect(Rect2(at + Vector2(-3.0, -4.0), Vector2(6.0, 4.0)), faded(p))
		cv.draw_rect(Rect2(at + Vector2(-3.0, -4.0), Vector2(6.0, 1.0)), faded(p, "stone"))
		cv.draw_rect(Rect2(at + Vector2(3.0, -6.0), Vector2(1.0, 7.0)), faded(p, "cream"))
		return
	cv.draw_rect(Rect2(at + Vector2(-2.0, -6.0), Vector2(5.0, 5.0)), faded(p))
	cv.draw_rect(Rect2(at + Vector2(-2.0, -6.0), Vector2(1.0, 5.0)), faded(p, "stone"))
	cv.draw_rect(Rect2(at + Vector2(-2.0, -3.0), Vector2(5.0, 1.0)), faded(p, "gold"))
	cv.draw_rect(Rect2(at + Vector2(-4.0, -1.0), Vector2(9.0, 1.0)), faded(p, "cream"))


static func _pipe(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var d := Vector2.from_angle(float(p["r"]))
	var s: float = float(p["s"])
	cv.draw_line((at - d * s * 0.6).round(), (at + d * s * 0.25).round(), faded(p, "stone"), 1.0)
	cv.draw_line((at - d * s * 0.6 + Vector2(0.0, 1.0)).round(), (at + d * s * 0.25 + Vector2(0.0, 1.0)).round(), faded(p, "mauve"), 1.0)
	var bowl: Vector2 = (at + d * s * 0.35).round()
	cv.draw_rect(Rect2(bowl + Vector2(-2.0, -3.0), Vector2(4.0, 4.0)), faded(p, "wine"))
	var k: float = (float(p["t"]) - float(p["t0"])) / float(p["life"])
	var ember: Array = ["gold", "apricot", "coral", "wine"]
	var ei: int = clampi(int(k * 4.0), 0, 3)
	cv.draw_rect(Rect2(bowl + Vector2(-1.0, -3.0), Vector2(2.0, 2.0)), col(str(ember[ei])))


static func _glass(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var s: float = float(p["s"])
	var d := Vector2.from_angle(snappedf(float(p["r"]), PI * 0.25))
	var n := d.orthogonal()
	var poly := PackedVector2Array([(at + d * s).round(), (at - d * s * 0.5 + n * s * 0.5).round(), (at - d * s * 0.5 - n * s * 0.4).round()])
	cv.draw_colored_polygon(poly, faded(p))
	if s >= 5.0: cv.draw_line(poly[0], poly[1], faded(p, "cream"), 1.0)
	var glint: bool = bool(p.get("glint", false)) and int((float(p["t"]) + float(p["ph"])) * 7.0) % 3 == 0
	cv.draw_rect(Rect2(poly[0], Vector2.ONE), faded(p, "cream") if glint else faded(p, "sky"))


static func _pin(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var ang: float = float(p["r"])
	var d := Vector2.from_angle(ang)
	if bool(p["rest"]): # stuck in the floor: leaning out of it, the point buried
		d = Vector2(signf(d.x) if absf(d.x) > 0.01 else 1.0, -2.2).normalized()
	var s: float = float(p["s"])
	var foot: Vector2 = at
	var head: Vector2 = (at + d * s).round() if bool(p["rest"]) else (at + d * s * 0.5).round()
	if not bool(p["rest"]): foot = (at - d * s * 0.5).round()
	cv.draw_line(foot, head, faded(p, "stone"), 1.0)
	cv.draw_rect(Rect2(head - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), faded(p))
	cv.draw_rect(Rect2(head - Vector2(1.0, 1.0), Vector2.ONE), faded(p, "cream"))


static func _thimble(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	cv.draw_rect(Rect2(at + Vector2(-1.0, -2.0), Vector2(3.0, 3.0)), faded(p))
	cv.draw_rect(Rect2(at + Vector2(-1.0, -2.0), Vector2(1.0, 1.0)), faded(p, "cream"))


static func _book(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var t: float = float(p["t"]) - float(p["t0"])
	var open: bool = t < 0.5 and not bool(p["rest"])
	if open: # flung open: two pages over the cover
		cv.draw_rect(Rect2(at + Vector2(-4.0, -3.0), Vector2(9.0, 5.0)), faded(p))
		cv.draw_rect(Rect2(at + Vector2(-3.0, -3.0), Vector2(3.0, 4.0)), faded(p, "cream"))
		cv.draw_rect(Rect2(at + Vector2(1.0, -3.0), Vector2(3.0, 4.0)), faded(p, "cream"))
		cv.draw_rect(Rect2(at + Vector2(0.0, -3.0), Vector2(1.0, 4.0)), faded(p, "gold"))
	else: # shut, lying
		cv.draw_rect(Rect2(at + Vector2(-3.0, -2.0), Vector2(7.0, 4.0)), faded(p))
		cv.draw_rect(Rect2(at + Vector2(-3.0, -2.0), Vector2(1.0, 4.0)), faded(p, "gold"))
		cv.draw_rect(Rect2(at + Vector2(-2.0, 1.0), Vector2(6.0, 1.0)), faded(p, "stone"))


static func _page(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var flip: float = sin((float(p["t"]) + float(p["ph"])) * 9.0)
	var rest: bool = bool(p["rest"]) or float(p["h"]) <= 0.1
	var w: float = 4.0 if rest else maxf(1.0, roundf(absf(flip) * 4.0))
	var face: String = "cream" if (flip >= 0.0 or rest) else "stone"
	var sway: float = 0.0 if rest else roundf(sin((float(p["t"]) + float(p["ph"])) * 4.0) * 2.0)
	var r := Rect2(at + Vector2(-w * 0.5 + sway, -3.0).round(), Vector2(w, 5.0))
	cv.draw_rect(r, faded(p, face))
	if w >= 3.0: # two lines of print
		cv.draw_rect(Rect2(r.position + Vector2(1.0, 1.0), Vector2(w - 2.0, 1.0)), faded(p, "mauve"))
		cv.draw_rect(Rect2(r.position + Vector2(1.0, 3.0), Vector2(w - 2.0, 1.0)), faded(p, "mauve"))


static func _bar(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var d := Vector2.from_angle(snappedf(float(p["r"]), PI * 0.125))
	var s: float = float(p["s"])
	var a: Vector2 = (at - d * s * 0.5).round()
	var b: Vector2 = (at + d * s * 0.5).round()
	cv.draw_line(a, b, faded(p), 1.0)
	if p.has("lit"): cv.draw_line((a + Vector2(0.0, -1.0)), (b + Vector2(0.0, -1.0)), faded(p, str(p["lit"])), 1.0) # a lit top edge
	cv.draw_rect(Rect2(b, Vector2.ONE), faded(p, str(p.get("edge", "mauve"))))


## A coal: hot gold when it drops, cooling down the ramp over its life (its "heat" head start for a cold dog).
static func _coal(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var k: float = clampf((float(p["t"]) - float(p["t0"])) / float(p["life"]) + float(p.get("heat", 0.0)), 0.0, 1.0)
	var steps: Array = ["gold", "apricot", "coral", "wine", "plum", "dusk"]
	var i: int = clampi(int(k * float(steps.size())), 0, steps.size() - 1)
	var s: float = float(p["s"])
	cv.draw_rect(Rect2(at + Vector2(-1.0, -s + 1.0), Vector2(s, s)), col(str(steps[i])))
	if i <= 1: cv.draw_rect(Rect2(at + Vector2(-1.0, -s + 1.0), Vector2.ONE), col("cream"))


static func _flame(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var k: float = (float(p["t"]) - float(p["t0"])) / float(p["life"])
	var s: float = float(p["s"])
	if k < 0.4: # one flare
		cv.draw_rect(Rect2(at + Vector2(-floorf(s * 0.5), -s - 1.0), Vector2(s, s + 2.0)), col("gold"))
		cv.draw_rect(Rect2(at + Vector2(-floorf(s * 0.25), -s), Vector2(maxf(2.0, s * 0.5), s)), col("cream"))
	elif k < 0.75: # guttering
		cv.draw_rect(Rect2(at + Vector2(-1.0, -3.0), Vector2(2.0, 3.0)), col("apricot"))
	else:
		cv.draw_rect(Rect2(at + Vector2(0.0, -2.0), Vector2(1.0, 2.0)), col("coral"))


static func _lampcap(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var d := Vector2.from_angle(snappedf(float(p["r"]), PI * 0.25) - PI * 0.5)
	var n := d.orthogonal()
	var k: float = float(p["s"]) / 6.0
	var poly := PackedVector2Array([(at + d * 4.0 * k - n * 1.5 * k).round(), (at + d * 4.0 * k + n * 1.5 * k).round(), (at - d * 2.0 * k + n * 3.5 * k).round(), (at - d * 2.0 * k - n * 3.5 * k).round()])
	cv.draw_colored_polygon(poly, faded(p))
	cv.draw_line(poly[2], poly[3], faded(p, "stone"), 1.0) # the empty rim, no glass, no light
	cv.draw_line(poly[0], poly[3], faded(p, "mauve"), 1.0)
	cv.draw_rect(Rect2((at + d * 5.0 * k).round(), Vector2(2.0, 2.0)), faded(p, "gold") if float(p["t"]) - float(p["t0"]) < 0.12 else faded(p, "dusk"))


static func _gear(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var r: float = float(p["s"])
	var c: Color = faded(p)
	cv.draw_circle(at, r, c)
	for i: int in 6:
		var a: float = float(p["r"]) + TAU * float(i) / 6.0
		cv.draw_rect(Rect2((at + Vector2.from_angle(a) * (r + 0.6)).round(), Vector2.ONE), c)
	cv.draw_rect(Rect2(at, Vector2.ONE), faded(p, "night"))


static func _spring(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var d := Vector2.from_angle(snappedf(float(p["r"]), PI * 0.25) - PI * 0.5)
	var n := d.orthogonal()
	var s: float = float(p["s"])
	var prev: Vector2 = (at - d * s * 0.5).round()
	for i: int in int(s):
		var q: Vector2 = (at - d * s * 0.5 + d * float(i + 1) + n * (1.0 if i % 2 == 0 else -1.0)).round()
		cv.draw_line(prev, q, faded(p), 1.0)
		prev = q


static func _key(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var d := Vector2.from_angle(snappedf(float(p["r"]), PI * 0.25))
	var n := d.orthogonal()
	var c: Color = faded(p)
	var k: float = float(p["s"]) / 5.0
	cv.draw_line((at - d * 1.0 * k).round(), (at + d * 3.0 * k).round(), c, 1.0)
	cv.draw_line((at - d * 1.0 * k + n).round(), (at + d * 3.0 * k + n).round(), faded(p, "apricot"), 1.0)
	for e: Vector2 in [at - d * 2.0 * k + n * 1.5 * k, at - d * 2.0 * k - n * 1.5 * k]: # the bow's two wings
		cv.draw_rect(Rect2(e.round() - Vector2.ONE, Vector2(2.0, 2.0) * maxf(1.0, roundf(k))), c)
	cv.draw_rect(Rect2((at + d * 3.0 * k).round(), Vector2.ONE), faded(p, "cream"))


static func _face(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	cv.draw_circle(at, 3.5, faded(p, "stone"))
	cv.draw_circle(at, 2.5, faded(p))
	var t: float = float(p["t"]) - float(p["t0"])
	var spin: float = t * (14.0 * maxf(0.0, 1.0 - t / 1.2)) # the hands race, then stop
	cv.draw_line(at, (at + Vector2.from_angle(spin - PI * 0.5) * 2.0).round(), faded(p, "plum"), 1.0)
	cv.draw_line(at, (at + Vector2.from_angle(spin * 0.3) * 1.5).round(), faded(p, "plum"), 1.0)


static func _candle(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var d := Vector2.from_angle(float(p["r"]) - PI * 0.5) if not bool(p["rest"]) else Vector2.from_angle(float(p["lie"]) - PI * 0.5)
	var s: float = float(p["s"])
	for i: int in int(s):
		cv.draw_rect(Rect2((at + d * float(i)).round(), Vector2(2.0, 1.0) if absf(d.y) > 0.7 else Vector2(1.0, 2.0)), faded(p))
	cv.draw_rect(Rect2((at + d * 1.0).round() + Vector2(2.0, 0.0), Vector2.ONE), faded(p, "stone")) # a wax drip
	if bool(p.get("lit", false)):
		var fp: Vector2 = (at + d * (s + 1.0)).round()
		cv.draw_rect(Rect2(fp + Vector2(0.0, -1.0), Vector2(1.0, 2.0)), col("gold"))
		cv.draw_rect(Rect2(fp, Vector2.ONE), col("cream"))


static func _plate(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var s: float = float(p["s"])
	cv.draw_rect(Rect2(at + Vector2(-floorf(s * 0.5), -floorf(s * 0.4)), Vector2(s, maxf(2.0, s - 1.0))), faded(p))
	cv.draw_rect(Rect2(at + Vector2(-floorf(s * 0.5), -floorf(s * 0.4)), Vector2(s, 1.0)), faded(p, "cream"))


## Wax spreading out from where the waltzer melted, then setting: a flat oval with a sheen line.
static func _puddle(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var k: float = clampf((float(p["t"]) - float(p["t0"])) / 0.5, 0.0, 1.0)
	var rx: float = roundf(lerpf(3.0, float(p["s"]), 1.0 - pow(1.0 - k, 2.0)))
	var ry: float = maxf(1.0, roundf(rx * 0.32))
	var pts := PackedVector2Array()
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0
		pts.append((at + Vector2(cos(a) * rx, sin(a) * ry)).round())
	cv.draw_colored_polygon(pts, faded(p))
	cv.draw_line((at + Vector2(-rx * 0.5, -ry * 0.4)).round(), (at + Vector2(rx * 0.2, -ry * 0.4)).round(), faded(p, "cream"), 1.0)


static func _anim(cv: CanvasItem, p: Dictionary, at: Vector2) -> void:
	var sh: LxSpriteSheet = p["sheet"] as LxSpriteSheet
	if sh != null: sh.draw_actor(cv, at, str(p["anim"]), p["face"] as Vector2, float(p["t"]) - float(p["t0"]))
