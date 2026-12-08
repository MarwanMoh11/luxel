class_name LxSceneryLife
extends RefCounted
## Idle life for a scenery prop, opt-in per entry in a room's "scenery" array (only rooms that ask for it change):
##   "wind": <px>   the part of the sprite above <px> from its top (the canopy, a rose head, a clipped yew) leans
##                  1 px with the gusts that roll east across the room; the trunk stays put. One gust clock for the
##                  whole room, so neighbouring trees lean one after another.
##   "smoke": [dx, dy]   chimney smoke from that point (relative to the prop's anchor): a few puffs rise, drift east
##                  with the same wind and thin out pixel by pixel (palette colours, no alpha).
## Bell Isle is night: smoke is mauve going to dusk, never cream.

const PAL: Dictionary = LxPalette.PAL
const PUFFS: int = 5
const PUFF_LIFE: float = 3.4
const RISE: float = 22.0

var wind_split: int = 0
var smoke_at: Vector2 = Vector2.INF
var _off: int = 0
var _world_x: float = 0.0
var _seed: float = 0.0


static func from_spec(spec: Dictionary, world_pos: Vector2) -> LxSceneryLife:
	var w: int = int(spec.get("wind", 0))
	var sm: Variant = spec.get("smoke", null)
	if w <= 0 and not (sm is Array and (sm as Array).size() >= 2):
		return null
	var life := LxSceneryLife.new()
	life.wind_split = maxi(0, w)
	if sm is Array and (sm as Array).size() >= 2:
		life.smoke_at = Vector2(float((sm as Array)[0]), float((sm as Array)[1]))
	life._world_x = world_pos.x
	life._seed = fposmod(world_pos.x * 0.37 + world_pos.y * 0.11, 10.0)
	return life


static func wind_clock() -> float:
	return float(Engine.get_physics_frames()) / 60.0


## The gust at world x: +1 while a gust passes (it travels east at about 40 px/s), now and then -1 as it lets go.
static func gust_at(world_x: float, t: float) -> int:
	var g: float = sin(t * 0.55 - world_x * 0.014) + 0.45 * sin(t * 1.3 - world_x * 0.031 + 1.7)
	if g > 0.95:
		return 1
	if g < -1.25:
		return -1
	return 0


## Returns true when the prop must redraw (the lean changed, or smoke is drifting).
func tick() -> bool:
	var changed: bool = false
	if wind_split > 0:
		var o: int = gust_at(_world_x, wind_clock())
		if o != _off:
			_off = o
			changed = true
	return changed or smoke_at != Vector2.INF


func draw_prop(ci: CanvasItem, sheet: LxSpriteSheet, prop_key: String, clock: float, origin: Vector2) -> bool:
	if wind_split <= 0 or _off == 0:
		return sheet.draw_prop(ci, origin, prop_key, clock)
	var pinfo: Dictionary = sheet.props.get(prop_key, {}) as Dictionary
	var rects: Array = pinfo.get("rects", []) as Array
	if rects.is_empty():
		return false
	var ms_v: Variant = pinfo.get("ms", [])
	var idx: int = LxSpriteSheet._pick_frame(rects.size(), ms_v as Array if ms_v is Array else [], clock, bool(pinfo.get("loop", true)))
	var r: Array = rects[idx] as Array
	var src := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	var anc_v: Variant = pinfo.get("anchor", null)
	var anchor: Vector2 = Vector2(float((anc_v as Array)[0]), float((anc_v as Array)[1])) if anc_v is Array else sheet.default_anchor
	var top_left: Vector2 = (origin - anchor).round()
	var split: float = minf(float(wind_split), src.size.y)
	var top := Rect2(src.position, Vector2(src.size.x, split))
	var bottom := Rect2(src.position + Vector2(0.0, split), Vector2(src.size.x, src.size.y - split))
	ci.draw_texture_rect_region(sheet.tex, Rect2(top_left + Vector2(float(_off), 0.0), top.size), top)
	if bottom.size.y > 0.0:
		ci.draw_texture_rect_region(sheet.tex, Rect2(top_left + Vector2(0.0, split), bottom.size), bottom)
	if LxSpriteSheet.record_draws: # the overlap audit sees the prop where it stands upright
		var u2: Rect2 = LxSpriteSheet.used_src(sheet.tex, src)
		LxSpriteSheet.note_drawn(ci, Rect2(top_left + u2.position, u2.size))
	return true


func draw_smoke(ci: CanvasItem) -> void:
	if smoke_at == Vector2.INF:
		return
	var t: float = wind_clock()
	var hi: Color = PAL["mauve"] as Color
	var mid: Color = PAL["dusk"] as Color
	for i: int in range(PUFFS):
		var u: float = fposmod(t / PUFF_LIFE + float(i) / float(PUFFS) + _seed * 0.1, 1.0)
		var drift: float = u * u * 9.0 + sin(t * 1.1 + float(i) * 2.3 + _seed) * 1.2 * u
		var p: Vector2 = (smoke_at + Vector2(drift, -u * RISE)).round()
		if u < 0.3:
			ci.draw_rect(Rect2(p + Vector2(-1.0, -1.0), Vector2(2.0, 2.0)), hi)
		elif u < 0.6:
			ci.draw_rect(Rect2(p + Vector2(-1.0, -1.0), Vector2(3.0, 2.0)), mid)
			ci.draw_rect(Rect2(p + Vector2(0.0, -1.0), Vector2(1.0, 1.0)), hi)
		elif u < 0.85:
			# thinning: a broken puff, two pixels apart
			ci.draw_rect(Rect2(p + Vector2(-1.0, 0.0), Vector2(1.0, 1.0)), mid)
			ci.draw_rect(Rect2(p + Vector2(1.0, -1.0), Vector2(1.0, 1.0)), mid)
		else:
			ci.draw_rect(Rect2(p, Vector2(1.0, 1.0)), mid)
