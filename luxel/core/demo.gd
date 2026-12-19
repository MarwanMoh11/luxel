class_name LxDemo
extends CanvasLayer
## Bell Isle pre-alpha demo (docs/fullgame/DEMO_PLAN.md). On when the export has the "demo" feature
## (the Web Demo / macOS Demo presets) or the run has `-- demo`.
## Static side: which exits are sealed, the demo objective, the demo save name.
## Node side (added by LxUiRoot when active): iron bars over sealed exits in the current room, the stranger-test
## play log (LxPlaytestLog), the Curfew Keeper's hunt (LxDemoHunt) and the end card. The demo ends in the hunt
## (Marwan, 2026-12-04, D4K_HUNT.md): once the Clapper seats into the Belfry door the Keeper follows Wick everywhere,
## and when he takes the lantern (LxDemoSteal) the card says THANK YOU FOR PLAYING (show_thanks). A finished save
## shows the card again when it is continued.

const ISLAND: int = 1
## region -> exit ids closed in the demo. Everything past them is the full game.
const SEALED: Dictionary = {
	"overworld": ["exit_to_island_2"],
	"cliff_foundry": ["exit_cf_trial", "exit_cf_grotto"],
	"manor_gardens": ["exit_mg_shed"],
	"belfry_forecourt": ["exit_forecourt_north", "exit_forecourt_toll"],
	"bell_yard": ["exit_town_west", "exit_town_well"],
}
const FLAG_TOWN: String = "demo_saw_town"
const FLAG_ARCH_CAVED: String = "demo_arch_caved"
const FLAG_ARCH_CLEARED: String = "demo_arch_cleared" # Wick shoved the rubble aside from the town side
const FLAG_END: String = "demo_end_seen"
const FLAG_DONE: String = "manor_cleared"
const FLAG_HOME: String = "bf_vow_mn_shown" # the forecourt's coming-home beat for the clapper
const CARD_GUARD_S: float = 0.8           # the card ignores keys this long (no mashing through it)
const NOTICE_GAP_MS: int = 2500
## Corner DEMO tag: bottom-left, offset from the left (safe) edge and the top. When the HUD's moves tray shows
## (hud.gd draws it at x 5, y 158, 21 px a move), the tag sits just right of it on the same baseline.
const TAG_MARGIN := Vector2(2.0, 170.0)
const TRAY_STEP: float = 21.0

static var _active: int = -1
static var _jam: int = -1
static var _last_notice_ms: int = -100000

var _seal_node: Node2D = null
var _canvas: Node2D = null
var _wait: float = 0.0
var _showing: bool = false
var _choice: int = 0
var _btn_rects: Array[Rect2] = []
var _tag: Node2D = null
var _opaque: bool = false
var _card_t: float = 0.0
var hunt: LxDemoHunt = null


static func active() -> bool:
	if _active < 0:
		_active = 1 if (OS.has_feature("demo") or jam() or OS.get_cmdline_user_args().has("demo")) else 0
	return _active == 1


## The OpenGame jam build (feature `jam` or `-- jam`; docs/fullgame/opengame/BRIEF_JAM_BUILD.md): the demo's content
## (active() is true too) presented as a whole short game. Presentation only: no DEMO tag or badge, no version, the
## JAM_* string overrides (luxel/data/packs/jam.json, read by LxStrings.text), Bell Isle as the whole map, its own
## saves, and PLAY THE ARCADE on the end card.
static func jam() -> bool:
	if _jam < 0:
		_jam = 1 if (OS.has_feature("jam") or OS.get_cmdline_user_args().has("jam")) else 0
	return _jam == 1


static func is_sealed(island_id: int, region_id: String, exit_id: String) -> bool:
	return active() and island_id == ISLAND and (SEALED.get(region_id, []) as Array).has(exit_id)


## Called by LxRegionLoader.check_exit for an exit Wick stands in: true = treat it as closed.
static func seal_exit(island_id: int, region_id: String, exit_id: String) -> bool:
	if active() and island_id == ISLAND and region_id == "overworld":
		if exit_id == "exit_to_manor_gardens" and not manor_bridge_open():
			notify_sealed("DEMO_MANOR_LATCH")
			return true
		if exit_id == "exit_to_belfry":
			return not arch_cleared()
	if not is_sealed(island_id, region_id, exit_id):
		return false
	notify_sealed()
	return true


static func notify_sealed(message: String = "DEMO_SEALED") -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_notice_ms < NOTICE_GAP_MS:
		return
	_last_notice_ms = now
	LxPlaytestLog.note("sealed_bump", {"msg": message})
	if Lx.ui != null and Lx.ui.has_method("show_notice"):
		Lx.ui.call("show_notice", message, 3.0)
	if Lx.audio != null:
		Lx.audio.play_sfx("denied", Vector2.ZERO, false)


## The objective once all three beacons are lit (replaces the Undercroft / Belfry goals).
static func objective() -> String:
	var fl: Dictionary = Lx.state.story_flags if Lx.state != null else {}
	if not manor_bridge_open():
		return "DEMO_OBJ_ARCH"
	if not bool(fl.get(FLAG_DONE, false)):
		return "ISL1_OBJ_MANOR"
	if bool(fl.get(LxDemoHunt.FLAG_DONE, false)):
		return "DEMO_OBJ_DONE"
	if bool(fl.get(LxDemoHunt.FLAG_HUNT, false)):
		return "DEMO_OBJ_HUNT"
	if not bool(fl.get("manor_clapper", false)) and not bool(fl.get(FLAG_HOME, false)):
		return "" # D6 (blind round 4, 17 2:01): quiet until the clapper is taken; its own TAKE prompt speaks first
	# The clapper to the door. Once it is home the hunt starts when the door is on screen in the forecourt; a Wick who
	# left before that is sent back up the road, not told to carry a clapper that is already home (D4I BUGS, clips 18/19).
	return "DEMO_OBJ_DOOR_HOME" if bool(fl.get(FLAG_HOME, false)) else "DEMO_OBJ_DOOR"


## In the forecourt the clapper's coming-home beat runs on arrival, often while Wick is down the road with the great
## door off screen (blind review 2026-12-04: the objective flipped to the town with nothing seen). The door step holds
## there until the door has been on screen once (`demo_door_seen`); anywhere else it moves on as before.
const FLAG_DOOR_SEEN: String = "demo_door_seen"
const DOOR_ID: String = "door_belfry_great"


static func _door_unseen() -> bool:
	if Lx.state == null or bool(Lx.state.story_flags.get(FLAG_DOOR_SEEN, false)):
		return false
	if Lx.state.island_id != ISLAND or Lx.state.region_id != "belfry_forecourt":
		return false
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w) or not w.has_method("find_interactable") or not (Lx.player is Node2D) \
			or not is_instance_valid(Lx.player):
		return true   # the room is still loading: no flicker to the town step
	var door: Node = w.call("find_interactable", DOOR_ID) as Node
	if not (door is Node2D):
		return true
	var d: Vector2 = (door as Node2D).global_position - (Lx.player as Node2D).global_position
	if absf(d.x) < 140.0 and absf(d.y) < 76.0:
		Lx.state.story_flags[FLAG_DOOR_SEEN] = true
		return false
	return true


## The end card is due: the Keeper has taken the light (LxDemoHunt) and the card hasn't shown yet.
static func end_ready() -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(LxDemoHunt.FLAG_DONE, false)) \
		and not bool(Lx.state.story_flags.get(FLAG_END, false))


static func arch_caved() -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(FLAG_ARCH_CAVED, false))


static func arch_cleared() -> bool:
	return arch_caved() and bool(Lx.state.story_flags.get(FLAG_ARCH_CLEARED, false))


static func manor_bridge_open() -> bool:
	# A save from before the latch was added may already be on the Manor side.
	return Lx.state != null and (arch_caved() or Lx.state.visited_regions.has("1:manor_gardens") \
			or bool(Lx.state.story_flags.get(FLAG_DONE, false)))


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = _DemoCard.new()
	_canvas.set("owner_card", self)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.visible = false
	add_child(_canvas)
	_tag = _DemoTag.new()
	_tag.set("owner_card", self)
	_tag.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_tag)
	move_child(_tag, 0)
	_label_window()
	var plog := LxPlaytestLog.new()
	plog.name = "PlaytestLog"
	add_child(plog)
	hunt = LxDemoHunt.new()
	hunt.name = "KeeperHunt"
	add_child(hunt)
	if LxFinale.enabled(): # FINALE: `-- finale=1 finale_at=fusion|sky|clash|home` (nothing with the switch off)
		(load("res://luxel/finale/sky/sky_finale.gd") as GDScript).call("install_jump", self)
		(load("res://luxel/finale/epilogue/epilogue.gd") as GDScript).call("install_bridge", self)
	if Lx.events != null:
		Lx.events.region_entered.connect(_on_region_entered)


## The window / browser tab reads "Luxel Demo" (project name stays Luxel for the full build).
func _label_window() -> void:
	var t: String = "Luxel" if jam() else "Luxel Demo"
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.title = '%s'" % t)
	elif DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title(t)


func _exit_tree() -> void:
	if Lx.events != null and Lx.events.region_entered.is_connected(_on_region_entered):
		Lx.events.region_entered.disconnect(_on_region_entered)


func _on_region_entered(island_id: int, region_id: String) -> void:
	if _seal_node != null and is_instance_valid(_seal_node):
		_seal_node.queue_free()
	_seal_node = null
	if island_id != ISLAND or Lx.state == null:
		return
	if region_id == "bell_yard":
		Lx.state.story_flags[FLAG_TOWN] = true
	var ids: Array = SEALED.get(region_id, []) as Array
	var w: Node = Lx.world
	if ids.is_empty() or w == null or not is_instance_valid(w) or not (w is Node2D):
		return
	var rects: Array[Rect2] = []
	for ex: Variant in (w.get("exits") as Array if w.get("exits") is Array else []):
		if ex is Dictionary and ids.has(str((ex as Dictionary).get("id", ""))):
			rects.append(LxMapFormat.to_rect2((ex as Dictionary).get("rect", [])))
	if rects.is_empty():
		return
	var bars := _DemoSeal.new()
	bars.rects = rects
	bars.z_index = 40
	w.add_child(bars)
	_seal_node = bars
	# D10 BEACON (GAP #15, blind rounds 4-6 A #7): the bars are solid, so Wick stops at the grate instead of walking in
	# behind it; pushing against them gives the notice (a bump, not a stand-in-the-exit).
	if w.has_method("spawn_interactable"):
		for i: int in rects.size():
			var r: Rect2 = rects[i]
			w.call("spawn_interactable", {"id": "demo_seal_solid_%d" % i, "kind": "solid",
				"pos": [r.get_center().x, r.get_center().y], "props": {"size": [r.size.x, r.size.y]}})


## Wick pressed against a sealed exit's bars: the notice and the denied sound (notify_sealed limits the rate).
func _tick_seal_bump() -> void:
	if _seal_node == null or not is_instance_valid(_seal_node) or not (Lx.player is Node2D) or not is_instance_valid(Lx.player):
		return
	var p: Vector2 = (Lx.player as Node2D).global_position
	for r: Rect2 in (_seal_node as _DemoSeal).rects:
		if r.grow(LxWick.BODY_RADIUS + 2.0).has_point(p):
			notify_sealed()
			return


func _process(dt: float) -> void:
	if _tag != null:
		_tag.queue_redraw()
	_tick_seal_bump()
	if _showing:
		_card_t += dt
		return
	if Lx.state == null or Lx.root == null or not LxDemoHunt.done():
		_wait = 0.0
		return
	# FINALE2: a finished finale save continues to Bell Isle dawn roaming instead of blocking with the black end card.
	if LxFinale.enabled() and LxFinale.flag(LxFinale.FLAG_DONE):
		_wait = 0.0
		return
	# A finished demo save, continued: the card again, over black (the steal shows it itself when it ends).
	var flow: Variant = Lx.root.get("flow")
	if not (flow is int and int(flow) == LxMain.Flow.PLAY) or (hunt != null and is_instance_valid(hunt.steal)):
		return
	_wait += dt
	if _wait >= 0.1:
		show_thanks(true)


## THANK YOU FOR PLAYING: the demo's end (after the Keeper takes the light). opaque = over black (a continued save).
func show_thanks(opaque: bool) -> void:
	if _showing:
		return
	_opaque = opaque
	_card_t = 0.0
	_show_card()


func _show_card() -> void:
	_showing = true
	_choice = 0 # FEEDBACK is the default (jam: PLAY THE ARCADE; finale2 won: ROAM BELL ISLE)
	if not (LxFinale.enabled() and LxFinale.flag(LxFinale.FLAG_DONE)) and jam() and _card_buttons().has(CARD_ARCADE):
		_choice = _card_buttons().find(CARD_ARCADE)
	Lx.state.story_flags[FLAG_END] = true
	LxPlaytestLog.note("end_card", {"summary": LxDemoFeedback.rooms_field(300)})
	if LxPlaytestLog.current != null:
		LxPlaytestLog.current.write_summary_file()
	if Lx.events != null:
		Lx.events.save_requested.emit("demo_end")
	get_tree().paused = true
	_canvas.visible = true
	_canvas.queue_redraw()
	if Lx.audio != null:
		Lx.audio.play_sfx("ui_confirm", Vector2.ZERO, false)


func _close_card(to_title: bool) -> void:
	_showing = false
	_opaque = false
	_canvas.visible = false
	if hunt != null and is_instance_valid(hunt.steal): # its black stays until the card closes
		hunt.steal.queue_free()
		hunt.steal = null
	get_tree().paused = false
	if Lx.audio != null:
		Lx.audio.play_sfx("ui_confirm", Vector2.ZERO, false)
	if to_title and Lx.root != null:
		Lx.root.call("flush_and_save", "title_exit")
		Lx.root.call("enter_title")
	elif LxFinale.enabled():
		LxEpilogue.notify_thanks_closed()


const CARD_BUTTONS: Array[String] = ["DEMO_FEEDBACK", "DEMO_END_LEAVE"]
const CARD_ARCADE: String = "JAM_CARD_ARCADE"
const CARD_ROAM: String = "FINALE_END_ROAM"
const CARD_LINES: Array[String] = ["DEMO_END_1", "DEMO_END_2"]


## The card's buttons: the jam build adds PLAY THE ARCADE; finale2 won adds ROAM BELL ISLE first.
static func _card_buttons() -> Array[String]:
	var base: Array[String] = []
	if LxFinale.enabled() and LxFinale.flag(LxFinale.FLAG_DONE):
		base.append(CARD_ROAM)
	base.append("DEMO_FEEDBACK")
	if jam() and LxArcade.available():
		base.append(CARD_ARCADE)
	base.append("DEMO_END_LEAVE")
	return base


func _card_step(d: int) -> void:
	var n: int = _card_buttons().size()
	_choice = (_choice + d + n) % n
	_canvas.queue_redraw()
	if Lx.audio != null:
		Lx.audio.play_sfx("ui_move", Vector2.ZERO, false)


## FEEDBACK opens the form (the card stays); ROAM returns to Bell Isle at dawn (finale2); the title; the arcade.
func _card_activate(i: int) -> void:
	var ids: Array[String] = _card_buttons()
	var id: String = ids[clampi(i, 0, ids.size() - 1)]
	if id == CARD_ROAM:
		_close_card(false)
		return
	if id == "DEMO_FEEDBACK":
		LxDemoFeedback.open_form("end")
		return
	_close_card(true)
	if id == CARD_ARCADE:
		LxArcade.launch("title")


## Keys: arrows move, Enter/Space/E press the button, Esc (gamepad B or Start) goes straight back to the title.
func _input(event: InputEvent) -> void:
	if not _showing:
		return
	var vp: Viewport = get_viewport()
	if _card_t < CARD_GUARD_S:
		vp.set_input_as_handled()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var k: Key = (event as InputEventKey).keycode
		if k == KEY_ESCAPE:
			_close_card(true)
		elif k in [KEY_UP, KEY_W, KEY_LEFT, KEY_A]:
			_card_step(-1)
		elif k in [KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D, KEY_TAB]:
			_card_step(1)
		elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]:
			_card_activate(_choice)
		vp.set_input_as_handled()
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		var b: JoyButton = (event as InputEventJoypadButton).button_index
		if b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT]:
			_card_step(-1)
		elif b in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT]:
			_card_step(1)
		elif b == JOY_BUTTON_A:
			_card_activate(_choice)
		elif b in [JOY_BUTTON_B, JOY_BUTTON_START]:
			_close_card(true)
		vp.set_input_as_handled()
	elif event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventScreenTouch:
		# Touch also emits a mouse press. Only the finger may activate the row (especially FEEDBACK).
		if LxTouchUi.on() and event is InputEventMouse:
			vp.set_input_as_handled()
			return
		var p: Vector2 = _canvas.get_global_transform_with_canvas().affine_inverse() * (event as InputEvent).get("position")
		if LxView.look: # the UI scale: a re-pushed pointer event goes back to the window's pixel first
			p = LxView.local_event(_canvas, event).get("position")
		for i: int in _btn_rects.size():
			var hit := _btn_rects[i].grow(3.0)
			if LxTouchUi.on():
				# Keep the slack between adjacent rows disjoint.
				hit = _btn_rects[i].grow_individual(5, 1, 5, 1)
			if hit.has_point(p):
				if _choice != i:
					_choice = i
					_canvas.queue_redraw()
				var press: bool = (event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
					and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) \
					or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
				if press:
					_card_activate(i)
				if LxTouchUi.on(): break
		vp.set_input_as_handled()


## The run so far, one short line: time, deaths, boss retries. (The room Wick spent longest in is gone from the card:
## blind reviewers read LONGEST STOP as leaked telemetry, 2026-12-04; it stays in the feedback log.)
static func card_summary() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if Lx.state == null:
		return out
	var retries: int = 0
	for k: Variant in Lx.state.boss_retries.keys():
		retries += int(Lx.state.boss_retries[k])
	out.append(LxStrings.fmt("DEMO_END_RUN_FMT", [LxStrings.format_time(Lx.state.play_time_s), Lx.state.deaths, retries]))
	return out


func draw_card(ci: CanvasItem, opening: bool = false) -> void:
	const Art := preload("res://luxel/ui/wide_screen_art.gd")
	var sr: Rect2 = LxView.screen_rect(ci)
	var cx: float = floorf(sr.position.x + sr.size.x * 0.5)
	var room := Art.extra(ci).min(Vector2(48, 36)) if LxView.look else Vector2.ZERO
	var panel := Rect2(cx - 120.0, 22.0, 240.0, 136.0)
	if LxView.look:
		panel = panel.grow_individual(floorf(room.x * 0.6), floorf(room.y * 0.7), floorf(room.x * 0.6), floorf(room.y * 0.7))
		panel.position.y += roundf(sr.get_center().y - 90.0)
	if opening:
		# SKYFALL opens the same card over the last shot. Live buttons and pause start only once it unfolds.
		Art.panel(ci, Rect2(panel.position, Vector2(panel.size.x, 30)), "dusk", "mauve", "night")
		LxPixelFont.draw_centered(ci, LxStrings.text("DEMO_END_TITLE"), cx, panel.position.y + 10.0, LxPalette.color("gold"), 2)
		return
	ci.draw_rect(sr.grow(2.0), Color(LxPalette.color("void"), 1.0 if _opaque else 0.82))
	Art.panel(ci, panel, "dusk", "mauve", "night")
	LxPixelFont.draw_centered(ci, LxStrings.text("DEMO_END_TITLE"), cx, panel.position.y + 10.0, LxPalette.color("gold"), 2)
	var y: float = panel.position.y + 30.0 + floorf(room.y * 0.25)
	var won := LxFinale.enabled() and LxFinale.flag(LxFinale.FLAG_DONE)
	var dawn_lines: Array[String] = ["EVERY STOLEN LIGHT HAS COME HOME.", "DAWN BREAKS OVER BELL ISLE."]
	for id: String in (dawn_lines if won else CARD_LINES):
		LxPixelFont.draw_centered(ci, id if won else LxStrings.text(id), cx, y, LxPalette.color("cream"))
		y += 10.0 + floorf(room.y * 0.1)
	y += 4.0
	for ln: String in card_summary():
		LxPixelFont.draw_centered(ci, ln, cx, y, LxPalette.color("stone"))
		y += 9.0
	_btn_rects.clear()
	var buttons: Array[String] = _card_buttons()
	var step_y: float = 13.0 if buttons.size() >= 4 else 15.0
	var top: float = 106.0 if buttons.size() <= 2 else (96.0 if buttons.size() == 3 else 86.0)
	if LxView.look:
		step_y = 17.0 + minf(4, floorf(room.y / 5.0))
		top = floorf(sr.get_center().y) + (buttons.size() - 4) * -10.0 - 3.0
	if LxTouchUi.on() and not LxView.look and buttons.size() >= 4:
		top = 86.0
		step_y = 16.0
	for i: int in buttons.size():
		var label: String = "ROAM BELL ISLE" if buttons[i] == CARD_ROAM else LxStrings.text(buttons[i])
		var w: float = float(LxPixelFont.width(label)) + 12.0
		if LxTouchUi.on(): w = maxf(w, 104.0)
		var r := Rect2(cx - floorf(w * 0.5), top + step_y * i, w, 12.0)
		_btn_rects.append(r)
		var on: bool = i == _choice
		Art.panel(ci, r, "night" if on else "dusk", "gold" if on else "mauve", "void")
		LxPixelFont.draw_centered(ci, label, cx, r.position.y + 4.0, LxPalette.color("gold" if on else "cream"))
	if not jam():
		LxPixelFont.draw_centered(ci, "V" + LxDemoFeedback.version().to_upper(), cx, panel.end.y - 8.0, LxPalette.color("mauve"))


## Title main menu: a PRE-ALPHA DEMO badge under the subtitle. Everywhere else: a small DEMO tag in a corner.
func draw_tag(ci: CanvasItem) -> void:
	if _showing or Lx.root == null or LxDemoHunt.scene_playing() or LxCinematic.on():
		return
	var flow: Variant = Lx.root.get("flow")
	if flow is int and int(flow) == LxMain.Flow.TITLE:
		var ts: Variant = Lx.ui.get("title") if Lx.ui != null else null
		if ts is LxTitleScreen and int((ts as LxTitleScreen).mode) == LxTitleScreen.Mode.MAIN:
			if jam(): # the jam build: no badge or version, only the private-window warning
				if not OS.is_userfs_persistent():
					LxPixelFont.draw_centered(ci, LxStrings.text("DEMO_SAVES_NO_KEEP"), 160.0, 64.0, LxPalette.color("coral"))
				return
			var txt: String = LxStrings.text("DEMO_BADGE")
			var w: float = float(LxPixelFont.width(txt)) + 12.0
			var r := Rect2(floorf(160.0 - w * 0.5), 60.0, w, 11.0)
			LxPixelFont.draw_panel(ci, r, "night", "gold", "void")
			LxPixelFont.draw_centered(ci, txt, 160.0, r.position.y + 3.0, LxPalette.color("gold"))
			LxPixelFont.draw_left(ci, "V" + LxDemoFeedback.version().to_upper(), Vector2(r.end.x + 4.0, r.position.y + 3.0), LxPalette.color("mauve"))
			if not OS.is_userfs_persistent(): # SHIP-13: a private window or blocked site storage
				LxPixelFont.draw_centered(ci, LxStrings.text("DEMO_SAVES_NO_KEEP"), 160.0, r.end.y + 3.0, LxPalette.color("coral"))
		return
	if jam():
		return
	var tag: String = LxStrings.text("DEMO_TAG")
	var tw: float = float(LxPixelFont.width(tag)) + 6.0
	var tx: float = LxView.left_x(ci) + LxView.safe_l + TAG_MARGIN.x
	var moves: int = _tray_moves()
	if moves > 0:
		tx += 3.0 + float(moves) * TRAY_STEP
	var tr := Rect2(floorf(tx), TAG_MARGIN.y + LxView.hud_bottom(), tw, 9.0) # the wide look: the real bottom edge
	LxPixelFont.draw_panel(ci, tr, "night", "mauve", "void")
	LxPixelFont.draw_centered(ci, tag, tr.get_center().x, tr.position.y + 2.0, LxPalette.color("apricot"))


## How many icons the HUD's moves tray shows (0 when it's hidden: no lantern yet, or a ceremony).
func _tray_moves() -> int:
	if Lx.state == null or not LxHud._has_lantern() or LxHudFx.hides_hud():
		return 0
	if Lx.data_moves.is_empty():
		return 0
	var n: int = 0
	for item: Variant in (Lx.data_moves.get("order", []) as Array):
		if LxHudOverlays.tray_shows(str(item)):
			n += 1
	return n


class _DemoTag extends Node2D:
	var owner_card: Object = null

	func _draw() -> void:
		if owner_card != null:
			owner_card.call("draw_tag", self)


class _DemoCard extends Node2D:
	var owner_card: Object = null

	func _draw() -> void:
		if owner_card != null:
			owner_card.call("draw_card", self)


## Iron gate bars over a sealed exit: reads as a closed way, not an invisible wall.
class _DemoSeal extends Node2D:
	var rects: Array[Rect2] = []

	func _draw() -> void:
		var iron: Color = LxPalette.color("mauve")
		var shade: Color = LxPalette.color("night")
		var rivet: Color = LxPalette.color("gold")
		for r0: Rect2 in rects:
			var r := Rect2(r0.position.round(), r0.size.round())
			var vertical: bool = r.size.y >= r.size.x
			draw_rect(r, Color(shade, 0.55))
			if vertical:
				var y: float = r.position.y
				while y < r.end.y:
					draw_rect(Rect2(r.position.x, y, r.size.x, 2.0), shade)
					draw_rect(Rect2(r.position.x, y, r.size.x, 1.0), iron)
					y += 4.0
				draw_rect(Rect2(r.position.x + floorf(r.size.x * 0.5) - 1.0, r.position.y, 2.0, r.size.y), iron)
			else:
				var x: float = r.position.x
				while x < r.end.x:
					draw_rect(Rect2(x, r.position.y, 2.0, r.size.y), shade)
					draw_rect(Rect2(x, r.position.y, 1.0, r.size.y), iron)
					x += 4.0
				draw_rect(Rect2(r.position.x, r.position.y + floorf(r.size.y * 0.5) - 1.0, r.size.x, 2.0), iron)
			draw_rect(Rect2(r.position, Vector2(2.0, 2.0)), rivet)
			draw_rect(Rect2(r.end - Vector2(2.0, 2.0), Vector2(2.0, 2.0)), rivet)
