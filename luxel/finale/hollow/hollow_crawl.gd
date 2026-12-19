class_name LxHollowCrawl
extends Node
## FINALE3 CRAWL (Marwan, Dec 17: "this shouldnt be a cinemeatic. instead you have to crawl with wasd . its total
## darkness first then the firefly flashes live back and you have to crawl to it yourself"), in 1:hollow_r1 right after
## the fall. No letterbox, no HUD: true black and a thud; his breath; then far off Pip flashes back to life (once, out,
## again) and stays, a weak light on the floor. From then on the player crawls to it with WASD (or the stick): Wick on
## his belly, one arm reaching and planting, the body dragged over it, the legs shoving, the broken chain dragging after
## him (LxHollowCrawlChain). Slow and heavy on purpose: he moves only on the drag frames of his cycle (wick_crawl.py
## ADVANCE). Halfway he tries to stand, his arms shake, give, and he slams back down (control back a second later).
## Reaching Pip: it lifts off the floor to his face, he rises, its light fills the room, the Hollow's music; play on.
## Lit only by Pip: his body and the chain are drawn above the dark, dimmed by the light where they lie, with a lime rim
## on the side toward Pip (LxHollowCrawlDraw). The dark is the steal's last-light shader on our own rect (layer 9).
## Pauses with the game (flow != PLAY). Seen once: holding E/Space/Enter 0.6 s skips it to the end.

const SHADER_PATH: String = "res://luxel/core/demo_last_light.gdshader"
const FLAG_SEEN: String = "fin_crawl_seen"
const LAND_AT: float = 0.15
const FLASH_A: float = 2.4      # Pip flashes back to life
const FLASH_B: float = 3.05     # ... out, and again
const CONTROL_AT: float = 3.3   # the player can crawl
const PROMPT_AT: float = 4.6    # the keys show by him if he hasn't moved yet
const START: Vector2 = Vector2(64.0, 116.0)
const PIP_SPOT: Vector2 = Vector2(188.0, 130.0)
const REACH_R: float = 17.0     # his head this close to Pip: it comes to him
const TRY_AT: float = 0.45      # share of the way crawled when he tries to stand
const REACH_LIFT: float = 0.55  # Pip off the floor to his face
const REACH_RISE: float = 0.35  # he starts to rise
const REACH_LIT: float = 1.45   # Pip lights the room
const REACH_END: float = 2.1
const CYCLE_FRAMES: int = 8
const ADVANCE: Array[float] = [0.0, 0.0, 2.0, 3.0, 0.0, 0.0, 2.0, 3.0] # wick_crawl.py ADVANCE
const RADIUS: float = 4.5
## Tests: steer to Pip by itself (finale2_hollow_check, finale2_e2e_check, finale3_crawl_check).
static var bot: bool = false

var t: float = 0.0
var stage: String = "black" # black | flash | wait | crawl | try | reach | lit (the checks read it)
var pos: Vector2 = START
var heading: Vector2 = Vector2.RIGHT
var crawled: float = 0.0       # px crawled in all
var frames_played: int = 0     # crawl frames shown (the check reads it)
var _w: LxWick
var _pip: LxFireflyCompanion
var _under: Node2D             # layer 8, under the dark: the scrape marks he leaves
var _rim: Node2D               # layer 9 after the dark: his silhouette in Pip's lime, 1 px toward it (the rim)
var _paint: Node2D             # layer 9 after the dark: Wick, his chain, Pip, dust, the keys
var _rect: ColorRect
var _mat: ShaderMaterial
var _chain: LxHollowCrawlChain = LxHollowCrawlChain.new()
var _hold: float = 0.0
var _done: bool = false
var _room: String = ""
var _dist0: float = 1.0
var _idx: int = 0              # the crawl frame shown
var _ft: float = 0.0           # time in this frame
var _idle: float = 0.0         # time without input
var _tried: bool = false
var _try_t: float = -1.0
var _reach_t: float = -1.0
var _moved_once: bool = false
var _last_move_t: float = 0.0
var _call_t: float = 0.0       # Pip's last call (when he stalls)
var _pulls: int = 0
var _dust: Array[Vector3] = [] # x, y, born
var _scrapes: PackedVector2Array = PackedVector2Array()
var _scrape_from: Vector2 = START


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_room = Lx.state.region_id
	_w = Lx.player as LxWick
	_pip = _w.firefly as LxFireflyCompanion
	pos = START
	_scrape_from = START
	heading = (PIP_SPOT - START).normalized()
	_dist0 = maxf(1.0, START.distance_to(PIP_SPOT))
	_w.visible = false
	_w.mercy_t = 999.0
	_w.velocity = Vector2.ZERO
	_w.knock = Vector2.ZERO
	_w.global_position = START
	_w.last_pos = START
	if _w.lantern != null:
		_w.lantern.visible = false
	if _pip != null:
		_pip.state = LxFireflyCompanion.State.ACT
		_pip.act_driver = self
		_pip.visible = false
		_pip.bubble_t = 0.0
		_pip.bubble_icon = ""
		_pip.bubble_text = ""
	# The HUD out and his normal moves held (we read the keys ourselves); no letterbox: this is play, not a scene.
	LxCinematic.begin(self, Vector2.RIGHT, 0.0)
	if LxCinematic.on():
		LxCinematic._inst._letterbox(false, 0.0)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.set_cinematic_focus(_focus(), 0.0)
	var m := LxHollow.music()
	if m != null:
		m.call("silence", 0.2)
	_under = _layer(8, false)
	_under.draw.connect(_draw_under)
	var dl := CanvasLayer.new()
	dl.layer = 9
	dl.set_meta(LxCinematic.NATIVE, true)
	add_child(dl)
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER_PATH) as Shader
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dl.add_child(_rect)
	_rim = _layer(9, true) # same layer as the dark, later children: drawn above it. First his rim of Pip's light,
	_rim.material = LxHollowCrawlDraw.rim_material()
	_rim.draw.connect(_draw_rim)
	_paint = _layer(9, true) # then him, the chain, Pip
	_paint.draw.connect(_draw_top)
	_chain.reset(pos + _emit(), -heading)
	_dark()
	LxPlaytestLog.note("fin_crawl", {})


func _layer(n: int, top: bool) -> Node2D:
	var l := CanvasLayer.new()
	l.layer = n
	l.follow_viewport_enabled = true
	add_child(l)
	var c := Node2D.new()
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.z_index = 1 if top else 0
	l.add_child(c)
	return c


func _sfx(id: String) -> void:
	if Lx.audio != null:
		Lx.audio.play_sfx(id)


func _shake(s: float) -> void:
	if Lx.events != null:
		Lx.events.shake_requested.emit(s * (0.45 if LxHudFx.flash_reduced() else 1.0))


## Where he is (his chest on the floor). The checks and the old callers read it.
func wick_at() -> Vector2:
	return pos


## His head: what has to reach Pip.
func head_at() -> Vector2:
	return pos + heading * 10.0


func dist_to_pip() -> float:
	return head_at().distance_to(PIP_SPOT)


## 0 at the start .. 1 at Pip.
func progress() -> float:
	return clampf(1.0 - (head_at().distance_to(PIP_SPOT) - REACH_R) / maxf(1.0, _dist0 - REACH_R - 10.0), 0.0, 1.0)


func _focus() -> Vector2:
	# the camera stays on him; it leans a little toward the light he is crawling to
	return pos + (PIP_SPOT - pos).limit_length(22.0) + Vector2(0.0, -6.0)


## The move the player is giving: keys, stick, touch, or a test's synthetic input (his own moves are held meanwhile).
func _move_in() -> Vector2:
	if bot:
		var to := PIP_SPOT - head_at()
		return to.normalized() if to.length() > 1.0 else Vector2.ZERO
	var inp := Lx.input
	if inp == null:
		return Vector2.ZERO
	if bool(inp.get("_use_synthetic")):
		return (inp.get("_synthetic_move") as Vector2).limit_length(1.0)
	if inp.is_touch():
		return (inp.get("_touch_move") as Vector2).limit_length(1.0)
	return Input.get_vector("lx_move_left", "lx_move_right", "lx_move_up", "lx_move_down", 0.25).limit_length(1.0)


func drive_pip(pip: LxFireflyCompanion, _dt: float, _wick: LxWick) -> void:
	pip.visible = false # drawn by us above the dark until it lights the room
	pip.pos = LxHollowCrawlDraw.pip_pos(self)
	pip.vel = Vector2.ZERO


func _physics_process(dt: float) -> void:
	if _done:
		return
	if (Lx.root as LxMain).flow == LxMain.Flow.TITLE or Lx.state.region_id != _room:
		_finish(false)
		return
	if (Lx.root as LxMain).flow != LxMain.Flow.PLAY:
		return
	var was := t
	t += dt
	var skip := Input.is_action_pressed("lx_interact") or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	skip = skip or (t > 0.35 and LxFinale.flag(FLAG_SEEN) and LxTouchUi.skip_pressed(self))
	_hold = _hold + dt if skip and t > 0.35 and LxFinale.flag(FLAG_SEEN) else 0.0
	if _hold >= 0.6:
		pos = PIP_SPOT - heading * 14.0
		_finish(true)
		return
	var st0 := stage
	_beats(was)
	if st0 in ["wait", "crawl"]: # (the control beat's own tick stays "wait": the checks see every stage)
		_crawl(dt)
	elif stage == "try":
		_tick_try(dt)
	elif stage in ["reach", "lit"]:
		_tick_reach(was)
	_chain.step(pos + _emit(), 0.0 if stage == "reach" else 0.3)
	_w.global_position = pos
	_w.last_pos = pos
	_w.velocity = Vector2.ZERO
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.set_cinematic_focus(_focus(), 0.25)
	for i: int in range(_dust.size() - 1, -1, -1):
		if t - _dust[i].z > 0.6:
			_dust.remove_at(i)
	_dark()
	_under.queue_redraw()
	_rim.queue_redraw()
	_paint.queue_redraw()
	if _done:
		return


## The fixed beats before he can move: the thud, the breath, the drip, Pip's two flashes.
func _beats(was: float) -> void:
	if was < LAND_AT and t >= LAND_AT:
		_sfx("hollow_land")
		_shake(0.5)
		if Lx.events != null:
			Lx.events.hitstop_requested.emit(0.07)
	if was < 0.8 and t >= 0.8:
		_sfx("hollow_breath")
	if was < 1.7 and t >= 1.7:
		_sfx("hollow_drip")
	if was < FLASH_A and t >= FLASH_A:
		stage = "flash"
		_sfx("pip_chirp")
		_sfx("hollow_light_free")
	if was < FLASH_B and t >= FLASH_B:
		_sfx("pip_chirp")
	if was < CONTROL_AT and t >= CONTROL_AT:
		stage = "wait"
		_last_move_t = t


func _crawl(dt: float) -> void:
	var mv := _move_in()
	if mv.length() < 0.2:
		_idle += dt
		if _idle > 0.3 and _idx % 4 != 0: # spent mid-cycle: he lets the reach go and lies on it
			_idx = 4 if _idx < 4 else 0
			_ft = 0.0
		if stage == "crawl" and t - _last_move_t > 4.0 and t - _call_t > 5.0:
			_call_t = t # Pip calls him on: a brighter beat and a whisper
			_sfx("pip_whisper")
		return
	_idle = 0.0
	_last_move_t = t
	stage = "crawl"
	_moved_once = true
	heading = heading.slerp(mv.normalized(), 0.35).normalized() if heading.dot(mv) > -0.5 else mv.normalized()
	var ms: float = _ms("crawl", _idx)
	_ft += dt * clampf(mv.length(), 0.55, 1.0) # a half-tilted stick crawls slower
	if _ft < ms:
		return
	_ft -= ms
	_idx = (_idx + 1) % CYCLE_FRAMES
	frames_played += 1
	var adv: float = ADVANCE[_idx]
	if adv > 0.0:
		var to := pos + mv.normalized() * adv
		var world := Lx.world as LxRegionLoader
		if world != null:
			to = world.collide(to, RADIUS)
			var hp := to + mv.normalized() * 12.0 # his head and reaching hands never go into a wall
			if world.collide(hp, 3.0).distance_to(hp) > 0.5:
				to = pos
		crawled += pos.distance_to(to)
		pos = to
		if _idx % 4 == 3: # the second drag frame: the body heaves over the hand
			_pulls += 1
			_sfx("hollow_crawl_drag")
			if _pulls % 3 == 0:
				_sfx("hollow_breath")
			if _chain.taut() > 0.5 and _pulls % 2 == 0:
				_sfx("hollow_chain_creak")
			_dust.append(Vector3(pos.x - heading.x * 14.0, pos.y - heading.y * 6.0, t))
		if pos.distance_to(_scrape_from) >= 4.0:
			_scrapes.append(pos.round())
			_scrape_from = pos
			if _scrapes.size() > 90:
				_scrapes.remove_at(0)
	elif _idx % 4 == 1: # the hand planting
		_dust.append(Vector3(pos.x + heading.x * 18.0, pos.y + heading.y * 4.0, t))
	if not _tried and progress() >= TRY_AT:
		_tried = true
		stage = "try"
		_try_t = 0.0
		_sfx("hollow_breath")
		return
	if dist_to_pip() <= REACH_R:
		stage = "reach"
		_reach_t = 0.0
		_sfx("pip_happy")


## The failed try: up on his arms, shaking, they give, he slams down; a breath on the floor, then on.
func _tick_try(dt: float) -> void:
	var was := _try_t
	_try_t += dt
	var down := _anim_len("crawl_try") - 0.26
	if was < down and _try_t >= down:
		_sfx("hollow_land")
		_shake(0.22)
		_dust.append(Vector3(pos.x + heading.x * 14.0, pos.y, t))
		_dust.append(Vector3(pos.x - heading.x * 12.0, pos.y, t))
	if was < down + 0.5 and _try_t >= down + 0.5:
		_sfx("pip_whisper")
	if _try_t >= down + 1.1:
		stage = "crawl"
		_idx = 0
		_ft = 0.0
		_last_move_t = t


## Reaching Pip: it lifts to his face, he rises, its light fills the room; then play.
func _tick_reach(_was_t: float) -> void:
	var was := _reach_t
	_reach_t += get_physics_process_delta_time()
	if was < REACH_RISE and _reach_t >= REACH_RISE:
		_sfx("hollow_breath")
	if was < REACH_LIT and _reach_t >= REACH_LIT:
		stage = "lit"
		_sfx("hollow_light_free")
		_sfx("pip_greet")
		var m := LxHollow.music()
		if m != null:
			m.call("play", "hollow", 0.6)
	if _reach_t >= REACH_END:
		_finish(true)


## Pip's light: 0 dead .. 1. Two flashes, then a weak steady glow with a beat, a flicker, brighter as he nears and
## when it calls him on; full when it lights the room.
func pip_light() -> float:
	if t < FLASH_A:
		return 0.0
	var f1 := 1.0 - smoothstep(FLASH_A, FLASH_A + 0.35, t)
	if t < FLASH_B:
		return f1
	var f2 := 0.8 * (1.0 - smoothstep(FLASH_B, FLASH_B + 0.3, t))
	var glow := 0.42 + 0.06 * sin(t * 3.1)
	var beat := fmod(t - FLASH_B, 1.6)
	glow += 0.16 * (1.0 - smoothstep(0.0, 0.25, beat)) if beat < 0.25 else 0.0
	if not LxHudFx.flash_reduced() and fmod(t * 7.3, 11.0) < 0.35:
		glow *= 0.55 # weak: it gutters now and then
	glow += 0.25 * (1.0 - smoothstep(0.0, 0.6, t - _call_t)) if _call_t > 0.0 else 0.0
	glow += 0.25 * progress()
	if stage == "try":
		glow *= 0.75
	if _reach_t >= 0.0:
		glow = lerpf(glow, 1.0, smoothstep(0.0, REACH_LIT, _reach_t))
	return clampf(maxf(f2, glow), 0.0, 1.0)


## The light on a point of the floor from Pip (0..1); the first flash and the room's bloom reach everywhere.
func light_at(p: Vector2) -> float:
	if t < FLASH_A:
		return 0.0
	var pl := pip_light()
	var r := lerpf(30.0, 80.0, progress()) + 40.0 * pl
	if t < FLASH_A + 0.35:
		r = 220.0
	var d := p.distance_to(LxHollowCrawlDraw.pip_pos(self))
	var l := pl * clampf(1.0 - d / r, 0.0, 1.0)
	return clampf(maxf(l, 0.16) if t >= FLASH_A else l, 0.0, 1.0)


## The dark: black; Pip's pool (the flash shows the whole room for an instant); the room lit at the end.
func _dark() -> void:
	var vp := get_viewport()
	if vp == null or _mat == null:
		return
	_rect.size = vp.get_visible_rect().size
	var xf := vp.get_canvas_transform()
	var zs := xf.get_scale().x
	var pl := pip_light()
	var bloom := smoothstep(REACH_LIT, REACH_LIT + 0.5, _reach_t) if _reach_t >= 0.0 else 0.0
	var r := lerpf(40.0, 84.0, progress()) * (0.8 + 0.5 * pl)
	if t >= FLASH_A and t < FLASH_A + 0.4:
		r = lerpf(190.0, r, smoothstep(FLASH_A, FLASH_A + 0.4, t))
	var pp := LxHollowCrawlDraw.pip_pos(self)
	_rect.visible = bloom < 0.999
	_mat.set_shader_parameter("px", maxf(1.0, zs))
	_mat.set_shader_parameter("org", xf.origin)
	_mat.set_shader_parameter("light", xf * (pp + Vector2(0.0, -2.0)))
	_mat.set_shader_parameter("radius", lerpf(r, 340.0, bloom) * zs)
	_mat.set_shader_parameter("power", lerpf((0.5 + 0.5 * pl) if t >= FLASH_A + 0.35 else (pl if t >= FLASH_A else 0.0), 1.0, bloom))
	_mat.set_shader_parameter("ambient", bloom)
	# his body casts a shadow away from Pip's light across the floor
	var o := xf * (pos + Vector2(0.0, -3.0))
	_mat.set_shader_parameter("occ_a", Vector3(o.x, o.y, 5.0 * zs) if t >= FLASH_A and bloom < 0.5 else Vector3.ZERO)
	_mat.set_shader_parameter("occ_b", Vector3.ZERO)
	_mat.set_shader_parameter("glint", Vector3.ZERO)


func _finish(play_on: bool) -> void:
	if _done:
		return
	_done = true
	Lx.state.story_flags[FLAG_SEEN] = true
	if is_instance_valid(_w):
		_w.visible = true
		_w.mercy_t = 0.0
		if play_on:
			_w.global_position = pos
			_w.last_pos = pos
			var f := Vector2.RIGHT if heading.x >= 0.0 else Vector2.LEFT
			_w.facing = f
			Lx.input.last_aim_dir = f
	if is_instance_valid(_pip) and _pip.act_driver == self:
		_pip.act_driver = null
		_pip.state = LxFireflyCompanion.State.FOLLOW
		_pip.visible = true
		_pip.pos = LxHollowCrawlDraw.pip_pos(self)
		_pip.prev_pos = _pip.pos
	if play_on:
		var m := LxHollow.music()
		if m != null and str(m.call("current_cue")) != "hollow":
			m.call("play", "hollow", 0.6)
		if Lx.camera != null and is_instance_valid(Lx.camera):
			Lx.camera.clear_cinematic_focus(0.4)
		LxCinematic.end(0.0)
		Lx.events.save_requested.emit(FLAG_SEEN)
	queue_free()


# ---- the rows ------------------------------------------------------------------------------------------------

## The anim to draw now and its clock (seconds into it).
func anim_now() -> Array:
	if stage in ["black", "flash"] or (stage == "wait" and not _moved_once):
		return ["crawl_rest", t]
	if stage == "try":
		return ["crawl_try", minf(_try_t, _anim_len("crawl_try") - 0.01)] if _try_t < _anim_len("crawl_try") else ["crawl_rest", _try_t]
	if stage in ["reach", "lit"]:
		var r := _reach_t - REACH_RISE
		return ["crawl_rest", _reach_t] if r < 0.0 else ["rise", minf(r, _anim_len("rise") - 0.01)]
	if _idle > 0.3:
		return ["crawl_rest", _idle]
	return ["crawl", _frame_time("crawl", _idx)]


func _row(anim: String) -> Dictionary:
	var s := LxHollowPose.sheet()
	if s == null or not s.animations.has(anim):
		return {}
	var dirs: Dictionary = (s.animations[anim] as Dictionary).get("dirs", {}) as Dictionary
	return dirs.get(LxHollowCrawlDraw.dir_key(heading), {}) as Dictionary


func _ms(anim: String, i: int) -> float:
	var ms: Array = _row(anim).get("ms", []) as Array
	return float(ms[i % ms.size()]) / 1000.0 if not ms.is_empty() else 0.13


func _anim_len(anim: String) -> float:
	var total := 0.0
	for m: Variant in _row(anim).get("ms", []) as Array:
		total += float(m) / 1000.0
	return maxf(total, 0.1)


## The frame `secs` into `anim` (looping rows wrap, the others hold their last frame).
func _frame_at(anim: String, secs: float) -> int:
	var ms: Array = _row(anim).get("ms", []) as Array
	if ms.is_empty():
		return 0
	var total := _anim_len(anim)
	var s := fposmod(secs, total) if anim in ["crawl", "crawl_rest"] else minf(secs, total - 0.001)
	for k: int in ms.size():
		s -= float(ms[k]) / 1000.0
		if s < 0.0:
			return k
	return ms.size() - 1


func _frame_time(anim: String, i: int) -> float:
	var acc := 0.0
	for k: int in i:
		acc += _ms(anim, k)
	return acc + _ms(anim, i) * 0.5


## His wrist with the chain on it, from the frame's `emit` (relative to his anchor; mirrored when he faces left).
func _emit() -> Vector2:
	var a := anim_now()
	var row := _row(str(a[0]))
	var em: Array = row.get("emit", []) as Array
	if em.is_empty():
		return heading * 12.0
	var i := _idx if str(a[0]) == "crawl" else _frame_at(str(a[0]), float(a[1]))
	var e: Array = em[i % em.size()] as Array
	var v := Vector2(float(e[0]), float(e[1]))
	if LxHollowCrawlDraw.dir_key(heading) == "side" and heading.x < 0.0:
		v.x = -v.x
	return v


func _draw_under() -> void:
	LxHollowCrawlDraw.draw_scrapes(_under, _scrapes)


func _draw_rim() -> void:
	LxHollowCrawlDraw.draw_rim(_rim, self)


func _draw_top() -> void:
	LxHollowCrawlDraw.draw_scene(_paint, self, _chain, _dust)


func prompt_alpha() -> float:
	if stage not in ["wait", "crawl"] or t < PROMPT_AT:
		return 0.0
	var a := smoothstep(PROMPT_AT, PROMPT_AT + 0.4, t) if not _moved_once else 1.0
	return a * (1.0 - smoothstep(10.0, 24.0, crawled))
