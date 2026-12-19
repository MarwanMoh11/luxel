extends RefCounted
## CUT BALL (docs/fullgame/compete/work/CUT_BALL.md): "The Ball", the Chandelier's first entrance, once per save.
## Draft: docs/fullgame/compete/work/DRAFT_CUTSCENES.md section B. Wordless, letterboxed, about 6.8 s:
##   0.00  letterbox in, the HUD out, input held (Wick looks up); the room is dark (the sconces start out, mb_pillar)
##   0.30  the doors shut behind him: a heavy latch
##   1.00  the pillar sconces light one by one, a waltz figure in D harmonic minor (D, F, A, D: one note a flame)
##   2.20  her king chain runs down from the ceiling rose and she lowers into the light (the camera rises with her)
##   3.40  she curtseys to him from her tiara (the sheet's `tic`)
##   3.60  the four guy chains run out to the pillars, slack; at 4.30 they pull taut (a creak)
##   4.80  today's intro, unchanged: the War bell jolts and its song runs down the chains (brain.jolt_war), the boss
##         music starts; her INTRO state still has exactly 2.0 s left here, as every entrance before CUT BALL
##   end   of her INTRO: letterbox out, the camera back on Wick, the fight starts as before (her bar at the first blow)
## Holding E / Space / Enter skips to 4.80 (the War jolt always plays). Re-entry after a death or a reload plays only
## today's short intro (story flag FLAG). Headless runs (every check and bot) skip it unless `-- ball=1`, so the fight
## numbers and every check's timing stay what they were; `-- ball=0` turns it off in a window.
## Fight rules untouched: only her INTRO lasts longer, and the drawing (drop_y, the guy chains' slack, the tic).

const FLAG: String = "chand_ball_seen"
const LEN: float = 4.8 # the cutscene's own part; today's 2.0 s War-jolt intro follows
const UP: float = 118.0 # how far above her hanging place she waits in the dark ceiling
const DESCEND: Vector2 = Vector2(2.2, 3.4)
const GUY_OUT: float = 3.6
const TAUT: Vector2 = Vector2(4.3, 4.55)
const SLACK: float = 30.0
const SKIP_HOLD: float = 0.45
const DARK_UNTIL: float = 0.85
const OUT_EARLY: float = 0.3 # the letterbox leaves this long before her INTRO ends (the bars slide out over 0.35 s)
const FLAMES: Array[float] = [1.0, 1.36, 1.72, 2.08] # one waltz beat (0.36 s) a flame
const FLAME_ORDER: Array[String] = ["sw", "se", "nw", "ne"] # the near pair first, then the far pair as the camera rises
const SKIP_AT: Vector2 = Vector2(296.0, 169.0)
const ROWS: Array[int] = [0, 1, 2, 1, 0]
const WIDE: Vector2 = Vector2(0.35, 0.8)  # CUT CINEMA: wide before the first flame, so every light that changes (four
                                          # sconces, the War and Dawn bells, the guy chains) is in one shot as it lights
const HOME: Vector2 = Vector2(5.9, 0.6)   # and back in before the bars leave (LxCinematic, eased)
const BALL_R: float = 1.6 # how much more room across: bell hangers (y ~58) to the south pillar feet (y ~278) clear of the bars (aim y 170)

static var force: int = -1 # -1 auto (on in a window), 0 off, 1 on (tests)

var active: bool = false
var t: float = 0.0
var _jolted: bool = false
var _fired: Dictionary = {}
var _skip_t: float = 0.0
var _skipped: bool = false
var _ui: CanvasLayer = null
var _b: LxChandelierBoss = null


## Whether the first entrance is still to come in this save (and allowed in this run). mb_pillar reads it to start dark.
static func pending() -> bool:
	if Lx.state == null: return false
	var sf: Dictionary = Lx.state.story_flags
	if bool(sf.get(FLAG, false)) or bool(sf.get("manor_cleared", false)): return false
	return enabled()


static func enabled() -> bool:
	var f: int = force
	for a: String in OS.get_cmdline_user_args():
		if a == "ball=0": f = 0
		elif a == "ball=1": f = 1
	if f >= 0: return f == 1
	return DisplayServer.get_name() != "headless"


## Before she is engaged: she waits up in the dark (drawing only).
func pre_drop() -> float:
	return -UP if pending() else 0.0


## From LxChandelierBoss._on_engage. True when The Ball starts (it rings the War bell itself at 4.8 s).
func begin(b: LxChandelierBoss) -> bool:
	if active or not pending(): return false
	_b = b
	Lx.state.story_flags[FLAG] = true # once per save: a death or a reload in the fight gets the short intro
	active = true; t = 0.0; _jolted = false; _fired.clear(); _skip_t = 0.0; _skipped = false
	b.state_timer = LEN + b.intro_duration # her INTRO: the cutscene, then today's 2.0 s
	b.drop_y = -UP
	b.stage.set_music("silence") # the boss music comes in with the War jolt
	for p: LxInteractable in b._pillars():
		if bool(p.get("lit")): p.call("snuff")
	_box(true)
	if not b.tree_exiting.is_connected(_cleanup): b.tree_exiting.connect(_cleanup, CONNECT_ONE_SHOT)
	return true


## From the brain's tick (after its own drop_y easing), every frame of her INTRO.
func tick(b: LxChandelierBoss, dt: float) -> void:
	if not active: return
	t += dt
	_tick_skip(dt)
	redraw_ui()
	if not _jolted:
		_stage(b)
	if t >= HOME.x and _once("home", HOME.x):
		LxCinematic.zoom(1.0, HOME.y)
	if t >= LEN and not _jolted:
		_jolted = true
		_end_tic(b)
		b.drop_y = 0.0
		if Lx.camera != null and is_instance_valid(Lx.camera): Lx.camera.set_cinematic_focus(Vector2(256.0, 150.0), 0.45)
		b.stage.set_music(b.music_cue)
		b.jolt_war()
	# out just before her INTRO ends: LxFairness freezes every foe but an INTRO under a letterbox, so the bars must be
	# gone (is_letterbox_on() turns false at once) by the frame her fight starts, or she would wait under them for good
	if b.boss_state != LxBossBase.BossState.INTRO or (_jolted and b.state_timer <= OUT_EARLY):
		_cleanup()


func _stage(b: LxChandelierBoss) -> void:
	var cam: LxCameraRig = Lx.camera if (Lx.camera != null and is_instance_valid(Lx.camera)) else null
	var w: Vector2 = _wick_pos(b)
	if _once("latch", 0.30):
		b.stage.play_sfx("d4j_ball_latch", w + Vector2(0.0, 36.0))
		b.stage.shake(0.16)
	if cam != null:
		if _once("wide", WIDE.x): LxCinematic.zoom(BALL_R, WIDE.y)
		if _once("cam1", 0.35): cam.set_cinematic_focus(Vector2(272.0, 170.0), 0.8) # the whole floor: all four pillars, both bells
		if _once("cam2", 1.55): cam.set_cinematic_focus(Vector2(272.0, 170.0), 0.7)
		if _once("cam3", 2.30): cam.set_cinematic_focus(Vector2(272.0, 164.0), 0.5) # up a little with her king chain
		if _once("cam4", 2.90): cam.set_cinematic_focus(Vector2(272.0, 168.0), 0.7) # and down as she settles
	for i: int in range(FLAMES.size()):
		if _once("flame%d" % i, FLAMES[i]):
			var p: LxInteractable = _pillar(b, FLAME_ORDER[i])
			if p != null: p.call("relight", false, "d4j_ball_n%d" % (i + 1))
	if _once("chain", DESCEND.x):
		b.stage.play_sfx("d4j_ball_chain", b.rose + Vector2(0.0, -90.0))
	var k: float = clampf((t - DESCEND.x) / (DESCEND.y - DESCEND.x), 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - k, 3.0) # eases into the light
	b.drop_y = lerpf(-UP, 0.0, e) + (0.0 if LxHudFx.flash_reduced() else 2.0 * sin(clampf(t - DESCEND.y, 0.0, 0.6) * 10.0) * exp(-6.0 * maxf(0.0, t - DESCEND.y)))
	if _once("settle", DESCEND.y - 0.1):
		b.stage.play_sfx("d4j_ball_n5", b.hook_point())
	if _once("bow", 3.40) and b._sprite_sheet != null and b._sprite_sheet.animations.has("tic"):
		b.set_meta(&"anim_override", "tic")
		b._anim_name = "" # from its first frame
		b.stage.play_sfx("d4j_ball_bow", b.pos)
	if _once("taut", TAUT.x):
		b.stage.play_sfx("d4j_ball_taut", b.hook_point())
	if _once("taut2", TAUT.y - 0.05):
		b.stage.shake(0.08)


## The guy chains while The Ball plays: 0 = not out yet, (0,1) running out, 1 = as the fight draws them.
func guy_reach() -> float:
	if not active or _jolted: return 1.0
	if t < GUY_OUT: return 0.0
	return clampf((t - GUY_OUT) / 0.3, 0.0, 1.0)


func guy_sag() -> float:
	if not active or _jolted: return 0.0
	if t < TAUT.x: return SLACK
	return lerpf(SLACK, 0.0, clampf((t - TAUT.x) / (TAUT.y - TAUT.x), 0.0, 1.0))


## draw_chain.gd asks first: true when this chain is drawn here (hidden, running out or slack).
func draw_guy(ci: CanvasItem, b: LxChandelierBoss, c: Dictionary) -> bool:
	var r: float = guy_reach()
	var s: float = guy_sag()
	if r >= 1.0 and s <= 0.0: return false
	if r <= 0.0: return true
	var crown: Vector2 = b.hook_point()
	var anc: Vector2 = c["anchor"] as Vector2
	var pts := PackedVector2Array()
	var n: int = 14
	for i: int in range(n + 1):
		var u: float = float(i) / float(n) * r
		pts.append((crown.lerp(anc, u) + Vector2(0.0, s * sin(PI * u))).round())
	var PAL: Dictionary = LxPalette.PAL
	for i: int in range(pts.size() - 1):
		ci.draw_line(pts[i] + Vector2(0.0, 1.0), pts[i + 1] + Vector2(0.0, 1.0), PAL["void"] as Color, 1.0)
		ci.draw_line(pts[i], pts[i + 1], PAL["night"] as Color, 1.0)
		if i % 2 == 0: ci.draw_rect(Rect2(pts[i], Vector2(1.0, 1.0)), PAL["stone"] as Color)
	return true


## The ballroom closes to black as the doors shut, until just before the first flame (the brain's darkness tick).
func dark() -> bool: return active and not _skipped and t < DARK_UNTIL


func skip_ratio() -> float: return clampf(_skip_t / SKIP_HOLD, 0.0, 1.0)
func skip_visible() -> bool: return active and not _skipped and not _jolted and t > 0.6


## Hold E / Space / Enter (after 0.35 s) to go straight to the War jolt: the room lit, she hanging, the chains taut.
func _tick_skip(dt: float) -> void:
	if _skipped or _jolted:
		return
	var down: bool = Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) \
			or Input.is_action_pressed("lx_interact") or (t > 0.35 and LxTouchUi.skip_pressed(self))
	_skip_t = _skip_t + dt if (down and t > 0.35) else 0.0
	if _skip_t >= SKIP_HOLD:
		skip_now()


## Also the test's way in.
func skip_now() -> void:
	if not active or _jolted or _b == null: return
	_skipped = true
	for key: String in ["latch", "wide", "cam1", "cam2", "cam3", "cam4", "chain", "settle", "bow", "taut", "taut2", "flame0", "flame1", "flame2", "flame3"]:
		_fired[key] = true
	for p: LxInteractable in _b._pillars():
		if not bool(p.get("lit")): p.call("relight", false, "")
	_b.state_timer = maxf(0.0, _b.state_timer - maxf(0.0, LEN - t)) # her INTRO keeps today's 2.0 s after the jolt
	t = LEN


func _once(key: String, at: float) -> bool:
	if _fired.has(key) or t < at: return false
	_fired[key] = true
	return true


func _pillar(b: LxChandelierBoss, corner: String) -> LxInteractable:
	for p: LxInteractable in b._pillars():
		if p.id.ends_with("_" + corner): return p
	return null


func _wick_pos(b: LxChandelierBoss) -> Vector2:
	return (Lx.player as Node2D).global_position if (is_instance_valid(Lx.player) and Lx.player is Node2D) else b.pos


func _end_tic(b: LxChandelierBoss) -> void:
	if is_instance_valid(b) and str(b.get_meta(&"anim_override", "")) == "tic": b.remove_meta(&"anim_override")


func _cleanup() -> void:
	if not active: return
	active = false
	if _b != null and is_instance_valid(_b): _end_tic(_b)
	_box(false)


## Bars in, the HUD out, Wick held looking up (LxCinematic); and back: input at once, the HUD once the bars are gone.
func _box(on: bool) -> void:
	var cam_ok: bool = Lx.camera != null and is_instance_valid(Lx.camera)
	if on:
		if _b != null: LxCinematic.begin(_b, Vector2.UP, 0.35)
		if cam_ok and _b != null: Lx.camera.set_cinematic_focus(_wick_pos(_b).round() + Vector2(0.0, -12.0), 0.3)
		if _ui == null and _b != null and _b.is_inside_tree():
			_ui = CanvasLayer.new()
			_ui.layer = 11
			var node := Node2D.new()
			node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			node.draw.connect(_draw_skip.bind(node))
			node.process_mode = Node.PROCESS_MODE_ALWAYS
			_ui.add_child(node)
			_b.add_child(_ui)
			_ui.set_meta(&"node", node)
	else:
		LxCinematic.end(0.35)
		if cam_ok and Lx.camera.is_cinematic(): Lx.camera.clear_cinematic_focus(0.6)
		if _ui != null and is_instance_valid(_ui): _ui.queue_free()
		_ui = null


## The hold-to-skip mark in the bottom bar (LxBeaconSkipUi's three chevrons, filling gold as the key is held).
func _draw_skip(node: Node2D) -> void:
	var modal: bool = Lx.ui != null and Lx.ui.has_method("is_modal_open") and bool(Lx.ui.call("is_modal_open"))
	if not skip_visible() or modal: return
	var fill: float = skip_ratio()
	for k: int in range(3):
		var col: Color = LxPalette.PAL["gold" if fill * 3.0 > float(k) else "mauve"] as Color
		for r: int in range(ROWS.size()):
			node.draw_rect(Rect2(SKIP_AT + Vector2(float(k * 5 + ROWS[r]), float(r - 2)), Vector2(2.0, 1.0)), col)


## Each frame while it plays: the skip mark repaints.
func redraw_ui() -> void:
	if _ui != null and is_instance_valid(_ui) and _ui.has_meta(&"node"):
		(_ui.get_meta(&"node") as Node2D).queue_redraw()
