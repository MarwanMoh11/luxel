class_name LxCards
extends Node2D
## Intro beats, Death card (instant retry), Both Endings (display_off & dawn),
## Results/Rank card, and Credits roll reading res://luxel/credits.json.

signal intro_finished()
signal retry_requested()
signal title_requested()
signal ending_finished()
signal credits_finished()

enum Mode { NONE, INTRO, DEATH, ENDING, RESULTS, CREDITS }

const Art := preload("res://luxel/ui/wide_screen_art.gd")
const Wide := preload("res://luxel/ui/wide_story_art.gd")
const CREDITS_PATH: String = "res://luxel/credits.json"
const INTRO_KEYS: Array[String] = ["INTRO_1", "INTRO_2", "INTRO_3", ""] # beat 4 (the arrival) is wordless
## [seconds, sfx]: the toll, the lantern lighting, then the arrival bridge (lantern lands, Wick flutters down, touches down).
const INTRO_CUES: Array[Array] = [[0.04, "intro_toll"], [5.0, "lamp_lit"], [8.05, "lantern_land"], [8.25, "feather_flutter"], [9.25, "footstep_stone"]]
const INTRO_BEAT_SECS: float = 2.5
const ENDING_DISPLAY_OFF_SECS: float = 7.8
const ENDING_DAWN_SECS: float = 7.6
const CREDITS_SPEED: float = 18.0
const CREDITS_HOLD_SECS: float = 2.2
const CREDITS_CLIP_TOP: float = 16.0
const CREDITS_CLIP_BOT: float = 134.0
const CREDITS_FADE_PX: float = 12.0
const DEATH_PANEL := Rect2(44.0, 36.0, 232.0, 102.0)
const RESULTS_PANEL := Rect2(24.0, 14.0, 272.0, 152.0)
const DEATH_BTN_RETRY := Rect2(64.0, 106.0, 90.0, 16.0)
const DEATH_BTN_TITLE := Rect2(166.0, 106.0, 90.0, 16.0)
const LANTERN_POS := Vector2(160.0, 96.0)
const EYE_COUNT: int = 24
const MOTE_COUNT: int = 18

const DAWN_ISLANDS: Array[Vector2] = [
	Vector2(28.0, 122.0), Vector2(66.0, 118.0), Vector2(104.0, 124.0), Vector2(142.0, 116.0),
	Vector2(178.0, 120.0), Vector2(216.0, 117.0), Vector2(254.0, 123.0), Vector2(292.0, 118.0),
]

var mode: int = Mode.NONE
var ending_mode: String = "display_off"
var _is_boss_death: bool = false
var _is_keeper_death: bool = false  # a live Curfew Keeper here: Wick is put back out the way he came in
var _death_idx: int = 0 # 0 = RETRY, 1 = TITLE
var _elapsed: float = 0.0
var _stats: Dictionary = {}
var _res_hard: bool = false; var _res_new_best: bool = false
var _credit_lines: Array[Dictionary] = [] # {text, color, scale, divider?}
var _scroll_y: float = 138.0
var _credits_hold_t: float = 0.0
var _ending_cue_stage: int = 0
var _intro_cue_stage: int = 0
var _eyes: Array[Dictionary] = [] # {start, heap, dir, blink_off, recoil}
var _motes: Array[Dictionary] = [] # {angle, speed, phase, color}

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; visible = false

func show_intro() -> void:
	mode = Mode.INTRO; _elapsed = 0.0; _intro_cue_stage = 0; visible = true; queue_redraw()

const DEATH_HOLD: float = 0.3 # D10 HUDFLOW (round 6 K #8, WICK FELL at impact): the lethal blow holds; presses ignored
func show_death(is_boss: bool = false) -> void:
	_is_keeper_death = not LxRunPersistence.keeper_retreat(Lx.state, Lx.world).is_empty()
	mode = Mode.DEATH; _is_boss_death = is_boss and not _is_keeper_death; _death_idx = 0; _elapsed = -LxWickHurtBeat.death_hold(DEATH_HOLD); visible = true; queue_redraw()

func show_ending(p_mode: String = "display_off") -> void:
	ending_mode = "dawn" if p_mode == "dawn" else "display_off"
	mode = Mode.ENDING; _elapsed = 0.0; _ending_cue_stage = 0; _build_ending_actors(); visible = true; queue_redraw()

func show_results(stats: Dictionary = {}) -> void:
	mode = Mode.RESULTS; _stats = stats.duplicate(true); _elapsed = 0.0; visible = true
	var deaths: int = int(_stats.get("deaths", Lx.state.deaths if Lx.state != null else 0))
	var relit: int = int(_stats.get("relit_count", Lx.state.relit_islands.size() if Lx.state != null else 0))
	var rec: Dictionary = LxHudOverlays.record_results_best(_stats, _compute_rank_key(deaths, relit))
	_res_hard = bool(rec["is_hard"]); _res_new_best = bool(rec["is_new_best"])
	if Lx.audio != null: Lx.audio.play_sfx("shrine_unlock" if deaths <= 3 else "waystone_lit", Vector2.ZERO, false, true)
	queue_redraw()

func show_credits() -> void:
	mode = Mode.CREDITS; _elapsed = 0.0; _scroll_y = 138.0 + _room().y; _credits_hold_t = 0.0
	_load_credits(); visible = true; queue_redraw()
func death_holding() -> bool: return mode == Mode.DEATH and _elapsed < 0.0 # D11 HITLAND: Wick's death beat runs
func close() -> void:
	if has_meta(&"intro_ground"): remove_meta(&"intro_ground")
	mode = Mode.NONE; _credits_hold_t = 0.0; visible = false

func _process(delta: float) -> void:
	if not visible or mode == Mode.NONE:
		return
	_elapsed += delta
	if mode == Mode.DEATH and _elapsed >= 0.0 and _elapsed - delta < 0.0 and Lx.ui != null: Lx.ui.call("_sync_overlay_state") # D11: the scrim waits for his death beat
	if mode == Mode.INTRO:
		while Lx.audio != null and _intro_cue_stage < INTRO_CUES.size() and _elapsed >= float(INTRO_CUES[_intro_cue_stage][0]):
			Lx.audio.play_sfx(str(INTRO_CUES[_intro_cue_stage][1]), Vector2.ZERO, false, true); _intro_cue_stage += 1
		if _elapsed >= INTRO_BEAT_SECS * float(INTRO_KEYS.size()):
			close()
			intro_finished.emit()
			return
	elif mode == Mode.ENDING:
		_tick_ending_audio()
		var limit: float = ENDING_DAWN_SECS if ending_mode == "dawn" else ENDING_DISPLAY_OFF_SECS
		if _elapsed >= limit:
			_finish_ending()
			return
	elif mode == Mode.CREDITS:
		var fast_fwd: bool = Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_SPACE) \
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
			or (InputMap.has_action("lx_move_down") and Input.is_action_pressed("lx_move_down")) \
			or (InputMap.has_action("lx_ui_accept") and Input.is_action_pressed("lx_ui_accept"))
		var total_h: float = _credits_total_height()
		if _scroll_y + total_h >= CREDITS_CLIP_TOP - _room().y:
			_scroll_y -= CREDITS_SPEED * (3.2 if fast_fwd else 1.0) * delta
			_credits_hold_t = 0.0
		else:
			_credits_hold_t += delta
			if _credits_hold_t >= CREDITS_HOLD_SECS:
				close()
				credits_finished.emit()
				return
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	event = LxView.local_event(self, event) if LxView.look else make_input_local(event)
	if not visible or mode == Mode.NONE: return
	if _elapsed < (0.0 if mode == Mode.DEATH else 0.25): return # D10: the death card's hold (DEATH_HOLD, 0.3 s) is its guard
	if mode == Mode.INTRO:
		if _is_any_action_press(event):
			if Lx.audio != null: Lx.audio.play_sfx("ui_confirm", Vector2.ZERO, false, true)
			close(); intro_finished.emit(); get_viewport().set_input_as_handled()
		return
	if mode == Mode.ENDING:
		var lmb_end: bool = event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
		if _elapsed >= 0.5 and (lmb_end or event.is_action_pressed("lx_ui_cancel") or event.is_action_pressed("lx_ui_accept") or _key_just(event, KEY_ESCAPE) or _key_just(event, KEY_SPACE) or _key_just(event, KEY_ENTER)):
			_finish_ending(); get_viewport().set_input_as_handled()
		return
	if mode == Mode.DEATH:
		if event is InputEventMouseMotion:
			var mp: Vector2 = (event as InputEventMouseMotion).position
			var ni: int = 0 if DEATH_BTN_RETRY.has_point(mp) else (1 if DEATH_BTN_TITLE.has_point(mp) else _death_idx)
			if ni != _death_idx: _death_idx = ni; queue_redraw()
			return
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if DEATH_BTN_TITLE.has_point((event as InputEventMouseButton).position):
				if Lx.audio != null: Lx.audio.play_sfx("ui_back", Vector2.ZERO, false, true)
				close(); title_requested.emit(); get_viewport().set_input_as_handled(); return
			if Lx.audio != null: Lx.audio.play_sfx("ui_confirm", Vector2.ZERO, false, true)
			close(); retry_requested.emit(); get_viewport().set_input_as_handled(); return
		if event.is_action_pressed("lx_move_left") or event.is_action_pressed("lx_move_right") or _key_just(event, KEY_LEFT) or _key_just(event, KEY_RIGHT):
			_death_idx = 1 - _death_idx; queue_redraw(); get_viewport().set_input_as_handled(); return
		if event.is_action_pressed("lx_ui_cancel") or _key_just(event, KEY_ESCAPE):
			if Lx.audio != null: Lx.audio.play_sfx("ui_back", Vector2.ZERO, false, true)
			close(); title_requested.emit(); get_viewport().set_input_as_handled(); return
		var rmb_d: bool = event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT
		if not rmb_d and _is_any_action_press(event):
			if _death_idx == 1 and (event.is_action_pressed("lx_ui_accept") or _key_just(event, KEY_ENTER) or _key_just(event, KEY_SPACE)):
				if Lx.audio != null: Lx.audio.play_sfx("ui_back", Vector2.ZERO, false, true)
				close(); title_requested.emit()
			else:
				if Lx.audio != null: Lx.audio.play_sfx("ui_confirm", Vector2.ZERO, false, true)
				close(); retry_requested.emit()
			get_viewport().set_input_as_handled(); return
	elif mode == Mode.RESULTS:
		var lmb_res: bool = event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
		var rmb_res: bool = event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT
		if rmb_res or event.is_action_pressed("lx_ui_cancel") or _key_just(event, KEY_ESCAPE):
			if Lx.audio != null: Lx.audio.play_sfx("ui_back", Vector2.ZERO, false, true)
			close(); title_requested.emit(); get_viewport().set_input_as_handled()
		elif lmb_res or event.is_action_pressed("lx_ui_accept") or _key_just(event, KEY_ENTER) or _key_just(event, KEY_SPACE):
			if Lx.audio != null: Lx.audio.play_sfx("ui_confirm", Vector2.ZERO, false, true)
			ending_finished.emit()
			if mode == Mode.RESULTS: show_credits()
			get_viewport().set_input_as_handled()
	elif mode == Mode.CREDITS:
		var rmb_c: bool = event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT
		if rmb_c or (LxTouchUi.on() and LxTouchUi.tapped(event, LxTouchUi.SKIP_RECT)) or event.is_action_pressed("lx_ui_cancel") or _key_just(event, KEY_ESCAPE):
			if Lx.audio != null: Lx.audio.play_sfx("ui_back", Vector2.ZERO, false, true)
			close(); credits_finished.emit(); get_viewport().set_input_as_handled()

func _finish_ending() -> void:
	if Lx.ui != null and Lx.ui.has_method("show_results"): Lx.ui.call("show_results")
	else: show_results()

func _tick_ending_audio() -> void:
	if Lx.audio == null: return
	if ending_mode == "display_off":
		if _ending_cue_stage == 0 and _elapsed >= 1.35:
			_ending_cue_stage = 1; Lx.audio.play_sfx("display_sell", Vector2.ZERO, false, true)
		elif _ending_cue_stage == 1 and _elapsed >= 4.35:
			_ending_cue_stage = 2; Lx.audio.play_sfx("shard_pickup", Vector2.ZERO, false, true)
		elif _ending_cue_stage == 2 and _elapsed >= 4.90:
			_ending_cue_stage = 3; Lx.audio.play_sfx("dawn_burst", Vector2.ZERO, false, true)
	else:
		if _ending_cue_stage == 0 and _elapsed >= 1.0:
			_ending_cue_stage = 1; Lx.audio.play_sfx("dawn_burst", Vector2.ZERO, false, true)
		elif _ending_cue_stage < 9 and _elapsed >= 1.0 + float(_ending_cue_stage) * 0.35:
			var dawn_sfx: Array[String] = ["bell_toll_heavy", "lighthouse_beam", "prop_chime", "wing_gale", "prism_chain", "forge_gust", "lens_reveal", "great_lamp_bloom"]
			Lx.audio.play_sfx(dawn_sfx[clampi(_ending_cue_stage - 1, 0, 7)], Vector2.ZERO, false, true)
			_ending_cue_stage += 1

func _draw() -> void:
	match mode:
		Mode.INTRO: _draw_intro()
		Mode.DEATH: _draw_death()
		Mode.ENDING:
			if ending_mode == "dawn": _draw_ending_dawn()
			else: _draw_ending_display_off()
		Mode.RESULTS: _draw_results()
		Mode.CREDITS: _draw_credits()

func _room() -> Vector2:
	return Art.extra(self) if LxView.look else Vector2.ZERO

func _draw_intro() -> void:
	LxEndingArt.draw_intro_backdrop(self, _elapsed)
	var idx: int = clampi(int(_elapsed / INTRO_BEAT_SECS), 0, INTRO_KEYS.size() - 1)
	var local_t: float = _elapsed - float(idx) * INTRO_BEAT_SECS
	var p: float = minf(local_t / 0.35, (INTRO_BEAT_SECS - local_t) / 0.35)
	var col_name: String = "gold" if idx == 2 else "cream"
	if not INTRO_KEYS[idx].is_empty():
		LxPixelFont.draw_faded(self, LxStrings.text(INTRO_KEYS[idx]), Vector2(160.0, 86.0), p, col_name, 1, HORIZONTAL_ALIGNMENT_CENTER)
	LxPixelFont.draw_right(self, LxTouchUi.hint("INTRO_SKIP"), 312.0 + _room().x, 168.0 + _room().y, LxPalette.PAL["mauve"], 1)

func _draw_death() -> void:
	if _elapsed < 0.0: return # the lethal impact holds (DEATH_HOLD)
	LxEndingArt.draw_death_vignette(self, DEATH_PANEL)
	Art.panel(self, DEATH_PANEL, "dusk", "coral", "night")
	LxEndingArt.draw_death_ornaments(self, DEATH_PANEL, _elapsed)
	var p: float = clampf(_elapsed / 0.3, 0.0, 1.0)
	LxPixelFont.draw_faded(self, LxStrings.text("DEATH_TITLE"), Vector2(160.0, 48.0), p, "coral", 2, HORIZONTAL_ALIGNMENT_CENTER)
	var in_dng: bool = Lx.world != null and Lx.world.get("is_dungeon") == true
	var sub_key: String = "DEATH_KEEPER_SUB" if _is_keeper_death else ("DEATH_BOSS_SUB" if _is_boss_death else ("DEATH_ANCHOR_SUB" if (in_dng and LxStrings.has_id("DEATH_ANCHOR_SUB")) else "DEATH_SUB"))
	var sub_txt: String = LxStrings.text(sub_key)
	var sw: float = float(LxPixelFont.width(sub_txt, 1))
	LxBubble.draw_icon(self, "skull" if _is_keeper_death else ("crown" if _is_boss_death else ("star" if in_dng else "lantern")), Vector2(roundf(160.0 - sw * 0.5 - 12.0), 66.0), 1.0)
	LxPixelFont.draw_faded(self, sub_txt, Vector2(160.0, 68.0), p, "cream", 1, HORIZONTAL_ALIGNMENT_CENTER)
	var play_s: float = Lx.state.play_time_s if Lx.state != null else 0.0
	var deaths: int = Lx.state.deaths if Lx.state != null else 0
	var shards: int = Lx.state.shards if Lx.state != null else 0
	LxPixelFont.draw_centered(self, LxStrings.fmt("DEATH_STATS_FMT", [LxUiNav.format_epic_time(play_s), deaths, shards]), 160.0, 86.0, LxPalette.PAL["stone"], 1)
	var pulse_b: bool = LxHudFx.flash_reduced() or fmod(_elapsed, 1.2) < 0.6
	Art.panel(self, DEATH_BTN_RETRY, "plum" if _death_idx == 0 else "night", ("cream" if pulse_b else "gold") if _death_idx == 0 else "mauve", "void")
	LxPixelFont.draw_centered(self, LxStrings.text("PAUSE_RETRY"), DEATH_BTN_RETRY.get_center().x, DEATH_BTN_RETRY.position.y + 5.0, LxPalette.PAL["gold"] if _death_idx == 0 else LxPalette.PAL["cream"], 1)
	Art.panel(self, DEATH_BTN_TITLE, "plum" if _death_idx == 1 else "night", "gold" if _death_idx == 1 else "mauve", "void")
	LxPixelFont.draw_centered(self, LxStrings.text("PAUSE_TITLE_BTN"), DEATH_BTN_TITLE.get_center().x, DEATH_BTN_TITLE.position.y + 5.0, LxPalette.PAL["gold"] if _death_idx == 1 else LxPalette.PAL["stone"], 1)
	LxPixelFont.draw_left(self, LxTouchUi.hint("DEATH_RETRY_HINT"), Vector2(54.0, 127.0), LxPalette.PAL["stone"], 1)
	LxPixelFont.draw_right(self, LxTouchUi.hint("DEATH_TITLE_HINT"), 266.0, 127.0, LxPalette.PAL["mauve"], 1)

func _draw_ending_display_off() -> void:
	var t: float = _elapsed
	draw_rect(LxView.hstrip(self, 0.0, 180.0), LxPalette.PAL["void"])

	# Stage 1 (0.0 - 1.4): THE LANTERN ASKS / SELL LOOK - SOUND - PIXELS
	if t < 1.4:
		var p1: float = _window_fade(t, 0.0, 1.4, 0.25)
		LxEndingArt.draw_lantern_core(self, LANTERN_POS, 2 if t < 1.0 else 1, t)
		LxPixelFont.draw_faded(self, LxStrings.text("END_ASK_TITLE"), Vector2(160.0, 42.0 - floorf(_room().y * 0.7)), p1, "gold", 2, HORIZONTAL_ALIGNMENT_CENTER)
		var p_sell: float = _window_fade(t, 0.25, 1.4, 0.22)
		LxPixelFont.draw_faded(self, LxStrings.text("END_ASK_SELL"), Vector2(160.0, 144.0 + floorf(_room().y * 0.7)), p_sell, "cream", 1, HORIZONTAL_ALIGNMENT_CENTER)

	# Stage 2 (1.4 - 2.6): DISPLAY: OFF
	if t >= 1.35 and t < 2.65:
		var p_off: float = _window_fade(t, 1.35, 2.65, 0.25)
		LxPixelFont.draw_faded(self, LxStrings.text("END_DISPLAY_OFF"), Vector2(160.0, 38.0 - floorf(_room().y * 0.7)), p_off, "ice", 2, HORIZONTAL_ALIGNMENT_CENTER)

	# Dimming lantern before dark smothers it (1.4 - 3.3)
	if t >= 1.4 and t < 3.3:
		var tier: int = 2 if t < 2.4 else (1 if t < 2.95 else 0)
		LxEndingArt.draw_lantern_core(self, LANTERN_POS, tier, t)

	# Stage 3 (1.9 - 5.3): Eyes creeping in void -> smother -> startled -> popped by burst
	if t >= 1.9 and t < 5.35:
		_draw_void_eyes(t)

	if t >= 3.0 and t < 4.25:
		var p_ate: float = _window_fade(t, 3.0, 4.25, 0.25)
		LxPixelFont.draw_faded(self, LxStrings.text("END_DARK_ATE"), Vector2(160.0, 148.0 + floorf(_room().y * 0.7)), p_ate, "mauve", 1, HORIZONTAL_ALIGNMENT_CENTER)

	# Stage 4 (4.35 - 4.9): Single gold pixel in the void, then rekindling
	if t >= 4.35 and t < 4.95:
		var px_col: Color = LxPalette.PAL["cream"] if t >= 4.75 else LxPalette.PAL["gold"]
		var sz: float = (0.5 if LxView.look else 1.0) if t < 4.68 else 3.0
		var half: float = floorf(sz * 0.5)
		draw_rect(Rect2(LANTERN_POS.x - half, LANTERN_POS.y - half, sz, sz), px_col)

	# Stage 5 (4.9 - 5.7): Burst ring sweeping past the screen corners
	if t >= 4.9:
		_draw_burst_and_motes(t)

	# Stage 6 & 7: THE LANTERN KEPT EVERYTHING YOU SOLD. -> IT WAS TOO MUCH LIGHT FOR THE DARK.
	if t >= 5.35 and t < 6.45:
		var p_kept: float = _window_fade(t, 5.35, 6.45, 0.22)
		var end_sold_k: String = LxHudOverlays.get_ending_sold_key("display_off", LxSold.current().get_dawn_receipts().size())
		LxPixelFont.draw_faded(self, LxStrings.text(end_sold_k if not end_sold_k.is_empty() else "END_KEPT_ALL"), Vector2(160.0, 148.0 + floorf(_room().y * 0.7)), p_kept, "cream", 1, HORIZONTAL_ALIGNMENT_CENTER)
	elif t >= 6.45 and t < 7.65:
		var p_much: float = _window_fade(t, 6.45, 7.65, 0.22)
		LxPixelFont.draw_faded(self, LxStrings.text("END_TOO_MUCH"), Vector2(160.0, 148.0 + floorf(_room().y * 0.7)), p_much, "cream", 1, HORIZONTAL_ALIGNMENT_CENTER)

	# Stage 8 (6.75 - 7.8): DISPLAY: ON
	if t >= 6.75:
		var p_on: float = _window_fade(t, 6.75, ENDING_DISPLAY_OFF_SECS, 0.25)
		LxPixelFont.draw_faded(self, LxStrings.text("END_DISPLAY_ON"), Vector2(160.0, 38.0 - floorf(_room().y * 0.7)), p_on, "gold", 2, HORIZONTAL_ALIGNMENT_CENTER)

	# Cinematic 16 px void letterbox bars
	draw_rect(LxView.edge_band(self, true, 16.0) if LxView.look else LxView.hstrip(self, 0.0, 16.0), LxPalette.PAL["void"])
	draw_rect(LxView.edge_band(self, false, 16.0) if LxView.look else LxView.hstrip(self, 164.0, 16.0), LxPalette.PAL["void"])
	if t >= 0.5:
		LxPixelFont.draw_right(self, LxTouchUi.hint("INTRO_SKIP"), 312.0 + _room().x, 168.0 + _room().y, LxPalette.PAL["mauve"], 1)

func _draw_ending_dawn() -> void:
	var t: float = _elapsed
	var receipts: PackedStringArray = LxSold.current().get_dawn_receipts()
	LxEndingArt.draw_ending_dawn(self, t, DAWN_ISLANDS, _motes)
	LxHudOverlays.draw_dawn_buyback_parade(self, t, receipts)
	if t >= 1.5:
		var p_title: float = _window_fade(t, 1.5, ENDING_DAWN_SECS, 0.35)
		LxPixelFont.draw_faded(self, LxStrings.text("END_DAWN_TITLE"), Vector2(160.0, 34.0 - floorf(_room().y * 0.7)), p_title, "gold", 1, HORIZONTAL_ALIGNMENT_CENTER)
	# Cinematic letterbox
	draw_rect(LxView.edge_band(self, true, 16.0) if LxView.look else LxView.hstrip(self, 0.0, 16.0), LxPalette.PAL["void"])
	draw_rect(LxView.edge_band(self, false, 16.0) if LxView.look else LxView.hstrip(self, 164.0, 16.0), LxPalette.PAL["void"])
	if t >= 3.6:
		var p_sub: float = _window_fade(t, 3.6, ENDING_DAWN_SECS, 0.35)
		var dawn_k: String = LxHudOverlays.get_ending_sold_key("dawn", receipts.size())
		LxPixelFont.draw_faded(self, LxStrings.text(dawn_k if not dawn_k.is_empty() else "END_DAWN_SUB"), Vector2(160.0, 169.0 + _room().y), p_sub, "cream", 1, HORIZONTAL_ALIGNMENT_CENTER)
	if t >= 0.5:
		LxPixelFont.draw_right(self, LxTouchUi.hint("INTRO_SKIP"), 312.0 + _room().x, 169.0 + _room().y, LxPalette.PAL["mauve"], 1)

func _draw_void_eyes(t: float) -> void:
	var burst_r: float = _burst_radius(t)
	var room := _room()
	for i: int in range(_eyes.size()):
		var e: Dictionary = _eyes[i]
		var start_p: Vector2 = e["start"] as Vector2
		var heap_p: Vector2 = e["heap"] as Vector2
		var dir: Vector2 = e["dir"] as Vector2
		var creep: float = clampf((t - 1.9) / 1.5, 0.0, 1.0)
		if LxView.look: start_p += dir * room
		var pos: Vector2 = start_p.lerp(heap_p, creep)
		# Eyes shut between 3.7 and 4.55, then snap open startled on the gold pixel
		var shut_at: float = 3.6 + float(i) * 0.025
		if t >= shut_at and t < 4.55:
			continue
		var col: Color = LxPalette.PAL["ice"]
		if t < 4.55:
			var bl: float = fmod(t + float(e["blink_off"]), 1.8)
			if bl < 0.08:
				continue
			if bl < 0.14:
				col = LxPalette.PAL["blue"]
		else:
			# Startled recoil away from the single gold pixel
			var rec: float = clampf((t - 4.55) / 0.35, 0.0, 1.0) * float(e["recoil"])
			pos += dir * rec
		pos = pos.snapped(Art.DOT) if LxView.look else pos.round()
		var dist: float = pos.distance_to(LANTERN_POS)
		if t >= 4.9 and burst_r >= dist:
			var pop_age: float = (burst_r - dist) / 380.0
			if pop_age < 0.12 and LxView.look:
				Art.spark(self, pos, LxPalette.PAL["cream"], LxPalette.PAL["ice"])
			elif pop_age < 0.12:
				draw_rect(Rect2(pos - Vector2(1.0, 0.0), Vector2(3.0, 1.0)), LxPalette.PAL["cream"])
				draw_rect(Rect2(pos - Vector2(0.0, 1.0), Vector2(1.0, 3.0)), LxPalette.PAL["cream"])
			continue
		draw_rect(Rect2(pos - Vector2(1.0, 0.0), Vector2(1.0, 1.0)), col)
		draw_rect(Rect2(pos + Vector2(1.0, 0.0), Vector2(1.0, 1.0)), col)

func _draw_burst_and_motes(t: float) -> void:
	var age: float = t - 4.9
	var r: float = _burst_radius(t)
	if age < 0.7 and LxView.look:
		Wide.burst(self, LANTERN_POS, r)
	elif age < 0.7:
		draw_arc(LANTERN_POS, r, 0.0, TAU, 36, LxPalette.PAL["cream"], 2.0)
		if r > 4.0:
			draw_arc(LANTERN_POS, r - 3.0, 0.0, TAU, 36, LxPalette.PAL["gold"], 2.0)
		if r > 9.0:
			draw_arc(LANTERN_POS, r - 7.0, 0.0, TAU, 32, LxPalette.PAL["apricot"], 1.0)
	LxEndingArt.draw_lantern_core(self, LANTERN_POS, 2, t)
	var spread := Art.frame(self).size / Vector2(320, 180) if LxView.look else Vector2.ONE
	for m: Dictionary in _motes:
		var ang: float = float(m["angle"])
		var spd: float = float(m["speed"])
		var dist: float = fmod(age * spd + float(m["phase"]) * 40.0, 150.0)
		var pos := LANTERN_POS + Vector2(cos(ang), sin(ang)) * dist * spread
		if LxView.look:
			pos = pos.snapped(Art.DOT)
			Art.spark(self, pos, LxPalette.PAL["cream"], LxPalette.color(str(m["color"])))
			continue
		draw_rect(Rect2(pos.round(), Vector2(2.0, 2.0)), LxPalette.color(str(m["color"])))

func _burst_radius(t: float) -> float:
	if t < 4.9:
		return 0.0
	var u: float = clampf((t - 4.9) / 0.55, 0.0, 1.0)
	var ease_u: float = 1.0 - pow(1.0 - u, 2.0)
	return ease_u * (maxf(210, Art.frame(self).size.length() * 0.5 + 12) if LxView.look else 210.0)

func _build_ending_actors() -> void:
	_eyes.clear()
	_motes.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in range(EYE_COUNT):
		var ang: float = -PI + TAU * (float(i) + 0.5) / float(EYE_COUNT) + rng.randf_range(-0.14, 0.14)
		var dir := Vector2(cos(ang), sin(ang))
		var start_p: Vector2 = (LANTERN_POS + Vector2(dir.x * 136.0, dir.y * 74.0)).clamp(Vector2(10.0, 22.0), Vector2(310.0, 158.0))
		var heap_r: float = rng.randf_range(7.0, 22.0)
		var heap_p: Vector2 = LANTERN_POS + Vector2(dir.x * heap_r * 1.3, dir.y * heap_r * 0.85)
		_eyes.append({"start": start_p, "heap": heap_p, "dir": dir, "blink_off": rng.randf_range(0.0, 1.8), "recoil": rng.randf_range(3.0, 7.0)})
	var mote_cols: Array[String] = ["cream", "gold", "apricot", "sky", "lime"]
	for i: int in range(MOTE_COUNT):
		_motes.append({"angle": TAU * float(i) / float(MOTE_COUNT) + rng.randf_range(-0.1, 0.1), "speed": rng.randf_range(42.0, 88.0), "phase": rng.randf(), "color": mote_cols[i % mote_cols.size()]})

func _draw_results() -> void:
	LxEndingArt.draw_results_backdrop(self, RESULTS_PANEL, _elapsed)
	Art.panel(self, RESULTS_PANEL, "dusk", "gold", "night")
	var play_s: float = float(_stats.get("play_time_s", Lx.state.play_time_s if Lx.state != null else 0.0))
	var deaths: int = int(_stats.get("deaths", Lx.state.deaths if Lx.state != null else 0))
	var embers: int = int(_stats.get("ember_pieces", Lx.state.ember_pieces if Lx.state != null else 0))
	var relit: int = int(_stats.get("relit_count", Lx.state.relit_islands.size() if Lx.state != null else 0))
	var harmony: int = int(_stats.get("harmony_count", Lx.state.get_harmony_count() if Lx.state != null else 0))
	var upg_t: Vector2i = Lx.state.get_upgrade_totals() if Lx.state != null else Vector2i(0, 20)
	var dng_t: Vector2i = LxUiNav.count_total_dungeons()
	var dng_done: int = int(_stats.get("dungeons_done", dng_t.x))
	var boss_t: Vector2i = LxUiNav.count_total_bosses()
	var boss_done: int = int(_stats.get("bosses_done", boss_t.x))
	var moths_n: int = int(_stats.get("moths_caught", LxQuests.current().get_moth_count()))
	var comp_pct: int = int(_stats.get("completion_pct", Lx.state.get_completion_pct(relit, embers) if Lx.state != null else 0))
	var tolls_n: int = int(_stats.get("sold_settings", LxSold.current().get_dawn_receipts().size()))
	var rank_key: String = _compute_rank_key(deaths, relit)
	LxEndingArt.draw_results_ornaments(self, RESULTS_PANEL, rank_key, _elapsed, relit)
	LxPixelFont.draw_faded(self, LxStrings.text("RESULTS_TITLE"), Vector2(160.0, 19.0), clampf(_elapsed / 0.35, 0.0, 1.0), "gold", 2, HORIZONTAL_ALIGNMENT_CENTER)
	LxPixelFont.draw_centered(self, LxStrings.fmt("RESULTS_RANK_FMT", [LxStrings.text(rank_key)]), 160.0, 42.0, LxEndingArt.rank_text_color(rank_key), 2)
	var p1: float = clampf((_elapsed - 0.08) / 0.22, 0.0, 1.0); var p2: float = clampf((_elapsed - 0.16) / 0.22, 0.0, 1.0)
	var p3: float = clampf((_elapsed - 0.24) / 0.22, 0.0, 1.0); var p4: float = clampf((_elapsed - 0.32) / 0.22, 0.0, 1.0)
	LxPixelFont.draw_faded(self, LxStrings.fmt("RESULTS_TIME_FMT", [LxUiNav.format_epic_time(play_s)]), Vector2(48.0, 64.0), p1, "cream", 1)
	LxPixelFont.draw_faded(self, LxStrings.fmt("RESULTS_COMPLETION_FMT", [comp_pct]), Vector2(175.0, 64.0), p1, "lime" if comp_pct >= 100 else "gold", 1)
	LxPixelFont.draw_faded(self, LxStrings.fmt("MAP_DUNGEON_COUNT_FMT", [dng_done, dng_t.y]), Vector2(48.0, 76.0), p2, "apricot", 1)
	LxPixelFont.draw_faded(self, LxUiNav.fmt_pair("MAP_DUNGEON_BOSS", LxFolkData.fmt_id("FMT_RATIO", [boss_done, boss_t.y])), Vector2(175.0, 76.0), p2, "coral", 1)
	LxPixelFont.draw_faded(self, LxFolkData.fmt_id("JOURNAL_MOTHS_FMT", [moths_n, 80]), Vector2(48.0, 88.0), p3, "gold", 1)
	LxPixelFont.draw_faded(self, LxStrings.fmt("RESULTS_ISLANDS_FMT", [relit]), Vector2(175.0, 88.0), p3, "sky", 1)
	LxPixelFont.draw_faded(self, LxStrings.fmt("RESULTS_DEATHS_FMT", [deaths]), Vector2(48.0, 100.0), p4, "cream", 1)
	var toll_txt: String = LxStrings.fmt("ISL8_RES_TOLLS", [mini(tolls_n, 12)]) if LxStrings.has_id("ISL8_RES_TOLLS") else LxStrings.fmt("RESULTS_EMBERS_FMT", [embers])
	LxPixelFont.draw_faded(self, toll_txt, Vector2(175.0, 100.0), p4, "coral" if tolls_n > 0 else "stone", 1)
	LxPixelFont.draw_faded(self, LxStrings.fmt("RESULTS_UPGRADES_FMT", [upg_t.x, upg_t.y]), Vector2(48.0, 112.0), p4, "sky", 1)
	LxPixelFont.draw_faded(self, LxStrings.fmt("RESULTS_HARMONY_FMT", [harmony]), Vector2(175.0, 112.0), p4, "gold", 1)
	LxHudOverlays.draw_results_mode_and_bests(self, RESULTS_PANEL, _res_hard, _res_new_best, _elapsed)
	LxPixelFont.draw_faded(self, LxTouchUi.hint("RESULTS_HINT"), Vector2(160.0, 156.0), clampf((_elapsed - 0.40) / 0.25, 0.0, 1.0), "stone", 1, HORIZONTAL_ALIGNMENT_CENTER)

func _credits_total_height() -> float:
	var total_h: float = 12.0
	for entry: Dictionary in _credit_lines:
		total_h += 10.0 if bool(entry.get("divider", false)) else 11.0 * float(int(entry.get("scale", 1)))
	return total_h

func _draw_credits() -> void:
	LxEndingArt.draw_credits_backdrop(self, _elapsed)
	var top := CREDITS_CLIP_TOP - _room().y
	var bottom := CREDITS_CLIP_BOT + _room().y
	var y: float = roundf(_scroll_y)
	for entry: Dictionary in _credit_lines:
		var is_div: bool = bool(entry.get("divider", false))
		var sc: int = int(entry.get("scale", 1))
		var line_h: float = 10.0 if is_div else 11.0 * float(sc)
		if is_div:
			var dy: float = y + 4.0
			if dy >= top + 2.0 and dy <= bottom - 2.0:
				var fp_d: float = clampf(minf((dy - top) / CREDITS_FADE_PX, (bottom - dy) / CREDITS_FADE_PX), 0.0, 1.0)
				if fp_d > 0.30:
					LxEndingArt._draw_filigree_divider(self, 92.0, 228.0, dy, "apricot" if fp_d > 0.65 else "mauve", "gold" if fp_d > 0.65 else "apricot")
		else:
			var line: String = str(entry["text"])
			var bot_y: float = y + 5.0 * float(sc)
			if not line.is_empty() and y >= top and bot_y <= bottom:
				var fp: float = clampf(minf((y - top) / CREDITS_FADE_PX, (bottom - bot_y) / CREDITS_FADE_PX), 0.0, 1.0)
				var col: Color = LxPalette.fade_step(fp, str(entry["color"]))
				if col.a > 0.0:
					LxPixelFont.draw_centered(self, line, 160.0, y, col, sc)
		y += line_h
	if _credits_hold_t > 0.0:
		var hp: float = _window_fade(_credits_hold_t, 0.0, CREDITS_HOLD_SECS, 0.35)
		if hp > 0.30:
			LxEndingArt._draw_filigree_divider(self, 108.0, 212.0, 74.0, "apricot", "gold")
		LxPixelFont.draw_faded(self, LxStrings.text("CREDITS_END"), Vector2(160.0, 84.0), hp, "gold", 1, HORIZONTAL_ALIGNMENT_CENTER)
	LxPixelFont.draw_centered(self, LxTouchUi.hint("CREDITS_HINT"), 160.0, 171.0 + _room().y, LxPalette.PAL["mauve"], 1)
	if LxTouchUi.on(): LxTouchUi.draw_pill(self, LxTouchUi.SKIP_RECT, LxStrings.text("TOUCH_SKIP"))

func _load_credits() -> void:
	_credit_lines.clear()
	_credit_lines.append({"text": LxStrings.text("CREDITS_TITLE"), "color": "gold", "scale": 2})
	var receipts: PackedStringArray = LxSold.current().get_dawn_receipts()
	if not receipts.is_empty():
		_credit_lines.append({"divider": true, "text": "", "color": "gold", "scale": 1})
		if LxStrings.has_id("ISL8_RES_TOLLS"): _add_credit_line(LxStrings.fmt("ISL8_RES_TOLLS", [mini(receipts.size(), 12)]), "gold")
		for sid: String in receipts:
			var nk: String = str(LxSold.current().get_setting(sid).get("name_key", ""))
			if not nk.is_empty() and LxStrings.has_id(nk): _add_credit_line(LxStrings.text(nk), "cream")
	var loaded: bool = false
	if FileAccess.file_exists(CREDITS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CREDITS_PATH))
		if parsed is Dictionary:
			loaded = _parse_credits_dict(parsed as Dictionary)
		elif parsed is Array:
			loaded = _parse_credits_array(parsed as Array)
	if not loaded:
		_credit_lines.append({"divider": true, "text": "", "color": "gold", "scale": 1})
		_credit_lines.append({"text": LxStrings.text("CREDITS_DEFAULT_1"), "color": "cream", "scale": 1})
		_credit_lines.append({"text": LxStrings.text("CREDITS_DEFAULT_2"), "color": "stone", "scale": 1})
		_credit_lines.append({"text": LxStrings.text("CREDITS_DEFAULT_3"), "color": "apricot", "scale": 1})

func _parse_credits_dict(d: Dictionary) -> bool:
	var added: bool = false
	if d.has("sections") and d["sections"] is Array:
		added = _parse_credits_array(d["sections"] as Array, true)
	else:
		for list_key: String in ["entries", "engine", "art", "audio", "third_party_audio", "third_party", "credits"]:
			if d.has(list_key) and d[list_key] is Array and _parse_credits_array(d[list_key] as Array):
				added = true
	if d.has("disclosure") and d["disclosure"] is String:
		var wrapped_disc: PackedStringArray = _wrap_sanitized(str(d["disclosure"]), LxStrings.MAX_LEN)
		if not wrapped_disc.is_empty():
			_credit_lines.append({"divider": true, "text": "", "color": "gold", "scale": 1})
			for wrapped: String in wrapped_disc:
				_credit_lines.append({"text": wrapped, "color": "stone", "scale": 1})
				added = true
	if not added:
		for k: Variant in d.keys():
			var ks: String = _clean_credit(str(k))
			var vs: String = _clean_credit(str(d[k]))
			if not ks.is_empty() and not vs.is_empty():
				_credit_lines.append({"text": LxStrings.fmt("FMT_PAIR", [ks, vs]).substr(0, LxStrings.MAX_LEN), "color": "cream", "scale": 1})
				added = true
	return added

func _parse_credits_array(arr: Array, curated: bool = false) -> bool:
	var added: bool = false
	for item: Variant in arr:
		if item is String:
			added = _add_credit_line(_clean_credit(item as String), "cream") or added
		elif item is Dictionary:
			var md: Dictionary = item as Dictionary
			if curated:
				_credit_lines.append({"divider": true, "text": "", "color": "gold", "scale": 1})
			var title: String = _clean_credit(str(md.get("title", md.get("role", md.get("id", md.get("file", ""))))))
			var name_s: String = _clean_credit(str(md.get("name", md.get("author", md.get("source", md.get("generator", ""))))))
			var lic: String = _clean_credit(str(md.get("license", "")))
			var sec_added: bool = _add_credit_line(title, "gold")
			var sub: String = (name_s if lic.is_empty() else _clean_credit(LxStrings.fmt("FMT_DASH_PAIR", [name_s, lic]))) if not name_s.is_empty() else lic
			sec_added = _add_credit_line(sub, "cream") or sec_added
			for wrapped: String in _wrap_sanitized(str(md.get("description", "")), LxStrings.MAX_LEN):
				sec_added = _add_credit_line(wrapped, "stone") or sec_added
			var lines: Variant = md.get("lines", [])
			if lines is Array:
				var line_idx: int = 0
				for ln: Variant in (lines as Array):
					if _add_credit_line(_clean_credit(str(ln)), "cream" if (curated and line_idx == 0) else "stone"):
						sec_added = true
						line_idx += 1
			if sec_added:
				added = true
				_credit_lines.append({"text": "", "color": "cream", "scale": 1})
	return added

func _add_credit_line(txt: String, col: String, sc: int = 1) -> bool:
	if txt.is_empty(): return false
	_credit_lines.append({"text": txt, "color": col, "scale": sc})
	return true

static func _clean_credit(raw: String, max_chars: int = LxStrings.MAX_LEN) -> String:
	return LxStrings.sanitize(raw.replace("_", " "), max_chars)

static func _wrap_sanitized(raw: String, max_chars: int) -> PackedStringArray:
	var clean: String = _clean_credit(raw, 0)
	var out := PackedStringArray()
	if clean.is_empty(): return out
	var cur: String = ""
	for w: String in clean.split(" ", false):
		if cur.is_empty(): cur = w.substr(0, max_chars)
		elif cur.length() + 1 + w.length() <= max_chars: cur += " " + w
		else: out.append(cur); cur = w.substr(0, max_chars)
	if not cur.is_empty(): out.append(cur)
	return out

static func _window_fade(t: float, from_t: float, to_t: float, edge: float) -> float:
	if t < from_t or t > to_t: return 0.0
	var fade_e: float = maxf(edge, 0.05)
	return clampf(minf((t - from_t) / fade_e, (to_t - t) / fade_e), 0.0, 1.0)

func _compute_rank_key(deaths: int, relit: int) -> String:
	if deaths == 0 and relit >= 8: return "RANK_S"
	if deaths <= 3: return "RANK_A"
	return "RANK_B" if deaths <= 8 else "RANK_C"

static func _key_just(event: InputEvent, kc: Key) -> bool:
	return event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == kc

static func _is_any_action_press(event: InputEvent) -> bool:
	if event is InputEventKey: return (event as InputEventKey).pressed and not (event as InputEventKey).echo
	if event is InputEventJoypadButton: return (event as InputEventJoypadButton).pressed
	return event is InputEventMouseButton and (event as InputEventMouseButton).pressed
