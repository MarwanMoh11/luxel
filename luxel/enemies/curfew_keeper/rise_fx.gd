extends Node2D
## KEEPRISE (docs/fullgame/compete/work/CUT_KEEPRISE.md): the pool of tar the Curfew Keeper rises out of in the Curfew
## Bell cutscene. Two of these run together, driven by the same clock `t` (seconds since the pool began):
##   under: a child of the Keeper drawn behind his sprite (show_behind_parent): the black pool, its ink tendrils and the
##          wet sheen, in the world under the night (the darkness dims it like the floor)
##   over:  on the scene's layer above the night: the rim, the ripples each surge sends out and the ground's light
##          being drawn in (pale specks crawling into the pool), so the rise reads at 1x on a dark forecourt.
## The sprite (anim `rise`, tools/epic/creatures/curfew_keeper.py) carries the tar on his body and the collar.
## Palette colours only; flash_reduced keeps fewer specks and no shimmer.

const SPREAD_S: float = 0.6   # the pool spreads from nothing
const RISE_S: float = 3.19    # he climbs out of it (KEEPFIX2: the sprite's `climb`, 22 frames, 3190 ms; `rise` was 2.59)
const SHRINK_S: float = 0.45  # it draws back under his feet
const FADE_S: float = 0.5     # and is gone
const R: float = 26.0         # full pool half-width (px); its height is R * FLAT
const R_FEET: float = 10.0
const FLAT: float = 0.36
const TENDRILS: int = 7
const SPECKS: int = 14
const BODY_HALF: float = 10.0 # over the pool's back half, the over layer leaves his body's column alone
# KEEPFIX2: where the climb's claws hit the rim (s into the climb, which claw) and when he heaves on them; the claws'
# rim spots per facing match tools/epic/creatures/curfew_keeper_climb.py RIM (side faces right)
const SLAPS: Array = [[0.42, 0], [0.78, 1]]
const HEAVES: Array = [[1.04, 1.26], [1.80, 2.04]]
const CLAWS: Dictionary = {"side": [Vector2(31.0, 1.0), Vector2(35.0, -2.0)], "front": [Vector2(-14.0, 10.0), Vector2(14.0, 10.0)],
	"back": [Vector2(14.0, -9.0), Vector2(-14.0, -9.0)]}
const GRIPS: Array = [[0.42, 2.37], [0.78, 2.22]] # s into the climb each claw is on the rim (near, far)

var over: bool = false
var keeper: Node = null # KEEPFIX2: whose facing places the claws (the over layer isn't his child)
var t: float = -1.0


static func total() -> float:
	return SPREAD_S + RISE_S + SHRINK_S + FADE_S


static func rise_start() -> float:
	return SPREAD_S


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not over:
		show_behind_parent = true


func _c(k: String, a: float = 1.0) -> Color:
	return Color(LxPalette.color(k), a)


## Pool half-width now.
func radius() -> float:
	if t < 0.0:
		return 0.0
	if t < SPREAD_S:
		var u: float = t / SPREAD_S
		return R * (1.0 - pow(1.0 - u, 3.0))
	if t < SPREAD_S + RISE_S:
		return R + sin((t - SPREAD_S) * 9.0) * 0.8 # it heaves as he comes up
	var s: float = t - SPREAD_S - RISE_S
	if s < SHRINK_S:
		return lerpf(R, R_FEET, smoothstep(0.0, 1.0, s / SHRINK_S))
	return R_FEET


func alpha() -> float:
	var s: float = t - SPREAD_S - RISE_S - SHRINK_S
	return 1.0 if s < 0.0 else clampf(1.0 - s / FADE_S, 0.0, 1.0)


func _draw() -> void:
	if t < 0.0 or t > total():
		return
	if over:
		_draw_over()
	else:
		_draw_under()


func _ell(rx: float, ry: float, col: Color) -> void:
	# a stepped pixel ellipse, row by row
	var h: int = int(ceilf(ry))
	for y: int in range(-h, h + 1):
		var k: float = 1.0 - (float(y) / maxf(ry, 0.5)) ** 2
		if k <= 0.0:
			continue
		var hw: float = roundf(rx * sqrt(k))
		draw_rect(Rect2(-hw, float(y), hw * 2.0 + 1.0, 1.0), col)


func _tendril_len(i: int) -> float:
	var grow: float = clampf((t - 0.12 - 0.05 * float(i % 3)) / (SPREAD_S + 0.3), 0.0, 1.0)
	var back: float = clampf((t - SPREAD_S - RISE_S * 0.6) / (RISE_S * 0.4 + SHRINK_S), 0.0, 1.0)
	return R * (0.55 + 0.35 * float((i * 5) % 4) / 3.0) * grow * (1.0 - back)


func _tendril_pts(i: int) -> Array[Vector2]:
	var a: float = TAU * (float(i) + 0.3 * sin(float(i) * 2.1)) / float(TENDRILS)
	var dir := Vector2(cos(a), sin(a) * FLAT)
	var side := Vector2(-dir.y, dir.x)
	var r0: float = radius() * 0.85
	var ln: float = _tendril_len(i)
	var pts: Array[Vector2] = []
	var n: int = int(ln / 2.0)
	for j: int in range(n + 1):
		var d: float = r0 + float(j) * 2.0
		var wig: float = sin(float(j) * 0.9 + float(i) * 1.7 + t * 3.0) * (1.0 + float(j) * 0.12)
		pts.append((Vector2(dir.x * d, dir.y * d) + side * wig).round())
	return pts


func _draw_under() -> void:
	var r: float = radius()
	var a: float = alpha()
	if r < 0.5 or a <= 0.0:
		return
	_ell(r + 1.0, r * FLAT + 1.0, _c("night", a))
	_ell(r, r * FLAT, _c("void", a))
	for i: int in range(TENDRILS):
		var pts: Array[Vector2] = _tendril_pts(i)
		for j: int in range(pts.size()):
			var w: float = 2.0 if j < pts.size() / 2 else 1.0
			draw_rect(Rect2(pts[j] - Vector2(0.0, 0.0), Vector2(w, 1.0)), _c("void", a))


func _skip_body(p: Vector2) -> bool:
	return p.y < 0.0 and absf(p.x) < BODY_HALF and t > SPREAD_S * 0.7


func _px(p: Vector2, col: Color) -> void:
	if not _skip_body(p):
		draw_rect(Rect2(p.round(), Vector2.ONE), col)


func _ring(rx: float, ry: float, col: Color, dash: int = 0) -> void:
	var n: int = maxi(16, int(rx * 2.2))
	for k: int in range(n):
		if dash > 0 and (k / dash) % 2 == 1:
			continue
		var an: float = TAU * float(k) / float(n)
		_px(Vector2(cos(an) * rx, sin(an) * ry), col)


func _draw_over() -> void:
	var r: float = radius()
	var a: float = alpha()
	if a <= 0.0:
		return
	var fred: bool = LxHudFx.flash_reduced()
	# the ground's light drawn in: pale specks crawling down spirals into the pool, going out at its edge
	var pull_end: float = SPREAD_S + RISE_S * 0.8
	if t < pull_end:
		var n: int = SPECKS / 2 if fred else SPECKS
		for i: int in range(n):
			var ph: float = fmod(t * 0.9 + float(i) * 0.37, 1.0)
			var start: float = r + 10.0 + 34.0 * (1.0 - ph)
			var an: float = TAU * float(i) / float(n) + ph * 1.2
			var p := Vector2(cos(an) * start, sin(an) * start * FLAT)
			var col: String = ["stone", "mauve", "sky"][i % 3]
			var fade: float = clampf(1.0 - (t - pull_end + 0.3) / 0.3, 0.0, 1.0) * clampf(t / 0.2, 0.0, 1.0)
			_px(p, _c(col, a * fade * (0.5 + 0.5 * ph)))
			if ph > 0.5 and not fred:
				var tail := Vector2(cos(an - 0.15) * (start + 3.0), sin(an - 0.15) * (start + 3.0) * FLAT)
				_px(tail, _c("dusk", a * fade))
	if r < 1.0:
		return
	# the rim: a thin plum edge with a mauve lip on its far (lit) side, broken where the tendrils leave
	_ring(r + 1.0, (r + 1.0) * FLAT, _c("plum", a * 0.9))
	var lip: int = maxi(8, int(r))
	for k: int in range(lip):
		var an: float = PI + PI * float(k) / float(lip)
		_px(Vector2(cos(an) * r, sin(an) * r * FLAT + 1.0), _c("mauve", a * 0.8))
	# tendril tips catch a little light: they read as fingers, not a stain
	for i: int in range(TENDRILS):
		var pts: Array[Vector2] = _tendril_pts(i)
		if pts.size() > 2:
			_px(pts[pts.size() - 1], _c("plum", a))
			_px(pts[pts.size() - 2] + Vector2(0.0, -1.0), _c("dusk", a))
	# ripples: while he comes up, each surge sends a ring out over the floor
	var rs: float = t - SPREAD_S
	if rs > -0.2 and rs < RISE_S + 0.2:
		for j: int in range(3):
			var q: float = fmod(rs * 1.6 + float(j) / 3.0, 1.0)
			var rr: float = r + 3.0 + q * 22.0
			_ring(rr, rr * FLAT, _c("dusk" if q > 0.5 else "plum", a * (1.0 - q) * 0.9), 3)
	# V20B KEEPFIX: the tar falls away: drops run off his sides back into the pool, a splash where each lands
	if rs > 0.25 and rs < RISE_S + SHRINK_S:
		for j: int in range(6 if not fred else 3):
			var cyc: float = 0.42 + 0.07 * float(j % 3)
			var q2: float = fmod(rs + float(j) * 0.29, cyc) / cyc
			var side: float = -1.0 if j % 2 == 0 else 1.0
			var x: float = side * (BODY_HALF + 1.0 + float((j * 3) % 4))
			var y0: float = -18.0 - float((j * 7) % 14)
			if q2 < 0.8:
				var y: float = lerpf(y0, 0.0, (q2 / 0.8) * (q2 / 0.8))
				_px(Vector2(x, y), _c("void", a))
				_px(Vector2(x, y - 1.0), _c("dusk", a))
			else:
				_px(Vector2(x - 1.0, -1.0), _c("plum", a))
				_px(Vector2(x + 1.0, -1.0), _c("plum", a))
				_px(Vector2(x, -2.0), _c("mauve", a * 0.7))
	_claw_rings(rs, a, fred)
	# a wet glint wandering on the surface
	if not fred:
		var g: float = sin(t * 5.0) * r * 0.5
		_px(Vector2(g, -r * FLAT * 0.4 + 1.0), _c("mauve", a * 0.7))


## KEEPFIX2: the claws' rim spots for his facing (the parent Keeper's), side mirrored when he faces left.
func _claws() -> Array:
	var f := Vector2.RIGHT
	var k: Node = keeper if keeper != null and is_instance_valid(keeper) else get_parent()
	if k != null and "facing" in k:
		f = Vector2.from_angle(float(k.get("facing")))
	var key: String = "side"
	if absf(f.y) > absf(f.x) * 1.15:
		key = "front" if f.y >= 0.0 else "back"
	var out: Array = []
	for c: Vector2 in CLAWS[key] as Array:
		out.append(Vector2(-c.x, c.y) if key == "side" and f.x < 0.0 else c)
	return out


## KEEPFIX2: a claw slapping onto the rim throws a splash ring; while he heaves the pool churns round both claws.
func _claw_rings(rs: float, a: float, fred: bool) -> void:
	var cl: Array = _claws()
	for j: int in range(2): # the bone talons gripping the rim, above the night: the grip reads at 1x on the dark pool
		var gr: Array = GRIPS[j] as Array
		if rs >= float(gr[0]) and rs < float(gr[1]):
			var p0: Vector2 = cl[j] as Vector2
			var fw: float = signf(p0.x) if absf(p0.x) > 20.0 else 0.0 # side: the talons point away from the pool
			for o: Vector2 in [Vector2(fw * 2.0, -1.0), Vector2(fw * 3.0, 1.0), Vector2(fw * 1.0 - 1.0, 2.0) if fw != 0.0 else Vector2(-1.0, 2.0),
					Vector2(1.0, 2.0) if fw == 0.0 else Vector2(fw * 2.0, 2.0)]:
				_px_free(p0 + o, _c("stone", a))
			_px_free(p0, _c("mauve", a * 0.9))
	for sl: Array in SLAPS:
		var q: float = (rs - float(sl[0])) / 0.4
		if q >= 0.0 and q < 1.0:
			var p: Vector2 = cl[int(sl[1])] as Vector2
			var rr: float = 2.0 + q * (9.0 if not fred else 6.0)
			for k: int in range(16):
				if k % 2 == 1 and q > 0.5:
					continue
				var an: float = TAU * float(k) / 16.0
				draw_rect(Rect2((p + Vector2(cos(an) * rr, sin(an) * rr * FLAT * 1.4)).round(), Vector2.ONE), _c("mauve" if q < 0.35 else "plum", a * (1.0 - q)))
	for hv: Array in HEAVES:
		if rs < float(hv[0]) or rs > float(hv[1]) + 0.3:
			continue
		var q2: float = fmod((rs - float(hv[0])) * 3.0, 1.0)
		for c: Variant in cl:
			var p2: Vector2 = c as Vector2
			var rr2: float = 3.0 + q2 * 6.0
			for k: int in range(12):
				var an2: float = TAU * float(k) / 12.0 + q2
				if k % 3 == 0:
					continue
				draw_rect(Rect2((p2 + Vector2(cos(an2) * rr2, sin(an2) * rr2 * FLAT * 1.4)).round(), Vector2.ONE), _c("dusk", a * (1.0 - q2) * 0.8))


func _px_free(p: Vector2, col: Color) -> void: # KEEPFIX2: a pixel even over his body's column (the claws are his)
	draw_rect(Rect2(p.round(), Vector2.ONE), col)
