class_name LxUiRoot
extends CanvasLayer
## Root UI coordinator for Luxel 1.0 (registered as Lx.ui).
## Manages Title, HUD, Pause, Map, Options, Rebind, Rest Shop, Narration, Cards,
## and the palette-coloured manual-aim cursor/reticle.

signal play_slot_requested(slot_num: int, is_new_game: bool)
signal quit_requested()
signal resume_requested()
signal retry_checkpoint_requested()
signal return_to_title_requested()
signal fast_travel_requested(island_id: int, waystone_id: String)
signal settings_changed(settings: Dictionary)
signal upgrade_bought(upgrade_id: String, new_rank: int)
signal death_retry_requested()
signal intro_finished()
signal ending_finished()
signal credits_finished()

enum Screen { NONE, TITLE, INTRO, HUD, PAUSE, MAP, OPTIONS, REBIND, SHOP, DEATH, ENDING, RESULTS, CREDITS, JOURNAL, PANES }

var current_screen: int = Screen.NONE
var _return_screen: int = Screen.TITLE
var _main: Node = null
var _last_visited_isl: int = -1

var hud: LxHud = null
var narration: LxNarration = null
var title: LxTitleScreen = null
var pause: LxPauseMenu = null
var map_screen: LxMapScreen = null
var options: LxOptionsMenu = null
var rebind: LxRebindScreen = null
var rest_shop: LxRestShop = null
var journal: LxJournal = null
var panes_menu: LxPanesMenu = null
var cards: LxCards = null
var _scrim_node: Node2D = null
var _cursor_node: Node2D = null


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	Lx.ui = self
	_build_children()
	_connect_signals()
	show_title()


func _build_children() -> void:
	hud = LxHud.new(); hud.name = "Hud"; add_child(hud)
	if LxDemo.active(): add_child(LxDemo.new())
	narration = LxNarration.new(); narration.name = "Narration"; add_child(narration)
	var touch: LxTouchControls = LxTouchControls.new(); touch.name = "TouchControls"; add_child(touch)
	_scrim_node = Node2D.new(); _scrim_node.name = "ModalScrim"
	_scrim_node.process_mode = Node.PROCESS_MODE_ALWAYS; _scrim_node.visible = false
	_scrim_node.draw.connect(_draw_modal_scrim); add_child(_scrim_node)
	title = LxTitleScreen.new(); title.name = "Title"; add_child(title)
	pause = LxPauseMenu.new(); pause.name = "Pause"; add_child(pause)
	map_screen = LxMapScreen.new(); map_screen.name = "Map"; add_child(map_screen)
	options = LxOptionsMenu.new(); options.name = "Options"; add_child(options)
	rebind = LxRebindScreen.new(); rebind.name = "Rebind"; add_child(rebind)
	rest_shop = LxRestShop.new(); rest_shop.name = "RestShop"; add_child(rest_shop)
	journal = LxJournal.new(); journal.name = "Journal"; add_child(journal)
	panes_menu = LxPanesMenu.new(); panes_menu.name = "PanesMenu"; add_child(panes_menu)
	cards = LxCards.new(); cards.name = "Cards"; add_child(cards)
	_cursor_node = Node2D.new(); _cursor_node.name = "Reticle"
	_cursor_node.process_mode = Node.PROCESS_MODE_ALWAYS
	_cursor_node.draw.connect(_draw_reticle); add_child(_cursor_node)
	var tg := LxTouchUi.TapGuard.new(); tg.name = "TapGuard"; tg.overlay = touch; add_child(tg) # last: its _input runs first


func _connect_signals() -> void:
	title.slot_selected.connect(func(slot_num: int, is_new: bool) -> void:
		var after_day: bool = (not is_new) and LxUiNav.is_slot_after_day(slot_num)
		play_slot_requested.emit(slot_num, is_new)
		if _main != null:
			if is_new and _main.has_method("start_new_game"):
				_main.call("start_new_game", slot_num, true)
			elif not is_new and _main.has_method("continue_slot"):
				_main.call("continue_slot", slot_num)
				if after_day and hud != null:
					hud.show_previously_bar(LxUiNav.build_previously_icons())
	)
	title.options_requested.connect(func() -> void: show_options(Screen.TITLE))
	title.quit_requested.connect(func() -> void:
		quit_requested.emit()
		if _main != null and is_inside_tree():
			get_tree().quit()
	)

	pause.resume_requested.connect(func() -> void:
		show_hud()
		resume_requested.emit()
		_notify_main_resume()
	)
	pause.map_requested.connect(func() -> void:
		_return_screen = Screen.PAUSE
		if _main != null and _main.has_method("open_map"):
			_main.call("open_map")
		else:
			show_map(Screen.PAUSE)
	)
	pause.journal_requested.connect(func() -> void: show_journal(Screen.PAUSE))
	pause.panes_requested.connect(func() -> void: show_panes(true, Screen.PAUSE))
	pause.options_requested.connect(func() -> void: show_options(Screen.PAUSE))
	pause.retry_checkpoint_requested.connect(func() -> void:
		show_hud()
		retry_checkpoint_requested.emit()
		if _main != null and _main.has_method("retry_from_death"):
			_main.call("retry_from_death")
	)
	pause.title_requested.connect(func() -> void:
		if Lx.state != null: Lx.state.story_flags["last_save_unix"] = int(Time.get_unix_time_from_system())
		if _main != null and _main.has_method("flush_and_save"):
			_main.call("flush_and_save", "title_exit")
		return_to_title_requested.emit()
		if _main != null and _main.has_method("enter_title"):
			_main.call("enter_title")
	)

	map_screen.closed.connect(func() -> void:
		if _return_screen == Screen.PAUSE:
			if _main != null:
				_main.set("flow", 3)
			show_pause()
		else:
			show_hud()
			resume_requested.emit()
			_notify_main_resume()
	)
	map_screen.fast_travel_requested.connect(func(isl: int, ws: String) -> void:
		show_hud()
		fast_travel_requested.emit(isl, ws)
		if _main != null and _main.has_method("fast_travel_waystone"):
			_main.call("fast_travel_waystone", isl, ws)
	)

	options.closed.connect(func() -> void:
		if _return_screen == Screen.TITLE:
			show_title()
		else:
			show_pause()
	)
	options.rebind_requested.connect(func() -> void: show_rebind())
	options.settings_changed.connect(func(cfg: Dictionary) -> void:
		apply_display_settings(cfg)
		settings_changed.emit(cfg)
		if _main != null and _main.has_method("apply_runtime_settings"):
			_main.call("apply_runtime_settings")
		LxSold.current()._apply_all_live_effects()
	)

	rebind.closed.connect(func() -> void: show_options(_return_screen))
	rebind.bindings_updated.connect(func() -> void:
		if Lx.save != null:
			settings_changed.emit(Lx.save.settings)
		if _main != null and _main.has_method("apply_runtime_settings"):
			_main.call("apply_runtime_settings")
	)

	rest_shop.closed.connect(func() -> void: show_hud(); resume_requested.emit(); _notify_main_resume())
	rest_shop.upgrade_bought.connect(func(uid: String, rank: int) -> void: upgrade_bought.emit(uid, rank))
	journal.closed.connect(func() -> void: _return_from_tab())
	panes_menu.closed.connect(func() -> void: _return_from_tab())

	cards.retry_requested.connect(func() -> void:
		show_hud()
		death_retry_requested.emit()
		if _main != null and _main.has_method("retry_from_death"):
			_main.call("retry_from_death")
	)
	cards.title_requested.connect(func() -> void:
		return_to_title_requested.emit()
		if _main != null and _main.has_method("enter_title"):
			_main.call("enter_title")
	)
	cards.intro_finished.connect(func() -> void:
		show_hud()
		intro_finished.emit()
		if _main != null and _main.has_method("finish_intro"):
			_main.call("finish_intro")
		elif _main != null and _main.get("flow") is int and int(_main.get("flow")) == 1:
			_main.set("flow", 2)
	)
	cards.ending_finished.connect(func() -> void:
		ending_finished.emit()
		if _main != null and _main.has_method("enter_credits"):
			_main.call("enter_credits")
		else:
			show_credits()
	)
	cards.credits_finished.connect(func() -> void:
		credits_finished.emit()
		if _main != null and _main.has_method("enter_title"):
			_main.call("enter_title")
	)


func setup(main_node: Node) -> void:
	_main = main_node
	bind_events()
	if Lx.save != null:
		apply_display_settings(Lx.save.settings)
	if harness_window() and ResourceLoader.exists(CAPTURE_GUARD): # keeps a capture's window drawing (D4I_HANG.md)
		add_child((load(CAPTURE_GUARD) as GDScript).new() as Node)


const CAPTURE_GUARD: String = "res://tests/luxel/capture_guard.gd"


## A windowed test or capture run (its scene is under res://tests/, or it writes a movie). Such a window never goes
## fullscreen: it took the player's fullscreen setting and opened in its own macOS Space, where it stops drawing
## whenever that Space is off screen (Movie Maker then repeats frames: D4I_HANG.md).
static func harness_window() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if OS.has_feature("movie"):
		return true
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree != null and tree.current_scene != null and tree.current_scene.scene_file_path.begins_with("res://tests/")


func _notify_main_resume() -> void:
	if _main == null or not _main.has_method("toggle_pause"):
		return
	var fl_v: Variant = _main.get("flow")
	var cur_flow: int = int(fl_v) if (fl_v is int or fl_v is float) else -1
	if cur_flow == 3 or cur_flow == 4 or cur_flow == 5:
		_main.call("toggle_pause")


func _pause_main_if_playing() -> void:
	if _main == null or not is_instance_valid(_main) or not (_main.get("flow") is int) or int(_main.get("flow")) != 2:
		return
	_main.set("flow", 3)
	if Lx.input != null: Lx.input.clear_all_toggles()
	if Lx.audio != null: Lx.audio.set_paused(true)
	if Lx.events != null: Lx.events.pause_toggled.emit(true)


func bind_events() -> void:
	if hud != null: hud.bind_events()
	if narration != null: narration.bind_events()
	if Lx.events != null and not Lx.events.region_entered.is_connected(_on_region_entered):
		Lx.events.region_entered.connect(_on_region_entered)

func _on_region_entered(island_id: int, _region_id: String) -> void:
	if island_id > 0 and island_id != _last_visited_isl:
		_last_visited_isl = island_id
		LxUiNav.record_island_visit(island_id)

func switch_pause_tab(target_screen: int) -> void:
	if target_screen == current_screen: return
	if target_screen == Screen.PAUSE:
		if _main != null: _main.set("flow", 3)
		show_pause()
	elif target_screen == Screen.MAP:
		show_map(Screen.PAUSE)
	elif target_screen == Screen.JOURNAL:
		show_journal(Screen.PAUSE)
	elif target_screen == Screen.PANES:
		show_panes(true, Screen.PAUSE)

func _unhandled_input(event: InputEvent) -> void:
	if current_screen == Screen.HUD and hud != null and hud.try_skip_ceremony(event):
		get_viewport().set_input_as_handled()


func is_modal_open() -> bool:
	return current_screen != Screen.HUD and current_screen != Screen.NONE


func _return_from_tab() -> void:
	if _return_screen == Screen.PAUSE:
		show_pause()
	elif _return_screen == Screen.SHOP:
		show_shop()
	else:
		show_hud(); resume_requested.emit(); _notify_main_resume()

func _any_overlay_visible() -> bool:
	return (title != null and title.visible) or (pause != null and pause.visible) or (map_screen != null and map_screen.visible) \
		or (options != null and options.visible) or (rebind != null and rebind.visible) or (rest_shop != null and rest_shop.visible) \
		or (journal != null and journal.visible) or (panes_menu != null and panes_menu.visible) or (cards != null and cards.visible) \
		or LxHubMenuHost.is_any_open()

func _should_show_scrim() -> bool:
	return (pause != null and pause.visible) or (map_screen != null and map_screen.visible) or (rest_shop != null and rest_shop.visible) \
		or (journal != null and journal.visible) or (panes_menu != null and panes_menu.visible) or (options != null and options.visible) \
		or (rebind != null and rebind.visible) or (cards != null and cards.visible and cards.mode == LxCards.Mode.DEATH and not cards.death_holding()) # D11 HITLAND: not over his death beat

func _sync_overlay_state() -> void:
	var any_ov: bool = _any_overlay_visible()
	if _scrim_node != null:
		var want_scrim: bool = _should_show_scrim()
		if _scrim_node.visible != want_scrim:
			_scrim_node.visible = want_scrim
			if want_scrim: _scrim_node.queue_redraw()
	if _cursor_node != null:
		_cursor_node.visible = (current_screen == Screen.HUD) and not any_ov

func _draw_modal_scrim() -> void:
	if _scrim_node != null and _should_show_scrim():
		_scrim_node.draw_rect(LxView.screen_rect(_scrim_node), Color(LxPalette.PAL["void"] as Color, 0.65))

func _hide_all_modals() -> void:
	title.close(); pause.close(); map_screen.close(); options.close(); rebind.close()
	rest_shop.close(); journal.close(); panes_menu.close(); cards.close()
	if _scrim_node != null: _scrim_node.visible = false
	if _cursor_node != null: _cursor_node.visible = false


func show_title(open_slots: bool = false) -> void:
	_hide_all_modals()
	LxSold.current().restore_all("title", true)
	if narration != null: narration.clear_all()
	if Lx.hitstop != null: Lx.hitstop.clear()
	if hud != null: hud.reset_session_banners()
	_last_visited_isl = -1
	hud.visible = false
	current_screen = Screen.TITLE
	title.open(open_slots)
	_sync_overlay_state()


func show_intro() -> void:
	_hide_all_modals()
	hud.visible = false
	current_screen = Screen.INTRO
	cards.show_intro()
	_sync_overlay_state()


func open_rest_shop() -> void:
	if _main != null and _main.has_method("open_rest_shop"):
		_main.call("open_rest_shop")
	else:
		show_shop()


func set_flow(flow_id: int) -> void:
	match flow_id:
		0: show_title()
		1: show_intro()
		2: show_hud()
		3: show_pause()
		4: show_map()
		5: show_shop()
		6: show_death(hud != null and hud.get("_boss_active") == true)
		7: show_ending()
		8: show_credits()


func show_hud() -> void:
	_hide_all_modals()
	hud.visible = true
	current_screen = Screen.HUD
	_sync_overlay_state()


func show_pause() -> void:
	if Lx.state != null: Lx.state.story_flags["last_save_unix"] = int(Time.get_unix_time_from_system())
	_hide_all_modals()
	hud.visible = false
	current_screen = Screen.PAUSE
	pause.open()
	_sync_overlay_state()


func show_map(from_screen: int = -1) -> void:
	if from_screen >= 0:
		_return_screen = from_screen
	elif current_screen == Screen.PAUSE or current_screen == Screen.HUD:
		_return_screen = current_screen
	_hide_all_modals()
	hud.visible = false
	current_screen = Screen.MAP
	map_screen.open()
	_sync_overlay_state()


func show_options(from_screen: int = -1) -> void:
	if from_screen >= 0:
		_return_screen = from_screen
	elif current_screen == Screen.TITLE or current_screen == Screen.PAUSE:
		_return_screen = current_screen
	_hide_all_modals()
	hud.visible = false
	current_screen = Screen.OPTIONS
	options.open()
	_sync_overlay_state()


func show_rebind() -> void:
	_hide_all_modals(); hud.visible = false; current_screen = Screen.REBIND; rebind.open(); _sync_overlay_state()

func show_shop() -> void:
	_hide_all_modals(); hud.visible = false; current_screen = Screen.SHOP; rest_shop.open(); _sync_overlay_state()

func show_journal(from_screen: int = -1, page: int = 0) -> void:
	if from_screen >= 0: _return_screen = from_screen
	elif current_screen in [Screen.PAUSE, Screen.HUD]: _return_screen = current_screen
	if _return_screen == Screen.HUD: _pause_main_if_playing()
	_hide_all_modals(); hud.visible = false; current_screen = Screen.JOURNAL; journal.open(page); _sync_overlay_state()

func show_panes(read_only: bool = false, from_screen: int = -1) -> void:
	if from_screen >= 0: _return_screen = from_screen
	elif current_screen in [Screen.PAUSE, Screen.HUD, Screen.SHOP]: _return_screen = current_screen
	if _return_screen == Screen.HUD: _pause_main_if_playing()
	_hide_all_modals(); hud.visible = false; current_screen = Screen.PANES; panes_menu.open(read_only); _sync_overlay_state()

func open_panes_menu() -> void: show_panes(false, Screen.HUD)

func show_death(is_boss: bool = false) -> void:
	_hide_all_modals(); hud.visible = false; current_screen = Screen.DEATH; cards.show_death(is_boss); _sync_overlay_state()

func show_ending(p_mode: String = "") -> void:
	var mode_str: String = p_mode
	if mode_str.is_empty():
		var host: Node = _main if _main != null else Lx.root
		if host != null and host.get("ending_mode") != null: mode_str = str(host.get("ending_mode"))
	if mode_str.is_empty(): mode_str = str(Lx.get_decision("ending_mode", "display_off"))
	_hide_all_modals(); hud.visible = false; current_screen = Screen.ENDING; cards.show_ending(mode_str); _sync_overlay_state()

func show_results(stats: Dictionary = {}) -> void:
	_hide_all_modals(); hud.visible = false; current_screen = Screen.RESULTS; cards.show_results(stats); _sync_overlay_state()

func show_credits() -> void:
	_hide_all_modals(); hud.visible = false; current_screen = Screen.CREDITS; cards.show_credits(); _sync_overlay_state()


func advance_ending() -> void:
	if current_screen == Screen.ENDING:
		show_results()
	elif current_screen == Screen.RESULTS:
		ending_finished.emit()
		if _main != null and _main.has_method("enter_credits"):
			_main.call("enter_credits")
		else:
			show_credits()


func close_modal() -> void:
	show_hud()


func show_notice(string_id: String, duration: float = 3.5) -> void:
	if hud != null:
		hud.show_notice(string_id, duration)


## The fullscreen mode for this desktop. Windows and Linux use exclusive fullscreen: on X11 plain FULLSCREEN sets
## _NET_WM_BYPASS_COMPOSITOR=2 (keep compositing), so the desktop compositor redraws every frame and tears on
## NVIDIA; exclusive sets it to 1, so the game's own vsync presents the frame. On Windows it lets the frame flip
## straight to the screen instead of going through DWM. macOS keeps plain FULLSCREEN (its own Space); exclusive
## there would only also hide the Dock and menu bar.
static func fullscreen_mode() -> DisplayServer.WindowMode:
	return DisplayServer.WINDOW_MODE_FULLSCREEN if OS.has_feature("macos") else DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func apply_display_settings(cfg: Dictionary) -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("web") or OS.has_feature("mobile"):
		return
	if harness_window(): # a capture keeps the window its command line asked for, never fullscreen (setup())
		if DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		return
	var full: bool = bool(cfg.get("fullscreen", true))
	var target_mode: DisplayServer.WindowMode = fullscreen_mode() if full else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)
		# vsync stays on across the mode change (some X11 drivers drop the swap interval with the old surface)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	if not full and not LxView.wide:
		var sc: int = clampi(int(cfg.get("window_scale", 3)), 1, 5)
		var usable: Rect2i = DisplayServer.screen_get_usable_rect()
		var target_sz := Vector2i(320 * sc, 180 * sc)
		if usable.size.x > 320 and usable.size.y > 180:
			target_sz.x = mini(target_sz.x, usable.size.x)
			target_sz.y = mini(target_sz.y, usable.size.y)
		DisplayServer.window_set_size(target_sz)
		if usable.size.x > target_sz.x and usable.size.y > target_sz.y:
			DisplayServer.window_set_position(usable.position + (usable.size - target_sz) / 2)


func _exit_tree() -> void:
	if Lx.events != null and Lx.events.region_entered.is_connected(_on_region_entered):
		Lx.events.region_entered.disconnect(_on_region_entered)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _process(_delta: float) -> void:
	if LxView.wide: LxView.refresh(get_window()) # wide mode: LxView centres this layer (offset.x = pad)
	_sync_overlay_state()
	if _cursor_node != null:
		var in_hud: bool = _cursor_node.visible
		if DisplayServer.get_name() != "headless":
			var want_mode: Input.MouseMode = Input.MOUSE_MODE_HIDDEN if in_hud else Input.MOUSE_MODE_VISIBLE
			if Input.get_mouse_mode() != want_mode:
				Input.set_mouse_mode(want_mode)
		if in_hud:
			_cursor_node.queue_redraw()


func _draw_reticle() -> void:
	var in_hud: bool = (current_screen == Screen.HUD) and not _any_overlay_visible() and not (Lx.input != null and Lx.input.is_touch()) \
		and not LxDemoHunt.scene_playing() # the demo's last scene: no cursor over the dark
	if _cursor_node == null or not in_hud:
		if _cursor_node != null:
			_cursor_node.visible = false
		return
	var cfg: Dictionary = Lx.save.settings if Lx.save != null else LxSaveService.default_settings()
	var sz: int = clampi(int(cfg.get("cursor_size", 1)), 1, 3)
	var cname: String = str(cfg.get("cursor_color", "gold"))
	var col: Color = LxPalette.color(cname, "gold")
	var pos: Vector2 = (get_viewport().get_mouse_position() - offset).round()
	if Lx.input != null and Lx.input.last_device == "gamepad":
		var center: Vector2 = Vector2(160.0, 90.0) # the layer is centred, so 160 is the screen centre
		if is_instance_valid(Lx.player) and Lx.player is Node2D and is_instance_valid(Lx.camera):
			center = (Lx.player as Node2D).global_position - Lx.camera.global_position + Vector2(160.0, 90.0)
		pos = (center + Lx.input.last_aim_dir.normalized() * 42.0).round()
		pos = Vector2(clampf(pos.x, 8.0 - offset.x, LxView.width() - 8.0 - offset.x), clampf(pos.y, 8.0, 172.0))
	if Lx.state != null and not Lx.state.has_lantern():
		_cursor_node.draw_rect(Rect2(pos.x - 1.0, pos.y - 1.0, 3.0, 3.0), LxPalette.PAL["mauve"] as Color)
		_cursor_node.draw_rect(Rect2(pos.x, pos.y, 1.0, 1.0), LxPalette.PAL["stone"] as Color)
		return
	if not bool(LxSold.current().get_hud_visibility().get("show_cursor_ring", true)):
		_cursor_node.draw_rect(Rect2(pos.x - 1.0, pos.y - 1.0, 3.0, 3.0), LxPalette.PAL["night"] as Color)
		_cursor_node.draw_rect(Rect2(pos.x, pos.y, 1.0, 1.0), LxPalette.PAL["cream"] as Color)
		return
	LxReticleRange.draw(_cursor_node, pos, Lx.input != null and Lx.input.last_device == "gamepad")
	var arm: float = float(sz + 2)
	var gap: float = float(sz + 1)
	var zip_ready: bool = false
	var lan_stolen: bool = false
	var beam_ready: bool = false
	var sunflare_ready: bool = false
	var counter_ready: bool = false
	if Lx.player != null and is_instance_valid(Lx.player):
		var mz: Variant = Lx.player.get("muzzle_t")
		if (mz is float or mz is int) and float(mz) > 0.0:
			gap += 1.0
		if Lx.player.has_method("beam_charge_progress"):
			var bp: float = float(Lx.player.call("beam_charge_progress"))
			if bp > 0.01:
				gap = maxf(1.0, roundf(gap + lerpf(2.0, -1.0, bp)))
				beam_ready = bp >= 0.999
		var md_v: Variant = Lx.player.get("move_dash")
		if is_instance_valid(md_v) and md_v is Object:
			var ct_v: Variant = (md_v as Object).get("counter_t")
			counter_ready = (ct_v is float or ct_v is int) and float(ct_v) > 0.0
		var sf_v: Variant = Lx.player.get("move_sunflare")
		if is_instance_valid(sf_v) and sf_v is Object and (sf_v as Object).has_method("can_use"):
			sunflare_ready = bool((sf_v as Object).call("can_use"))
		var lan_v: Variant = Lx.player.get("lantern")
		if is_instance_valid(lan_v) and lan_v is Object:
			if (lan_v as Object).has_method("is_lure_active"):
				zip_ready = bool((lan_v as Object).call("is_lure_active"))
			lan_stolen = int((lan_v as Object).get("state")) == 4
	var outline: Color = LxPalette.PAL["night"]
	var cream: Color = LxPalette.PAL["cream"]
	var draw_col: Color = LxPalette.PAL["coral"] if lan_stolen else (cream if beam_ready else (LxPalette.PAL["apricot"] if zip_ready else col))
	var arms: Array[Rect2] = [
		Rect2(pos.x - gap - arm, pos.y, arm, 1.0),
		Rect2(pos.x + 1.0 + gap, pos.y, arm, 1.0),
		Rect2(pos.x, pos.y - gap - arm, 1.0, arm),
		Rect2(pos.x, pos.y + 1.0 + gap, 1.0, arm),
	]
	if sz == 3:
		arms.append(Rect2(pos.x - gap - arm + 1.0, pos.y - 1.0, arm - 2.0, 3.0))
		arms.append(Rect2(pos.x + 2.0 + gap, pos.y - 1.0, arm - 2.0, 3.0))
		arms.append(Rect2(pos.x - 1.0, pos.y - gap - arm + 1.0, 3.0, arm - 2.0))
		arms.append(Rect2(pos.x - 1.0, pos.y + 2.0 + gap, 3.0, arm - 2.0))
	if sz >= 2 or zip_ready or lan_stolen:
		var d: float = float(sz + 1)
		for corner: Vector2 in [
			Vector2(-d, -d), Vector2(d, -d),
			Vector2(-d, d), Vector2(d, d),
		]:
			arms.append(Rect2(pos + corner, Vector2(1.0, 1.0)))
	for r: Rect2 in arms:
		_cursor_node.draw_rect(r.grow(1.0), outline)
	for r: Rect2 in arms:
		_cursor_node.draw_rect(r, draw_col)
	if sz == 3:
		_cursor_node.draw_rect(Rect2(pos.x - gap - arm + 2.0, pos.y, arm - 3.0, 1.0), cream)
		_cursor_node.draw_rect(Rect2(pos.x + 2.0 + gap, pos.y, arm - 3.0, 1.0), cream)
		_cursor_node.draw_rect(Rect2(pos.x, pos.y - gap - arm + 2.0, 1.0, arm - 3.0), cream)
		_cursor_node.draw_rect(Rect2(pos.x, pos.y + 2.0 + gap, 1.0, arm - 3.0), cream)
	# Dark-outlined center pinpoint stays razor-sharp on bright stone and dark floors.
	_cursor_node.draw_rect(Rect2(pos.x - 1.0, pos.y, 3.0, 1.0), outline)
	_cursor_node.draw_rect(Rect2(pos.x, pos.y - 1.0, 1.0, 3.0), outline)
	_cursor_node.draw_rect(Rect2(pos.x, pos.y, 1.0, 1.0), cream)
	if counter_ready and not lan_stolen:
		var cd: float = gap + 2.0
		for cp: Vector2 in [Vector2(-cd, -cd), Vector2(cd, -cd), Vector2(-cd, cd), Vector2(cd, cd)]:
			_cursor_node.draw_rect(Rect2(pos + cp - Vector2.ONE, Vector2(3.0, 3.0)), outline)
			_cursor_node.draw_rect(Rect2(pos + cp, Vector2(1.0, 1.0)), LxPalette.PAL["ice"])
	if sunflare_ready and not lan_stolen:
		var no_flash: bool = bool(cfg.get("flash_reduction", false))
		var sf_col: Color = LxPalette.PAL["gold"] if (no_flash or true) else cream # steady (D3_UI.md)
		var sd: float = gap + arm + 2.0
		for sp: Vector2 in [Vector2(-sd, 0.0), Vector2(sd, 0.0), Vector2(0.0, -sd), Vector2(0.0, sd)]:
			_cursor_node.draw_rect(Rect2(pos + sp - Vector2.ONE, Vector2(3.0, 3.0)), outline)
			_cursor_node.draw_rect(Rect2(pos + sp, Vector2(1.0, 1.0)), sf_col)
	var biome_col: Color = _active_biome_reticle_color()
	if biome_col.a > 0.5 and not lan_stolen:
		var no_flash_b: bool = bool(cfg.get("flash_reduction", false))
		var tick_b: int = 0 if no_flash_b else 0 # steady pips (was a 1.2 Hz swap)
		var bd: float = gap + 4.0
		var b_pts: Array[Vector2] = [Vector2(-bd, -bd), Vector2(bd, -bd), Vector2(-bd, bd), Vector2(bd, bd)]
		for bi: int in range(b_pts.size()):
			var bp: Vector2 = b_pts[bi]
			var pip_c: Color = cream if (not no_flash_b and ((bi + tick_b) % 2 == 0)) else biome_col
			_cursor_node.draw_rect(Rect2(pos + bp - Vector2.ONE, Vector2(3.0, 3.0)), outline)
			_cursor_node.draw_rect(Rect2(pos + bp, Vector2(1.0, 1.0)), pip_c)


func _active_biome_reticle_color() -> Color:
	var rules: LxBiomeRules = LxBiomeRules.active_instance
	var mech: LxBiomeMechanics = LxBiomeMechanics.active_instance
	if rules != null and is_instance_valid(rules):
		if rules.beam_buff_t > 0.0: return LxPalette.PAL["ice"]
		if rules.starlight_surge_t > 0.0: return LxPalette.PAL["sky"]
	if mech != null and is_instance_valid(mech):
		if mech.molten_charges > 0: return LxPalette.PAL["coral"]
		if mech.tailwind_t > 0.0: return LxPalette.PAL["rose"]
		if mech.mirror_echo_active and rules != null and is_instance_valid(rules) and rules.lunar_phase > 0.65: return LxPalette.PAL["ice"]
		if mech.dawn_seals_broken > 0 and rules != null and is_instance_valid(rules) and rules.island_id == 8: return LxPalette.PAL["gold"]
	return Color(0.0, 0.0, 0.0, 0.0)
