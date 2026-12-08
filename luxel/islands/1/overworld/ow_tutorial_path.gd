class_name LxOwTutorialPath
extends Node2D
## Island 1 tutorial-path overlay (world space, strict Last Light palette, pixel-snapped, flash_reduced-aware).
## - The Orchard Beacon holds the Flare Dash: a coral dash emblem floats in it until it is lit.
## - First dash: the real dash key over Wick until he dashes once; a ghost Wick dashes the chasm until he crosses.
## - Sentinels (the big road Wardens) wear a tall coral crest so a stray player reads "too strong for now".
## - The Belfry gate always carries a faint light pillar: the goal is visible from anywhere on the island.
##   Once all three beacons burn it turns gold, a bead of lamplight runs from the arch to the gate, an edge
##   waypoint points at it when off-screen, and the arch bell tolls now and then.
## It also marks the throw / zip / dash habits as learned (story_flags) so the old keycaps retire for good.

const G := preload("res://luxel/islands/1/tutorial_glyphs.gd")
const CueFx := preload("res://luxel/ui/cue_fx.gd")
const BEACONS: Array[String] = ["beacon_orchard", "beacon_observatory", "beacon_bridge"]
const DASH_BEACON_FALLBACK := Vector2(312.0, 236.0)
const CHASM_MID := Vector2(312.0, 288.0)
const CHASM_TOP := Vector2(312.0, 258.0)
const CHASM_BOT := Vector2(312.0, 320.0)
const ARCH_POS := Vector2(640.0, 236.0)
const GATE_POS := Vector2(640.0, 104.0)
const ARCH_PATH: Array[Vector2] = [
	Vector2(640.0, 228.0), Vector2(640.0, 208.0), Vector2(640.0, 188.0), Vector2(640.0, 168.0),
	Vector2(640.0, 148.0), Vector2(640.0, 128.0), Vector2(640.0, 112.0),
]
const TOLL_EVERY_S: float = 18.0
const TOLL_MAX: int = 3

var flow: Object = null
var _clock: float = 0.0
var _refresh_t: float = 0.0
var _toll_t: float = 6.0
var _tolls: int = 0
var _overworld: bool = false
var _glow_t: float = 0.0
var _cavein: LxOwDemoCaveIn = null # demo only: the arch caves in, then the path points at the Manor bridge
var _bump: LxOwEdgeBump = null # D4I 5.2: walls, lips and hedges answer a bump (both modes)
const BRIDGE_POS := Vector2(1236.0, 360.0)


func _ready() -> void:
	z_index = 6
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(p_flow: Object, region_id: String) -> void:
	flow = p_flow
	_overworld = region_id == "overworld"
	if _overworld and LxDemo.active() and _cavein == null:
		_cavein = LxOwDemoCaveIn.new()
		_cavein.name = "DemoArchCaveIn"
		add_child(_cavein)
	if _overworld and _bump == null:
		_bump = LxOwEdgeBump.new()
		_bump.name = "EdgeBump"
		add_child(_bump)
	_tolls = 0
	_toll_t = 6.0


func _process(delta: float) -> void:
	if Lx.state == null or Lx.state.island_id != 1:
		visible = false
		return
	var modal: bool = Lx.ui != null and Lx.ui.has_method("is_modal_open") and bool(Lx.ui.call("is_modal_open"))
	visible = not modal
	if modal:
		return
	_clock += delta
	_mark_habits()
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 0.5
		if flow != null and is_instance_valid(flow) and flow.has_method("refresh_objective"):
			flow.call("refresh_objective")
	if _overworld and not _flag("tut_belfry_entered") and not _caved() and not _screening():
		if _all_lit():
			_tick_toll(delta)
		_tick_goal_glow(delta)
	queue_redraw()


func _mark_habits() -> void:
	var w: Node = Lx.player
	if w == null or not is_instance_valid(w):
		return
	if w.has_method("is_dashing") and bool(w.call("is_dashing")):
		LxIsland1TutorialFlow.learn("tut_dash_used")
	if w.has_method("is_zipping") and bool(w.call("is_zipping")):
		LxIsland1TutorialFlow.learn("tut_zip_done")
		LxIsland1TutorialFlow.learn("tut_throw_done")


## Keeps a soft light on the goal pillar so it reads through the night from anywhere on the island.
func _tick_goal_glow(delta: float) -> void:
	_glow_t -= delta
	if _glow_t > 0.0 or LxDarknessLayer.active_instance == null or not is_instance_valid(LxDarknessLayer.active_instance):
		return
	_glow_t = 0.8
	var lit: bool = _all_lit()
	LxDarknessLayer.active_instance.add_burst_light(GATE_POS + Vector2(0.0, -36.0), 56.0 if lit else 40.0, 0.85 if lit else 0.5, 1.1)


func _tick_toll(delta: float) -> void:
	if _tolls >= TOLL_MAX or Lx.events == null:
		return
	if _wick_pos().distance_to(ARCH_POS) <= 200.0:
		return
	_toll_t -= delta
	if _toll_t <= 0.0:
		_toll_t = TOLL_EVERY_S
		_tolls += 1
		Lx.events.sfx_requested.emit("bell_toll", ARCH_POS, true)


func _draw() -> void:
	if not visible or Lx.state == null:
		return
	var fred: bool = LxHudFx.flash_reduced()
	var wpos: Vector2 = _wick_pos()
	_draw_rough_crests(fred)
	if not _overworld or _screening():
		return
	var has_dash: bool = Lx.state.has_move("dash")
	var lit_orchard: bool = _beacon_lit("beacon_orchard")
	if not has_dash and not lit_orchard and not _flag("tut_belfry_entered"):
		_draw_dash_emblem(_inter_pos("beacon_orchard", DASH_BEACON_FALLBACK), wpos, fred)
	if has_dash and not _flag("tut_dash_crossed") and not _all_lit() and wpos.distance_to(CHASM_MID) <= 170.0:
		_draw_ghost_dash(fred)
	if has_dash and not _flag("tut_dash_used") and wpos.distance_to(CHASM_MID) > 120.0 and not _ceremony_open():
		G.draw_dash_keycap(self, (wpos + Vector2(0.0, -26.0)).round(), 1.0, _clock, fred)
	if _flag("throw_combat_hint_shown") and not _flag("tut_throw_done"):
		_draw_throw_lesson(wpos, fred)
	if not _caved() and not _flag("tut_belfry_entered"):
		_draw_beacon_signs(wpos)
	if _caved():
		if not LxDemo.objective() in ["DEMO_OBJ_DONE", "DEMO_OBJ_HUNT"]:
			_draw_waypoint(wpos, _manor_waypoint(wpos))
	elif not _flag("tut_belfry_entered"):
		if _all_lit():
			_draw_arch_nudge(wpos, fred)
		else:
			_draw_goal_pillar(fred, false)


# --- Shields block bolts: throw the lantern over them (replaces the old PRESS RMB text line) ----------

## Shown once bolts have bounced off a shield (tutorial_cues sets throw_combat_hint_shown) until the first throw comes back:
## a dotted lob from Wick's lantern over the nearest shielded Warden to the ground behind it, with the throw input.
func _draw_throw_lesson(wpos: Vector2, fred: bool) -> void:
	if Lx.player == null or not Lx.player.has_method("is_zipping") or _ceremony_open():
		return
	var lan: Variant = Lx.player.get("lantern")
	if lan == null or not (lan as Object).has_method("is_in_hand") or not bool((lan as Object).call("is_in_hand")):
		return
	var foe: LxWardenBrain = null
	var best: float = 150.0
	if Lx.world != null and Lx.world.has_method("get_enemies"):
		for e: Variant in (Lx.world.call("get_enemies") as Array):
			if e is LxWardenBrain and is_instance_valid(e) and (e as LxWardenBrain).is_alive() and (e as LxWardenBrain).shield_hp > 0.0:
				var d: float = (e as LxWardenBrain).pos.distance_to(wpos)
				if d < best:
					best = d
					foe = e as LxWardenBrain
	if foe == null:
		return
	var a: Vector2 = wpos + Vector2(0.0, -6.0)
	var dir: Vector2 = (foe.pos - wpos).normalized() if foe.pos.distance_to(wpos) > 1.0 else Vector2.RIGHT
	var b: Vector2 = foe.pos + dir * 22.0 + Vector2(0.0, -2.0)
	var span: float = a.distance_to(b)
	var lift: float = clampf(span * 0.35, 18.0, 40.0)
	var steps: int = maxi(6, int(span / 7.0))
	var run: float = 0.0 if fred else fmod(_clock * 0.8, 1.0)
	for i: int in range(steps + 1):
		var u: float = float(i) / float(steps)
		var p: Vector2 = (a.lerp(b, u) + Vector2(0.0, -4.0 * lift * u * (1.0 - u))).round()
		var hot: bool = not fred and absf(u - run) < 0.08
		CueFx.px(self, p, (LxPalette.PAL["cream"] if (hot or u > 0.8) else LxPalette.PAL["gold"]) as Color, 1.0)
	CueFx.ellipse(self, b + Vector2(0.0, 2.0), 6.0, LxPalette.PAL["gold"] as Color, 0.9)
	var side: float = -16.0 if dir.x >= 0.0 else 16.0
	var at: Vector2 = (wpos + Vector2(side, -22.0)).round()
	var dev: String = str(Lx.input.get("last_device")) if Lx.input != null else "kbm"
	if dev == "gamepad":
		G.draw_gamepad_glyph(self, at, "lx_throw", 1.0, _clock, fred)
	elif dev != "touch":
		G.draw_pixel_mouse(self, at, true, 1.0, _clock, fred)


# --- Orchard Beacon holds the Flare Dash -------------------------------------------------------------

func _draw_dash_emblem(bpos: Vector2, wpos: Vector2, fred: bool) -> void:
	var near: float = clampf((240.0 - wpos.distance_to(bpos)) / 120.0, 0.6, 1.0)
	var bob: float = 0.0 if fred else roundf(sin(_clock * 2.6) * 1.0)
	var c: Vector2 = (bpos + Vector2(0.0, -77.0 + bob)).round() # over the beacon's crown (D5: the monument is 69 px tall)
	var c_coral: Color = LxPalette.fade_step(near, "coral")
	var c_cream: Color = LxPalette.fade_step(near, "cream")
	if c_coral.a <= 0.0:
		return
	# The dash glyph (three speed lines and a chevron, like the HUD dash icon) in 1 px with a dark drop, no plate.
	for r: Rect2 in [Rect2(-4.0, -2.0, 4.0, 1.0), Rect2(-3.0, 0.0, 5.0, 1.0), Rect2(-4.0, 2.0, 4.0, 1.0)]:
		CueFx.dots(self, c + r.position, c + r.position + Vector2(r.size.x - 1.0, 0.0), Color(c_coral, 1.0), c_coral.a, 1.0)
	CueFx.chevron(self, c + Vector2(4.0, 0.0), Vector2.RIGHT, Color(c_cream, 1.0), c_cream.a, 2)
	# Two motes orbit the beacon flame: this beacon is special.
	var spd: float = 0.6 if fred else 1.2
	for i: int in range(2):
		var a: float = _clock * spd + PI * float(i)
		CueFx.px(self, bpos + Vector2(0.0, -53.0) + Vector2(cos(a) * 13.0, sin(a) * 5.0), (LxPalette.PAL["coral"] if sin(a) > 0.0 else LxPalette.PAL["cream"]) as Color, c_coral.a)


# --- First dash: ghost Wick shows the chasm hop ----------------------------------------------------------

func _draw_ghost_dash(fred: bool) -> void:
	# D6 POLISH (Codex r2: "Shift appears beside the gap ... but it still leaves you to infer that Shift dashes you
	# across"): the dash key rides above the ghost Wick at the near lip, PRESSES (drops 1 px, gold) the instant the
	# ghost launches, and goes with it across the gap in a streak of afterimages to a landing puff: key -> dash across,
	# one picture. The gap's own static keycap (tutorial_glyphs) gives way to this one.
	var period: float = 2.4 if fred else 1.9
	var u: float = fmod(_clock, period) / period
	var c_coral: Color = LxPalette.fade_step(0.9, "coral")
	var c_apr: Color = LxPalette.fade_step(0.9, "apricot")
	var launch: float = 0.34
	var du: float = clampf((u - launch) / 0.22, 0.0, 1.0)
	var head: Vector2 = CHASM_TOP.lerp(CHASM_BOT, du).round()
	if u >= launch:
		var trail_n: int = 3 if fred else 6
		for k: int in range(trail_n):
			var tp: Vector2 = CHASM_TOP.lerp(CHASM_BOT, maxf(0.0, du - 0.07 * float(k + 1))).round()
			draw_rect(Rect2(tp + Vector2(-3.0, -10.0), Vector2(7.0, 9.0)), Color(_c_void(), 0.5))
			draw_rect(Rect2(tp + Vector2(-2.0, -9.0), Vector2(5.0, 7.0)), c_apr if k % 2 == 0 else c_coral)
		if du >= 1.0 and u < launch + 0.40: # the landing puff on the far lip
			var pk: float = clampf((u - launch - 0.22) / 0.18, 0.0, 1.0)
			CueFx.ellipse(self, CHASM_BOT + Vector2(0.0, 1.0), 5.0 + pk * 6.0, LxPalette.PAL["cream"] as Color, 1.0 - pk, -1.0, 2.0)
	_draw_ghost_body(head, 0.9 if (du > 0.0 and du < 1.0) else 0.65)
	# the key: over the ghost at the lip; pressed from the launch until the landing
	var pressed: bool = u >= launch and u < launch + 0.26
	var cap_at: Vector2 = (head + Vector2(0.0, -20.0 + (1.0 if pressed else 0.0))).round()
	if not pressed and u >= launch + 0.26:
		cap_at = (CHASM_TOP + Vector2(0.0, -20.0)).round() # back to the near lip for the next go
	G.draw_dash_keycap(self, cap_at, 1.0, 0.6 if pressed else 0.0, false) # gold while pressed, cream at rest
	if pressed and not fred:
		CueFx.ring(self, cap_at, 9.0 + (u - launch) * 20.0, LxPalette.PAL["gold"] as Color, 1.0 - (u - launch) / 0.26, 2.0)


func _draw_ghost_body(p: Vector2, w: float) -> void:
	var c_body: Color = LxPalette.fade_step(w, "rose")
	var c_glow: Color = LxPalette.fade_step(w, "gold")
	if c_body.a <= 0.0:
		return
	var b: Vector2 = p.round()
	draw_rect(Rect2(b + Vector2(-4.0, -12.0), Vector2(9.0, 11.0)), _c_void())
	draw_rect(Rect2(b + Vector2(-3.0, -11.0), Vector2(7.0, 9.0)), c_body)
	draw_rect(Rect2(b + Vector2(-5.0, -9.0), Vector2(2.0, 4.0)), c_body) # wings
	draw_rect(Rect2(b + Vector2(4.0, -9.0), Vector2(2.0, 4.0)), c_body)
	draw_rect(Rect2(b + Vector2(2.0, -7.0), Vector2(3.0, 3.0)), c_glow) # the lantern


# --- Rough frontier guards ------------------------------------------------------------------------------

func _draw_rough_crests(_fred: bool) -> void:
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("get_enemies"):
		return
	var arr: Variant = Lx.world.call("get_enemies")
	if not (arr is Array):
		return
	for e: Variant in (arr as Array):
		if not (e is LxEnemyBrain) or not is_instance_valid(e):
			continue
		var en: LxEnemyBrain = e as LxEnemyBrain
		if not en.enemy_id.begins_with(LxIsland1TutorialFlow.SENTINEL_PREFIX) or not en.is_alive() or not en.visible:
			continue
		# A dark ground ring that marks its post. (The old sentinel Wardens' coral crest is gone: Marwan, 2026-11-29.)
		if en.state == LxEnemyBrain.State.ROUTINE:
			var hp: Vector2 = en.home.round()
			draw_arc(hp + Vector2(0.0, 2.0), 20.0, 0.0, TAU, 24, LxPalette.fade_step(0.5, "wine"), 1.0)


# --- All beacons lit: lead the eye to the Bell Arch -------------------------------------------------------

func _draw_arch_nudge(wpos: Vector2, fred: bool) -> void:
	var c_gold: Color = LxPalette.PAL["gold"] as Color
	var c_cream: Color = LxPalette.PAL["cream"] as Color
	# Lamp beads along the road: each lights in turn, plaza -> arch -> belfry gate, then all glow.
	var n: int = ARCH_PATH.size()
	var spd: float = 0.35 if fred else 0.7
	var head: float = fmod(_clock * spd, 1.4) * float(n)
	for i: int in range(n):
		var p: Vector2 = ARCH_PATH[i].round()
		var hot: bool = float(i) <= head
		CueFx.px(self, p, (c_cream if (hot and absf(float(i) - head) < 1.0 and not fred) else (c_gold if hot else LxPalette.PAL["dusk"])) as Color, 1.0)
	_draw_goal_pillar(fred, true)
	_draw_waypoint(wpos, ARCH_POS)


func _caved() -> bool:
	return _cavein != null and is_instance_valid(_cavein) and _cavein.caved_in()


func _screening() -> bool:
	return is_instance_valid(_cavein) and _cavein.is_screening()


func _manor_waypoint(wpos: Vector2) -> Vector2:
	if wpos.x >= 592.0 and wpos.x <= 724.0 and wpos.y < 320.0:
		return LxOwDemoCaveIn.ROAD_TURN
	if wpos.x < 1040.0:
		return Vector2(1024.0, 360.0)
	return BRIDGE_POS


## A single small compass needle, inset from the HUD and hidden when its destination is in view.
func _draw_waypoint(wpos: Vector2, goal: Vector2) -> void:
	var view: Rect2 = _view_rect()
	if not view.has_area() or view.grow(-8.0).has_point(goal):
		return
	var lo: Vector2 = view.position + Vector2(15, 29)
	var hi: Vector2 = view.end - Vector2(15, 43)
	var center := Vector2(clampf(goal.x, lo.x, hi.x), clampf(goal.y, lo.y, hi.y))
	if center.x > view.end.x - 74.0 and center.y < view.position.y + 65.0:
		center.y = view.position.y + 65.0
	center = center.round()
	var dir: Vector2 = Vector2.from_angle(snappedf((goal - wpos).angle(), TAU / 8.0))
	# One small 1 px chevron with a second behind it (the LxCueFx edge pointer), gold; no filled needle.
	CueFx.chevron(self, center + dir * 3.0, dir, LxPalette.PAL["gold"] as Color, 1.0, 4)
	CueFx.chevron(self, center - dir * 1.0, dir, LxPalette.PAL["apricot"] as Color, 0.7, 3)
	if goal == ARCH_POS: # D6: the needle names where it goes: the Bell Arch's own glyph behind it
		_arch_glyph((center - dir * 10.0).round(), 3, false)


# --- D6 (blind round 4, item 7, clip 01 1:06: "the beacon should name and show what it opens") ---------------

## Over each beacon while Wick is near: the Bell Arch it helps open and three pips (one per beacon, lit ones gold), so
## "these three open the arch" reads before the answer. Wordless; hidden under cards.
func _draw_beacon_signs(wpos: Vector2) -> void:
	if _ceremony_open():
		return
	var lit_n: int = 0
	for b: String in BEACONS:
		if _beacon_lit(b):
			lit_n += 1
	if lit_n >= BEACONS.size():
		return
	for b: String in BEACONS:
		var bp: Vector2 = _inter_pos(b, Vector2.INF)
		if not bp.is_finite():
			continue
		var d: float = wpos.distance_to(bp)
		if d > 120.0:
			continue
		_arch_glyph((bp + Vector2(0.0, -86.0)).round(), lit_n, true, clampf((120.0 - d) / 30.0, 0.0, 1.0))


## A stone arch on a dark plate (the Bell Arch), with three beacon pips under it when `pips`. D6 POLISH (Codex r2:
## "neither shows where it is or tracks beacon progress"): over a beacon it is drawn at 2x (18 x 16 arch, 4 x 4 pips,
## the newest lit pip ringed) with a chevron run on the plate's edge pointing the way to the real Bell Arch.
func _arch_glyph(c: Vector2, lit_n: int, pips: bool, a: float = 1.0) -> void:
	var pal: Dictionary = LxPalette.PAL
	var s: float = 2.0 if pips else 1.0
	var h: float = 25.0 if pips else 10.0
	var w: float = 13.0 * s
	draw_rect(Rect2(c + Vector2(-6.0 * s - 1.0, -6.0 * s - 1.0), Vector2(w + 2.0, h + 2.0)), Color(pal["void"] as Color, 0.85 * a))
	var stone: Color = Color(pal["ice"] as Color if lit_n >= 3 else pal["stone"] as Color, a)
	for r: Rect2 in [Rect2(-4, -4, 1, 6), Rect2(4, -4, 1, 6), Rect2(-3, -5, 1, 1), Rect2(3, -5, 1, 1), Rect2(-2, -6, 5, 1), Rect2(-5, 2, 11, 1)]:
		draw_rect(Rect2(c + r.position * s, r.size * s), stone)
	draw_rect(Rect2(c + Vector2(0.0, -4.0 * s), Vector2(s, s + 1.0)), Color(pal["gold"] as Color, a)) # the bell in its crown
	if not pips:
		return
	for i: int in range(3):
		var pp: Vector2 = c + Vector2(-9.0 + float(i) * 7.0, 8.0)
		var on: bool = i < lit_n
		draw_rect(Rect2(pp, Vector2(4.0, 4.0)), Color((pal["gold"] if on else pal["night"]) as Color, a))
		if on:
			draw_rect(Rect2(pp, Vector2(4.0, 1.0)), Color(pal["cream"] as Color, a))
		else:
			draw_rect(Rect2(pp, Vector2(4.0, 4.0)), Color(pal["stone"] as Color, a), false, 1.0)
	# the way to the arch: three chevrons stepping out from the plate toward ARCH_POS
	var dir: Vector2 = ARCH_POS - (c + Vector2(0.0, 82.0))
	if dir.length() > 24.0:
		dir = dir.normalized()
		var edge: Vector2 = c + Vector2(0.5, 2.0) + dir * 20.0
		var run: float = 0.0 if LxHudFx.flash_reduced() else fposmod(_clock * 1.5, 1.0)
		for k: int in range(3):
			var tip: Vector2 = (edge + dir * (float(k) * 5.0 + run * 5.0)).round()
			var fa: float = a * (1.0 - float(k) * 0.25)
			LxCueFx.chevron(self, tip + Vector2(1.0, 0.0), dir, pal["void"] as Color, fa, 4)
			LxCueFx.chevron(self, tip, dir, pal["gold"] as Color, fa, 4)


## Light pillar over the Belfry gate (the ruins' mouth), seen from across the island: faint before the
## beacons burn (the goal is always in sight), gold once they do.
func _draw_goal_pillar(fred: bool, lit: bool) -> void:
	var top_y: float = GATE_POS.y - 72.0
	var flick: float = 0.0 if (fred or not lit) else roundf(sin(_clock * 5.0))
	var c_a: Color = (LxPalette.PAL["gold"] if lit else LxPalette.PAL["apricot"]) as Color
	var c_b: Color = (LxPalette.PAL["apricot"] if lit else LxPalette.PAL["mauve"]) as Color
	for k: int in range(9):
		var y: float = roundf(top_y + float(k) * 8.0)
		var wdt: float = (3.0 if k % 3 == 0 else 1.0) if lit else 1.0
		draw_rect(Rect2(Vector2(GATE_POS.x - floorf(wdt * 0.5) + (flick if k % 2 == 0 else 0.0), y), Vector2(wdt, 5.0)), c_a if k % 2 == 0 else c_b)


func _view_rect() -> Rect2:
	var vp: Viewport = get_viewport()
	if vp == null:
		return Rect2()
	var cam: Camera2D = vp.get_camera_2d()
	if cam != null and is_instance_valid(cam):
		var half: Vector2 = LxCinematic.world_half()
		return Rect2(cam.get_screen_center_position() - half, half * 2.0)
	var inv: Transform2D = vp.get_canvas_transform().affine_inverse()
	var sz: Vector2 = vp.get_visible_rect().size
	var a: Vector2 = inv * Vector2.ZERO
	var b: Vector2 = inv * sz
	return Rect2(a, b - a).abs()


# --- helpers ----------------------------------------------------------------------------------------------

static func _c_void() -> Color:
	return LxPalette.PAL["void"] as Color


func _flag(name_id: String) -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(name_id, false))


func _beacon_lit(bid: String) -> bool:
	if Lx.state == null:
		return false
	if Lx.state.lit_beacons.has(bid) or bool(Lx.state.story_flags.get(bid, false)):
		return true
	if Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("find_interactable"):
		var it: Variant = Lx.world.call("find_interactable", bid)
		return it is LxInteractable and is_instance_valid(it) and bool((it as Object).get("lit"))
	return false


func _all_lit() -> bool:
	for b: String in BEACONS:
		if not _beacon_lit(b):
			return false
	return true


func _inter_pos(iid: String, fallback: Vector2) -> Vector2:
	if Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("find_interactable"):
		var it: Variant = Lx.world.call("find_interactable", iid)
		if it is LxInteractable and is_instance_valid(it):
			return (it as LxInteractable).pos
	return fallback


func _wick_pos() -> Vector2:
	return (Lx.player as Node2D).global_position if (Lx.player is Node2D and is_instance_valid(Lx.player)) else Vector2(708.0, 366.0)


func _ceremony_open() -> bool:
	return LxHudFx.is_ceremony_active()
