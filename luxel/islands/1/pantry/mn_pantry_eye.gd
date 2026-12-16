class_name LxMnPantryEye
extends LxToy
## The Bellmaker's painted eye over the pantry safe (1:manor_r3). Review: docs/fullgame/level_qa/manor_r3_review.md.
## A fixed gaze: a band straight down the pantry aisle from the portrait. It never turns and never blinks.
## It sees Wick (unless the Shutter Hood hides him while his lantern is out) and the lantern while it is out.
## Seeing Wick sounds the alarm on the safe (its dial spins back). Seeing a light: a tell (a coral dotted line that
## follows it and locks for its last 0.12 s), then a glare: a flash along that line that stops at the first thing on it:
## a wall, the pantry bell (rung: it hangs too high for anything else to reach), Wick (a hit) or the lantern.
## Dusk shuts the eye for 2.5 s; a Dusk wave that reaches it while it is already shut does nothing. Once the safe is
## open the portrait has swung aside on its hinge and the eye looks at the wall.
## Props: dir (radians, 0 = east), range, band_x0 (world x where the gaze starts), axis_y, half (band half-width),
## near (all-round sight radius), safe_id, bell_id, eye_at ([x, y] where the painted eye is drawn), hook_id.
## Why the hook helps, drawn in the world: the glare strikes the bell, the bell's lullaby runs back down the band to the
## eye as a blue streak, the eye shuts and sleeps (rising z's); once Wick has slept the eye himself, a ghost lantern
## shows on the hook under the bell until a lantern hangs there.
## The eye sees only Wick and the lantern, never a foe; but a foe standing on the glare's line before what it was
## aimed at takes the glare (a heavy strike of light: the pantry's brass eagle pecking a decoy in the band reels).
## D4M portrait safe redesign: the painted eye is a 3 px eye in the Bellmaker's face, drawn on the wall at z -1 (under
## Wick and every foe); its sleep shows as the painted moon in the lock bonnet lighting up and waning (prop moon_at, the
## 5 x 5 disc's top-left), coral as it is about to wake, with z's drifting off it: on LxMnPantryOverlay, above the dark
## and cut out under bodies, and above y 62, so Wick turning the wheel never hides it.

enum St { WATCH, TELL, REST, SHUT, OFF }

const TELL_SECS: float = 0.62
const LOCK_SECS: float = 0.12
const REST_SECS: float = 0.50
const SHUT_SECS: float = 2.50
const WAKE_WARN: float = 0.95 # look only (the coral moon, bar and band breath). Round 2: the wheel moved beside the
# portrait, ~65 px from the nook (0.7 s at Wick's 92 px/s), so the warning comes early enough to duck after it shows
const FLASH_SECS: float = 0.16
const WICK_R: float = 5.0
const GLARE_DMG: float = 1.0
const SONG_SECS: float = 0.5        # the bell's lullaby, drawn running back down the band to the eye (the wave's own time)
const FOE_DMG: float = 1.5          # a foe on the glare's line takes it as a heavy strike of light
const FOE_PAD: float = 2.0          # px added to the foe's body radius for the line test

var state: int = St.WATCH
var gaze_dir: Vector2 = Vector2.RIGHT
var reach: float = 200.0
var band_x0: float = 0.0
var axis_y: float = 0.0
var half: float = 26.0
var near_r: float = 22.0
var eye_at: Vector2 = Vector2.ZERO
var shut_t: float = 0.0
var shut: bool = false              # mirror of the SHUT state, for checks and room solutions
var sees_wick: bool = false
var sees_light: bool = false
var foe_glares: int = 0             # glares that struck a foe standing on the line
var glares: int = 0
var bell_rings: int = 0
var _t: float = 0.0
var _target: Vector2 = Vector2.INF
var _aim: Vector2 = Vector2.RIGHT
var _flash_from: Vector2 = Vector2.ZERO
var _flash_to: Vector2 = Vector2.ZERO
var _flash_t: float = 0.0
var _safe: Object = null
var _bell: Object = null
var _overlay_layer: CanvasLayer = null
var _overlay: Node2D = null
var _band: PackedVector2Array = PackedVector2Array()
var _song_t: float = 0.0
var _song_from: Vector2 = Vector2.ZERO
var _hook: Object = null
var _wick_rang: bool = false        # Wick has stood under the bell and been glared to it: the hook's hint may show
var moon_at: Vector2 = Vector2.ZERO # the bonnet's painted moon (top-left of its 5 x 5 disc), lit while the eye sleeps
var _moon_ov: LxMnPantryOverlay = null
## Round 2 (Marwan, 2026-12-17: "the red indicator for danger zone should not be infront of the sprite ... and the
## paintings"): the gaze band, the tell's aim line and the glare draw on their own layer above the dark that is cut out
## under every body (Wick, Pip, the eagle) and every still sprite in the aisle (the portrait, the cupboards, the bell),
## so the danger lies on the floor under them. The bell's mark, the lullaby and the hook hint stay on _overlay.
var _danger_ov: LxMnPantryOverlay = null
var _statics_set: bool = false


func _toy_setup() -> void:
	kind = "mn_pantry_eye"
	radius = 8.0
	gaze_dir = Vector2.from_angle(float(props.get("dir", 0.0)))
	reach = maxf(32.0, float(props.get("range", 200.0)))
	band_x0 = float(props.get("band_x0", pos.x - 24.0))
	axis_y = float(props.get("axis_y", pos.y))
	half = maxf(4.0, float(props.get("half", 26.0)))
	near_r = maxf(0.0, float(props.get("near", 22.0)))
	eye_at = LxMapFormat.to_vec2(props.get("eye_at", null), pos + Vector2(0.0, -14.0))
	moon_at = LxMapFormat.to_vec2(props.get("moon_at", null), eye_at + Vector2(-6.0, -18.0))
	state = St.WATCH
	shut_t = 0.0
	z_index = -1 # painted on the wall: under Wick and every foe
	if _overlay_layer == null:
		_overlay_layer = CanvasLayer.new()
		_overlay_layer.name = "GazeOverlay"     # capture tools keep this world overlay visible (lying_portrait, mn_hearth)
		_overlay_layer.layer = 6
		_overlay_layer.follow_viewport_enabled = true
		add_child(_overlay_layer)
		_overlay = Node2D.new()
		_overlay_layer.add_child(_overlay)
		_overlay.draw.connect(_draw_gaze)
	if _moon_ov == null:
		_moon_ov = LxMnPantryOverlay.make(self, Rect2(moon_at + Vector2(-16.0, -13.0), Vector2(40.0, 20.0)), _draw_moon)
	if _danger_ov == null:
		var x0: float = minf(band_x0, eye_at.x) - 4.0
		_danger_ov = LxMnPantryOverlay.make(self, Rect2(Vector2(x0, eye_at.y - 4.0),
			Vector2(pos.x + reach - x0 + 4.0, axis_y + half - eye_at.y + 8.0)), _draw_danger)
		_danger_ov.silhouette = true
	_statics_set = false
	queue_redraw()


func is_solid() -> bool:
	return false


func blocks_sight() -> bool:
	return false


func get_interact_prompt() -> String:
	return ""


## True when the eye is open and would see a thing at p (the gaze band or its all-round reach, and a clear line).
func can_see(p: Vector2) -> bool:
	if state == St.SHUT or state == St.OFF:
		return false
	return in_gaze(p)


## The gaze's shape on its own (ignores whether the eye is open): used by the check and the capture.
func in_gaze(p: Vector2) -> bool:
	var rel: Vector2 = p - pos
	var along: float = rel.dot(gaze_dir)
	var band: bool = p.x >= band_x0 and along <= reach and absf(p.y - axis_y) <= half
	if not band and rel.length() > near_r:
		return false
	return _clear(pos, p)


func is_shut() -> bool:
	return state == St.SHUT or state == St.OFF


func shut_left() -> float:
	return shut_t if state == St.SHUT else 0.0


func on_ring(tone: String, _dir: Vector2) -> void:
	if tone.strip_edges().to_lower() != "dusk" or state == St.SHUT or state == St.OFF:
		return
	state = St.SHUT
	shut_t = SHUT_SECS
	_target = Vector2.INF
	_song_t = 0.0
	_emit_sfx("clockwork_chime")
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	if _safe == null or not is_instance_valid(_safe):
		_safe = _find(str(props.get("safe_id", "")))
	if _bell == null or not is_instance_valid(_bell):
		_bell = _find(str(props.get("bell_id", "")))
	_flash_t = maxf(0.0, _flash_t - dt)
	_song_t = maxf(0.0, _song_t - dt)
	if _hook == null or not is_instance_valid(_hook):
		_hook = _find(str(props.get("hook_id", "")))
	shut = state == St.SHUT
	if _safe != null and _safe.has_method("is_open") and bool(_safe.call("is_open")):
		if state != St.OFF:
			state = St.OFF
			sees_wick = false
			sees_light = false
		_redraw()
		return
	match state:
		St.SHUT:
			shut_t = maxf(0.0, shut_t - dt)
			sees_wick = false
			sees_light = false
			if shut_t <= 0.0:
				state = St.WATCH
				_emit_sfx("portrait_eye_blink")
		St.WATCH, St.REST, St.TELL:
			_look()
			if sees_wick and _safe != null and _safe.has_method("alarm"):
				_safe.call("alarm")
			_t = maxf(0.0, _t - dt)
			if state == St.REST and _t <= 0.0:
				state = St.WATCH
			if state == St.WATCH and _target.is_finite():
				state = St.TELL
				_t = TELL_SECS
				_aim = _target
				_emit_sfx("portrait_eye_blink")
			elif state == St.TELL:
				if not _target.is_finite():
					state = St.WATCH            # lost it: the tell is called off
				else:
					if _t > LOCK_SECS:
						_aim = _target
					if _t <= 0.0:
						_glare()
						state = St.REST
						_t = REST_SECS
	_redraw()


func _look() -> void:
	sees_wick = false
	sees_light = false
	_target = Vector2.INF
	var wp: Vector2 = wick_pos()
	var lan: Object = _lantern()
	var lan_out: bool = false
	var lan_pos: Vector2 = Vector2.INF
	if lan != null and lan.get("state") != null:
		var st: int = int(lan.get("state"))
		lan_out = st == 1 or st == 2
		if lan_out and lan.get("pos") is Vector2:
			lan_pos = lan.get("pos") as Vector2
	var hooded: bool = lan_out and Lx.state != null and bool(Lx.state.story_flags.get("item_shutter_hood", false))
	if wp.x > -9000.0 and not hooded and in_gaze(wp):
		sees_wick = true
		_target = wp
	elif lan_pos.is_finite() and in_gaze(lan_pos):
		sees_light = true
		_target = lan_pos


func _glare() -> void:
	glares += 1
	var d: Vector2 = _aim - pos
	if d.length() < 0.5:
		d = gaze_dir
	var dir: Vector2 = d.normalized()
	var far: float = minf(reach + 64.0, 420.0)
	var stop: float = _march_wall(dir, far)
	var hit: String = "wall"
	# the bell: hung high, it is struck only if the line passes it before anything else
	if _bell != null and is_instance_valid(_bell):
		var bp: Vector2 = _bell.get("pos") as Vector2
		var br: float = float(_bell.get("glare_r")) if _bell.get("glare_r") != null else 10.0
		var tb: float = (bp - pos).dot(dir)
		if tb > 0.0 and tb < stop and absf((bp - pos).cross(dir)) <= br:
			stop = tb
			hit = "bell"
	var wp: Vector2 = wick_pos()
	if wp.x > -9000.0:
		var tw: float = (wp - pos).dot(dir)
		if tw > 0.0 and tw < stop and absf((wp - pos).cross(dir)) <= WICK_R + 1.0:
			stop = tw
			hit = "wick"
	var struck_foe: LxEnemyBrain = _foe_on_line(dir, stop)
	if struck_foe != null:
		stop = (struck_foe.pos - pos).dot(dir)
		hit = "foe"
	var lan: Object = _lantern()
	if lan != null and lan.get("pos") is Vector2 and int(lan.get("state")) in [1, 2]:
		var lp: Vector2 = lan.get("pos") as Vector2
		var tl: float = (lp - pos).dot(dir)
		if tl > 0.0 and tl < stop and absf((lp - pos).cross(dir)) <= 6.0:
			stop = tl
			hit = "lantern"
			struck_foe = null
	_flash_from = pos
	_flash_to = pos + dir * stop
	_flash_t = FLASH_SECS
	_emit_sfx("orrery_bolt")
	match hit:
		"bell":
			_flash_to = (_bell.get("pos") as Vector2) + Vector2(0.0, -16.0)   # drawn up to the bell where it hangs
			if _bell.has_method("glare_strike") and bool(_bell.call("glare_strike")):
				bell_rings += 1
				_song_t = SONG_SECS
				_song_from = _flash_to
				var wp2: Vector2 = wick_pos()
				_wick_rang = _wick_rang or (wp2.x > -9000.0 and wp2.distance_to(_bell.get("pos") as Vector2) < 64.0)
		"wick":
			if Lx.player != null and is_instance_valid(Lx.player) and Lx.player.has_method("take_damage"):
				Lx.player.call("take_damage", GLARE_DMG, pos, dir, "glare")
		"foe":
			if struck_foe != null and is_instance_valid(struck_foe):
				foe_glares += 1
				struck_foe.take_hit(LxHit.make(LxHit.SOURCE_BEAM, FOE_DMG, dir, pos, 1.0, true, false, self))
		"lantern":
			if Lx.player != null and is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"):
				Lx.player.call("spawn_sparks", _flash_to, -dir, 3, PAL["coral"] as Color, 20.0, 50.0, 0.18)


## The nearest live foe whose body the glare's line crosses before `stop`, or null.
func _foe_on_line(dir: Vector2, stop: float) -> LxEnemyBrain:
	if region == null or not is_instance_valid(region) or not region.has_method("get_enemies"):
		return null
	var best: LxEnemyBrain = null
	var best_t: float = stop
	for e: Variant in (region.call("get_enemies") as Array):
		var en: LxEnemyBrain = e as LxEnemyBrain
		if en == null or not is_instance_valid(en) or not en.is_alive():
			continue
		var t: float = (en.pos - pos).dot(dir)
		if t > 0.0 and t < best_t and absf((en.pos - pos).cross(dir)) <= maxf(5.0, en.body_radius) + FOE_PAD:
			best_t = t
			best = en
	return best


func _march_wall(dir: Vector2, far: float) -> float:
	var d: float = 4.0
	while d < far:
		if not _clear(pos, pos + dir * d):
			return maxf(4.0, d - 4.0)
		d += 4.0
	return far


func _clear(a: Vector2, b: Vector2) -> bool:
	if region != null and is_instance_valid(region) and region.has_method("clear_view"):
		return bool(region.call("clear_view", a, b))
	return true


func _lantern() -> Object:
	if Lx.player == null or not is_instance_valid(Lx.player):
		return null
	var lan: Variant = Lx.player.get("lantern")
	return lan as Object if (lan is Object and is_instance_valid(lan)) else null


func _find(iid: String) -> Object:
	if iid.is_empty() or region == null or not is_instance_valid(region) or not region.has_method("get_interactables"):
		return null
	for it: Variant in (region.call("get_interactables") as Array):
		if it is Object and is_instance_valid(it) and str((it as Object).get("id")) == iid:
			return it as Object
	return null


func _redraw() -> void:
	queue_redraw()
	if _overlay != null:
		_overlay.visible = is_visible_in_tree()
		_overlay.queue_redraw()
	if _moon_ov != null:
		_moon_ov.refresh(is_visible_in_tree() and state == St.SHUT)
	if _danger_ov != null:
		if not _statics_set:
			_statics_set = true
			_danger_ov.statics = LxMnPantryOverlay.still_sprites(region, _danger_ov.area, self)
		_danger_ov.refresh(is_visible_in_tree() and state != St.OFF)


# ------------------------------------------------------------------------------------------------ drawing
## The band's outline in world space, clipped at the first wall down each edge (computed once: walls don't move).
func _band_poly() -> PackedVector2Array:
	if _band.size() > 0:
		return _band
	var pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 12
	var top: PackedVector2Array = PackedVector2Array()
	var bot: PackedVector2Array = PackedVector2Array()
	for i: int in range(steps + 1):
		var x: float = lerpf(band_x0, pos.x + reach, float(i) / float(steps))
		var y0: float = axis_y - half
		var y1: float = axis_y + half
		# pull each edge in to the aisle's walls
		while y0 < axis_y and not _floor_at(Vector2(x, y0)):
			y0 += 2.0
		while y1 > axis_y and not _floor_at(Vector2(x, y1)):
			y1 -= 2.0
		if not _floor_at(Vector2(x, axis_y)):
			break
		top.append(Vector2(x, y0))
		bot.append(Vector2(x, y1))
	for p: Vector2 in top:
		pts.append(p)
	for j: int in range(bot.size() - 1, -1, -1):
		pts.append(bot[j])
	_band = pts
	return _band


func _floor_at(p: Vector2) -> bool:
	if region == null or not is_instance_valid(region) or not region.has_method("tile_at"):
		return true
	return not LxMapFormat.is_solid_tile(str(region.call("tile_at", p)))


func _draw_gaze() -> void:
	if _overlay == null or state == St.OFF:
		return
	var red: bool = LxHudFx.flash_reduced()
	_draw_lullaby(red)
	_draw_hook_hint(red)
	_draw_bell_mark(red)


## The danger: the band on the floor, the tell's aim and the glare (on _danger_ov, cut out under bodies and sprites).
func _draw_danger() -> void:
	if _danger_ov == null or state == St.OFF:
		return
	var _overlay: Node2D = _danger_ov
	var red: bool = LxHudFx.flash_reduced()
	var poly: PackedVector2Array = _band_poly()
	var open: bool = state != St.SHUT
	if poly.size() >= 3:
		var col: Color = (PAL["coral"] if (state == St.TELL or sees_wick) else PAL["gold"]) as Color
		var a: float = 0.0
		if open:
			a = 0.16 if state == St.TELL else 0.10
		elif shut_t < WAKE_WARN and not red:
			a = 0.08 * (0.5 + 0.5 * sin(_clock * 7.0)) # a slow breath before it wakes (was a 4.5 Hz strobe)
		if a > 0.0:
			_overlay.draw_colored_polygon(poly, Color(col, a))
			var edge := Color(col, minf(0.55, a * 4.0))
			var n: int = poly.size() >> 1
			for i: int in range(n - 1):
				_overlay.draw_line(poly[i].round(), poly[i + 1].round(), edge, 1.0)
				_overlay.draw_line(poly[poly.size() - 1 - i].round(), poly[poly.size() - 2 - i].round(), edge, 1.0)
	# the tell: a coral dotted line from the painted eye to what it is about to glare at
	if state == St.TELL:
		var a0: Vector2 = eye_at
		var a1: Vector2 = _aim
		var L: float = a0.distance_to(a1)
		var k: float = clampf(1.0 - _t / TELL_SECS, 0.0, 1.0)
		var dotc := Color(PAL["coral"] as Color, 0.55 + 0.45 * k)
		var step: float = 4.0 if _t > LOCK_SECS else 2.0
		var s: float = 0.0 # still dots (LxTellFx: no crawl), packed closer once locked
		while s < L:
			_overlay.draw_rect(Rect2((a0 + (a1 - a0) * (s / L)).round(), Vector2.ONE), dotc)
			s += step * 2.0
		_overlay.draw_arc(a1.round(), 5.0 - 2.0 * k, 0.0, TAU, 12, dotc, 1.0)
	# the glare: a flash along the locked line to where it stopped
	if _flash_t > 0.0:
		var f: float = _flash_t / FLASH_SECS
		var c_core := Color(PAL["cream"] as Color, (0.55 if red else 0.95) * f)
		var c_halo := Color(PAL["coral"] as Color, (0.30 if red else 0.60) * f)
		_overlay.draw_line(eye_at.round() + Vector2(0.0, 1.0), _flash_to.round() + Vector2(0.0, 1.0), c_halo, 1.0) # 1 px strike
		_overlay.draw_line(eye_at.round(), _flash_to.round(), c_core, 1.0)
		_overlay.draw_circle(_flash_to.round(), 3.0 * f + 1.0, c_halo)


## The bell's song running back down the band to the eye: a blue streak with a crescent at its head.
func _draw_lullaby(red: bool) -> void:
	if _song_t <= 0.0:
		return
	var k: float = 1.0 - _song_t / SONG_SECS
	var a0: Vector2 = _song_from
	var a1: Vector2 = eye_at
	var head: Vector2 = a0.lerp(a1, k)
	var c_sky: Color = PAL["sky"] as Color
	var c_ice: Color = PAL["ice"] as Color
	var L: float = a0.distance_to(head)
	var s: float = 0.0 if red else fmod(_clock * 30.0, 6.0)
	while s < L:
		_overlay.draw_rect(Rect2(a0.lerp(head, s / maxf(1.0, L)).round(), Vector2.ONE), Color(c_sky, 0.75))
		s += 6.0
	_overlay.draw_line(a0.lerp(head, 0.7).round(), head.round(), Color(c_ice, 0.85), 1.0)
	LxToyDraw.draw_tone_crest(_overlay, head + Vector2(0.0, -1.0), "dusk", true)


## Once Wick has put the eye to sleep himself, the empty hook under the bell shows a ghost lantern: the light that can
## stand there for him. Gone the moment a lantern hangs on it.
func _draw_hook_hint(red: bool) -> void:
	# D7 PUZZLE3: gone for good once the safe is open (the eye is off: no rule left on screen after the answer)
	if state == St.OFF or not _wick_rang or _hook == null or not is_instance_valid(_hook) or bool(_hook.get("hooked")):
		return
	var hp: Vector2 = (_hook.get("pos") as Vector2).round() + Vector2(0.0, -9.0)
	var w: float = 0.55 if red else 0.35 + 0.30 * (0.5 + 0.5 * sin(_clock * 3.2))
	var c: Color = Color(PAL["gold"] as Color, w)
	var rim: Color = Color(PAL["cream"] as Color, w)
	var pts: Array[Vector2] = [Vector2(-1, -5), Vector2(1, -5), Vector2(-3, -3), Vector2(3, -3), Vector2(-3, -1),
		Vector2(3, -1), Vector2(-3, 1), Vector2(3, 1), Vector2(-3, 3), Vector2(3, 3), Vector2(-1, 4), Vector2(1, 4)]
	for p: Vector2 in pts:
		_overlay.draw_rect(Rect2(hp + p, Vector2.ONE), c)
	_overlay.draw_rect(Rect2(hp + Vector2(0, -7), Vector2(1, 2)), rim)
	_overlay.draw_rect(Rect2(hp + Vector2(-1, -1), Vector2(2, 2)), c)


func _draw() -> void:
	# the live eye in the Bellmaker's face (the frame and the painting are the safe's sprite): 3 px wide, on the wall
	if state == St.OFF:
		return
	var c: Vector2 = (eye_at - pos).round()
	if state == St.SHUT:
		draw_rect(Rect2(c + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), PAL["void"] as Color) # the lid, shut
		return
	var look: float = 0.0
	if _target.is_finite():
		look = clampf(roundf((_target - eye_at).normalized().x), -1.0, 1.0)
	var tell: bool = state == St.TELL
	draw_rect(Rect2(c + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), (PAL["coral"] if tell else PAL["cream"]) as Color)
	draw_rect(Rect2(c + Vector2(look, 0.0), Vector2.ONE), (PAL["cream"] if tell else PAL["void"]) as Color)


## D4M PUZZLE2 (blind round 2: "the Dusk bell small and dark on dark"): the night bell drawn again above the dark, so it
## reads in the unlit pantry: a moonlit ice outline round its silhouette, its crescent crest, and a slow ring of moon motes
## round it (a still ring with flashes reduced). Look only.
func _draw_bell_mark(red: bool) -> void:
	if _bell == null or not is_instance_valid(_bell) or state == St.OFF:
		return
	var top: Vector2 = ((_bell.get("pos") as Vector2) + Vector2(0.0, -LxMnPantryBell.HANG)).round()
	var c_ice: Color = PAL["ice"] as Color
	var c_sky: Color = PAL["sky"] as Color
	var breath: float = 1.0 if red else 0.65 + 0.35 * sin(_clock * 2.4)
	# outline one px outside the bell's silhouette (crown, shoulder, waist, lip)
	var rim := Color(c_ice, 0.85 * breath)
	for r: Rect2 in [Rect2(-2, -2, 4, 1), Rect2(-4, 0, 1, 1), Rect2(3, 0, 1, 1), Rect2(-5, 2, 1, 1), Rect2(4, 2, 1, 1),
			Rect2(-6, 3, 1, 5), Rect2(5, 3, 1, 5), Rect2(-8, 8, 1, 4), Rect2(7, 8, 1, 4), Rect2(-7, 12, 14, 1)]:
		_overlay.draw_rect(Rect2(top + r.position, r.size), rim)
	LxToyDraw.draw_tone_crest(_overlay, top + Vector2(1.0, 5.0), "dusk", true)
	# moon motes circling it, a 12 px ring
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0 + (0.0 if red else _clock * 0.9)
		var q: Vector2 = (top + Vector2(0.0, 6.0) + Vector2(cos(a) * 12.0, sin(a) * 9.0)).round()
		_overlay.draw_rect(Rect2(q, Vector2.ONE), Color(c_sky if i % 2 == 0 else c_ice, 0.75 * breath))


## The eye's sleep in the lock bonnet's painted moon (D4M portrait safe redesign; it replaced the moon clock round the
## eye): the 5 x 5 disc lit ice while the eye sleeps, waning from the right as the sleep runs out (one column per fifth of
## SHUT_SECS), coral and breathing in its last WAKE_WARN; two small z's drift off it. Above the dark, cut out under
## bodies (world coordinates). Same SHUT_SECS; look only.
const MOON_ROWS: Array[Vector2i] = [Vector2i(1, 3), Vector2i(0, 5), Vector2i(0, 5), Vector2i(0, 5), Vector2i(1, 3)]


func _draw_moon() -> void:
	if state != St.SHUT or _moon_ov == null:
		return
	var red: bool = LxHudFx.flash_reduced()
	var left: float = clampf(shut_t / SHUT_SECS, 0.0, 1.0)
	var warn: bool = shut_t < WAKE_WARN
	var col: Color = (PAL["coral"] if warn else PAL["ice"]) as Color
	if warn and not red:
		col.a = 0.6 + 0.4 * sin(_clock * 9.0)
	var n: int = clampi(int(ceilf(left * 5.0)), 0, 5)
	var m: Vector2 = moon_at.round()
	for r: Rect2 in [Rect2(1, -1, 3, 1), Rect2(1, 5, 3, 1), Rect2(-1, 1, 1, 3), Rect2(5, 1, 1, 3), Rect2(0, 0, 1, 1),
			Rect2(4, 0, 1, 1), Rect2(0, 4, 1, 1), Rect2(4, 4, 1, 1)]: # a fixed dark rim, so the waning edge reads as the moon's
		_moon_ov.draw_rect(Rect2(m + r.position, r.size), PAL["void"] as Color)
	for r: int in range(5):
		var row: Vector2i = MOON_ROWS[r]
		for x: int in range(row.x, row.x + row.y):
			_moon_ov.draw_rect(Rect2(m + Vector2(x, r), Vector2.ONE), col if x < n else PAL["night"] as Color)
	if n > 0:
		_moon_ov.draw_rect(Rect2(m + Vector2(1.0, 1.0), Vector2.ONE), PAL["cream"] as Color)
	# D6 (blind round 4, item 7: "a shrinking sleep indicator ... whether there's time for another turn"): a 25 px bar on a
	# dark pill over the contraption, draining right to left over the sleep, ice then coral in its last WAKE_WARN.
	# D6 POLISH (Codex r2: "the eye's final pink sliver is easy to miss mid-fight"): a 31 x 5 bar on a 2 px dark pill; in
	# the last WAKE_WARN the pill's rim turns coral and blinks, and the remaining fill never drops below a 3 px coral
	# block until the eye opens, so the end of the sleep reads at 1x in motion.
	var bw: float = 31.0
	var bar_at: Vector2 = m + Vector2(-13.0, -10.0)
	_moon_ov.draw_rect(Rect2(bar_at - Vector2(2.0, 2.0), Vector2(bw + 4.0, 9.0)), Color(PAL["void"] as Color, 0.95))
	if warn and (red or fposmod(_clock, 0.3) < 0.18):
		_moon_ov.draw_rect(Rect2(bar_at - Vector2(2.0, 2.0), Vector2(bw + 4.0, 9.0)), PAL["coral"] as Color, false, 1.0)
	_moon_ov.draw_rect(Rect2(bar_at, Vector2(bw, 5.0)), PAL["night"] as Color)
	var fill: float = roundf(bw * left)
	if warn:
		fill = maxf(fill, 3.0)
	if fill >= 1.0:
		var fc: Color = (PAL["coral"] if warn else PAL["ice"]) as Color
		_moon_ov.draw_rect(Rect2(bar_at, Vector2(fill, 5.0)), fc)
		_moon_ov.draw_rect(Rect2(bar_at, Vector2(fill, 1.0)), PAL["cream"] as Color if not warn else PAL["rose"] as Color)
	# z's drifting up off the moon's left (still with flashes reduced)
	for i: int in 2:
		var ph: float = 0.0 if red else fmod(_clock * 0.8 + float(i) * 0.5, 1.0)
		var zp: Vector2 = (m + Vector2(-6.0 - float(i) * 4.0, -2.0 - float(i) * 3.0 - ph * 4.0)).round()
		var zc := Color(PAL["ice"] as Color, 0.95 if red else 0.95 * (1.0 - ph * 0.7))
		_moon_ov.draw_rect(Rect2(zp, Vector2(4.0, 1.0)), zc) # a 4 px z
		_moon_ov.draw_rect(Rect2(zp + Vector2(2.0, 1.0), Vector2.ONE), zc)
		_moon_ov.draw_rect(Rect2(zp + Vector2(1.0, 2.0), Vector2.ONE), zc)
		_moon_ov.draw_rect(Rect2(zp + Vector2(0.0, 3.0), Vector2(4.0, 1.0)), zc)
