class_name LxHollowCrawlChain
extends RefCounted
## FINALE3 CRAWL: the lantern's broken chain, still fastened to Wick's wrist, trailing behind him on the floor while he
## crawls. A short rope of links that lie where they fell (the floor holds them) until his pull drags them taut, so the
## chain snakes after him, piles up when he stops and straightens out behind each drag. Drawn link by link on whole
## pixels: flat links (open rings) and edge-on links (bars) alternating, stone over mauve with a dark contact pixel, a
## gold glint that travels down it as it moves, and the snapped link open at the end.

const LINKS: int = 17
const SEG: float = 3.0

var pts: PackedVector2Array = PackedVector2Array()
var _prev: PackedVector2Array = PackedVector2Array()
var moved: float = 0.0 # how far the links have been dragged in all (the glint's clock, the scrape sounds)


## Laid out straight from the wrist `at`, trailing away along `back`.
func reset(at: Vector2, back: Vector2) -> void:
	pts.resize(LINKS)
	_prev.resize(LINKS)
	var b := back.normalized() if back.length() > 0.01 else Vector2.LEFT
	for i: int in LINKS:
		# a loose S on the floor, as if it fell with him
		var p := at + b * SEG * float(i) + b.orthogonal() * sin(float(i) * 0.7) * 2.0
		pts[i] = p
		_prev[i] = p


## One step: the first link follows the wrist; the rest keep still (the floor's friction) except where the one before
## pulls them past a link's length. A little slide after a hard pull (`slide` 0..1).
func step(wrist: Vector2, slide: float = 0.35) -> void:
	if pts.size() != LINKS:
		reset(wrist, Vector2.LEFT)
	var before := pts.duplicate()
	for i: int in range(1, LINKS):
		var v := (pts[i] - _prev[i]) * slide
		pts[i] += v
	pts[0] = wrist
	for _it: int in 4:
		for i: int in range(1, LINKS):
			var d := pts[i] - pts[i - 1]
			var l := d.length()
			if l > SEG:
				pts[i] = pts[i - 1] + d / l * SEG
	for i: int in LINKS:
		moved += pts[i].distance_to(before[i]) / float(LINKS)
	_prev = before


## How hard the chain is pulled now (0 slack .. 1 taut): the drag sound's volume.
func taut() -> float:
	var l := 0.0
	for i: int in range(1, LINKS):
		l += pts[i].distance_to(pts[i - 1])
	return clampf((l / (SEG * float(LINKS - 1)) - 0.6) / 0.4, 0.0, 1.0)


## `lit` (Callable(Vector2) -> float, 0 dark .. 1 lit) dims each link by the light where it lies. `front_y`: only
## links with y > front_y (in front of him) when `front` is true, only the others when false (drawn around his body).
func draw(c: CanvasItem, lit: Callable, front: bool, front_y: float) -> void:
	if pts.size() != LINKS:
		return
	for i: int in range(LINKS - 1, 0, -1):
		var a := pts[i - 1]
		var b := pts[i]
		var m := ((a + b) * 0.5).round()
		if (m.y > front_y) != front:
			continue
		var l := clampf(float(lit.call(m)), 0.0, 1.0)
		if l <= 0.0:
			continue
		var horiz := absf(b.x - a.x) >= absf(b.y - a.y)
		var glint := int(moved / 2.0 + float(i)) % 9 == 0
		if i == LINKS - 1:
			_broken(c, b.round(), b - a, l)
		elif i % 2 == 0:
			_ring(c, m, horiz, l, glint)
		else:
			_bar(c, m, horiz, l, glint)


static func _col(n: String, l: float) -> Color:
	# as dim as he is in the dark (LxHollowCrawlDraw._mod): never lost, brighter in Pip's light
	return Color(LxPalette.color(n) * Color(0.30, 0.26, 0.40).lerp(Color.WHITE, clampf(l, 0.0, 1.0)), 1.0)


## A flat link seen from above: an open 4 x 3 ring (3 x 4 upright), its contact shadow under it.
func _ring(c: CanvasItem, m: Vector2, horiz: bool, l: float, glint: bool) -> void:
	var w := 4.0 if horiz else 3.0
	var h := 3.0 if horiz else 4.0
	var o := m - Vector2(floorf(w * 0.5), floorf(h * 0.5))
	c.draw_rect(Rect2(o + Vector2(0, 1), Vector2(w, h)), _col("void", 1.0)) # contact shadow
	c.draw_rect(Rect2(o, Vector2(w, h)), _col("mauve", l))
	c.draw_rect(Rect2(o, Vector2(w, 1)), _col("gold" if glint else "stone", l))
	c.draw_rect(Rect2(o + Vector2(1, 1), Vector2(w - 2, h - 2)), _col("night", l * 0.6)) # the hole: the floor through it


## An edge-on link: a 3 x 1 bar (1 x 3 upright).
func _bar(c: CanvasItem, m: Vector2, horiz: bool, l: float, glint: bool) -> void:
	var s := Vector2(3, 1) if horiz else Vector2(1, 3)
	var o := m - (Vector2(1, 0) if horiz else Vector2(0, 1))
	c.draw_rect(Rect2(o + Vector2(0, 1), s), _col("void", 1.0))
	c.draw_rect(Rect2(o, s), _col("stone" if not glint else "gold", l))
	c.draw_rect(Rect2(o + (Vector2(1, 0) if horiz else Vector2(0, 1)), Vector2(1, 1)), _col("mauve", l))


## The snapped link at the end: a ring open on the side away from the chain, its torn ends bright.
func _broken(c: CanvasItem, at: Vector2, dir: Vector2, l: float) -> void:
	var away := dir.normalized() if dir.length() > 0.01 else Vector2.LEFT
	var gap := (at + away * 2.0).round()
	for q: Vector2 in [Vector2(-1, -2), Vector2(0, -2), Vector2(1, -2), Vector2(-2, -1), Vector2(2, -1), Vector2(-2, 0),
			Vector2(2, 0), Vector2(-2, 1), Vector2(2, 1), Vector2(-1, 2), Vector2(0, 2), Vector2(1, 2)]:
		var p := at + q
		if p.distance_to(gap) < 1.6:
			continue
		c.draw_rect(Rect2(p + Vector2(0, 1), Vector2.ONE), _col("void", 1.0))
		c.draw_rect(Rect2(p, Vector2.ONE), _col("stone" if q.y < 0 else "mauve", l))
	for q: Vector2 in [gap + away.orthogonal().round(), gap - away.orthogonal().round()]:
		c.draw_rect(Rect2(q, Vector2.ONE), _col("apricot", l))
