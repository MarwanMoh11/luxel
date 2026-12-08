class_name LxPhysMoverWall
extends LxToy
## Solid sliding masonry/iron wall along `path` at `speed`, controlled by `on_signal` (or auto pingpong).
## Pushes Wick cleanly ahead of its face and safely ejects if crushed — never traps Wick!
## look "bookcase" (manor_r7): a rolling library shelf from the manor_gallery sheet (`sprite`), with a crown jewel in the
## colour of whatever moves it (`jewel`), a coral lock while a veto source holds it (toy.gd veto_signals), a rattle when
## it is pulled against that lock, and it nudges a free-hanging lantern ahead of its face instead of swallowing it.
## pin_flag: once that story flag is set the wall sits at its path end for good, whatever its inputs say
## (manor_r7: walking out through the exit kicks a brass wedge under the shelf, so every later trip is free).

const GALLERY_SHEET: String = "res://luxel/art/props/manor_gallery.json"

var path: Array[Vector2] = []
var speed: float = 48.0
var sig_mode: String = "move" # "move" (powered -> end, unpowered -> start), "toggle", "auto"
var _path_t: float = 0.0
var _dir_sign: int = 1
var _target_end: bool = false
var look: String = ""
var sprite_key: String = "bookcase_a"
var jewel_c: Color = Color("78a9da")
var _sheet: LxSpriteSheet = null
var _rattle_t: float = 0.0
var _lock_t: float = 0.0
var pin_flag: String = ""
var _was_pinned: bool = false


func _toy_setup() -> void:
	kind = "mover_wall"
	size = _parse_size(props.get("size", [24.0, 24.0]), Vector2(24.0, 24.0))
	radius = maxf(size.x, size.y) * 0.5
	path = LxPhysDraw.parse_path(props.get("path", []), pos)
	speed = maxf(10.0, float(props.get("speed", 48.0)))
	sig_mode = str(props.get("on_signal", "move")).strip_edges().to_lower()
	look = str(props.get("look", "")).strip_edges().to_lower()
	if look == "bookcase":
		sprite_key = str(props.get("sprite", "bookcase_a"))
		jewel_c = PAL.get(str(props.get("jewel", "sky")), PAL["sky"]) as Color
		_sheet = LxSpriteSheet.load_sheet(GALLERY_SHEET)
	pin_flag = str(props.get("pin_flag", "")).strip_edges()
	_path_t = 0.0
	_dir_sign = 1
	_target_end = powered
	if not path.is_empty():
		pos = path[0]
		position = pos.round()
	if _pinned() and path.size() >= 2:
		_target_end = true
		_path_t = 1.0
		pos = path[path.size() - 1]
		position = pos.round()
	_was_pinned = _pinned()
	queue_redraw()


func _pinned() -> bool:
	return not pin_flag.is_empty() and LxRegionLoader.check_flag_static(pin_flag)


func _on_power_changed(is_on: bool) -> void:
	if _pinned():
		_target_end = true
		queue_redraw()
		return
	if sig_mode == "toggle":
		if is_on:
			_target_end = not _target_end
	else:
		_target_end = is_on
	_emit_sfx(str(props.get("move_sfx", "wood_shift" if look == "bookcase" else "golem_stomp")))
	queue_redraw()


func on_signal(from_id: String, is_on: bool) -> void:
	var was_locked: bool = is_vetoed()
	super.on_signal(from_id, is_on)
	if look != "bookcase":
		return
	var locked: bool = is_vetoed() and not _pinned()
	if locked and not was_locked:
		_lock_t = 0.35
		_emit_sfx("door_locked")
	if locked and _pulled_any():
		_rattle_t = 0.45
	queue_redraw()


func _pulled_any() -> bool:
	var veto_v: Variant = props.get("veto_signals", [])
	for k: Variant in _in_signals.keys():
		if veto_v is Array and (veto_v as Array).has(k):
			continue
		if bool(_in_signals[k]):
			return true
	return false


func is_solid() -> bool:
	return active


func blocks_sight() -> bool:
	return active


func get_solid_rect() -> Rect2:
	return Rect2(pos - size * 0.5, size) if active else Rect2()


func _total_len() -> float:
	var total: float = 0.0
	for i: int in range(path.size() - 1):
		total += path[i].distance_to(path[i + 1])
	return total


func _pos_at_dist(d_px: float) -> Vector2:
	if path.size() < 2:
		return pos
	var rem: float = clampf(d_px, 0.0, _total_len())
	for i: int in range(path.size() - 1):
		var slen: float = path[i].distance_to(path[i + 1])
		if rem <= slen or i == path.size() - 2:
			return path[i].lerp(path[i + 1], clampf(rem / maxf(0.01, slen), 0.0, 1.0))
		rem -= slen
	return path[path.size() - 1]


func tick(dt: float) -> void:
	super.tick(dt)
	if _rattle_t > 0.0 or _lock_t > 0.0:
		_rattle_t = maxf(0.0, _rattle_t - dt)
		_lock_t = maxf(0.0, _lock_t - dt)
		queue_redraw()
	elif look == "bookcase" and is_vetoed() and _pulled_any() and not _pinned() and not LxHudFx.flash_reduced():
		_rattle_t = 0.45   # keeps straining while it is held
	if not _was_pinned and _pinned():
		_was_pinned = true
		_target_end = true
		_emit_sfx("key_drop")
		queue_redraw()
	if not active or path.size() < 2:
		return
	var total: float = _total_len()
	if total <= 0.5:
		return
	var old_pos: Vector2 = pos
	var cur_d: float = _path_t * total
	if sig_mode == "auto":
		cur_d += float(_dir_sign) * speed * dt
		if cur_d >= total:
			cur_d = total
			_dir_sign = -1
		elif cur_d <= 0.0:
			cur_d = 0.0
			_dir_sign = 1
	else:
		var goal_d: float = total if _target_end else 0.0
		cur_d = move_toward(cur_d, goal_d, speed * dt)
	_path_t = clampf(cur_d / total, 0.0, 1.0)
	pos = _pos_at_dist(cur_d)
	position = pos.round()
	var delta: Vector2 = pos - old_pos
	if delta.length_squared() > 0.00001:
		if Lx.player is LxWick and is_instance_valid(Lx.player):
			LxPhysDraw.safe_eject_wick(Lx.player as Node2D, get_solid_rect(), region, id, delta)
			_nudge_free_lantern(Lx.player as LxWick, delta)
		queue_redraw()


func _nudge_free_lantern(w: LxWick, delta: Vector2) -> void:
	# A thrown lantern left hanging in the shelf's path rides ahead of its face (a hooked one never sits in a path).
	var lan: LxLantern = w.lantern
	if lan == null or not is_instance_valid(lan) or lan.state != LxLantern.State.HANGING:
		return
	var r: Rect2 = get_solid_rect().grow(3.0)
	if not r.has_point(lan.pos):
		return
	var d: Vector2 = delta.normalized()
	var push_to: Vector2 = lan.pos
	if absf(d.x) >= absf(d.y):
		push_to.x = (r.end.x if d.x > 0.0 else r.position.x) + signf(d.x)
	else:
		push_to.y = (r.end.y if d.y > 0.0 else r.position.y) + signf(d.y)
	lan.pos = push_to
	lan.prev_pos = push_to
	lan.global_position = push_to.round()


func save_state() -> Dictionary:
	var d: Dictionary = super.save_state()
	if persist:
		d["path_t"] = _path_t
		d["target_end"] = _target_end
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	if persist and d.has("path_t"):
		_path_t = clampf(float(d.get("path_t", 0.0)), 0.0, 1.0)
		_target_end = bool(d.get("target_end", false))
		pos = _pos_at_dist(_path_t * _total_len())
		position = pos.round()
	queue_redraw()


func _draw() -> void:
	if look == "bookcase" and _sheet != null:
		_draw_bookcase()
		return
	var c_void: Color = PAL["void"] as Color
	var c_night: Color = PAL["night"] as Color
	var c_dusk: Color = PAL["dusk"] as Color
	var c_mauve: Color = PAL["mauve"] as Color
	var c_stone: Color = PAL["stone"] as Color
	var c_plum: Color = PAL["plum"] as Color
	var c_cream: Color = PAL["cream"] as Color

	LxPhysDraw.draw_track_line(self, pos, path, c_night, c_dusk, biome("hi") if _target_end else c_mauve)
	var r := Rect2((-size * 0.5).round(), size.round())
	# Tall 2.5D sliding masonry block (top plateau + darker shaded front wall face!)
	LxPhysDraw.draw_shadow_rect(self, r, Vector2(2.0, 3.0), 0.48)
	var wall_r := Rect2(r.position.x, r.position.y - 3.0, r.size.x, r.size.y + 3.0)
	var face_h: float = minf(6.0, floorf(wall_r.size.y * 0.38))
	var top_r := Rect2(wall_r.position, Vector2(wall_r.size.x, wall_r.size.y - face_h))
	var front_r := Rect2(wall_r.position.x, top_r.end.y - 1.0, wall_r.size.x, face_h + 1.0)
	LxPhysDraw.draw_bevel_box(self, front_r, c_night, c_dusk, c_void, c_void)
	LxPhysDraw.draw_bevel_box(self, top_r, c_dusk, c_stone if _target_end else c_mauve, c_night, c_void, biome("hi"))
	# Vertical riveted iron binder straps across top & front face
	for sx: float in [wall_r.position.x + 4.0, wall_r.end.x - 6.0]:
		draw_rect(Rect2(sx, wall_r.position.y + 1.0, 2.0, wall_r.size.y - 2.0), c_night)
		draw_rect(Rect2(sx, wall_r.position.y + 1.0, 1.0, top_r.size.y - 2.0), c_stone if _target_end else c_mauve)
	# Ashlar stone joint line on front face
	var fy: float = roundf(front_r.position.y + front_r.size.y * 0.5)
	draw_line(Vector2(front_r.position.x + 2.0, fy), Vector2(front_r.end.x - 3.0, fy), c_void, 1.0)
	# Central carved signal jewel boss on top face
	var cy: float = roundf(top_r.get_center().y)
	draw_rect(Rect2(-4.0, cy - 3.0, 8.0, 6.0), c_void)
	draw_rect(Rect2(-3.0, cy - 2.0, 6.0, 4.0), biome("hi") if _target_end else c_plum)
	draw_rect(Rect2(-2.0, cy - 1.0, 4.0, 2.0), biome("glow") if _target_end else c_dusk)
	if _target_end:
		draw_rect(Rect2(-1.0, cy - 1.0, 2.0, 1.0), c_cream)


func _draw_bookcase() -> void:
	var c_void: Color = PAL["void"] as Color
	var red: bool = LxHudFx.flash_reduced()
	var base_y: float = roundf(size.y * 0.5)
	# brass floor rails the castors run in, the whole length of the path
	if path.size() >= 2:
		var a: Vector2 = (path[0] - pos).round()
		var b: Vector2 = (path[path.size() - 1] - pos).round()
		for off: float in [-12.0, 11.0]:
			var o := Vector2(off, base_y - 1.0) if absf(b.x - a.x) >= absf(b.y - a.y) else Vector2(off, 0.0)
			draw_line(a + o + Vector2(0.0, 1.0), b + o + Vector2(0.0, 1.0), Color(c_void, 0.7), 1.0)
			draw_line(a + o, b + o, PAL["plum"] as Color, 1.0)
	# soft contact shadow under the plinth
	draw_rect(Rect2(-15.0, base_y - 3.0, 32.0, 4.0), Color(c_void, 0.45))
	var shake := Vector2.ZERO
	if _rattle_t > 0.0 and not red:
		shake.x = 1.0 if int(floorf(_clock * 30.0)) % 2 == 0 else -1.0
	var origin := Vector2(0.0, base_y) + shake
	_sheet.draw_prop(self, origin, sprite_key, 0.0)
	# crown jewel: the colour of the portrait that moves this shelf; bright while it is pulled
	var jp: Vector2 = origin + Vector2(-2.0, -41.0)
	var pulled: bool = _pulled_any()
	var pinned: bool = _pinned()
	var locked: bool = is_vetoed() and not pinned
	var jc: Color = jewel_c
	draw_rect(Rect2(jp, Vector2(4.0, 4.0)), (PAL["dusk"] as Color) if not (pulled or powered) else jc)
	if pulled or powered:
		draw_rect(Rect2(jp, Vector2(2.0, 1.0)), PAL["cream"] as Color)
	else:
		draw_rect(Rect2(jp + Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(jc, 0.55))
	if locked:
		_draw_veto_lock(origin)
	if pinned and _path_t > 0.98:
		_draw_wedge(origin)


func _draw_wedge(origin: Vector2) -> void:
	# a brass doorstop kicked under the castor on the doorway side: the shelf is propped open for good
	var dir_x: float = signf((path[0] - path[path.size() - 1]).x) if path.size() >= 2 else 1.0
	var bx: float = origin.x + dir_x * 13.0
	var by: float = origin.y - 1.0
	var c_void: Color = PAL["void"] as Color
	draw_rect(Rect2(bx - 4.0, by - 3.0, 9.0, 5.0), c_void)
	for i: int in range(3):
		var w: float = 7.0 - float(i) * 2.0
		var x0: float = bx - 3.0 if dir_x > 0.0 else bx + 4.0 - w
		draw_rect(Rect2(x0, by - float(i) - 1.0, w, 1.0), (PAL["gold"] as Color) if i == 2 else (PAL["apricot"] as Color))
	draw_rect(Rect2(bx - 3.0, by, 7.0, 1.0), PAL["plum"] as Color)


func _draw_veto_lock(origin: Vector2) -> void:
	# Two coral bars chained across the shelves with a hasp in the middle: the Steward is holding this one shut.
	var c_coral: Color = PAL["coral"] as Color
	var c_wine: Color = PAL["wine"] as Color
	var c_void: Color = PAL["void"] as Color
	var grow: float = 1.0 + clampf(_lock_t / 0.35, 0.0, 1.0) * (0.0 if LxHudFx.flash_reduced() else 1.0)
	for y: float in [-30.0, -16.0]:
		var yy: float = origin.y + y
		draw_rect(Rect2(origin.x - 15.0, yy - 1.0, 30.0, 3.0), c_void)
		draw_rect(Rect2(origin.x - 14.0, yy, 28.0, 1.0), c_coral)
		for lx: float in [-10.0, -4.0, 2.0, 8.0]:
			draw_rect(Rect2(origin.x + lx, yy - 1.0, 2.0, 1.0), c_wine)
	var hp := Vector2(origin.x - 3.0, origin.y - 27.0)
	draw_rect(Rect2(hp - Vector2(1.0, 1.0) * grow, Vector2(8.0, 10.0) + Vector2(2.0, 2.0) * grow), c_void)
	draw_rect(Rect2(hp, Vector2(7.0, 8.0)), c_coral)
	draw_rect(Rect2(hp + Vector2(1.0, 0.0), Vector2(5.0, 1.0)), PAL["apricot"] as Color)
	draw_rect(Rect2(hp + Vector2(3.0, 3.0), Vector2(1.0, 3.0)), c_void)
