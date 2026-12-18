class_name LxClashBeams
extends RefCounted
## BEAMFIX: the sky clash's beam struggle, drawn as pixel art on the game grid (every rect a whole game pixel).
## Wick's light climbs from the super lantern over his head; the Curfew Keeper's dark pours out of his open mouth; they
## grind together in a churning knot that throws shards sideways and short shock rings. Each beam is built row by row:
## an outer fringe, an edge, the body, a bright core (his: an ice crackle), with energy bands travelling toward the
## knot and the width breathing by whole pixels. Muzzle flare, mouth pour and knot are hand-built strips from
## tools/finale/clash_beam_art.py. Drawing only: the clash's numbers live in sky_clash.gd.

const KNOT: Texture2D = preload("res://luxel/finale/sky/art/clash_knot.png")
const FLARE: Texture2D = preload("res://luxel/finale/sky/art/clash_flare_wick.png")
const POUR: Texture2D = preload("res://luxel/finale/sky/art/clash_pour_dark.png")
const KNOT_SZ := Vector2(40, 34)
const FLARE_SZ := Vector2(30, 22)
const FLARE_O := Vector2(15, 17) # the lantern's top in a flare frame
const POUR_SZ := Vector2(34, 22)
const POUR_O := Vector2(17, 2) # the mouth's centre in a pour frame
const LIGHT_SPEED: float = 70.0 # px/s his bands climb toward the knot
const DARK_SPEED: float = 55.0
const WHITE := Color(1, 1, 1)
const HOTLIME := Color("dcf59c")
const DEEP := Color("07060f")

var rings: Array[Dictionary] = []
var _ring_cd: float = 0.0
var _last_p: float = -1.0
var _last_t: float = 0.0
var _jolt: float = 0.0


static func c(key: String, a: float = 1.0) -> Color:
	var col: Color = LxPalette.color(key)
	col.a = a
	return col


## One frame of the struggle. foot: the lantern's top; knot: where the beams meet; surge 0..1 (his tell); lime 0..1
## (Wick's fresh press); held: fire held.
func draw(ci: CanvasItem, mouth: Vector2, foot: Vector2, knot: Vector2, t: float, held: bool, push: float,
		surge: float, lime: float, p: float, fred: bool) -> void:
	_tick(knot, t, held, surge, p, fred)
	var k: Vector2 = knot.round()
	if surge > 0.15 and not fred:
		k.x += float(int(t * 30.0) % 2) # the knot shudders as his jaws strain
	_dark_beam(ci, mouth.round(), k, t, surge, fred)
	_pour(ci, mouth.round(), t, fred)
	_light_beam(ci, foot.round(), k, t, held, push, lime, fred)
	_flare(ci, foot.round(), t, held, false, fred)
	_rings(ci, fred)
	_spray(ci, k, t, held, surge, fred)
	var row: int = 1
	if surge > 0.2 or not held:
		row = 0
	elif lime > 0.3 or push > 1.1:
		row = 2
	var fi: int = int(t * (6.0 if fred else 14.0)) % 8
	_frame(ci, KNOT, KNOT_SZ, fi, row, k - (KNOT_SZ * 0.5).floor())


## The win's first beat: his jaws can't close on it; Wick's light floods the mouth (u 0..1 over the beat).
func draw_flood(ci: CanvasItem, mouth: Vector2, foot: Vector2, u: float, t: float, fred: bool) -> void:
	var top: Vector2 = mouth.round() + Vector2(0, 3)
	var hw: int = 7 if u < 0.6 else maxi(1, roundi(7.0 * (1.0 - u) / 0.4))
	_light_rows(ci, foot.round(), top, t, hw, 0.0, true, fred)
	_flare(ci, foot.round(), t, true, false, fred)
	# the light bursting inside his mouth: the lantern's burst, upside down, and rings thrown off his teeth
	var fi: int = int(t * (6.0 if fred else 16.0)) % 6
	var at: Vector2 = top + Vector2(-FLARE_O.x, FLARE_O.y - FLARE_SZ.y)
	ci.draw_texture_rect_region(FLARE, Rect2(at + Vector2(0, FLARE_SZ.y), Vector2(FLARE_SZ.x, -FLARE_SZ.y)),
		Rect2(Vector2(float(fi) * FLARE_SZ.x, 0), FLARE_SZ))
	for i: int in 2:
		var v: float = fposmod(u * 2.0 + float(i) * 0.5, 1.0)
		LxFusionArt.px_ellipse_ring(ci, top, 8.0 + v * 26.0, 4.0 + v * 9.0,
			c("cream" if i == 0 else "gold", (1.0 - v) * (0.5 if fred else 0.9)))


# ---- state: rings off the knot ---------------------------------------------------------------------------------

func _tick(knot: Vector2, t: float, held: bool, surge: float, p: float, fred: bool) -> void:
	var dt: float = clampf(t - _last_t, 0.0, 0.1)
	_last_t = t
	_ring_cd -= dt
	if _last_p >= 0.0 and p < _last_p - 0.08: # his surge (or a bite) slams the knot down
		_add_ring(knot, "coral", 30.0, 0.42)
		_add_ring(knot, "wine", 20.0, 0.3)
		_jolt = 0.25
	_last_p = p
	_jolt = maxf(0.0, _jolt - dt)
	if _ring_cd <= 0.0:
		if surge > 0.1:
			_add_ring(knot, "coral", 18.0, 0.22)
			_ring_cd = 0.22
		elif held:
			_add_ring(knot, "cream", 22.0, 0.26)
			_ring_cd = 0.38 if fred else 0.3
	for r: Dictionary in rings:
		r["age"] = float(r["age"]) + dt
	rings = rings.filter(func(r: Dictionary) -> bool: return float(r["age"]) < float(r["life"]))


func _add_ring(at: Vector2, col: String, reach: float, life: float) -> void:
	if rings.size() < 6:
		rings.append({"pos": at.round(), "col": col, "reach": reach, "life": life, "age": 0.0})


func _rings(ci: CanvasItem, fred: bool) -> void:
	for r: Dictionary in rings:
		var v: float = float(r["age"]) / float(r["life"])
		var reach: float = float(r["reach"])
		# flat ellipses: the two beams press from above and below, so the shock spreads sideways
		LxFusionArt.px_ellipse_ring(ci, r["pos"] as Vector2, 6.0 + v * reach, 2.0 + v * reach * 0.3,
			c(str(r["col"]), (1.0 - v) * (0.45 if fred else 0.85)))


# ---- Wick's light ----------------------------------------------------------------------------------------------

func _light_beam(ci: CanvasItem, foot: Vector2, knot: Vector2, t: float, held: bool, push: float, lime: float,
		fred: bool) -> void:
	var hw: int = 4 + (1 if push > 1.15 else 0) if held else 1
	_light_rows(ci, foot, knot, t, hw, lime, held, fred)


func _light_rows(ci: CanvasItem, a: Vector2, b: Vector2, t: float, hw0: int, lime: float, held: bool,
		fred: bool) -> void:
	var length: int = int(a.y - b.y)
	if length < 1:
		return
	var speed: float = LIGHT_SPEED * (0.5 if fred else 1.0)
	var spit: int = int(t * 12.0)
	var lp: float = (1.0 - lime) / 0.5 * float(length) if lime > 0.5 else -99.0 # Wick's press races up the beam
	var gold: Color = c("gold")
	var cream: Color = c("cream")
	var lime_c: Color = c("lime")
	var jade: Color = c("jade")
	for i: int in range(length):
		var y: float = a.y - float(i) - 1.0
		var x0: float = roundf(lerpf(a.x, b.x, float(i) / float(length)))
		var hw: int = hw0
		var hot: bool = false
		if held:
			if fposmod(float(i) - t * speed, 13.0) < 3.0: # a pulse of light travelling to the knot
				hw += 1
			if length - i < 5:
				hw += 1 # it spreads as it drives into the knot
			if absf(float(i) - lp) < 3.0:
				hw += 2
				hot = true
		elif (spit + i / 3) % 5 == 0:
			continue # the lantern gutters: gaps in a thin line
		var band: bool = fposmod(float(i) - t * speed * 0.7, 8.0) < 3.0
		var w: float = float(hw)
		if hw >= 3:
			if (int(x0) + int(y)) % 2 == 0:
				ci.draw_rect(Rect2(x0 - w - 2.0, y, 1, 1), jade)
				ci.draw_rect(Rect2(x0 + w + 1.0, y, 1, 1), jade)
			ci.draw_rect(Rect2(x0 - w - 1.0, y, 1, 1), lime_c)
			ci.draw_rect(Rect2(x0 + w, y, 1, 1), lime_c)
		ci.draw_rect(Rect2(x0 - w, y, w * 2.0, 1), HOTLIME if (band or hot) else gold)
		if hw >= 3:
			ci.draw_rect(Rect2(x0 - w + 1.0, y, w * 2.0 - 2.0, 1), cream)
		if hw >= 2:
			ci.draw_rect(Rect2(x0 - 1.0, y, 2, 1), WHITE if (held and not fred) or hot else cream)
		else:
			ci.draw_rect(Rect2(x0 - 1.0, y, 1, 1), cream if (spit + i) % 4 else WHITE)
	if held and not fred: # speed streaks riding up the beam's flanks
		for k: int in 3:
			var d: float = fposmod(t * 150.0 + float(k) * 23.0, float(length) + 8.0)
			if d >= float(length) - 3.0:
				continue
			var side: float = -1.0 if k % 2 == 0 else 1.0
			var x: float = roundf(lerpf(a.x, b.x, d / float(length))) + side * float(hw0 + 4) - (1.0 if side < 0.0 else 0.0)
			ci.draw_rect(Rect2(x, a.y - d - 4.0, 1, 4), cream if k != 1 else HOTLIME)


func _flare(ci: CanvasItem, foot: Vector2, t: float, held: bool, _flip: bool, fred: bool) -> void:
	var fi: int = int(t * (7.0 if fred else 16.0)) % 6 + (0 if held else 6)
	_frame(ci, FLARE, FLARE_SZ, fi, 0, foot - FLARE_O)


# ---- the Keeper's dark -----------------------------------------------------------------------------------------

func _dark_beam(ci: CanvasItem, a: Vector2, b: Vector2, t: float, surge: float, fred: bool) -> void:
	var start: int = 6 # under the pour
	var length: int = int(b.y - a.y)
	if length <= start:
		return
	var speed: float = DARK_SPEED * (0.5 if fred else 1.0)
	var hw0: int = 4 + roundi(surge * 2.0)
	var fringe: Color = c("coral") if surge > 0.3 and (fred or int(t * 10.0) % 2 == 0) else c("wine")
	var wine: Color = c("wine")
	var plum: Color = c("plum")
	var void_c: Color = c("void")
	var night: Color = c("night")
	var ice: Color = c("ice")
	var seed: int = int(t * (5.0 if fred else 16.0))
	var jag: int = 0
	for i: int in range(start, length):
		var y: float = a.y + float(i)
		var x0: float = roundf(lerpf(a.x, b.x, float(i) / float(length)))
		var hw: int = hw0
		if fposmod(float(i) - t * speed, 11.0) < 3.0: # his dark heaving down toward the knot
			hw += 1
		if length - i < 4:
			hw += 1
		var w: float = float(hw)
		if (int(x0) + int(y)) % 2 == 0:
			ci.draw_rect(Rect2(x0 - w - 1.0, y, 1, 1), fringe)
			ci.draw_rect(Rect2(x0 + w, y, 1, 1), fringe)
		ci.draw_rect(Rect2(x0 - w, y, w * 2.0, 1), wine)
		var band: bool = fposmod(float(i) - t * speed, 7.0) < 2.0
		ci.draw_rect(Rect2(x0 - w + 1.0, y, w * 2.0 - 2.0, 1), night if band else void_c)
		ci.draw_rect(Rect2(x0 - w + 1.0, y, 1, 1), plum) # a cold sheen down one side
		if hw >= 4:
			ci.draw_rect(Rect2(x0 - 1.0, y, 2, 1), DEEP if not band else void_c)
		# the ice crackle: a jagged line re-struck many times a second, joined row to row
		var h: int = hash(Vector2i(seed, i))
		var nj: int = clampi(jag + (h % 3) - 1, -2, 1)
		var lo: int = mini(jag, nj)
		var hi: int = maxi(jag, nj)
		ci.draw_rect(Rect2(x0 + float(lo), y, float(hi - lo + 1), 1), WHITE if (h >> 4) % 9 == 0 else ice)
		if (h >> 8) % 23 == 0 and hw >= 4: # a branch reaching for his edge
			var dir: float = -1.0 if nj < 0 else 1.0
			ci.draw_rect(Rect2(x0 + float(nj) + dir * 2.0 - (1.0 if dir < 0.0 else 0.0), y + 1.0, 2, 1), ice)
		jag = nj


func _pour(ci: CanvasItem, mouth: Vector2, t: float, fred: bool) -> void:
	var fi: int = int(t * (5.0 if fred else 12.0)) % 6
	_frame(ci, POUR, POUR_SZ, fi, 0, mouth - POUR_O)


# ---- the knot's spray ------------------------------------------------------------------------------------------

## Shards of his dark (wine, ice) and sparks of Wick's light (gold, lime, white) thrown out sideways; stateless.
func _spray(ci: CanvasItem, k: Vector2, t: float, held: bool, surge: float, fred: bool) -> void:
	var n: int = 6 if fred else 14
	for i: int in n:
		var dark: bool = i % 2 == 0
		if not dark and not held and i % 4 == 1:
			continue
		var rate: float = 1.3 + 0.35 * float(i % 3)
		var v: float = fposmod(t * rate + float(i) * 0.371, 1.0)
		if v > 0.85:
			continue
		var side: float = -1.0 if (i / 2) % 2 == 0 else 1.0
		var spread: float = 0.6 + 0.4 * float((i * 7) % 5) / 4.0
		var reach: float = (22.0 if dark == (surge > 0.2) else 16.0) * spread
		var px: float = k.x + side * (8.0 + v * reach)
		var py: float = k.y + (-1.0 if dark else 1.0) * (1.0 + v * v * 9.0 * spread) + (_jolt * 12.0 if dark else 0.0)
		var col: Color
		if dark:
			col = c("ice") if v < 0.3 else (c("wine") if i % 3 else c("coral"))
		else:
			col = WHITE if v < 0.2 else (c("gold") if i % 3 else HOTLIME)
		var big: bool = v < 0.45
		ci.draw_rect(Rect2(Vector2(px, py).round(), Vector2(2 if big else 1, 1)), col)


static func _frame(ci: CanvasItem, tex: Texture2D, sz: Vector2, col: int, row: int, at: Vector2) -> void:
	ci.draw_texture_rect_region(tex, Rect2(at.round(), sz), Rect2(Vector2(float(col) * sz.x, float(row) * sz.y), sz))
