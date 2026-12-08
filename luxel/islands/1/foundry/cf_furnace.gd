class_name LxCfFurnace
extends LxInteractable
## The Sunken Foundry's great furnace, the "old foundry hearth" of Grandma's quest (1:cliff_foundry). Three flues feed
## it from the three moulds on the casting floor; each flue mouth glows while its mould burns. It catches only when one
## Dawn ring has all three moulds burning at once (same ring, see LxCfMould.wave_id): then it roars, keeps the moulds
## blazing for good, sets `sets_flag` (foundry_hearth_lit: Grandma's quest, the hall lamps, the overworld's stair and
## garden lamps) and emits its signal. Saved; an old save with the flag already set loads it lit.
## Props: moulds [ids] (west, east, south: flue order left to right), sets_flag, size [w, h] (solid footprint).

const SHEET_PATH: String = "res://luxel/art/props/foundry.json"
const CATCH_SECS: float = 0.9

var lit: bool = false
var mould_ids: PackedStringArray = PackedStringArray()
var sets_flag: String = ""
var size: Vector2 = Vector2(48.0, 24.0)
var _sheet: LxSpriteSheet = null
var _catch_t: float = 0.0
var _smoke: LxSceneryLife = null # chimney smoke once it burns (look only)


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "cf_furnace"
	mould_ids = PackedStringArray()
	for m: Variant in (props.get("moulds", []) as Array):
		mould_ids.append(str(m))
	sets_flag = str(props.get("sets_flag", ""))
	size = LxMapFormat.to_vec2(props.get("size", [48, 24]), Vector2(48.0, 24.0))
	radius = maxf(size.x, size.y) * 0.5
	_sheet = LxSpriteSheet.load_sheet(SHEET_PATH)
	_smoke = LxSceneryLife.from_spec({"smoke": [0, -47]}, pos)
	if not sets_flag.is_empty() and Lx.state != null and bool(Lx.state.story_flags.get(sets_flag, false)):
		lit = true
	z_index = 0


func is_solid() -> bool:
	return active


func get_solid_rect() -> Rect2:
	return Rect2(pos - size * 0.5, size) if active else Rect2()


func _moulds() -> Array[LxCfMould]:
	var out: Array[LxCfMould] = []
	if region == null or not region.has_method("find_interactable"):
		return out
	for mid: String in mould_ids:
		var it: Variant = region.call("find_interactable", mid)
		if it is LxCfMould and is_instance_valid(it):
			out.append(it as LxCfMould)
	return out


func tick(dt: float) -> void:
	super.tick(dt)
	var ms: Array[LxCfMould] = _moulds()
	if lit:
		for m: LxCfMould in ms:
			if not m.blaze:
				m.blaze = true
				m.queue_redraw()
	elif ms.size() == mould_ids.size() and not ms.is_empty():
		var wid: int = ms[0].wave_id
		var all_same: bool = wid != 0
		for m: LxCfMould in ms:
			all_same = all_same and m.flare_t > 0.0 and m.wave_id == wid
		if all_same:
			catch_fire()
	if _catch_t > 0.0:
		_catch_t = maxf(0.0, _catch_t - dt)
	queue_redraw()


func catch_fire() -> void:
	if lit:
		return
	lit = true
	_catch_t = CATCH_SECS
	for m: LxCfMould in _moulds():
		m.blaze = true
	if not sets_flag.is_empty() and Lx.state != null:
		Lx.state.story_flags[sets_flag] = true
	_emit_sfx("furnace_draw")
	_notify_linked_targets(true)
	var lighting: LxDarknessLayer = LxDarknessLayer.active_instance
	if is_instance_valid(lighting):
		lighting.add_burst_light(pos + Vector2(0.0, -16.0), 150.0, 0.7 if LxHudFx.flash_reduced() else 1.0, 0.9)
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.3)
	if region != null and region.has_method("save_interactables_to_state"):
		region.call("save_interactables_to_state")


func save_state() -> Dictionary:
	return {"lit": true} if lit else {}


func load_state(d: Dictionary) -> void:
	if bool(d.get("lit", false)):
		lit = true


func get_light_pool() -> Vector4:
	if lit:
		return Vector4(pos.x, pos.y - 18.0, 96.0, 0.9)
	return Vector4.ZERO


## The firedog's heat query (luxel/enemies/firedog/heat.gd; room_foes/cliff_foundry.md). The pool's centre sits in the
## wall behind the furnace, so a plain pool would be shaded by the furnace's own body: lit, its glare reaches the hall
## floor inside the drawn pool's warm part (72 px) on a clear line from the firebox mouth. Carts, the cope and the
## moulds cast its shadows.
func lights_point(p: Vector2) -> bool:
	if not lit or p.y < pos.y - size.y * 0.5:
		return false
	var pool: Vector4 = get_light_pool()
	if p.distance_to(Vector2(pool.x, pool.y)) > pool.z * 0.75:
		return false
	var half: float = size.x * 0.5 - 4.0
	var mouth: Vector2 = Vector2(clampf(p.x, pos.x - half, pos.x + half), pos.y + size.y * 0.5 + 2.0)
	return LxToyDraw._clear_light_view(region, mouth, p, self, null)


## Where a cold firedog goes to warm up (the firebox mouth); it only counts while lit (lights_point).
var fire: Vector2:
	get:
		return Vector2(pos.x, pos.y + size.y * 0.5 + 8.0)


func _draw() -> void:
	if _sheet == null:
		return
	var base := Vector2(0.0, size.y * 0.5)
	_sheet.draw_prop(self, base, "furnace", 0.0)
	var red: bool = LxHudFx.flash_reduced()
	var t: float = 0.0 if red else _clock
	var ms: Array[LxCfMould] = _moulds()
	# the three flue mouths across the hood (sprite x 11/27/43, y 26..28): each glows while its mould burns
	var flue_x: Array[float] = [-17.0, -1.0, 15.0]
	for i: int in range(mini(ms.size(), 3)):
		var on: bool = lit or ms[i].burning()
		if not on:
			continue
		var k: float = 1.0 if lit else clampf(ms[i].flare_t / LxCfMould.FLARE_SECS, 0.0, 1.0)
		var fx: float = flue_x[i]
		draw_rect(Rect2(Vector2(fx - 2.0, -17.0), Vector2(5.0, 3.0)), PAL["coral"] as Color)
		if k > 0.3:
			draw_rect(Rect2(Vector2(fx - 1.0, -16.0), Vector2(3.0, 2.0)), PAL["apricot"] as Color)
		if k > 0.7:
			draw_rect(Rect2(Vector2(fx, -16.0), Vector2(1.0, 1.0)), PAL["gold"] as Color)
	if not lit:
		_draw_cold(t, red)
		return
	# the firebox (sprite x 21..34, y 43..55) roars: tongues from the grate up to the arch, a white-gold bed of coals
	var boost: float = _catch_t / CATCH_SECS
	for j: int in range(7):
		var x: float = -7.0 + float(j) * 2.0
		var h: float = roundf(7.0 + 3.0 * boost + (0.0 if red else 2.0 * sin(t * 9.0 + float(j) * 1.9)))
		draw_rect(Rect2(Vector2(x, 12.0 - h), Vector2(2.0, h)), PAL["coral"] as Color)
		draw_rect(Rect2(Vector2(x, 13.0 - maxf(2.0, h - 3.0)), Vector2(1.0, maxf(1.0, h - 4.0))), PAL["apricot"] as Color)
	draw_rect(Rect2(Vector2(-6.0, 8.0), Vector2(12.0, 4.0)), PAL["apricot"] as Color)
	draw_rect(Rect2(Vector2(-5.0, 9.0), Vector2(10.0, 3.0)), PAL["gold"] as Color)
	draw_rect(Rect2(Vector2(-2.0, 10.0), Vector2(4.0, 1.0)), PAL["cream"] as Color)
	# heat on the arch's iron frame and a spark now and then from the chimney
	draw_rect(Rect2(Vector2(-6.0, -4.0), Vector2(12.0, 1.0)), PAL["coral"] as Color)
	if _smoke != null:
		_smoke.draw_smoke(self)
	if not red:
		for k2: int in range(3):
			var sp: float = fposmod(t * 0.9 + float(k2) * 0.37, 1.0)
			var spc: Color = (PAL["gold"] if sp < 0.3 else (PAL["apricot"] if sp < 0.7 else PAL["coral"])) as Color
			draw_rect(Rect2(Vector2(roundf(sin(t * 3.1 + float(k2) * 2.0) * 2.0 + float(k2 - 1) * 2.0), roundf(-43.0 - sp * 14.0)), Vector2(1.0, 1.0)), spc)
		_draw_hall_motes(t)


## Cold, the furnace isn't dead: two coals breathe dull red in the grate (no light, so the hall's dark read holds).
func _draw_cold(t: float, red: bool) -> void:
	var b: float = 0.5 if red else 0.5 + 0.5 * sin(t * 1.3)
	draw_rect(Rect2(Vector2(-3.0, 11.0), Vector2(2.0, 1.0)), (PAL["coral"] if b > 0.8 else PAL["wine"]) as Color)
	draw_rect(Rect2(Vector2(2.0, 11.0), Vector2(1.0, 1.0)), (PAL["wine"] if b > 0.35 else PAL["plum"]) as Color)


## Lit, dust and ash hang in the furnace's light over the casting floor and rise slowly through it.
func _draw_hall_motes(t: float) -> void:
	for i: int in range(9):
		var fi: float = float(i)
		var u: float = fposmod(t * (0.05 + fmod(fi * 0.013, 0.03)) + fi * 0.271, 1.0)
		var x: float = roundf(-58.0 + fmod(fi * 37.0, 116.0) + sin(t * 0.7 + fi * 1.9) * 3.0)
		var y: float = roundf(64.0 - u * 84.0)
		var c: Color = (PAL["gold"] if (i % 3 == 0 and u < 0.6) else PAL["apricot"]) as Color
		if u > 0.85:
			c = PAL["coral"] as Color
		draw_rect(Rect2(Vector2(x, y), Vector2(1.0, 1.0)), c)
