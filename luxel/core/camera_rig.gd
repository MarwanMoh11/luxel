class_name LxCameraRig
extends Camera2D
## Pixel-snapped camera that always follows Wick on every island. The view is 320x180, or wider on
## phones (LxView: wide mode); a map narrower than the view is centred, its edge shows the clear colour.
## Marwan (2026-11-28): "The camera should always stick on the character."
## No room locks, no screen slides, no pans to points of interest and no boss framing.
## The only framing rule left is clamping to the outer edge of the current map
## (`world_bounds` = the whole region), so the view never shows outside it.
## Screen shake and hit kicks are short offsets that always settle back on Wick.
## The one scripted exception is Pip's arrival on 2:overworld (LxPipIntro): set_cinematic_focus() blends
## toward a two-shot that keeps Wick in frame, and clear_cinematic_focus() hands back to Wick-follow.
## The one gameplay exception (Marwan, 2026-12-06, D7 KEEPER): while a Curfew Keeper winds up (his tell) the view
## leans toward him, only as far as it takes to bring him into frame and never past 40 px, then eases back onto Wick
## (luxel/enemies/curfew_keeper/camera_lean.gd). Nothing else leans it.

const VIEW_SIZE := Vector2(320.0, 180.0) # desktop size; the live size is LxView.size()
const KeeperLean := preload("res://luxel/enemies/curfew_keeper/camera_lean.gd")

var world_bounds: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)
## Kept for old callers and tests; always false (the camera never locks to a room).
var room_lock: bool = false
var shake_scale: float = 1.0 # 0.0..1.0 from Options screen_shake 0..100

var _target_pos: Vector2 = Vector2(160.0, 90.0)
var _shake_trauma: float = 0.0
var _shake_clock: float = 0.0
var _shake_seed: float = 0.0
var _kick_offset: Vector2 = Vector2.ZERO
var _kick_vel: Vector2 = Vector2.ZERO
var _lean: Vector2 = Vector2.ZERO # the Keeper's wind-up lean (KeeperLean), eased
var _lean_on: Vector2 = Vector2.ZERO # how far the lean moved the view this frame (after the map clamp)
# Cinematic focus (Pip's arrival only): weight 0..1 eased by smoothstep; retargets ease the point.
var _cine_on: bool = false
var _cine_w: float = 0.0
var _cine_w_from: float = 0.0
var _cine_w_to: float = 0.0
var _cine_w_t: float = 0.0
var _cine_w_s: float = 0.0
var _cine_point: Vector2 = Vector2.ZERO
var _cine_from: Vector2 = Vector2.ZERO
var _cine_to: Vector2 = Vector2.ZERO
var _cine_move_t: float = 0.0
var _cine_move_s: float = 0.0
# Render interpolation (LxInterp, big screens A1): the tick's unrounded centre, the centre drawn this frame, and a cut.
var _sim_center: Vector2 = Vector2(160.0, 90.0)
var _draw_center: Vector2 = Vector2(160.0, 90.0)
var _interp_cut: bool = true


func _ready() -> void:
	enabled = true
	position_smoothing_enabled = false
	var listener := AudioListener2D.new()
	listener.name = "AudioListener"
	add_child(listener)
	listener.make_current()


## `bounds` must be the whole map (region) rect: it is only an edge clamp.
## `_locked_room` is ignored; the camera never locks to a room or arena.
func set_bounds(bounds: Rect2, _locked_room: bool = false) -> void:
	world_bounds = bounds
	room_lock = false


func snap_to(pos: Vector2) -> void:
	_kick_offset = Vector2.ZERO
	_kick_vel = Vector2.ZERO
	_lean = Vector2.ZERO
	_lean_on = Vector2.ZERO
	_shake_trauma = 0.0
	_shake_clock = 0.0
	_reset_cinematic()
	_target_pos = _clamp_center(pos)
	_sim_center = _target_pos
	_draw_center = _target_pos
	_interp_cut = true
	LxInterp.cut_camera(_target_pos)
	global_position = _target_pos.round()


## Blends the camera centre toward `world_pos` over `blend_s` (smoothstep). A later call while the focus is
## on eases the focus point to the new spot over `blend_s`. Wick-follow and the map clamp stay underneath.
func set_cinematic_focus(world_pos: Vector2, blend_s: float = 0.8) -> void:
	if not world_pos.is_finite():
		return
	var bs: float = maxf(0.0, blend_s)
	if _cine_w <= 0.001 and not _cine_on:
		_cine_point = world_pos
		_cine_from = world_pos
		_cine_to = world_pos
		_cine_move_t = 0.0
		_cine_move_s = 0.0
	else:
		_cine_from = _cine_point
		_cine_to = world_pos
		_cine_move_t = 0.0
		_cine_move_s = bs
		if bs <= 0.0:
			_cine_point = world_pos
	_cine_on = true
	_start_weight(1.0, bs)
	if bs <= 0.0:
		_interp_cut = true # a cut, never a slide (LxInterp)


## Hands the camera back to Wick-follow over `blend_s` (smoothstep); 0 snaps back at once.
func clear_cinematic_focus(blend_s: float = 0.6) -> void:
	if not _cine_on and _cine_w <= 0.0:
		return
	_cine_on = false
	_start_weight(0.0, maxf(0.0, blend_s))
	if blend_s <= 0.0:
		_interp_cut = true


func is_cinematic() -> bool:
	return _cine_on or _cine_w > 0.0


func _start_weight(to_w: float, secs: float) -> void:
	_cine_w_from = _cine_w
	_cine_w_to = to_w
	_cine_w_t = 0.0
	_cine_w_s = secs
	if secs <= 0.0:
		_cine_w = to_w


func _reset_cinematic() -> void:
	_cine_on = false
	_cine_w = 0.0
	_cine_w_from = 0.0
	_cine_w_to = 0.0
	_cine_w_s = 0.0
	_cine_move_s = 0.0


func _tick_cinematic(dt: float) -> void:
	if _cine_w_s > 0.0 and _cine_w_t < _cine_w_s:
		_cine_w_t = minf(_cine_w_s, _cine_w_t + dt)
		var e: float = _cine_w_t / _cine_w_s
		_cine_w = lerpf(_cine_w_from, _cine_w_to, e * e * (3.0 - 2.0 * e))
	if _cine_move_s > 0.0 and _cine_move_t < _cine_move_s:
		_cine_move_t = minf(_cine_move_s, _cine_move_t + dt)
		var m: float = _cine_move_t / _cine_move_s
		_cine_point = _cine_from.lerp(_cine_to, m * m * (3.0 - 2.0 * m))
	if not _cine_on and _cine_w <= 0.0005:
		_cine_w = 0.0


## Former dungeon screen slide. The camera follows Wick across room lines now; no-op.
func slide_to_room(_room_rect: Rect2, _duration: float = 0.0) -> void:
	pass


func add_shake(intensity: float) -> void:
	if _shake_trauma <= 0.02 and intensity > 0.02:
		_shake_seed = fmod(_shake_seed + 1.6180339, TAU)
	_shake_trauma = clampf(maxf(_shake_trauma, intensity), 0.0, 1.0)


func add_kick(dir: Vector2, px: float = 3.0) -> void:
	if shake_scale <= 0.01 or dir.length_squared() <= 0.0001:
		return
	var fr_k: float = 0.55 if (Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))) else 1.0
	var target_kick: Vector2 = dir.normalized() * clampf(px, 0.5, 5.0) * shake_scale * fr_k
	if target_kick.length_squared() >= _kick_offset.length_squared():
		_kick_offset = target_kick
		_kick_vel = target_kick * 5.0
	else:
		_kick_vel += target_kick * 3.5


## Former pan toward a point of interest (beacons, shrines, bosses, skiff look-ahead). No-op.
func trigger_focus_nudge(_world_pos: Vector2, _duration: float = 0.55) -> void:
	pass


## Former one-time room-entry camera hint (manor rooms, opened arches). Never pans; always false.
func trigger_room_hint(_world_pos: Vector2, _hint_key: String = "", _duration: float = 0.0) -> bool:
	return false


func cancel_room_hint(_fast_return: bool = true) -> void:
	pass


func is_room_hint_active() -> bool:
	return false


func follow(target: Vector2, dt: float) -> void:
	_target_pos = _clamp_center(target)
	var lean_to: Vector2 = KeeperLean.target(target, _target_pos)
	var lr: float = KeeperLean.IN_RATE if lean_to.length_squared() > _lean.length_squared() else KeeperLean.OUT_RATE
	_lean = _lean.lerp(lean_to, 1.0 - exp(-lr * maxf(0.0, dt)))
	if lean_to == Vector2.ZERO and _lean.length_squared() < 0.09:
		_lean = Vector2.ZERO
	_lean_on = Vector2.ZERO
	if _lean != Vector2.ZERO:
		var unleaned: Vector2 = _target_pos
		_target_pos = _clamp_center(_target_pos + _lean)
		_lean_on = _target_pos - unleaned
	if _cine_on or _cine_w > 0.0:
		_tick_cinematic(dt)
		_target_pos = _target_pos.lerp(_clamp_center(_cine_point), clampf(_cine_w, 0.0, 1.0))
	var shake_off: Vector2 = Vector2.ZERO
	if _shake_trauma > 0.02:
		_shake_clock += dt
		var fr_sh: float = 0.45 if (Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))) else 1.0
		var mag: float = _shake_trauma * _shake_trauma * 6.5 * shake_scale * fr_sh
		var t30: float = floorf(_shake_clock * 30.0) / 30.0
		var sx: float = sin(t30 * 53.0 + _shake_seed) * 0.65 + sin(t30 * 89.0 + _shake_seed * 2.1) * 0.35
		var sy: float = cos(t30 * 47.0 + _shake_seed * 1.3) * 0.65 + sin(t30 * 79.0 - _shake_seed * 1.7) * 0.35
		shake_off = Vector2(sx * mag, sy * mag)
		_shake_trauma = maxf(0.0, _shake_trauma - dt * 2.6)
	else:
		_shake_trauma = 0.0
		_shake_clock = 0.0
	if _kick_offset.length_squared() > 0.0025 or _kick_vel.length_squared() > 0.25:
		var sdt: float = minf(dt, 0.033)
		var acc: Vector2 = -_kick_offset * 340.0 - _kick_vel * 26.0
		_kick_vel += acc * sdt
		_kick_offset = (_kick_offset + _kick_vel * sdt).limit_length(6.0)
	else:
		_kick_offset = Vector2.ZERO
		_kick_vel = Vector2.ZERO
	_sim_center = _target_pos + shake_off + _kick_offset
	global_position = _sim_center.round()


## The tick's camera centre before rounding (LxInterp blends it between ticks).
func sim_center() -> Vector2:
	return _sim_center


## The centre drawn this frame, unrounded (interpolated when LxInterp is on). Package B presents from this for a
## sub-pixel camera; darkness and overlays that place things on screen should use it too (A2/A3).
func draw_center() -> Vector2:
	return _draw_center if LxInterp.enabled() else _sim_center


## LxInterp: draw this frame at `c` (rounded to the present grid: whole game pixels until package B).
func interp_show(c: Vector2) -> void:
	_draw_center = c
	var p: Vector2 = LxInterp.snap(c)
	if global_position != p:
		global_position = p


## LxInterp: back to the tick's own (rounded) position before the next tick, so gameplay reads what it always did.
func interp_restore() -> void:
	_draw_center = _sim_center
	var p: Vector2 = _sim_center.round()
	if global_position != p:
		global_position = p


## True once after a snap or a cut (snap_to, a zero-blend cinematic focus): LxInterp shows it at once.
func take_interp_cut() -> bool:
	var c: bool = _interp_cut
	_interp_cut = false
	return c


## Where the camera centre should be for `pos` (Wick), i.e. `pos` clamped to the map edge.
func follow_center_for(pos: Vector2) -> Vector2:
	return _clamp_center(pos)


## Gameplay's "on screen" (foes' attack gates, the Keeper's chains): Wick's own frame. The Keeper's wind-up lean is a
## look only, so it never changes what counts as on screen (D7: with it, his chains read the leaned view and the
## curfew_keeper_check fights changed).
func is_on_screen(world_pos: Vector2, margin: float = 8.0) -> bool:
	var half: Vector2 = LxView.half() + Vector2(margin, margin)
	var d: Vector2 = (world_pos - (global_position - _lean_on)).abs()
	return d.x <= half.x and d.y <= half.y


func _clamp_center(pos: Vector2) -> Vector2:
	var half: Vector2 = LxCinematic.world_half() # a cutscene may show more (LxCinematic); else LxView.half()
	var min_x: float = world_bounds.position.x + half.x
	var max_x: float = world_bounds.end.x - half.x
	var min_y: float = world_bounds.position.y + half.y
	var max_y: float = world_bounds.end.y - half.y
	var cx: float = world_bounds.get_center().x if min_x >= max_x else clampf(pos.x, min_x, max_x)
	var cy: float = world_bounds.get_center().y if min_y >= max_y else clampf(pos.y, min_y, max_y)
	return Vector2(cx, cy)
