class_name LxMnFoyerDoor
extends LxDoor
## One of the Grand Foyer's flag-gated ways (1:manor_r1), drawn as what it is so its state reads without text
## (sheet `manor_foyer`). The door logic is LxDoor's (kind "door", `requires_flags`, persisted when opened, the exit's
## `locked_door_id`); only the look, the opening moment and the light change:
## - look "gallery": the door to the Hall of Eyes' gallery stair. Shut it has no handle and no keyhole on this side:
##   it is bolted from the stair, and opens once Wick has come down it (`manor_gallery_stair`).
## - look "lift": the dumbwaiter. Shut it is a brass lattice over an empty shaft; the car comes down once it has been
##   sent from the Valet's workshop (`manor_dumbwaiter`), its lamp lit.
## - look "balcony": the double doors up to the Whispering Balustrade. Two iron lock plates, one per key (`plates`);
##   each lights gold while Wick holds its key, and the doors open in front of him when he walks up with both. An
##   empty plate is a small iron plate with a dark keyhole. Opening them uses up the keys their plates name
##   (`consume_keys`: [{dungeon, kind}]), so the key count on the HUD goes down as the keys are spent.
## - look "hatch": a floor hatch (the pantry's coal chute, 1:manor_r3; `sheet` names the props sheet): two oak leaves
##   shut, the dark throat open. Opens without light spilling out.
## Each stands in its wall gap (the LxDoorGapSnap rule). A way that opens does so with a short swing and a warm spill of light from beyond; open ways stay lit.
## Props: look, near_open (px; >0 = a ward way only opens with Wick that close), plates [{flag, x, y, tint}],
## consume_keys [{dungeon, kind}], sheet (a props sheet path in place of the foyer's).

const FOYER_SHEET: String = "res://luxel/art/props/manor_foyer.json"

var look: String = "gallery"
var near_open: float = 0.0
var plates: Array[Dictionary] = []
var _sheet: LxSpriteSheet = null
var _plate_lit: Array[bool] = []
var consume_keys: Array[Dictionary] = []


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	look = str(props.get("look", "gallery")).strip_edges().to_lower()
	near_open = maxf(0.0, float(props.get("near_open", 0.0)))
	plates.clear()
	var raw: Variant = props.get("plates", [])
	if raw is Array:
		for p: Variant in raw:
			if p is Dictionary:
				plates.append(p as Dictionary)
	_plate_lit.clear()
	for _p: Dictionary in plates:
		_plate_lit.append(false)
	consume_keys.clear()
	var ck: Variant = props.get("consume_keys", [])
	if ck is Array:
		for k: Variant in ck:
			if k is Dictionary:
				consume_keys.append(k as Dictionary)
	_sheet = LxSpriteSheet.load_sheet(str(props.get("sheet", FOYER_SHEET)))
	_refresh_plates()
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	if _refresh_plates():
		queue_redraw()
	if opened and (look == "lift" or _open_t > 0.0):
		queue_redraw()


func _refresh_plates() -> bool:
	var changed: bool = false
	for i: int in range(plates.size()):
		var on: bool = _flag(str(plates[i].get("flag", "")))
		if on != _plate_lit[i]:
			_plate_lit[i] = on
			changed = true
	return changed


func _flag(fl: String) -> bool:
	if fl.is_empty():
		return false
	if region != null and region.has_method("is_flag_set"):
		return bool(region.call("is_flag_set", fl))
	return Lx.state != null and LxRegionRuntime.flag_truthy(Lx.state.story_flags.get(fl, false))


## A ward way opens in front of Wick (`near_open`), so he sees it happen; the shortcut doors open the moment he arrives
## through them, which is right in front of them anyway.
func _ward_requirements_met() -> bool:
	if not super._ward_requirements_met():
		return false
	if near_open <= 0.0:
		return true
	return Lx.player is Node2D and is_instance_valid(Lx.player) and (Lx.player as Node2D).global_position.distance_to(pos) <= near_open


## Quieter than a broken seal: no seal event, no star decal, no hitstop; a swing, a puff of air and the door's sound.
func _open(persist: bool) -> bool:
	_script_lock_saved.clear()
	opened = true
	_open_t = OPEN_DUR
	if persist and Lx.state != null and not id.is_empty():
		var skey: String = get_state_key()
		if not Lx.state.opened_doors.has(skey):
			Lx.state.opened_doors.append(skey)
			for k: Dictionary in consume_keys:
				Lx.state.consume_key(str(k.get("dungeon", "")), str(k.get("kind", "wick_key")))
		if door_type == "ward_barrier" and not Lx.state.broken_seals.has(skey):
			Lx.state.broken_seals.append(skey)
	_emit_gust(maxf(size.x, size.y) + 18.0, 36.0)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(pos, 56.0, 0.7 if LxHudFx.flash_reduced() else 1.0, 0.45)
	_emit_sfx("door_open")
	if persist:
		_emit_save("door_" + id)
	queue_redraw()
	return true


func get_light_pool() -> Vector4:
	if not active or not opened:
		return Vector4.ZERO
	var swell: float = clampf(_open_t / OPEN_DUR, 0.0, 1.0)
	match look:
		"balcony": return Vector4(pos.x, pos.y + 10.0, 52.0 + swell * 16.0, 0.9)
		"hatch": return Vector4.ZERO
		_:
			if size.x > size.y: # a door in a north wall spills its light south, onto the gallery
				return Vector4(pos.x, pos.y + 12.0, 44.0 + swell * 16.0, 0.85)
			# a side door in its wall gap spills its light into the hall, away from the wall
			var inward: float = 12.0 if pos.x < 256.0 else -12.0
			return Vector4(pos.x + inward, pos.y, (40.0 if look == "lift" else 44.0) + swell * 16.0, 0.85)


func get_interact_prompt() -> String:
	return ""


func _draw() -> void:
	var w: float = roundf(size.x)
	var h: float = roundf(size.y)
	var rattle_dx: float = (1.0 if int(floorf(_rattle_t * 36.0)) % 2 == 0 else -1.0) if (_rattle_t > 0.0 and LxHudFx.shake_enabled()) else 0.0
	var red: bool = LxHudFx.flash_reduced()
	var c_void: Color = PAL["void"] as Color
	var key: String = {"gallery": "gallery_door", "lift": "lift", "balcony": "balcony", "hatch": "chute_hatch"}.get(look, "gallery_door")
	if look == "gallery" and w > h: key = "gallery_door_n" # in a north wall (the gallery's back stair)
	key += "_open" if opened else "_shut"
	if _sheet == null or not _sheet.draw_prop(self, Vector2(rattle_dx, 0.0), key, _clock, Color.WHITE, -1):
		draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), PAL["plum"] as Color if not opened else PAL["dusk"] as Color)
	if not opened and look != "hatch":
		draw_rect(Rect2(-w * 0.5, h * 0.5, w, 1.0), Color(c_void, 0.6))
	match look:
		"lift":
			if opened:
				# the car's lamp on its back wall: a small steady flame
				var fl: float = 0.0 if red else (1.0 if fmod(_clock, 0.5) < 0.25 else 0.0)
				draw_rect(Rect2(5.0, -4.0, 1.0, 2.0 + fl), PAL["apricot"] as Color)
				draw_rect(Rect2(5.0, -3.0, 1.0, 1.0), PAL["cream"] as Color)
		"balcony":
			if not opened:
				# the lock plates (sprite (11,9) and (20,9); anchor (16,8)): gold while their key is held
				for i: int in range(plates.size()):
					var pp: Vector2 = Vector2(float(plates[i].get("x", -5.0 + 9.0 * i)), float(plates[i].get("y", 1.0)))
					var tint: Color = PAL.get(str(plates[i].get("tint", "gold")), PAL["gold"]) as Color
					if _plate_lit[i]:
						draw_rect(Rect2(pp + Vector2(-1.0, -2.0), Vector2(3.0, 5.0)), PAL["apricot"] as Color)
						draw_rect(Rect2(pp + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), tint)
						if not red and fmod(_clock + float(i) * 0.4, 1.6) < 0.2:
							draw_rect(Rect2(pp + Vector2(0.0, -3.0), Vector2(1.0, 1.0)), PAL["cream"] as Color)
					else:
						# an empty plate: a small iron plate with a dark keyhole, rimmed so it reads at 1x
						draw_rect(Rect2(pp + Vector2(-1.0, -2.0), Vector2(3.0, 5.0)), PAL["stone"] as Color)
						draw_rect(Rect2(pp + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), c_void)
						draw_rect(Rect2(pp + Vector2(-1.0, 2.0), Vector2(3.0, 1.0)), tint.darkened(0.35))
	if _open_t > 0.0:
		# the swing: a warm wash fading from the doorway
		var k: float = clampf(_open_t / OPEN_DUR, 0.0, 1.0)
		draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Color(PAL["gold"] as Color, (0.25 if red else 0.45) * k))
