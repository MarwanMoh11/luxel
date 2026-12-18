class_name LxMgButler
extends LxToy
## A night butler of the Manor gardens (1:manor_gardens). Not a fighter: a watchman with a bullseye lamp who keeps a
## routine, answers bells and searches. The rules (the room's puzzle stands on them; tests/luxel/manor_gardens_check
## proves them):
## - ROUTINE: he walks his round (props `route`: waypoints, each with a wait and the directions he looks there); a
##   round of one waypoint is a sentry who sweeps his lamp. The same round every time, so it can be read and timed.
## - SIGHT: his lamp lights a cone (108 px, half angle 0.48 rad) that hedges and walls cut; the overlay shows exactly
##   what he sees. Wick in the cone fills his suspicion (faster the closer he is): he stops, turns to look and a "?"
##   fills over his head. Full = caught ("!", whistle; mg_relay resets the relay and shows Wick out).
## - HEARING: Wick moving inside the pool at his feet (26 px), dashing near him, or bumping into him (12 px) fills it
##   too. Standing still outside the cone is safe: that is how the hedges' alcoves work.
## - GLIMPSE: if Wick slips out of sight before the "?" fills, he walks to where he last saw him and searches.
## - BELLS: a garden bell's song that reaches him (the real LxRingWave: hedges stop it) calls him: "?", he hurries to
##   the bell (the slot mg_relay gives him), looks at it, searches round it (the bell's `search` directions), then walks
##   back to his round where he left it. A bell is a whistle that moves the staff, for a while.
## - a bolt or thrown lantern that hits him: he turns, the "?" jumps and he searches the way it came; he can't be hurt.
## - after the relay is won (flag manor_portico_open) the staff are off duty: lamps lowered, and later visits are empty.
## Props: route [{p: [x, y], wait: s, look: [deg, ...]}], relay_id. Degrees: 0 east, 90 south.

const CONE_R: float = 108.0
const CONE_HALF: float = 0.48
const HEAR_R: float = 26.0
const NEAR_R: float = 12.0
const DASH_HEAR_R: float = 56.0
const REACT_S: float = 0.6
const PATROL_V: float = 34.0
const HURRY_V: float = 46.0
const WALK_TURN: float = 6.0
const LOOK_TURN: float = 2.4
const NOTICE_TURN: float = 2.0
const SEARCH_HOLD: float = 1.4
const ARRIVE_HOLD: float = 0.9
const SUS_DECAY: float = 0.6 # 2026-12-18 easier (was 0.35): he forgets a glimpse faster
const SUS_GLIMPSE: float = 0.06
const ALERT_S: float = 1.1
const RAYS: int = 24
const OPEN_FLAG: String = "manor_portico_open"
const SHEET_PATH: String = "res://luxel/art/enemies/lamp_butler.json" # D4E: the garden staff (carriage lantern, tailcoat)
const HEAD_LAMP: Vector2 = Vector2(4.0, -24.0) # where the light sits in his lamp, side-on (drawing only)

enum St { PATROL, HEAR, GO, SEARCH, RETURN, ALERT, OFF }

var state: int = St.PATROL
var facing: float = 0.0
var sus: float = 0.0                       # suspicion 0..1: full = caught
var noticing: bool = false                 # Wick is in his light or his hearing this frame
var post_bell: String = ""                 # the bell he is answering ("" on his round)
var relay_id: String = "mg_relay"
var route_pts: Array[Vector2] = []
var route_wait: Array[float] = []
var route_looks: Array[PackedFloat32Array] = []
var ri: int = 0                            # the waypoint of his round he is walking to / waiting at
var waiting: bool = true
var target: Vector2 = Vector2.ZERO         # where he is going when he answers or searches
var last_seen: Vector2 = Vector2.INF
var route: PackedVector2Array = PackedVector2Array()
var route_i: int = 0

var _looks: PackedFloat32Array = PackedFloat32Array()
var _look_i: int = 0
var _look_t: float = 0.0
var _look_hold: float = 1.0
var _arrive_face: float = 0.0
var _search: PackedFloat32Array = PackedFloat32Array()
var _react_t: float = 0.0
var _alert_t: float = 0.0
var _walk_t: float = 0.0
var _moving: bool = false
var _sheet: LxSpriteSheet = null
var _ends: PackedFloat32Array = PackedFloat32Array()
var _ray_key: Vector3 = Vector3(INF, INF, INF)
var _layer: CanvasLayer = null
var _overlay: Node2D = null
var _off_k: float = 0.0


func _toy_setup() -> void:
	kind = "mg_butler"
	size = Vector2(14.0, 14.0)
	radius = 8.0
	persist = false
	z_index = 0
	relay_id = str(props.get("relay_id", "mg_relay"))
	_parse_route()
	reset_to_start()
	if Lx.state != null and bool(Lx.state.story_flags.get(OPEN_FLAG, false)):
		active = false
		visible = false
	if FileAccess.file_exists(SHEET_PATH):
		_sheet = LxSpriteSheet.load_sheet(SHEET_PATH)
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


func _parse_route() -> void:
	route_pts.clear()
	route_wait.clear()
	route_looks.clear()
	var raw: Variant = props.get("route", [])
	if raw is Array:
		for v: Variant in (raw as Array):
			if not (v is Dictionary):
				continue
			var d: Dictionary = v as Dictionary
			route_pts.append(_parse_vec2(d.get("p", null), pos))
			route_wait.append(float(d.get("wait", 1.5)))
			var looks := PackedFloat32Array()
			var lr: Variant = d.get("look", [])
			if lr is Array:
				for a: Variant in (lr as Array):
					looks.append(deg_to_rad(float(a)))
			route_looks.append(looks)
	if route_pts.is_empty():
		route_pts.append(pos)
		route_wait.append(2.0)
		route_looks.append(PackedFloat32Array([deg_to_rad(float(props.get("facing_deg", 90.0)))]))


## Back to the start of his round (room load, and after Wick has been shown out).
func reset_to_start() -> void:
	ri = 0
	pos = route_pts[0]
	position = pos.round()
	var l0: PackedFloat32Array = route_looks[0]
	facing = l0[0] if l0.size() > 0 else 0.0
	sus = 0.0
	noticing = false
	post_bell = ""
	last_seen = Vector2.INF
	route = PackedVector2Array()
	_moving = false
	if state != St.OFF:
		state = St.PATROL
	_begin_wait(0)


func _begin_wait(i: int) -> void:
	waiting = true
	_set_looks(route_looks[i], route_wait[i] / float(maxi(1, route_looks[i].size())))


func _set_looks(looks: PackedFloat32Array, hold: float) -> void:
	_looks = looks
	_look_i = 0
	_look_t = 0.0
	_look_hold = hold


func is_solid() -> bool:
	return false


func lamp_origin() -> Vector2:
	return pos + Vector2.from_angle(facing) * 3.0 + Vector2(0.0, -2.0)


func is_watching() -> bool:
	return active and state not in [St.ALERT, St.OFF]


## Is p inside his light (the cone, cut by hedges), or close enough to bump? The rule the overlay draws.
func lights_point(p: Vector2) -> bool:
	if not is_watching():
		return false
	var d: float = p.distance_to(pos)
	if d <= NEAR_R:
		return true
	if d > CONE_R or d < 0.01:
		return false
	if absf(angle_difference(facing, (p - pos).angle())) > CONE_HALF:
		return false
	return _march(pos, (p - pos) / d, d) >= d


## lights_point, plus the pool at his feet (he hears anyone who moves in it). Used by the checks for "never go there".
func sees_point(p: Vector2) -> bool:
	return lights_point(p) or (is_watching() and p.distance_to(pos) <= HEAR_R)


func _cloaked() -> bool:
	return LxIsland1Rule.active_instance != null and LxIsland1Rule.active_instance.is_wick_cloaked()


func sees_wick() -> bool:
	if Lx.player == null or not is_instance_valid(Lx.player) or _cloaked():
		return false
	return lights_point(wick_pos())


func is_curious() -> bool:
	return state in [St.HEAR, St.GO, St.SEARCH]


func phase_name() -> String:
	return ["patrol", "hear", "go", "search", "return", "alert", "off"][state]


# ---------------------------------------------------------------------------------------------------- senses
func _sense(dt: float) -> void:
	noticing = false
	if Lx.player == null or not is_instance_valid(Lx.player) or _cloaked():
		sus = maxf(0.0, sus - SUS_DECAY * dt)
		return
	var w: Vector2 = wick_pos()
	var d: float = w.distance_to(pos)
	var rate: float = 0.0
	var moving: bool = false
	var dashing: bool = false
	if Lx.player is LxWick:
		var wk: LxWick = Lx.player as LxWick
		dashing = wk.is_dashing()
		moving = dashing or wk.velocity.length() > 10.0
	if d <= NEAR_R:
		rate = 6.0
	elif lights_point(w):
		rate = 0.85 + 1.7 * (1.0 - d / CONE_R) # 2026-12-18 easier (was 1.3 + 2.4): more time to step back out
	elif (moving and d <= HEAR_R) or (dashing and d <= DASH_HEAR_R):
		rate = 3.0
	if rate > 0.0:
		if is_curious() or state == St.RETURN:
			rate *= 1.15
		noticing = true
		sus = minf(1.0, sus + rate * dt)
		last_seen = w
		if sus >= 1.0:
			_caught()
		return
	sus = maxf(0.0, sus - SUS_DECAY * dt)
	# he lost Wick before he was sure: go and look where he last saw him
	if last_seen.is_finite() and sus >= SUS_GLIMPSE and post_bell != "glimpse":
		var a: float = (last_seen - pos).angle()
		investigate(last_seen, a, PackedFloat32Array([a, a + 0.9, a - 0.9]), "glimpse")
	last_seen = Vector2.INF


func _caught() -> void:
	var relay: Node = _relay()
	if relay != null and relay.has_method("caught"):
		relay.call("caught", self, wick_pos())
	else:
		alert_at(wick_pos())


## Answer a bell: the relay hands out the slot (where he stands, which way he searches).
func on_ring_wave(wave: LxRingWave, _tone: String, _dir: Vector2) -> void:
	if wave == null or not is_watching():
		return
	var relay: Node = _relay()
	if relay != null and relay.has_method("butler_heard"):
		relay.call("butler_heard", self, wave.source_id)


func on_ring(_tone: String, _dir: Vector2) -> void:
	pass


## Go and look at `at`: a short "?" first, then hurry there, face `face`, then search the `looks` directions.
func investigate(at: Vector2, face: float, looks: PackedFloat32Array, why: String) -> void:
	if not is_watching():
		return
	var again: bool = is_curious()
	post_bell = why
	target = at
	_arrive_face = face
	_search = looks
	state = St.HEAR
	_react_t = 0.3 if again else REACT_S
	_moving = false
	route = PackedVector2Array()
	queue_redraw()


func alert_at(p: Vector2) -> void:
	if state == St.OFF:
		return
	state = St.ALERT
	sus = 1.0
	_alert_t = ALERT_S
	_moving = false
	if p.distance_to(pos) > 0.5:
		facing = (p - pos).angle()
	_emit_sfx("warden_alert")


func go_off_duty() -> void:
	state = St.OFF
	sus = 0.0
	noticing = false
	route = PackedVector2Array()
	_moving = false
	queue_redraw()


func on_hit(hit: LxHit) -> bool:
	if not is_watching() or hit == null:
		return false
	var w: Vector2 = wick_pos()
	var a: float = (w - pos).angle()
	sus = maxf(sus, 0.6)
	investigate(pos + (w - pos).limit_length(56.0), a, PackedFloat32Array([a, a + 0.7, a - 0.7]), "struck")
	_emit_sfx("bolt_chip")
	return true


# ---------------------------------------------------------------------------------------------------- tick
func tick(dt: float) -> void:
	super.tick(dt)
	if not active:
		return
	_moving = false
	match state:
		St.OFF:
			_off_k = minf(1.0, _off_k + dt * 1.5)
		St.ALERT:
			_alert_t = maxf(0.0, _alert_t - dt)
		_:
			_sense(dt)
			if state == St.ALERT:
				pass
			elif noticing:
				_face(last_seen_angle(), NOTICE_TURN, dt)
			else:
				_act(dt)
	_sync_rays()
	position = pos.round()
	queue_redraw()
	if _overlay != null:
		_overlay.visible = is_visible_in_tree()
		_overlay.queue_redraw()


func last_seen_angle() -> float:
	return (last_seen - pos).angle() if last_seen.is_finite() and last_seen.distance_to(pos) > 0.5 else facing


func _act(dt: float) -> void:
	match state:
		St.PATROL:
			if waiting:
				if _do_looks(dt):
					if route_pts.size() > 1:
						ri = (ri + 1) % route_pts.size()
						waiting = false
						route = plan_route(pos, route_pts[ri])
						route_i = 0
					else:
						_begin_wait(0)
			elif _follow(dt, PATROL_V):
				_begin_wait(ri)
		St.HEAR:
			_react_t -= dt
			_face((target - pos).angle() if target.distance_to(pos) > 2.0 else _arrive_face, LOOK_TURN, dt)
			if _react_t <= 0.0:
				state = St.GO
				route = plan_route(pos, target)
				route_i = 0
		St.GO:
			if _follow(dt, HURRY_V):
				state = St.SEARCH
				var looks := PackedFloat32Array([_arrive_face])
				looks.append_array(_search)
				_set_looks(looks, SEARCH_HOLD)
				_look_t = SEARCH_HOLD - ARRIVE_HOLD
		St.SEARCH:
			if _do_looks(dt):
				state = St.RETURN
				post_bell = ""
				route = plan_route(pos, route_pts[ri])
				route_i = 0
		St.RETURN:
			if _follow(dt, PATROL_V):
				state = St.PATROL
				_begin_wait(ri)


## Turn through the look directions, holding each; true when done.
func _do_looks(dt: float) -> bool:
	if _looks.is_empty():
		_look_t += dt
		return _look_t >= _look_hold
	_face(_looks[mini(_look_i, _looks.size() - 1)], LOOK_TURN, dt)
	_look_t += dt
	if _look_t >= _look_hold:
		_look_t = 0.0
		_look_i += 1
	return _look_i >= _looks.size()


func _face(to: float, rate: float, dt: float) -> void:
	var diff: float = angle_difference(facing, to)
	facing = to if absf(diff) <= rate * dt else facing + signf(diff) * rate * dt
	facing = wrapf(facing, -PI, PI)


func _follow(dt: float, speed: float) -> bool:
	var step: float = speed * dt
	while step > 0.0 and route_i < route.size():
		var tgt: Vector2 = route[route_i]
		var to: Vector2 = tgt - pos
		var d: float = to.length()
		if d <= step:
			pos = tgt
			step -= d
			route_i += 1
			continue
		_face(to.angle(), WALK_TURN, dt)
		pos += to / d * step
		step = 0.0
		_moving = true
	if _moving:
		_walk_t += dt
	return route_i >= route.size()


func _relay() -> Node:
	if region != null and is_instance_valid(region) and region.has_method("find_interactable"):
		var r: Variant = region.call("find_interactable", relay_id)
		if r is Node and is_instance_valid(r):
			return r as Node
	return null


# ---------------------------------------------------------------------------------------------------- routes
func plan_route(a: Vector2, b: Vector2) -> PackedVector2Array:
	return LxMgRoute.plan(region, a, b)


# ---------------------------------------------------------------------------------------------------- the lamp
## Distance from o along unit d to the first sight-blocking tile (Amanatides-Woo), capped at cap.
func _march(o: Vector2, d: Vector2, cap: float) -> float:
	if region == null or not (region is LxRegionLoader):
		return cap
	var rl: LxRegionLoader = region as LxRegionLoader
	var ts: float = float(rl.tile_size)
	var p: Vector2 = o + d * 0.01
	var cx: int = int(floor(p.x / ts))
	var cy: int = int(floor(p.y / ts))
	var sx: int = 1 if d.x > 0.0 else -1
	var sy: int = 1 if d.y > 0.0 else -1
	var tdx: float = absf(ts / d.x) if absf(d.x) > 0.00001 else INF
	var tdy: float = absf(ts / d.y) if absf(d.y) > 0.00001 else INF
	var tmx: float = ((float(cx + 1) * ts - p.x) / d.x if d.x > 0.0 else (float(cx) * ts - p.x) / d.x) if absf(d.x) > 0.00001 else INF
	var tmy: float = ((float(cy + 1) * ts - p.y) / d.y if d.y > 0.0 else (float(cy) * ts - p.y) / d.y) if absf(d.y) > 0.00001 else INF
	var t: float = 0.0
	for _n: int in range(40):
		if t >= cap:
			return cap
		if LxMapFormat.blocks_sight_tile(rl.tile_at(Vector2((float(cx) + 0.5) * ts, (float(cy) + 0.5) * ts))):
			return t
		if tmx < tmy:
			t = tmx
			tmx += tdx
			cx += sx
		else:
			t = tmy
			tmy += tdy
			cy += sy
	return cap


func _sync_rays() -> void:
	var key := Vector3(roundf(pos.x), roundf(pos.y), snappedf(facing, 0.02))
	if key == _ray_key and _ends.size() == RAYS + 1:
		return
	_ray_key = key
	_ends.resize(RAYS + 1)
	for i: int in range(RAYS + 1):
		var a: float = facing - CONE_HALF + 2.0 * CONE_HALF * float(i) / float(RAYS)
		_ends[i] = _march(pos, Vector2.from_angle(a), CONE_R)


func _draw_lamp() -> void:
	if _overlay == null or not active:
		return
	var red: bool = LxHudFx.flash_reduced()
	var alert: bool = state == St.ALERT
	var c: Color = (PAL["gold"] as Color).lerp(PAL["coral"] as Color, 1.0 if alert else clampf(sus * 1.3, 0.0, 1.0))
	var k: float = 1.0 - _off_k
	if k <= 0.01:
		return
	var a0: float = (0.32 if alert else 0.24 + 0.08 * sus) * k
	if not red and not alert:
		a0 *= 0.94 + 0.06 * sin(_clock * 5.3)
	var o: Vector2 = pos.round()
	if state != St.OFF:
		for i: int in range(RAYS):
			var aa: float = facing - CONE_HALF + 2.0 * CONE_HALF * float(i) / float(RAYS)
			var ab: float = facing - CONE_HALF + 2.0 * CONE_HALF * float(i + 1) / float(RAYS)
			var e0: float = _ends[i] if _ends.size() > i else 0.0
			var e1: float = _ends[i + 1] if _ends.size() > i + 1 else 0.0
			_overlay.draw_primitive(PackedVector2Array([o, o + Vector2.from_angle(aa) * e0, o + Vector2.from_angle(ab) * e1]),
				PackedColorArray([Color(c, a0), Color(c, a0 * (1.0 - e0 / CONE_R * 0.75)), Color(c, a0 * (1.0 - e1 / CONE_R * 0.75))]),
				PackedVector2Array())
		var rim := PackedVector2Array([o])
		for i2: int in range(RAYS + 1):
			var ai: float = facing - CONE_HALF + 2.0 * CONE_HALF * float(i2) / float(RAYS)
			rim.append(o + Vector2.from_angle(ai) * (_ends[i2] if _ends.size() > i2 else 0.0))
		rim.append(o)
		_overlay.draw_polyline(rim, Color(c, 0.42 * k), 1.0)
		# the pool at his feet: as far as he hears footsteps
		_overlay.draw_circle(o, HEAR_R, Color(c, 0.10 * k))
		_overlay.draw_arc(o, HEAR_R, 0.0, TAU, 32, Color(c, 0.26 * k), 1.0)
		_draw_head_spill(o, c, a0 * 0.55)
		_draw_mark(o + Vector2(0.0, -39.0), red) # D4E: clear of the lamp on his head (it stands 33 px)


const _Q: Array[String] = [".###.", "#...#", "....#", "..##.", "..#..", ".....", "..#.."]
const _X: Array[String] = ["..#..", "..#..", "..#..", "..#..", "..#..", ".....", "..#.."]


## Over his head: "?" when something caught his ear or eye (it fills coral as he grows sure), "!" when he is.
func _draw_mark(at: Vector2, red: bool) -> void:
	var alert: bool = state == St.ALERT
	if not alert and sus <= 0.01 and not is_curious():
		return
	var rows: Array[String] = _X if alert else _Q
	var p0: Vector2 = (at - Vector2(2.0, 3.0)).round()
	for y: int in range(7): # a 1 px dark outline hugging the glyph (reads over his lamp; no 7x9 box: D3_UI.md)
		for x: int in range(5):
			if rows[y][x] == "#":
				_overlay.draw_rect(Rect2(p0 + Vector2(x - 1, y - 1), Vector2(3.0, 3.0)), Color(PAL["void"] as Color, 0.85))
	var fill_from: float = 7.0 - roundf(sus * 7.0)
	var blink: bool = alert and not red and fmod(_clock, 1.0) < 0.15 # one flash a second at most (was 3.3 Hz)
	for y: int in range(7):
		for x: int in range(5):
			if rows[y][x] != "#":
				continue
			var col: Color = PAL["gold"] as Color
			if alert:
				col = (PAL["cream"] if blink else PAL["coral"]) as Color
			elif float(y) >= fill_from:
				col = PAL["coral"] as Color
			elif sus <= 0.01:
				col = PAL["apricot"] as Color
			_overlay.draw_rect(Rect2(p0 + Vector2(x, y), Vector2.ONE), col)


## D4E: which pose of the Lamp Staff sheet each state draws (name, clock). "?" = notice, "!" = caught, a search
## = bent low sweeping the lamp, off duty = the gloves folded and the wick turned down; else the tiptoe walk or,
## standing at his post, the glove tic.
func _pose() -> Array:
	match state:
		St.ALERT:
			return ["caught", ALERT_S - _alert_t]
		St.OFF:
			return ["off_duty", _clock]
	if noticing or state == St.HEAR:
		return ["notice", _clock]
	if _moving:
		return ["routine", _walk_t]
	if state == St.SEARCH:
		return ["search", _clock]
	return ["idle", _clock]


## D4E: the light falls out of the lamp on his head to the floor where the cone starts (side-on only: from the
## front it would sit over his body, from behind the lamp faces away).
func _draw_head_spill(o: Vector2, c: Color, a: float) -> void:
	var dx: float = cos(facing)
	if absf(dx) < 0.45:
		return
	var s: float = signf(dx)
	var top := o + Vector2(s * HEAD_LAMP.x, HEAD_LAMP.y)
	var pts := PackedVector2Array([top, top + Vector2(s * 1.0, 2.0), o + Vector2(s * 15.0, 1.0), o + Vector2(s * 5.0, 1.0)])
	_overlay.draw_primitive(pts, PackedColorArray([Color(c, a), Color(c, a), Color(c, 0.0), Color(c, a * 0.5)]), PackedVector2Array())


func get_light_pool() -> Vector4:
	if not active:
		return Vector4.ZERO
	var l: Vector2 = lamp_origin()
	return Vector4(l.x, l.y, 22.0 if state == St.OFF else 30.0, 0.45 if state == St.OFF else 0.8)


func _draw() -> void:
	if not active:
		return
	var dirv: Vector2 = Vector2.from_angle(facing)
	LxToyDraw.draw_contact_shadow(self, Vector2(0.0, 1.0), 4.0, 1.0) # D4E: under his toes only (no baked shadow)
	var drew: bool = false
	if _sheet != null:
		var pose: Array = _pose()
		drew = _sheet.draw_actor(self, Vector2.ZERO, str(pose[0]), dirv, float(pose[1]))
		if not drew:
			drew = _sheet.draw_actor(self, Vector2.ZERO, "routine", dirv, _walk_t if _moving else _clock * 0.35)
	if not drew:
		draw_rect(Rect2(-5.0, -14.0, 10.0, 16.0), PAL["night"] as Color)
		draw_rect(Rect2(-4.0, -13.0, 8.0, 6.0), PAL["jade"] as Color)
