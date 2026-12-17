class_name LxMn2Butler
extends LxToy
## A Lamp Butler of the Banquet Screen Hall (1:manor_r2). Not a fighter: the Manor's night staff keep watch with a
## bullseye lamp (the numbers of the Manor gardens' butlers). The room's rules stand on these; manor_r2_check proves them:
## - Sight: his lamp lights a cone (CONE_R px, half angle CONE_HALF) cut by walls and by every sight-blocking solid (the
##   banquet table, a shut moon gate), and he hears footsteps in a small pool at his feet (HEAR_R). Wick in either is
##   seen; the hall controller (LxMn2Hall) then shows him back to the last door. What the overlay lights is what he sees.
## - Light: his lamp lights the floor (get_light_pool) but never holds a moon gate (Marwan, 2026-12-17: "the door should be
##   open by default in the dark"): only Wick's own lantern holds the hall's gates shut. Prop holds_gates: true brings the
##   old rule back (beam_illuminates_point).
## - The Shutter Hood: once Wick has it and his lantern is out of his hand (thrown or hung) he is cloaked
##   (LxIsland1Rule.is_wick_cloaked): no lamp sees him and no butler hears him. Without the Hood they always do.
## - Dawn (D4C, Marwan 2026-12-04: "the light bell is the one that stuns them, and the Darkness Bell doesn't"): the
##   light bell's song that reaches him dazzles him for FREEZE_S (Island 1's bell stun): the light on his silhouette,
##   his lamp shuttered, so for those two seconds he neither sees, hears nor lights anything. A sweeping lamp stops
##   mid-sweep. A Dusk song does nothing to him.
## - Struck: a bolt, a throw or a recalled lantern that hits him while he watches counts as being seen (he can't be hurt).
## - Off duty: once the room is solved (story flag `off_flag`) the staff stand down: lamp lowered, no cone, no light.
## Props: facing (rad), sweep (rad, 0 = a still lamp), period (s), dusk_douse (bool: moon gates thread to the Dusk
## gong), off_flag, off_pos [x, y], off_facing (rad).
## Read-only for scripts and bots: frost (dazzled by the Dawn gong; the D3 name is kept), lamp_side ("west" | "middle" | "east" of his sweep).

const CONE_R: float = 108.0
const CONE_HALF: float = 0.48
const HEAR_R: float = 26.0
const FREEZE_S: float = 2.0
const ALARM_S: float = 0.9
const RAYS: int = 36
const SHEET_PATH: String = "res://luxel/art/enemies/lamp_butler_hall.json" # D4E: the hall staff (lampshade, apron)
const HEAD_LAMP: Vector2 = Vector2(3.0, -21.0) # where the light sits under his shade, side-on (drawing only)

var home_facing: float = 0.0
var facing: float = 0.0
var sweep: float = 0.0
var period: float = 6.0
var sweep_t: float = 0.0
var frozen_t: float = 0.0
var alarm_t: float = 0.0
var off_duty: bool = false
var off_flag: String = "manor_r2_passed"
var struck: bool = false          # set by on_hit; the hall controller reads and clears it
var frost: bool = false
var lamp_side: String = "middle"

var _sheet: LxSpriteSheet = null
var _layer: CanvasLayer = null
var _overlay: Node2D = null
var _ends: PackedFloat32Array = PackedFloat32Array()
var _ray_key: Vector3 = Vector3.INF
var _rects: Array[Rect2] = []
var _rect_sig: int = 0


func _toy_setup() -> void:
	kind = "mn2_butler"
	size = Vector2(12.0, 8.0)
	radius = 6.0       # what a bolt or a throw must pass within (+3.5 px) to strike him
	persist = false
	z_index = 0
	home_facing = float(props.get("facing", PI * 0.5))
	sweep = maxf(0.0, float(props.get("sweep", 0.0)))
	period = maxf(1.0, float(props.get("period", 6.0)))
	off_flag = str(props.get("off_flag", "manor_r2_passed"))
	props["dusk_douse"] = bool(props.get("dusk_douse", true))    # moon gates lit by his lamp thread to the Dusk gong
	off_duty = not off_flag.is_empty() and Lx.state != null and bool(Lx.state.story_flags.get(off_flag, false))
	if off_duty:
		pos = LxMapFormat.to_vec2(props.get("off_pos", null), pos)
		position = pos.round()
		home_facing = float(props.get("off_facing", home_facing))
	reset_watch()
	if FileAccess.file_exists(SHEET_PATH):
		_sheet = LxSpriteSheet.load_sheet(SHEET_PATH)
	_sync_readouts()
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.name = "GazeOverlay"       # the world-overlay name capture tools keep visible
		_layer.layer = 6
		_layer.follow_viewport_enabled = true
		add_child(_layer)
		_overlay = Node2D.new()
		_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_layer.add_child(_overlay)
		_overlay.draw.connect(_draw_lamp)
	queue_redraw()


## Back to his post as the room starts: lamp at the start of its sweep, no frost, no alarm.
func reset_watch() -> void:
	sweep_t = 0.0
	if frozen_t > 0.0:
		LxDuskStun.release(self)
	frozen_t = 0.0
	alarm_t = 0.0
	struck = false
	facing = home_facing
	_ray_key = Vector3.INF


## For checks and captures: put the lamp where it is `t` seconds into its sweep.
func set_phase(t: float) -> void:
	sweep_t = t
	facing = home_facing + (sweep * sin(TAU * sweep_t / period) if sweep > 0.0 else 0.0)
	_sync_readouts()
	_sync_rays()


func is_solid() -> bool:
	return active


func blocks_sight() -> bool:
	return false


func get_solid_rect() -> Rect2:
	return Rect2(pos + Vector2(-6.0, -2.0), Vector2(12.0, 6.0)) if active else Rect2()


func is_watching() -> bool:
	return active and not off_duty and frozen_t <= 0.0


func is_frozen() -> bool:
	return active and not off_duty and frozen_t > 0.0


func lamp_origin() -> Vector2:
	return pos + Vector2.from_angle(facing) * 3.0 + Vector2(0.0, -2.0)


## The single sight rule, shared by the overlay, the hall controller and the checks.
func sees_point(p: Vector2) -> bool:
	if not is_watching():
		return false
	var d: float = p.distance_to(pos)
	if d <= HEAR_R:
		return _clear(pos, p)
	if d > CONE_R:
		return false
	if absf(angle_difference(facing, (p - pos).angle())) > CONE_HALF:
		return false
	return _clear(pos, p)


func sees_wick() -> bool:
	if Lx.player == null or not is_instance_valid(Lx.player):
		return false
	if Lx.player.get("dead") == true:
		return false
	if LxIsland1Rule.active_instance != null and LxIsland1Rule.active_instance.is_wick_cloaked():
		return false
	return sees_point(wick_pos())


## The lamp as a gate-holding light, only with prop holds_gates (off in the hall since 2026-12-17): the cone only.
func beam_illuminates_point(world_p: Vector2) -> bool:
	if not is_watching() or not bool(props.get("holds_gates", false)):
		return false
	var d: float = world_p.distance_to(pos)
	if d >= CONE_R or d < 0.5:
		return false
	if absf(angle_difference(facing, (world_p - pos).angle())) > CONE_HALF:
		return false
	return _clear(pos, world_p)


func get_light_pool() -> Vector4:
	if not active or is_frozen():
		return Vector4.ZERO
	var l: Vector2 = lamp_origin()
	if off_duty:
		return Vector4(l.x, l.y + 4.0, 16.0, 0.45)
	return Vector4(l.x, l.y, 24.0, 0.7)


func on_ring_wave(_wave: LxRingWave, in_tone: String, _dir: Vector2) -> void:
	if not active or off_duty or in_tone != "dawn":
		return
	frozen_t = FREEZE_S
	alarm_t = 0.0
	LxDuskStun.hold(self, frozen_t, FREEZE_S) # dazzled: the light on his own silhouette (visual only)
	_emit_sfx("clockwork_chime")
	queue_redraw()


func on_ring(in_tone: String, dir: Vector2) -> void:
	on_ring_wave(null, in_tone, dir)


func on_hit(hit: LxHit) -> bool:
	if hit == null or not is_watching():
		return false
	if hit.source in ["bolt", "prism_bolt", "throw", "recall", "zip", "beam", "sunflare"]:
		struck = true
		return true
	return false


## The hall controller calls this when he has seen Wick: the lamp flares coral and he whistles.
func raise_alarm() -> void:
	alarm_t = ALARM_S
	_emit_sfx("butler_whistle")
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	if not active:
		return
	if frozen_t > 0.0:
		frozen_t = maxf(0.0, frozen_t - dt)
		if frozen_t <= 0.0:
			_emit_sfx("warden_shield_reform")
			LxDuskStun.release(self)
		else:
			LxDuskStun.hold(self, frozen_t, FREEZE_S)
	elif not off_duty and alarm_t <= 0.0:
		sweep_t += dt
		facing = home_facing + (sweep * sin(TAU * sweep_t / period) if sweep > 0.0 else 0.0)
	if alarm_t > 0.0:
		alarm_t = maxf(0.0, alarm_t - dt)
	_sync_readouts()
	_refresh_rects()
	_sync_rays()
	position = pos.round()
	queue_redraw()
	if _overlay != null:
		_overlay.visible = is_visible_in_tree()
		_overlay.queue_redraw()


func _sync_readouts() -> void:
	frost = is_frozen()
	var off: float = angle_difference(home_facing, facing)
	# facing south, a positive offset turns the lamp west (clockwise in screen space)
	if sweep <= 0.0 or absf(off) < sweep * 0.5:
		lamp_side = "middle"
	else:
		var west: bool = Vector2.from_angle(facing).x < Vector2.from_angle(home_facing).x
		lamp_side = "west" if west else "east"


# ---------------------------------------------------------------------------------------------------------- occlusion
func _refresh_rects() -> void:
	_rects.clear()
	var sig: int = 0
	if region != null and region.has_method("get_interactables"):
		for it_v: Variant in (region.call("get_interactables") as Array):
			if not is_instance_valid(it_v) or not (it_v is LxInteractable) or it_v == self:
				continue
			var it: LxInteractable = it_v as LxInteractable
			if not it.active or not it.blocks_sight():
				continue
			var r: Rect2 = it.get_solid_rect()
			if r.has_area() and r.get_center().distance_to(pos) < CONE_R + 48.0:
				_rects.append(r)
				sig = (sig * 31 + int(r.position.x) * 7919 + int(r.position.y) * 104729 + int(r.size.x)) % 2147483647
	if sig != _rect_sig:
		_rect_sig = sig
		_ray_key = Vector3.INF


## Same 4 px sampling as LxToyDraw._clear_light_view: wall tiles and sight-blocking solids (not the one b stands in).
func _clear(a: Vector2, b: Vector2) -> bool:
	var dist: float = a.distance_to(b)
	if dist <= 1.0 or region == null or not (region is LxRegionLoader):
		return true
	var rl: LxRegionLoader = region as LxRegionLoader
	var steps: int = maxi(1, int(ceil(dist / 4.0)))
	for i: int in range(1, steps):
		var pt: Vector2 = a.lerp(b, float(i) / float(steps))
		if LxMapFormat.blocks_sight_tile(rl.tile_at(pt)):
			return false
		for r: Rect2 in _rects:
			if r.has_point(pt) and not r.has_point(b):
				return false
	return true


## How far the lamp reaches along unit d (walls and solids), for the drawn cone.
func _reach(d: Vector2) -> float:
	if region == null or not (region is LxRegionLoader):
		return CONE_R
	var rl: LxRegionLoader = region as LxRegionLoader
	var t: float = 2.0
	while t < CONE_R:
		var pt: Vector2 = pos + d * t
		if LxMapFormat.blocks_sight_tile(rl.tile_at(pt)):
			return maxf(0.0, t - 1.0)
		for r: Rect2 in _rects:
			if r.has_point(pt):
				return maxf(0.0, t - 1.0)
		t += 2.0
	return CONE_R


func _sync_rays() -> void:
	var key := Vector3(roundf(pos.x), roundf(pos.y), snappedf(facing, 0.01))
	if key == _ray_key and _ends.size() == RAYS + 1:
		return
	_ray_key = key
	_ends.resize(RAYS + 1)
	for i: int in range(RAYS + 1):
		var a: float = facing - CONE_HALF + 2.0 * CONE_HALF * float(i) / float(RAYS)
		_ends[i] = _reach(Vector2.from_angle(a))


# ---------------------------------------------------------------------------------------------------------- drawing
func _draw_lamp() -> void:
	if _overlay == null or not active:
		return
	var o: Vector2 = pos.round()
	if off_duty:
		_overlay.draw_circle(o + Vector2(0.0, 3.0), 10.0, Color(PAL["gold"] as Color, 0.10))
		return
	if is_frozen():
		# dazzled: a faint warm wash where he would hear (no ring round him; the sparkles over him count down)
		_overlay.draw_circle(o, HEAR_R, Color(PAL["gold"] as Color, 0.06))
		return
	var red: bool = LxHudFx.flash_reduced()
	var alert: bool = alarm_t > 0.0
	var c: Color = (PAL["coral"] if alert else PAL["gold"]) as Color
	var a0: float = 0.32 if alert else 0.22
	if not red and not alert:
		a0 *= 0.94 + 0.06 * sin(_clock * 5.3)
	for i: int in range(RAYS):
		var aa: float = facing - CONE_HALF + 2.0 * CONE_HALF * float(i) / float(RAYS)
		var ab: float = facing - CONE_HALF + 2.0 * CONE_HALF * float(i + 1) / float(RAYS)
		var e0: float = _ends[i] if _ends.size() > i else 0.0
		var e1: float = _ends[i + 1] if _ends.size() > i + 1 else 0.0
		_overlay.draw_primitive(PackedVector2Array([o, o + Vector2.from_angle(aa) * e0, o + Vector2.from_angle(ab) * e1]),
			PackedColorArray([Color(c, a0), Color(c, a0 * (1.0 - e0 / CONE_R * 0.7)), Color(c, a0 * (1.0 - e1 / CONE_R * 0.7))]),
			PackedVector2Array())
	var rim := PackedVector2Array([o])
	for i2: int in range(RAYS + 1):
		var ai: float = facing - CONE_HALF + 2.0 * CONE_HALF * float(i2) / float(RAYS)
		rim.append(o + Vector2.from_angle(ai) * (_ends[i2] if _ends.size() > i2 else 0.0))
	rim.append(o)
	_overlay.draw_polyline(rim, Color(c, 0.45), 1.0)
	_overlay.draw_circle(o, HEAR_R, Color(c, 0.12))
	_overlay.draw_arc(o, HEAR_R, 0.0, TAU, 40, Color(c, 0.32), 1.0)
	var dx: float = cos(facing)
	if absf(dx) >= 0.45: # D4E: the light falls out from under his shade to where the cone starts (side-on only)
		var sg: float = signf(dx)
		var top := o + Vector2(sg * HEAD_LAMP.x, HEAD_LAMP.y)
		var sp := PackedVector2Array([top, top + Vector2(sg, 2.0), o + Vector2(sg * 15.0, 1.0), o + Vector2(sg * 5.0, 1.0)])
		_overlay.draw_primitive(sp, PackedColorArray([Color(c, a0 * 0.55), Color(c, a0 * 0.55), Color(c, 0.0), Color(c, a0 * 0.28)]), PackedVector2Array())


func _draw() -> void:
	if not active:
		return
	var dirv: Vector2 = Vector2.from_angle(facing)
	LxToyDraw.draw_contact_shadow(self, Vector2(0.0, 1.0), 4.0, 1.0) # D4E: under his toes only (no baked shadow)
	# the night staff stand at their posts (only the lamp sweeps): the glove tic on `idle`; "!" = caught (up on his
	# toes, pointing, the lamp flaring); dazzled = hands up, the shutter shut, held (one-shot from the stun's start);
	# off duty = the gloves folded, a small bow, the wick down
	var anim: String = "idle"
	var t: float = _clock
	if alarm_t > 0.0:
		anim = "caught"
		t = ALARM_S - alarm_t
	elif is_frozen():
		anim = "dazzled"
		t = FREEZE_S - frozen_t
	elif off_duty:
		anim = "off_duty"
	var drew: bool = false
	if _sheet != null:
		drew = _sheet.draw_actor(self, Vector2.ZERO, anim, dirv, t)
	if not drew:
		draw_rect(Rect2(-5.0, -14.0, 10.0, 16.0), PAL["night"] as Color)
		draw_rect(Rect2(-4.0, -13.0, 8.0, 6.0), PAL["jade"] as Color)
	var c_void: Color = PAL["void"] as Color
	# dazzled: LxDuskStun draws the light on his silhouette, the sparkles and the glare
	if alarm_t > 0.0 and not is_frozen():
		var c_coral: Color = PAL["coral"] as Color
		draw_rect(Rect2(-2.0, -43.0, 4.0, 9.0), c_void) # D4E: above the shade (he stands 32 px)
		draw_rect(Rect2(-1.0, -42.0, 2.0, 5.0), c_coral)
		draw_rect(Rect2(-1.0, -36.0, 2.0, 1.0), c_coral)
