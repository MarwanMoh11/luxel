class_name LxHollowFall
extends Node
## The last lamp goes out. A fault runs from the Keeper to Wick. The shaft cuts to
## the real first room under cover of darkness. Only Pip breaks the silence there.

const DROP := 1.02
const SHAFT := 1.40
const LOAD := 3.12
const LAND := 3.78
const PIP := 4.52
const END := 5.83

var keeper: LxCurfewKeeperBrain
var t: float = 0.0
var _wick: LxWick
var _pip: LxFireflyCompanion
var _loaded := false
var _done := false
var _hold := 0.0
var _paint: Node2D
var _art: LxSpriteSheet
var _fault_from: Vector2
var _room: String


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_room = Lx.state.region_id
	_wick = Lx.player as LxWick
	_pip = _wick.firefly as LxFireflyCompanion
	_art = LxSpriteSheet.load_sheet("res://luxel/art/props/hollow.json")
	var p := _wick.global_position
	var d := keeper.pos - p if is_instance_valid(keeper) else Vector2(74, -18)
	_fault_from = p + d.limit_length(108.0)
	_wick.mercy_t = 999.0
	_wick.knock = Vector2.ZERO
	_wick.velocity = Vector2.ZERO
	_wick.lantern.visible = false
	_hide_pip()
	LxCinematic.begin(self, d.normalized(), 0.16)
	Lx.camera.set_cinematic_focus(p.lerp(_fault_from, 0.3), 0.24)
	Lx.audio.silence_music(0.05)
	var layer := CanvasLayer.new()
	layer.layer = 9
	layer.follow_viewport_enabled = true
	add_child(layer)
	_paint = Node2D.new()
	_paint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(_paint)
	_paint.draw.connect(_draw_shot)
	LxPlaytestLog.note("fin_fall", {"region": _room})


func _hide_pip() -> void:
	if _pip == null:
		return
	_pip.state = LxFireflyCompanion.State.ACT
	_pip.act_driver = self
	_pip.visible = false
	_pip.bubble_t = 0.0
	_pip.bubble_icon = ""
	_pip.bubble_text = ""


func drive_pip(pip: LxFireflyCompanion, _dt: float, wick: LxWick) -> void:
	pip.visible = t >= PIP
	var u := smoothstep(PIP, END - 0.22, t)
	pip.pos = wick.global_position + Vector2(lerpf(-66.0, 12.0, u), lerpf(-71.0, -13.0, u) + sin(u * TAU) * 9.0)
	pip.vel = Vector2.ZERO


func _physics_process(dt: float) -> void:
	if _done:
		return
	if (Lx.root as LxMain).flow == LxMain.Flow.TITLE or Lx.state.region_id != _room:
		_restore()
		_wick.lantern.visible = true
		Lx.camera.clear_cinematic_focus(0.0)
		queue_free()
		return
	if (Lx.root as LxMain).flow != LxMain.Flow.PLAY:
		return
	var was := t
	t += dt
	var skip := Input.is_action_pressed("lx_interact") or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	skip = skip or (t > 0.35 and LxTouchUi.skip_pressed(self))
	_hold = _hold + dt if skip and t > 0.35 else 0.0
	if _hold >= 0.6:
		if not _loaded:
			_load_room()
		_finish()
		return
	if was < 0.13 and t >= 0.13:
		_impact("hollow_fall_crack", 0.18)
	if was < 0.67 and t >= 0.67:
		_impact("hollow_root_snap", 0.26)
		Lx.camera.set_cinematic_focus(_wick.global_position, 0.26)
	if was < DROP and t >= DROP:
		_wick.visible = false
		_impact("hollow_gulp", 0.35)
	if was < SHAFT and t >= SHAFT:
		Lx.audio.play_sfx("hollow_fall_wind")
	if was < 2.20 and t >= 2.20:
		Lx.audio.play_sfx("hollow_far_bell")
	if t >= LOAD and not _loaded:
		_load_room()
	if was < LAND and t >= LAND:
		_impact("hollow_land", 0.48)
		Lx.events.hitstop_requested.emit(0.07)
		_wick.visible = true
		_wick.facing = Vector2.DOWN
		LxFists.pose(_wick, "bare_dash", 0.52)
		_wick.spawn_sparks(_wick.global_position, Vector2.UP, 11, LxPalette.color("mauve"), 22, 58, 0.46)
		_wick.spawn_ring(_wick.global_position, 3, 24, 0.32, LxPalette.color("stone"), 2)
	if was < PIP and t >= PIP:
		Lx.audio.play_sfx("pip_chirp")
	if t >= END:
		_finish()
	_paint.queue_redraw()


func _impact(sound: String, strength: float) -> void:
	Lx.audio.play_sfx(sound)
	Lx.events.shake_requested.emit(strength * (0.45 if LxHudFx.flash_reduced() else 1.0))


func _load_room() -> void:
	_loaded = true
	_room = LxHollow.ROOMS[0]
	Lx.camera.clear_cinematic_focus(0.0)
	Lx.state.story_flags[LxHollow.FLAG_FALL_SEEN] = true
	Lx.state.heal_full()
	if not (Lx.root as LxMain).load_island_region(1, _room):
		push_error("HOLLOW: could not load first room")
		_finish()
		return
	_wick.lantern.visible = false
	_wick.visible = false
	_wick.mercy_t = 999.0
	_hide_pip()
	Lx.input.set_cinematic_hold(true, Vector2.DOWN)
	var narration: Node = Lx.ui.get("narration") as Node
	if narration != null:
		narration.call("set_letterbox", true, 0.0)


func _restore() -> void:
	if not is_instance_valid(_wick):
		return
	_wick.visible = true
	_wick.mercy_t = 0.0
	_wick.set_light_scale(1.0)
	if is_instance_valid(_pip) and _pip.act_driver == self:
		_pip.act_driver = null
		_pip.state = LxFireflyCompanion.State.FOLLOW
		_pip.visible = true
		_pip.pos = _wick.global_position + Vector2(12, -13)
		_pip.prev_pos = _pip.pos
		_pip.global_position = _pip.pos.round()


func _finish() -> void:
	_done = true
	_restore()
	_wick.facing = Vector2.RIGHT
	Lx.camera.clear_cinematic_focus(0.25)
	LxCinematic.end(0.30)
	Lx.events.save_requested.emit(LxHollow.FLAG_FALL_SEEN)
	queue_free()


func _rect(at: Vector2, size: Vector2, color: String, alpha: float = 1.0) -> void:
	_paint.draw_rect(Rect2(at.round(), size.round()), Color(LxPalette.color(color), alpha))


func _draw_shot() -> void:
	var vp := get_viewport()
	var mid := (vp.get_canvas_transform().affine_inverse() * (vp.get_visible_rect().size * 0.5)).round()
	var half := LxView.half() + Vector2(8, 8)
	var p := _wick.global_position.round()
	if t < SHAFT:
		_crack(mid, half, p)
	elif t < LOAD:
		_shaft(mid, half)
	elif t < END:
		var dim := lerpf(1.0, 0.62, smoothstep(LOAD, LAND, t)) * (1.0 - smoothstep(PIP - 0.2, PIP + 0.47, t))
		_rect(mid - half, half * 2.0, "void", dim)
		if t < LAND:
			var u := (t - LOAD) / (LAND - LOAD)
			_tumble(p + Vector2(-16 * (1.0 - u), -119.0 + 110.0 * u * u), 12 + int(4 * u))
		elif t < LAND + 0.42:
			var k := (t - LAND) / 0.42
			for i: int in 14:
				var d := Vector2.from_angle(float(i) * 2.4)
				_rect(p + d * Vector2(35, 12) * k - Vector2(0, 7 * sin(k * PI)), Vector2(3, 2), "mauve", 1.0 - k)
	if _hold > 0.0:
		_rect(mid + half - Vector2(52, 24), Vector2(30 * _hold / 0.6, 2), "stone")


func _crack(mid: Vector2, half: Vector2, p: Vector2) -> void:
	_rect(mid - half, half * 2, "void", lerpf(0.67, 0.30, smoothstep(0.0, 0.25, t)))
	var f := smoothstep(0.13, 0.65, t)
	_fissure(_fault_from, p, f, 1)
	var split := smoothstep(0.62, DROP + 0.12, t)
	for i: int in 7:
		var to := Vector2.from_angle(0.24 + 0.89 * i) * Vector2(38 + 4 * (i % 3), 21 + 5 * (i % 2))
		_fissure(p, p + to, split, i + 3)
	if split > 0.0:
		for y: int in range(-12, 13):
			var w := sqrt(float(144 - y * y)) * split * 2.1 + float(abs(y * 7) % 3)
			_rect(p + Vector2(-w, y * split), Vector2(w * 2 + 1, 1), "void")
	if t >= DROP:
		var k := (t - DROP) / (SHAFT - DROP)
		_tumble(p + Vector2(0, 32 * k * k - 9), int(k * 4))
		for i: int in 15:
			var d := Vector2.from_angle(i * 2.4)
			_rect(p + d * (14 + 20 * k) + Vector2(0, k * k * 38), Vector2(4, 3), "dusk")
		_rect(mid - half, half * 2, "void", smoothstep(0.14, 1.0, k))


func _fissure(a: Vector2, b: Vector2, u: float, seed_i: int) -> void:
	var n := maxi(1, ceili(a.distance_to(b)))
	var normal := (b - a).normalized().orthogonal()
	for i: int in int(n * u):
		var at := a.lerp(b, float(i) / n) + normal * (sin(i * 0.29 + seed_i) * 2.0 + sin(i * 0.63))
		_rect(at - Vector2.ONE, Vector2(4, 4), "void")
		_rect(at, Vector2(2, 2), "stone" if i > int(n * u) - 6 else "plum")


func _tumble(p: Vector2, frame: int) -> void:
	_art.draw_prop(_paint, p.round(), "tumble", 0.0, Color.WHITE, frame % 16)


func _shaft(mid: Vector2, half: Vector2) -> void:
	var u := (t - SHAFT) / (LOAD - SHAFT)
	var travel := 84.0 * u + 288.0 * u * u
	_rect(mid - half, half * 2, "void")
	# Three depths. Distant ribbed masonry, swinging strings of drained jars, then
	# the iron hoops of the shaft crossing in front. Everything accelerates upward.
	for side: int in [-1, 1]:
		for i: int in 16:
			var y := fposmod(i * 15.0 - travel * 0.54, 240.0) - 120.0
			var edge := 69 + ((i * 29 + side * 3) % 19)
			var q := mid + Vector2(edge if side > 0 else -half.x, y)
			_rect(q, Vector2(half.x - edge, 15), "night")
			_rect(mid + Vector2(edge * side, y), Vector2(3, 11), "dusk")
		for j: int in 9:
			var y := fposmod(j * 61.0 - travel + side * 17, 549.0) - 125
			if y > 146:
				continue
			var x := side * (43 + ((j * 17 + side * 5) % 28)) + 3 * sin(j + t * 2.4)
			var jar := mid + Vector2(x, y)
			_rect(jar - Vector2(1, 45), Vector2(2, 39), "plum")
			_rect(jar - Vector2(3, 9), Vector2(6, 4), "mauve")
			_rect(jar - Vector2(6, 6), Vector2(12, 15), "dusk")
			_rect(jar - Vector2(4, 4), Vector2(8, 11), "night")
			_rect(jar - Vector2(5, 5), Vector2(2, 6), "sky")
			_rect(jar + Vector2(-2, 1), Vector2(4, 4), "coral" if j % 3 else "plum")
			_rect(jar + Vector2(-1, 1), Vector2(2, 2), "gold" if j % 3 else "mauve")
		for j: int in 3:
			var y := fposmod(j * 113.0 - travel * 1.65, 339.0) - 140.0
			for s: int in 6:
				var x := side * (85 - 5 * s)
				_rect(mid + Vector2(x, y + s * s), Vector2(9, 14), "void")
				_rect(mid + Vector2(x, y + s * s), Vector2(8, 3), "plum")
	for j: int in 28:
		var point := mid + Vector2((j * 41) % 211 - 105, fposmod(j * 57.0 - travel * 1.3, 222.0) - 111.0)
		_rect(point, Vector2(2, 2 + u * (j % 7)), "dusk" if j % 4 else "mauve")
	_tumble(mid + Vector2(sin(u * TAU) * 10, -40 + 64 * u), int(u * 28.0))
	_rect(mid - half, half * 2, "void", maxf(1.0 - smoothstep(0.0, 0.13, u), smoothstep(0.89, 1.0, u)))
