class_name LxPipTrail
extends Node2D
## Bell Isle demo: the Light Thief's trail. Pip, carried off in the thief's talons, sheds seeds of light that fall to
## the ground along the flight: the path Wick follows. Seeds glow above the night (an overlay layer), a pulse runs
## along them toward the thief, and they rise into Wick's lantern as he walks over them. Also draws the thief's nest
## on the Orchard lawn. LxPipDemo owns the data (LxPipDemo.seeds) and mounts this node in the overworld.

const LxCueFxRef := preload("res://luxel/ui/cue_fx.gd")
const NODE_NAME: String = "PipTrail"
const PAL: Dictionary = LxPalette.PAL
const DROP_S: float = 0.38       # a seed falls from Pip to the ground
const TAKE_R: float = 10.0       # a pulled seed this close to Wick is taken: it rises into his lantern
const MAGNET_R: float = 84.0     # Marwan 2026-12-08: very forgiving: any seed this near flies to Wick
const MAGNET_SPEED: float = 240.0 # px/s at the edge of the pull, x3 when it is close
const TAKE_S: float = 0.42
const PULSE_SPEED: float = 150.0 # px/s along the trail, toward the thief
const PULSE_EVERY: float = 1.8
const HOT_R: float = 16.0        # px either side of the pulse's head that burn bright
const LAND_LIGHT_R: float = 26.0 # a seed landing lifts the night round it for a moment (D4I LEGIBLE 5.1)
const FADE_S: float = 2.2        # after the rescue, the trail rises and goes out
const FREE_BURST_S: float = 0.5  # D7: the ring round Pip when the talons open

var _overlay_layer: CanvasLayer = null
var _overlay: Node2D = null
var _clock: float = 0.0
var _fade_t: float = -1.0
var _was_captive: bool = false
var _free_burst_t: float = -1.0
static var draw_count: int = 0 # seed/pointer passes drawn (checks)


static func mount(region: Node) -> LxPipTrail:
	if region == null or not is_instance_valid(region):
		return null
	var old: Node = region.get_node_or_null(NODE_NAME)
	if old is LxPipTrail and not old.is_queued_for_deletion():
		return old as LxPipTrail
	var t := LxPipTrail.new()
	t.name = NODE_NAME
	region.add_child(t)
	return t


func _ready() -> void:
	z_index = -5 # the nest lies on the ground, under Wick and the birds
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "PipTrailOverlay"
	_overlay_layer.layer = 6
	_overlay_layer.follow_viewport_enabled = true
	add_child(_overlay_layer)
	_overlay = Node2D.new()
	_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay.draw.connect(_draw_seeds)
	_overlay_layer.add_child(_overlay)


## The trail goes out: every seed rises and fades, then the node frees itself.
func fade_out() -> void:
	if _fade_t < 0.0:
		_fade_t = 0.0


func _process(delta: float) -> void:
	var st: LxGameState = Lx.state
	if st == null or st.island_id != 1 or st.region_id != "overworld" or not LxDemo.active():
		queue_free()
		return
	if Lx.root != null and Lx.root.get("flow") is int and int(Lx.root.get("flow")) != LxMain.Flow.PLAY:
		return
	_clock += delta
	if _free_burst_t >= 0.0: _free_burst_t += delta
	var wpos: Vector2 = (Lx.player as Node2D).global_position if (Lx.player is Node2D and is_instance_valid(Lx.player)) else Vector2(-9999.0, -9999.0)
	for s: Dictionary in LxPipDemo.seeds:
		var was_t: float = float(s["t"])
		s["t"] = was_t + delta
		if was_t < DROP_S and float(s["t"]) >= DROP_S and LxDarknessLayer.active_instance != null \
				and is_instance_valid(LxDarknessLayer.active_instance):
			LxDarknessLayer.active_instance.add_burst_light(s["pos"] as Vector2, LAND_LIGHT_R,
					0.9 * (0.7 if LxHudFx.flash_reduced() else 1.0), 0.8)
		if float(s["take_t"]) >= 0.0:
			s["take_t"] = float(s["take_t"]) + delta
		elif float(s["t"]) >= DROP_S and _fade_t < 0.0:
			var cur: Vector2 = s.get("mag", s["pos"]) as Vector2
			var to: Vector2 = wpos + Vector2(0.0, -6.0) # his lantern
			var d: float = cur.distance_to(to)
			if s.has("mag") or d <= MAGNET_R:
				var sp: float = MAGNET_SPEED * (1.0 + 2.0 * (1.0 - clampf(d / MAGNET_R, 0.0, 1.0)))
				cur = cur.move_toward(to, sp * delta)
				s["mag"] = cur
				if cur.distance_to(to) <= TAKE_R:
					s["take_t"] = 0.0
	if _fade_t >= 0.0:
		_fade_t += delta
		if _fade_t >= FADE_S + 0.4:
			LxPipDemo.seeds.clear() # the trail is out; the nest stays until Wick leaves the overworld
			_fade_t = -1.0
	queue_redraw()
	if _overlay != null:
		_overlay.queue_redraw()


# --- the nest (in the world: lit only by Pip and the lantern) -------------------------------------------------

func _draw() -> void:
	if not LxPipDemo.nest_visible():
		return
	var c: Vector2 = LxPipDemo.NEST.round()
	var twig: Array[String] = ["dusk", "plum", "mauve", "dusk", "night"]
	draw_rect(Rect2(c + Vector2(-12.0, 1.0), Vector2(24.0, 3.0)), PAL["void"] as Color) # its shadow
	for i: int in 22:
		var a: float = float(i) / 22.0 * TAU
		var p := Vector2(roundf(cos(a) * 10.0), roundf(sin(a) * 4.0))
		var col: Color = PAL[twig[i % twig.size()]] as Color
		draw_rect(Rect2(c + p + Vector2(-2.0, -1.0), Vector2(4.0 if i % 3 != 0 else 5.0, 1.0)), col)
		if i % 4 == 1:
			draw_rect(Rect2(c + p + Vector2(0.0, -2.0), Vector2(1.0, 1.0)), PAL["stone"] as Color)
	draw_rect(Rect2(c + Vector2(-7.0, -2.0), Vector2(14.0, 3.0)), PAL["night"] as Color) # the hollow
	draw_rect(Rect2(c + Vector2(-5.0, -1.0), Vector2(10.0, 1.0)), PAL["void"] as Color)


# --- the seeds and the nest's stolen shinies (above the night) ------------------------------------------------
# Each seed is a 3 px mote of light with a dark drop (Marwan 2026-12-08: much smaller than D4I's 5 px), a pulse runs
# along the trail, a landing seed lifts the night round it, and any seed within MAGNET_R flies into Wick's lantern.

func _draw_seeds() -> void:
	draw_count += 1
	var fred: bool = LxHudFx.flash_reduced()
	var n: int = LxPipDemo.seeds.size()
	var pulse_at: float = -999.0
	if n > 1 and not fred and _fade_t < 0.0:
		var span: float = LxPipDemo.trail_length()
		var cycle: float = maxf(PULSE_EVERY, span / PULSE_SPEED + 0.6)
		pulse_at = fmod(_clock, cycle) * PULSE_SPEED
	# D6 PIPKEEP: when Pip breaks half loose its call runs back down the seeds toward Wick (newest to oldest, faster)
	var call_at: float = -999.0
	if n > 1 and not fred and _fade_t < 0.0 and LxPipDemo.call_pulse_t >= 0.0:
		call_at = LxPipDemo.trail_length() - LxPipDemo.call_pulse_t * PULSE_SPEED * 2.2
	var along: float = 0.0
	var prev: Vector2 = Vector2.INF
	for i: int in n:
		var s: Dictionary = LxPipDemo.seeds[i]
		var p: Vector2 = s["pos"] as Vector2
		if prev != Vector2.INF:
			along += prev.distance_to(p)
		prev = p
		var t: float = float(s["t"])
		var take_t: float = float(s["take_t"])
		if take_t >= TAKE_S:
			continue
		var at: Vector2 = s.get("mag", p) as Vector2
		if t < DROP_S:
			var u: float = t / DROP_S
			at = (s["from"] as Vector2).lerp(p, u * u)
		if take_t >= 0.0:
			at = (s.get("mag", p) as Vector2) + Vector2(0.0, -8.0 * take_t / TAKE_S)
		var fade_u: float = 0.0
		if _fade_t >= 0.0:
			var my_t: float = _fade_t - float(i) / maxf(1.0, float(n)) * 0.9
			if my_t > 0.0:
				fade_u = clampf(my_t / 1.2, 0.0, 1.0)
				at += Vector2(0.0, -22.0 * fade_u)
			if fade_u >= 1.0:
				continue
		var hot: bool = absf(along - pulse_at) <= HOT_R or absf(along - call_at) <= HOT_R * 1.5 or take_t >= 0.0
		var twinkle: bool = not fred and int(_clock * 3.0 + float(i) * 0.7) % 5 == 0
		var core: Color = PAL["cream"] if (hot or twinkle) else PAL["lime"]
		var arm: Color = PAL["lime"] if hot else PAL["jade"]
		if fade_u > 0.5 or take_t >= TAKE_S * 0.6:
			core = PAL["gold"]
			arm = PAL["apricot"]
		var q: Vector2 = at.round()
		if t >= DROP_S and take_t < 0.0:
			# its glow on the ground: a short lit smear under it
			draw_rect_on(Rect2(q + Vector2(-1.0, 2.0), Vector2(3.0, 1.0)), Color(PAL["teal"] as Color, 0.6))
		# a dark drop round the mote so it reads on lit paving as well as on the night grass
		draw_rect_on(Rect2(q + Vector2(-1.0, -1.0), Vector2(3.0, 3.0)), Color(PAL["void"] as Color, 0.5))
		draw_rect_on(Rect2(q + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), arm)
		draw_rect_on(Rect2(q + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), arm)
		draw_rect_on(Rect2(q, Vector2(1.0, 1.0)), core)
		if hot and not fred:
			draw_rect_on(Rect2(q + Vector2(-2.0, 0.0), Vector2(1.0, 1.0)), Color(PAL["lime"] as Color, 0.7))
			draw_rect_on(Rect2(q + Vector2(2.0, 0.0), Vector2(1.0, 1.0)), Color(PAL["lime"] as Color, 0.7))
	var cp: Vector2 = LxPipDemo.captive_pos()
	if cp.is_finite() and _fade_t < 0.0:
		_draw_pointer(cp, fred)
		_draw_refusal(cp, fred)
	_draw_pip_mark(cp, fred)
	_draw_rescue_lesson(fred)
	if LxPipDemo.nest_visible():
		var c: Vector2 = LxPipDemo.NEST.round()
		var glints: Array[Vector2] = [Vector2(-6.0, -2.0), Vector2(3.0, -2.0), Vector2(7.0, 0.0), Vector2(-2.0, 1.0)]
		var cols: Array[String] = ["gold", "ice", "coral", "cream"]
		for gi: int in glints.size():
			var on: bool = fred or int(_clock * 2.0 + float(gi) * 1.3) % 3 != 0
			draw_rect_on(Rect2(c + glints[gi], Vector2(1.0, 1.0)), PAL[cols[gi] if on else "dusk"] as Color)


## Pip off-screen in the thief's talons: its light blinks at the edge of view, a lime tick pointing at it (the
## objective line is quiet during the chase; this and the trail are the guide).
func _draw_pointer(goal: Vector2, _fred: bool) -> void:
	var vp: Viewport = get_viewport()
	var cam: Camera2D = vp.get_camera_2d() if vp != null else null
	if cam == null or not is_instance_valid(cam):
		return
	var half: Vector2 = LxCinematic.world_half()
	var view := Rect2(cam.get_screen_center_position() - half, half * 2.0)
	if view.grow(-6.0).has_point(goal):
		return
	var lo: Vector2 = view.position + Vector2(10.0, 24.0)
	var hi: Vector2 = view.end - Vector2(10.0, 30.0)
	var at := Vector2(clampf(goal.x, lo.x, hi.x), clampf(goal.y, lo.y, hi.y)).round()
	var dir: Vector2 = Vector2.from_angle(snappedf((goal - at).angle(), TAU / 8.0))
	# Pip's light at the edge (a steady 3 px lime light) and a 1 px chevron toward it (D3_UI.md: no box, no blink).
	_overlay.draw_rect(Rect2(at - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), Color(PAL["void"] as Color, 0.7))
	_overlay.draw_rect(Rect2(at - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), PAL["lime"] as Color)
	_overlay.draw_rect(Rect2(at, Vector2.ONE), PAL["cream"] as Color)
	LxCueFxRef.chevron(_overlay, at + dir * 6.0, dir, PAL["lime"] as Color, 1.0, 3)


## The thief refusing a bait on its guarded perch: cream dots run from Pip in its talons to each frog still standing
## (LxPipDemo.refuse_t), fading out: the frogs hold it there. A slow drift, no blink.
func _draw_refusal(from: Vector2, fred: bool) -> void:
	var guards: Array[Vector2] = LxPipDemo.refusal_guards()
	if guards.is_empty():
		return
	var a: float = clampf(LxPipDemo.refuse_t / 0.8, 0.0, 1.0)
	for g: Vector2 in guards:
		LxCueFxRef.dots(_overlay, from, g + Vector2(0.0, -10.0), PAL["cream"] as Color, 0.85 * a, 4.0, 0.0 if fred else _clock * 8.0)
		LxCueFxRef.ellipse(_overlay, g + Vector2(0.0, 2.0), 7.0, PAL["cream"] as Color, 0.7 * a)


## D7 ONBOARD3 (blind round 5: "keep Pip visible beneath the thief ... let Pip flutter free in front of the canopy"):
## Pip's light drawn again on this layer, above the night and the Orchard's canopy, while the thief carries it (with
## the talons' grip line up to the bird's belly), while it is free at the nest and through the thank-you until the
## heart; the moment the talons open, a lime ring bursts round it. Pip's own sprite still draws in the world.
func _draw_pip_mark(cp: Vector2, fred: bool) -> void:
	var pip: LxFireflyCompanion = (Lx.player as LxWick).firefly as LxFireflyCompanion if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null
	if pip == null or not is_instance_valid(pip) or not pip.visible:
		_was_captive = false
		return
	var captive: bool = cp.is_finite() and _fade_t < 0.0
	var free_now: bool = LxPipDemo.free_mark_on()
	if _was_captive and not captive and free_now:
		_free_burst_t = 0.0
	_was_captive = captive
	if not captive and not free_now:
		return
	var at: Vector2 = pip.pos.round()
	if captive:
		at = (pip.pos + (pip.get_meta(&"lx_struggle_off", Vector2.ZERO) as Vector2)).round()
		var belly: Vector2 = (cp + Vector2(0.0, -LxSnatcherBrain.PIP_HANG_Y + 2.0)).round()
		for y: int in range(int(belly.y), int(at.y) - 1): # the talons' grip: a dark 1 px line from the belly down to Pip
			_overlay.draw_rect(Rect2(Vector2(belly.x, float(y)), Vector2.ONE), PAL["stone"] as Color)
	_overlay.draw_rect(Rect2(at - Vector2(2.0, 1.0), Vector2(5.0, 3.0)), Color(PAL["void"] as Color, 0.7))
	_overlay.draw_rect(Rect2(at - Vector2(1.0, 2.0), Vector2(3.0, 5.0)), Color(PAL["void"] as Color, 0.7))
	_overlay.draw_rect(Rect2(at - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), PAL["lime"] as Color)
	_overlay.draw_rect(Rect2(at, Vector2.ONE), PAL["cream"] as Color)
	if _free_burst_t >= 0.0 and _free_burst_t < FREE_BURST_S:
		var u: float = _free_burst_t / FREE_BURST_S
		LxCueFxRef.ring(_overlay, at, roundf(lerpf(4.0, 20.0, u)), PAL["lime"] as Color, (0.6 if fred else 1.0) * (1.0 - u), 3.0)


## D7 ONBOARD3, zip first taught here (Marwan, 2026-12-06): a marked throw -> zip crossing at the nest, drawn on this
## layer so the night and the canopy never hide it. Lantern in hand by the roosting thief: the gold landing ring just
## past it, the dotted lob and a chevron (LxIsland1CueQuery.find_rescue_bait); the bait hung and the thief let go of
## Pip: the zip lane from Wick to the lantern, until the first zip. The mouse glyphs stay by Wick (tutorial_cues).
func _draw_rescue_lesson(fred: bool) -> void:
	var wick: LxWick = Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null
	if wick == null or wick.lantern == null or _fade_t >= 0.0 or not LxPipDemo.mission_active() or LxIsland1CueQuery.is_ceremony_open():
		return
	var region: LxRegionLoader = Lx.world as LxRegionLoader if (Lx.world != null and is_instance_valid(Lx.world)) else null
	var bird: LxSnatcherBrain = LxPipDemo._find_bird(region) if region != null else null
	if bird == null or not bird.is_alive() or not bird.pip_roosting():
		return
	var wpos: Vector2 = wick.global_position
	if wpos.distance_to(bird.pos) > 170.0:
		return
	var lan: LxLantern = wick.lantern
	var w: float = 1.0
	if lan.state == LxLantern.State.IN_HAND and bird.pip_beat == LxSnatcherBrain.PipBeat.PERCHED:
		var bait: Vector2 = LxIsland1CueQuery.find_rescue_bait(wpos, bird)
		# a steady landing mark that holds against the canopy (Codex: "the landing ring blends into the trees"):
		# a dark ring under a cream one, then the guide's own pulsing ring, lob and chevron
		LxCueFxRef.ellipse(_overlay, bait + Vector2(0.0, 1.0), 11.0, PAL["void"] as Color, 0.85, -1.0, 2.0)
		LxCueFxRef.ellipse(_overlay, bait, 10.0, PAL["cream"] as Color, 1.0, -1.0, 2.0)
		LxIsland1TutorialGlyphs.draw_bait_guide(_overlay, wpos + Vector2(0.0, -6.0), bait, w, _clock, fred)
	elif lan.is_lure_active() and bird.pip_beat == LxSnatcherBrain.PipBeat.RELEASED \
			and not bool(Lx.state.story_flags.get("tut_zip_done", false)):
		LxIsland1TutorialGlyphs.draw_zip_lane(_overlay, wpos + Vector2(0.0, -5.0), lan.pos + Vector2(0.0, -4.0), w, _clock, fred)


func draw_rect_on(r: Rect2, col: Color) -> void:
	_overlay.draw_rect(r, col)
