class_name LxHollowPose
extends RefCounted
## FINALE2 HOLLOW2: Wick drawn by the Hollow's cinematics (the pull, the hang, the fall, the crawl, the reunite) and the
## lantern's broken chain, on the game's pixel grid. Wick's rows come from WICK's sheet (notes/FINALE2_WICK.md); a row
## that hasn't landed yet falls back to the nearest one already on the sheet, so nothing ever draws empty.

const WICK_SHEET: String = "res://luxel/art/wick/wick.json"
const ATLAS: String = "res://luxel/art/props/hollow.json"
## WICK's round 2 rows -> the fallback on the sheet today.
const FALLBACK: Dictionary = {
	"brace": "bare_dash", "hang": "float", "crawl": "bare_dash", "rise": "bare_idle", "reunite": "pickup_lantern",
	"chain_idle": "bare_idle", "chain_walk": "bare_walk", "tumble": "",
}

static var _sheet: LxSpriteSheet = null
static var _atlas: LxSpriteSheet = null


static func sheet() -> LxSpriteSheet:
	if _sheet == null:
		_sheet = LxSpriteSheet.load_sheet(WICK_SHEET)
	return _sheet


static func atlas() -> LxSpriteSheet:
	if _atlas == null:
		_atlas = LxSpriteSheet.load_sheet(ATLAS)
	return _atlas


## Is WICK's row on the sheet yet?
static func has_row(row: String) -> bool:
	var s := sheet()
	return s != null and s.animations.has(row)


## The row to draw for `row` today ("" = none: the Hollow atlas tumble for a fall).
static func row(r: String) -> String:
	if has_row(r):
		return r
	return str(FALLBACK.get(r, "bare_idle"))


## Draws Wick (feet at `at`) in `r` (or its fallback) at time `secs`. A fallback crawl is drawn low and squat.
static func draw_wick(canvas: CanvasItem, at: Vector2, r: String, facing: Vector2, secs: float, tint: Color = Color.WHITE) -> void:
	var use := row(r)
	if use.is_empty():
		atlas().draw_prop(canvas, at.round(), "tumble", 0.0, tint, int(secs * 14.0) % 16)
		return
	var sc := Vector2.ONE
	if use != r and r == "crawl":
		sc = Vector2(1.0, 0.62) # no crawl row yet: the dash pose pressed flat to the floor
	sheet().draw_actor(canvas, at.round(), use, facing, secs, tint, sc)


## Where the chain leaves his hands in each pose (from the feet, facing east; x mirrors with `fx`). WICK's rows
## (notes/FINALE2_WICK.md): brace's chain leaves the frame at (41, 23) = anchor + (19, -13); hang grips at (7, -29).
static func hands(r: String, fx: float) -> Vector2:
	var real := has_row(r)
	match r:
		"brace": return Vector2((19.0 if real else 9.0) * fx, -13.0 if real else -12.0)
		"hang": return Vector2((7.0 if real else 3.0) * fx, -29.0 if real else -27.0)
		"crawl": return Vector2(7.0 * fx, -5.0)
		"rise": return Vector2(5.0 * fx, -9.0)
		"reunite": return Vector2(8.0 * fx, -7.0)
	return Vector2(6.0 * fx, -10.0)


## The chain from `a` to `b`: 2 px links on whole pixels, alternating brass and its shadow, a sag when slack,
## a tremble when strained, and the links glowing hotter toward `b` with `heat` (0..1).
static func draw_chain(c: CanvasItem, a: Vector2, b: Vector2, sag: float = 0.0, tremble: float = 0.0, heat: float = 0.0, clock: float = 0.0) -> void:
	var d := b - a
	var n := maxi(2, int(d.length() / 3.0))
	var nrm := d.normalized().orthogonal() if d.length() > 0.1 else Vector2.DOWN
	var dark := LxPalette.color("plum")
	for i: int in n + 1:
		var u := float(i) / float(n)
		var p := a.lerp(b, u) + Vector2(0.0, sag * 4.0 * u * (1.0 - u))
		if tremble > 0.0:
			p += nrm * sin(u * 9.0 + clock * 41.0) * tremble * sin(u * PI)
		p = p.round()
		var hot := heat * smoothstep(0.35, 1.0, u)
		var col := "apricot" if i % 2 == 0 else "gold"
		if hot > 0.66:
			col = "cream" if i % 2 == 0 else "gold"
		elif hot > 0.33:
			col = "gold"
		c.draw_rect(Rect2(p + Vector2(0.0, 1.0), Vector2(2.0, 1.0)), dark)
		c.draw_rect(Rect2(p, Vector2(2.0, 1.0 if i % 2 == 0 else 2.0)), LxPalette.color(col))


## The lantern, upright, at `p` (its base): drawn by the shared beacon-bell art so it matches every other lantern.
static func draw_lantern(c: CanvasItem, p: Vector2, clock: float, flame: float = 1.0) -> void:
	LxBeaconBellArt.draw_lantern(c, p.round(), clock, flame)


## A wobbling fissure from `a` toward `b`, grown to `u` (0..1): a void groove with a lit edge (the floor splitting).
static func fissure(c: CanvasItem, a: Vector2, b: Vector2, u: float, seed_i: int, width: int = 2) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / 2.0))
	var nrm := (b - a).normalized().orthogonal()
	var upto := int(float(n) * clampf(u, 0.0, 1.0))
	for i: int in upto:
		var at := a.lerp(b, float(i) / float(n)) + nrm * (sin(float(i) * 0.58 + float(seed_i)) * 2.0 + sin(float(i) * 1.26))
		at = at.round()
		c.draw_rect(Rect2(at - Vector2(1, 0), Vector2(width + 2, 3)), LxPalette.color("void"))
		c.draw_rect(Rect2(at, Vector2(width, 1)), LxPalette.color("mauve" if i > upto - 4 else "plum"))
