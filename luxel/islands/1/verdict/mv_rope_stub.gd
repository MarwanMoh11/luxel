class_name LxMvRopeStub
extends LxToy
## The scene of the crime on the Whispering Balustrade (1:manor_r9): the bell rope lashed round the stair-head newel and
## cut clean, its tail hanging over the stairwell; the painter scores brass into the rail cap beside it, where the stolen
## clapper was hauled up over the rail. Not solid, not interactive: something to look at.
## Its braid is the coil in the Steward's case (`match_id`): when Wick stands at either and that case holds its evidence,
## both catch the light together.
## Props: match_id (the evidence case whose coil this rope matches).

const SHEET: String = "res://luxel/art/props/manor_verdict.json"
const NEAR: float = 30.0

var match_id: String = ""
var _sheet: LxSpriteSheet = null
var _lit: bool = false


func _toy_setup() -> void:
	kind = "mv_rope_stub"
	match_id = str(props.get("match_id", "")).strip_edges()
	_sheet = LxSpriteSheet.load_sheet(SHEET)
	radius = 6.0
	_lit = false


func is_solid() -> bool:
	return false


func get_interact_prompt() -> String:
	return ""


func _match() -> LxMvEvidence:
	if match_id.is_empty() or region == null or not region.has_method("find_interactable"):
		return null
	return region.call("find_interactable", match_id) as LxMvEvidence


## True while the rope and its matching coil glint together (Wick at either, the evidence found).
func is_matching() -> bool:
	var ev: LxMvEvidence = _match()
	if ev == null or not ev.is_found():
		return false
	var wp: Vector2 = wick_pos()
	if wp.x < -9000.0:
		return false
	return wp.distance_to(pos) <= NEAR or wp.distance_to(ev.pos) <= NEAR


func tick(dt: float) -> void:
	super.tick(dt)
	var now: bool = is_matching()
	if now != _lit:
		_lit = now
		var ev: LxMvEvidence = _match()
		if ev != null:
			ev.coil_lit = now
			ev.queue_redraw()
	if _lit:
		queue_redraw()
		var ev2: LxMvEvidence = _match()
		if ev2 != null:
			ev2.queue_redraw()


func get_light_pool() -> Vector4:
	return Vector4(pos.x, pos.y, 22.0, 0.40) if _lit else Vector4.ZERO


func _draw() -> void:
	if _sheet == null:
		return
	_sheet.draw_prop(self, Vector2.ZERO, "rope_stub", 0.0)
	if not _lit:
		return
	var on: bool = LxHudFx.flash_reduced() or int(floorf(_clock * 4.0)) % 2 == 0
	if on:
		var c_cream: Color = PAL["cream"] as Color
		for p: Vector2 in [Vector2(-4.0, -2.0), Vector2(0.0, 1.0), Vector2(3.0, -2.0), Vector2(3.0, 6.0)]:
			draw_rect(Rect2(p, Vector2.ONE), c_cream)
