class_name LxPipSecrets
extends Node2D
## One hidden firefly spot per island (LxFireflyState.SECRET_SPOTS). A faint mote marks it.
## When Wick arrives with Pip, Pip flies over, does a little dance unique to that island,
## chirps, and its wings take the island's colour. Revisiting puts that colour back on.
## No puzzle, no power, no text, no HUD.

const NOTICE_R: float = 44.0
const DANCE_S: float = 2.6
const REPRISE_S: float = 1.3

var region_key: String = ""
var spot: Vector2 = Vector2.ZERO
var tint_id: String = "meadow"
var island: int = 0
var dancing: bool = false

var _t: float = 0.0
var _dance_t: float = 0.0
var _dance_len: float = DANCE_S
var _first: bool = false
var _climaxed: bool = false
var _done_this_visit: bool = false
var _fx: Array[Dictionary] = []


func _ready() -> void:
	top_level = true
	global_position = Vector2.ZERO
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(p_key: String) -> void:
	region_key = p_key
	var spec: Dictionary = LxFireflyState.SECRET_SPOTS[p_key] as Dictionary
	spot = spec["pos"] as Vector2
	tint_id = str(spec["tint"])
	island = int(spec["island"])
	dancing = false
	_done_this_visit = false
	_fx.clear()


func get_light_pool() -> Vector4:
	return Vector4(spot.x, spot.y - 3.0, 10.0, 0.22)


func tick(dt: float, player_pos: Vector2) -> void:
	_t += dt
	_age_fx(dt)
	queue_redraw()
	if dancing or _done_this_visit or not LxFireflyState.is_joined():
		return
	if player_pos.distance_to(spot) > NOTICE_R:
		return
	var pip: LxFireflyCompanion = Lx.companion as LxFireflyCompanion if Lx.companion is LxFireflyCompanion else null
	if pip == null or pip.state != LxFireflyCompanion.State.FOLLOW or LxHudFx.is_ceremony_active():
		return
	if LxFireflyGuide.has_nearby_enemies(Lx.player as LxWick, Lx.world, 118.0):
		return
	var found: bool = LxFireflyState.is_secret_found(region_key)
	if found and LxFireflyState.get_tint_id() == tint_id:
		_done_this_visit = true
		return
	start_dance(pip, not found)


func start_dance(pip: LxFireflyCompanion, first: bool) -> void:
	dancing = true
	_done_this_visit = true
	_first = first
	_climaxed = false
	_dance_t = 0.0
	_dance_len = DANCE_S if first else REPRISE_S
	pip.act_driver = self
	pip.state = LxFireflyCompanion.State.ACT
	_sfx("pip_curious" if first else "pip_chirp")


## Called by the companion each tick while Pip is in State.ACT.
func drive_pip(pip: LxFireflyCompanion, dt: float, _wick: LxWick) -> void:
	_dance_t += dt
	var c: Vector2 = spot + Vector2(0.0, -10.0)
	var lead: float = 0.5 if _first else 0.25
	if _dance_t < lead:
		pip.pos = pip.pos.lerp(c, clampf(dt * 8.0, 0.0, 1.0))
		return
	var u: float = clampf((_dance_t - lead) / (_dance_len - lead), 0.0, 1.0)
	pip.pos = c + _dance_offset(u, (_dance_t - lead))
	pip.visible = not (island == 8 and u < 0.45 and _first)
	if not _climaxed and u >= 0.6:
		_climaxed = true
		LxFireflyState.mark_secret_found(region_key)
		_ring(pip.pos, 2.0, 16.0, LxFireflyState.get_tint_colors()["glow"] as Color)
		_burst(pip.pos, 8)
		_sfx("pip_happy")
	_style_fx(pip.pos, u, dt)
	if u >= 1.0:
		dancing = false
		pip.visible = true
		pip.act_driver = null
		pip.state = LxFireflyCompanion.State.FOLLOW
		if _first and Lx.events != null:
			Lx.events.save_requested.emit("pip_secret")


## Each island's own little dance, as an offset from the hover point above the spot.
func _dance_offset(u: float, t: float) -> Vector2:
	var s: float = sin(u * PI)
	match island:
		1: return Vector2(0.0, -absf(sin(t * 7.0)) * 8.0 * s) # bell bob
		2: return Vector2(sin(t * 3.4) * 14.0 * s, 6.0 - cos(t * 6.8) * 6.0 * s) # rides a wave
		3: return Vector2(sin(t * 9.0) * 8.0 * (1.0 - u), -u * 18.0) # climbs like a vine
		4: return Vector2(cos(t * 7.0) * 10.0 * s, sin(t * 7.0) * 6.0 * s) # twirl
		5: return Vector2(0.0, -minf(u * 2.0, 1.0) * 20.0 * (1.0 - maxf(0.0, u - 0.8) * 5.0)) # shoots up, hangs
		6: return Vector2(sin(t * 13.0) * 2.0 * s, -s * 6.0) # flares in place
		7: return Vector2(cos(PI + u * PI) * 14.0, -sin(u * PI) * 10.0) # crescent arc
	return Vector2(0.0, -s * 4.0) # 8: goes dark, then lights slowly


func _style_fx(p: Vector2, u: float, _dt: float) -> void:
	if LxHudFx.flash_reduced() and int(_t * 30.0) % 2 == 0:
		return
	if int(_t * 60.0) % 7 != 0 or _fx.size() >= 22:
		return
	match island:
		1: _fx.append({"pos": p, "ring": true, "r0": 2.0, "r1": 9.0, "age": 0.0, "life": 0.35, "col": "gold"})
		2: _fx.append({"pos": spot, "ring": true, "r0": 2.0, "r1": 10.0, "age": 0.0, "life": 0.45, "col": "sky"})
		3: _fx.append({"pos": p, "vel": Vector2(0.0, 8.0), "age": 0.0, "life": 0.6, "col": "lime"})
		4: _fx.append({"pos": p + Vector2(0.0, 2.0), "vel": Vector2(sin(_t * 5.0) * 6.0, 14.0), "age": 0.0, "life": 0.8, "col": "rose"})
		5:
			if u > 0.5:
				_fx.append({"pos": p, "star": true, "age": 0.0, "life": 0.4, "col": "cream"})
		6: _fx.append({"pos": p, "vel": Vector2(sin(_t * 9.0) * 5.0, -18.0), "age": 0.0, "life": 0.7, "col": "coral"})
		7: _fx.append({"pos": Vector2(p.x, spot.y * 2.0 - p.y + 4.0), "age": 0.0, "life": 0.3, "col": "ice"})
		8:
			if u > 0.45:
				_fx.append({"pos": p, "ring": true, "r0": 1.0, "r1": 12.0, "age": 0.0, "life": 0.7, "col": "mauve"})


func _draw() -> void:
	var pal: Dictionary = LxPalette.PAL
	var void_c: Color = pal["void"] as Color
	var sp: Vector2 = spot.round()
	var found: bool = LxFireflyState.is_secret_found(region_key)
	if not dancing:
		# Unfound: one faint mote that comes and goes. Found: a steady speck in the island's colour.
		var spec: Dictionary = LxFireflyState.TINT_KEYS.get(tint_id, {}) as Dictionary
		var col: Color = LxPalette.color(str(spec.get("glow", "lime")), "lime") if found else (pal["lime"] as Color)
		var on: bool = found or LxHudFx.flash_reduced() or fmod(_t, 2.4) < 1.5
		var bob: float = 0.0 if LxHudFx.flash_reduced() else roundf(sin(_t * 1.3) * 1.0)
		if on:
			var mp: Vector2 = sp + Vector2(0.0, -4.0 + bob)
			draw_rect(Rect2(mp - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), void_c)
			draw_rect(Rect2(mp - Vector2(1.0, 0.0), Vector2(3.0, 1.0)), col)
			draw_rect(Rect2(mp - Vector2(0.0, 1.0), Vector2(1.0, 3.0)), col)
			draw_rect(Rect2(mp, Vector2.ONE), pal["cream"] as Color)
	for f: Dictionary in _fx:
		var u: float = clampf(float(f["age"]) / maxf(0.01, float(f["life"])), 0.0, 1.0)
		var col2: Color = (f["col"] as Color) if f["col"] is Color else LxPalette.color(str(f["col"]), "cream")
		var fp: Vector2 = (f["pos"] as Vector2).round()
		if f.has("ring"):
			var r: float = roundf(lerpf(float(f["r0"]), float(f["r1"]), u))
			draw_arc(fp, r, 0.0, TAU, 16, void_c, 3.0)
			draw_arc(fp, r, 0.0, TAU, 16, col2, 1.0)
		elif f.has("star"):
			var arm: float = roundf(lerpf(4.0, 1.0, u))
			draw_rect(Rect2(fp + Vector2(-arm, 0.0), Vector2(arm * 2.0 + 1.0, 1.0)), col2)
			draw_rect(Rect2(fp + Vector2(0.0, -arm), Vector2(1.0, arm * 2.0 + 1.0)), col2)
		else:
			draw_rect(Rect2(fp - Vector2.ONE, Vector2(3.0, 3.0)), void_c)
			draw_rect(Rect2(fp, Vector2.ONE), col2)


func _ring(p: Vector2, r0: float, r1: float, col: Color) -> void:
	_fx.append({"pos": p, "ring": true, "r0": r0, "r1": r1, "age": 0.0, "life": 0.45, "col": col})


func _burst(p: Vector2, n: int) -> void:
	var cnt: int = maxi(1, n / 2) if LxHudFx.flash_reduced() else n
	var glow: Color = LxFireflyState.get_tint_colors()["glow"] as Color
	for i: int in range(cnt):
		var a: float = TAU * float(i) / float(cnt)
		_fx.append({"pos": p, "vel": Vector2(cos(a), sin(a)) * 26.0, "age": 0.0, "life": 0.45, "col": glow})


func _age_fx(dt: float) -> void:
	for i: int in range(_fx.size() - 1, -1, -1):
		var f: Dictionary = _fx[i]
		f["age"] = float(f["age"]) + dt
		if f.has("vel"):
			f["pos"] = (f["pos"] as Vector2) + (f["vel"] as Vector2) * dt
		if float(f["age"]) >= float(f["life"]):
			_fx.remove_at(i)


func _sfx(id: String) -> void:
	if Lx.events != null:
		Lx.events.sfx_requested.emit(id, spot, true)
