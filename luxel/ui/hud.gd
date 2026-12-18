class_name LxHud
extends Node2D
## Gameplay HUD (320x180, Last Light palette): hearts (4..12), 3-lantern beacon gauge,
## unlocked move icons with dynamic input glyphs, ember meter, shard/key counters,
## boss health bar, and floating world cues.

const HudJuice := preload("res://luxel/ui/hud_juice.gd")
const LANTERN_FRAME: Array[Rect2] = [Rect2(1.0, 0.0, 3.0, 1.0), Rect2(0.0, 1.0, 5.0, 1.0), Rect2(0.0, 2.0, 1.0, 4.0), Rect2(4.0, 2.0, 1.0, 4.0), Rect2(0.0, 6.0, 5.0, 1.0)]
const MOVE_COLORS: Dictionary = {"bolt": "gold", "dash": "coral", "throw": "apricot", "prism": "sky", "beam": "cream", "wings": "lime", "lens": "ice", "sunflare": "gold"}
const BEACON_CUES: Dictionary = {
	1: "CUE_BEACON_LIT", 2: "CUE_BEACON_LIT_2", 3: "CUE_BEACON_LIT_3", 4: "CUE_BEACON_LIT_4",
	5: "CUE_BEACON_LIT_5", 6: "CUE_BEACON_LIT_6", 7: "CUE_BEACON_LIT_7", 8: "CUE_BEACON_LIT_8",
}
const PHASE2_CUES: Dictionary = {
	1: "CUE_PHASE_2", 2: "CUE_PHASE_2_ISL2", 3: "CUE_PHASE_2_ISL3", 4: "CUE_PHASE_2_ISL4",
	5: "CUE_PHASE_2_ISL5", 6: "CUE_PHASE_2_ISL6", 7: "CUE_PHASE_2_ISL7", 8: "CUE_PHASE_2_ISL8",
}

var _cues: Array[Dictionary] = [] # {text, pos, is_world, color, t, dur}
var _notice_text: String = ""; var _notice_t: float = 0.0; var _notice_dur: float = 3.5

var _boss_active: bool = false; var _boss_name_key: String = ""; var _boss_phase: int = 1
var _boss_hp: float = 0.0; var _boss_max_hp: float = 1.0; var _boss_trail_hp: float = 0.0
const BOSS_LOSS_HOLD: float = 0.45 # s a fresh HP loss shows as a white chunk before it drains
var _boss_entries: Array[Dictionary] = [] # [{id, name_key, hp, max_hp, trail_hp, phase}]

var _ember_val: float = 0.0; var _ember_max: float = 100.0
var _blink_t: float = 0.0; var _hit_cue_cd: float = 0.0
var _shard_ctr: LxShardCounter = LxShardCounter.new() # S1: rolls up one pickup at a time (luxel/ui/shard_counter.gd)
var _juice := HudJuice.new() # D4B_E1: hearts, moves, beacons and keys answer a change (luxel/ui/hud_juice.gd)
var _moves_idle_t: float = 0.0; var _last_hearts: float = -1.0; var _heart_pop_t: float = 0.0; var _heart_loss_t: float = 0.0
var _zip_cue_alpha: float = 0.0
var _prompt_a: float = 1.0; var _impact_t: float = 0.0 # D10 HUDFLOW: prompts step back at a live threat or an impact
var _challenge: Dictionary = {"active": false, "kind": "", "limit": 1.0, "rem": 0.0, "frac": 1.0, "state": 0}
var _banner_cooldowns: Dictionary = {} # banner_key -> last_shown_s
var _seen_boss_intros: Dictionary = {} # boss_id -> true
var _boss_yard: bool = false # the live boss is a yard guard: no intro card, world prompts hidden
var _boss_bar_top: bool = false # the first boss bar is drawn in the top band (the boss is below Wick)
var ceremony: LxHudCeremony = LxHudCeremony.new()
var objective_line: LxObjectiveLine = null
var _bound: bool = false; var _bound_events: Object = null; var _bound_sold: Object = null
var _sim_tick_frame: int = -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	objective_line = LxObjectiveLine.new(); objective_line.name = "ObjectiveLine"; add_child(objective_line)
	bind_events()

func _exit_tree() -> void:
	if is_instance_valid(_bound_events):
		for p: Array in [[_bound_events.beacon_lit, _on_beacon_lit], [_bound_events.waystone_lit, _on_waystone_lit], [_bound_events.move_unlocked, _on_move_unlocked], [_bound_events.boss_phase_changed, _on_boss_phase], [_bound_events.boss_defeated, _on_boss_defeated], [_bound_events.ember_piece_collected, _on_ember_piece], [_bound_events.enemy_hit, _on_enemy_hit], [_bound_events.lantern_stolen, _on_lantern_stolen], [_bound_events.great_lamp_relit, _on_great_lamp_relit], [_bound_events.narration_requested, _on_narration_cue]]:
			if (p[0] as Signal).is_connected(p[1] as Callable): (p[0] as Signal).disconnect(p[1] as Callable)
	if is_instance_valid(_bound_sold) and (_bound_sold as LxSold).hud_visibility_changed.is_connected(_on_hud_visibility_changed):
		(_bound_sold as LxSold).hud_visibility_changed.disconnect(_on_hud_visibility_changed)
	_bound = false; _bound_events = null; _bound_sold = null

func bind_events() -> void:
	if objective_line != null: objective_line.bind_events()
	if _bound or Lx.events == null: return
	_bound = true; _bound_events = Lx.events; _bound_sold = LxSold.current()
	var pairs: Array = [
		[Lx.events.beacon_lit, _on_beacon_lit], [Lx.events.waystone_lit, _on_waystone_lit],
		[Lx.events.move_unlocked, _on_move_unlocked], [Lx.events.boss_phase_changed, _on_boss_phase],
		[Lx.events.boss_defeated, _on_boss_defeated], [Lx.events.ember_piece_collected, _on_ember_piece],
		[Lx.events.enemy_hit, _on_enemy_hit], [Lx.events.lantern_stolen, _on_lantern_stolen],
		[Lx.events.great_lamp_relit, _on_great_lamp_relit], [Lx.events.narration_requested, _on_narration_cue],
		[(_bound_sold as LxSold).hud_visibility_changed, _on_hud_visibility_changed],
	]
	for p: Array in pairs:
		var sig: Signal = p[0] as Signal
		var cb: Callable = p[1] as Callable
		if not sig.is_connected(cb): sig.connect(cb)

func _on_hud_visibility_changed(_flags: Dictionary) -> void: queue_redraw()

func set_ember(current: float, maximum: float) -> void:
	_ember_max = maxf(1.0, maximum); _ember_val = clampf(current, 0.0, _ember_max); queue_redraw()

static func resolve_boss_name_key(boss_id_or_key: String) -> String:
	return LxBossHud.resolve_name_key(boss_id_or_key)

func show_boss(name_key: String, hp: float, max_hp: float, phase: int = 1) -> void:
	_boss_active = true
	_boss_name_key = resolve_boss_name_key(name_key)
	_boss_max_hp = maxf(1.0, max_hp)
	_boss_hp = clampf(hp, 0.0, _boss_max_hp)
	_boss_trail_hp = _boss_hp
	_boss_phase = maxi(1, phase)
	_boss_entries = [{"id": name_key, "name_key": _boss_name_key, "hp": _boss_hp, "max_hp": _boss_max_hp, "trail_hp": _boss_trail_hp, "phase": _boss_phase}]
	_check_hollow_twist(_boss_name_key)
	queue_redraw()

func sync_bosses(live_bosses: Array) -> void:
	if live_bosses.is_empty():
		hide_boss(); return
	var prev_trails: Dictionary = {}
	var prev_hold: Dictionary = {} # [hp, hold]: a fresh loss holds white before it drains
	var prev_ghost: Dictionary = {} # D6/D10: the plate shows its boss through while it stands under it
	var prev_in: Dictionary = {} # D10: seconds since the bar came in
	var prev_band: Dictionary = {} # D11 item 4: the band a bar holds now, and its slide / flip clocks
	for pe: Dictionary in _boss_entries:
		var tk: String = str(pe.get("iid", pe.get("id", "")))
		prev_trails[tk] = float(pe.get("trail_hp", pe.get("hp", 0.0)))
		prev_hold[tk] = [float(pe.get("hp", 0.0)), float(pe.get("hold", 0.0))]
		prev_ghost[tk] = float(pe.get("ghost", 0.0)); prev_in[tk] = float(pe.get("in_t", 0.0))
		prev_band[tk] = pe
	var next_list: Array[Dictionary] = []
	for item: Variant in live_bosses:
		if not is_instance_valid(item) or not (item is LxEnemyBrain): continue
		var b: LxEnemyBrain = item as LxEnemyBrain
		var bid: String = b.boss_id if not b.boss_id.is_empty() else b.kind
		var iid: String = str(b.get_instance_id())
		var nk: String = resolve_boss_name_key(bid)
		var mh: float = maxf(1.0, b.max_hp)
		var ch: float = clampf(b.hp, 0.0, mh)
		var from_hp: float = float(b.get_meta(&"lx_bar_from", ch)) # a bar that comes up on a blow shows the chunk it took (the Valet's opening)
		var tr: float = clampf(float(prev_trails.get(iid, prev_trails.get(bid, from_hp))), ch, mh)
		var stag_r: float = clampf((b as LxBossBase).stagger_meter / maxf(0.01, (b as LxBossBase).stagger_threshold), 0.0, 1.0) if (b is LxBossBase) else 0.0
		var stag_on: bool = b.state == LxEnemyBrain.State.STAGGER
		var ph_v: Array = prev_hold.get(iid, [from_hp, 0.0]) as Array
		var hold: float = BOSS_LOSS_HOLD if float(ph_v[0]) > ch + 0.0001 else float(ph_v[1])
		var sp: Vector2 = (b.get_viewport().get_canvas_transform() * b.global_position / LxView.layer_k) if b.is_inside_tree() else Vector2(160.0, 90.0) # D6: where it stands on screen
		if LxUiScale.on(): sp = LxView.world_to_ui(self, b.global_position) if b.is_inside_tree() else Vector2(160.0, 90.0) # the UI scale (UI.md)
		elif LxView.look: sp -= Vector2(LxView.pad(), LxView.pad_y()) # the wide look: in the centred UI layer's units, as the bands
		var pb: Dictionary = prev_band.get(iid, {}) as Dictionary
		var sky_fin: bool = LxFinale.flag(LxFinale.FLAG_SKY) and LxFinale.enabled() # SKYFIX: in the sky the Keeper is above Wick: bar on top, no flips
		var top: bool = sky_fin or bool(pb.get("top", b.get("bar_top") == true or b.get("yard_guard") == true))
		var under: bool = LxBossHud.under_band(sp, top)
		var gh: float = move_toward(float(prev_ghost.get(iid, 0.0)), 1.0 if under else 0.0, 0.12)
		next_list.append({"id": bid, "iid": iid, "name_key": nk, "hp": ch, "max_hp": mh, "trail_hp": tr, "hold": hold, "phase": maxi(1, b.phase), "stagger_ratio": stag_r, "staggered": stag_on, "top": top, "yard": b.get("yard_guard") == true,
			"sx": sp.x, "sy": sp.y, "telling": b.state == LxEnemyBrain.State.TELL, "pips": b.get_meta(&"lx_bar_pips", []), "ghost": gh, "in_t": float(prev_in.get(iid, 0.0)),
			"under": under, "under_o": LxBossHud.under_band(sp, not top), "under_t": float(pb.get("under_t", 0.0)), "flip_cd": float(pb.get("flip_cd", 0.0)),
			"bar_y": float(pb.get("bar_y", (26.0 + LxView.hud_top()) if top else (148.0 + LxView.hud_bottom()))), "flips": not (b.get_meta(&"lx_bar_pips", []) is Dictionary) and not sky_fin}) # the Chandelier's chained bar keeps its place (her UI hangs off it)
		_check_hollow_twist(nk)
		if next_list.size() >= 2: break
	if next_list.is_empty(): hide_boss(); return
	_boss_entries = next_list
	_boss_active = true
	var b0: Dictionary = _boss_entries[0]
	_boss_name_key = str(b0["name_key"]); _boss_hp = float(b0["hp"]); _boss_max_hp = float(b0["max_hp"])
	_boss_trail_hp = float(b0["trail_hp"]); _boss_phase = int(b0["phase"])
	var b0_id: String = str(b0["id"])
	# yard guard (the Keeper): no world prompts, and its bar holds the top band for the whole fight (it used to follow the
	# Keeper north / south of Wick and flipped many times a fight: read as a bug, blind review). D10 HUDFLOW: no boss
	# name card at all (it covered the live arena at the entrance); the name sits in the bar, which comes in at the first
	# blow (LxBossHud.engaged).
	_boss_yard = bool(b0.get("yard", false)); _boss_bar_top = bool(b0.get("top", false))
	queue_redraw()

func _check_hollow_twist(nk: String) -> void:
	if nk == "BOSS_HOLLOW" and Lx.state != null \
			and not bool(Lx.state.story_flags.get("twist_hollow_shown", false)) \
			and not bool(Lx.state.story_flags.get("trig_7_overworld_trig_twist_hollow_1", false)):
		Lx.state.story_flags["twist_hollow_shown"] = true
		if Lx.events != null: Lx.events.narration_requested.emit("TWIST_HOLLOW", "ice", 4.0)

func update_boss(hp: float, max_hp: float, phase: int = -1) -> void:
	_boss_max_hp = maxf(1.0, max_hp); _boss_hp = clampf(hp, 0.0, _boss_max_hp)
	if phase > 0: _boss_phase = phase
	if not _boss_entries.is_empty():
		_boss_entries[0]["hp"] = _boss_hp; _boss_entries[0]["max_hp"] = _boss_max_hp; _boss_entries[0]["phase"] = _boss_phase
	queue_redraw()

func hide_boss() -> void: _boss_active = false; _boss_yard = false; _boss_bar_top = false; _boss_entries.clear(); queue_redraw()
func show_challenge_timer(kind: String, time_limit: float) -> void:
	_challenge = {"active": true, "kind": kind, "limit": maxf(0.1, time_limit), "rem": time_limit, "frac": 1.0, "state": 0}; queue_redraw()
func update_challenge_timer(rem: float, frac: float, state: int) -> void:
	_challenge["active"] = true; _challenge["rem"] = rem; _challenge["frac"] = frac; _challenge["state"] = state; queue_redraw()
func hide_challenge_timer() -> void: _challenge["active"] = false; queue_redraw()

func show_notice(string_id: String, duration: float = 3.5, force: bool = false) -> void:
	var is_region_banner: bool = string_id.begins_with("ZONE_") or string_id.begins_with("DUNGEON_") or string_id.begins_with("REGION_") or string_id.begins_with("HUB_")
	if is_region_banner and not force:
		var last_t: float = float(_banner_cooldowns.get(string_id, -999.0))
		if (_blink_t - last_t) < 60.0:
			return
		_banner_cooldowns[string_id] = _blink_t
	_notice_text = LxStrings.text(string_id); _notice_t = 0.0; _notice_dur = maxf(duration, 1.0); queue_redraw()
	if string_id.begins_with("ZONE_") and Lx.ui != null:
		var nar: Object = Lx.ui.get("narration") as Object
		if nar != null and is_instance_valid(nar) and nar.has_method("clear_overworld_caption"): nar.call("clear_overworld_caption")

func show_reward_ceremony(icon_id: String, title_id: String, accent_col: String = "gold", sub_icons: Array[String] = []) -> void:
	ceremony.trigger_reward(icon_id, title_id, accent_col, sub_icons); queue_redraw()

func show_previously_bar(icons: Array[String]) -> void:
	ceremony.trigger_previously(icons); queue_redraw()

func try_skip_ceremony(event: InputEvent) -> bool:
	var card_up: bool = ceremony.has_skippable()
	if card_up and event.is_pressed() and not event.is_echo() and (event.is_action("lx_interact") or event.is_action("lx_fire")) \
			and Lx.player != null and is_instance_valid(Lx.player) and Lx.player.has_method("prime_input_edges"):
		Lx.player.call("prime_input_edges") # D7 BUGS4: the press meant for the card never also uses the shrine under it
	if ceremony.try_skip(event):
		queue_redraw(); return true
	return false

func reset_session_banners() -> void:
	_banner_cooldowns.clear(); _seen_boss_intros.clear(); ceremony.reset(); _juice.reset()
	if objective_line != null: objective_line.reset()

func spawn_world_cue(string_id: String, world_pos: Vector2, color_name: String = "gold", duration: float = 1.4, args: Array = []) -> void:
	var txt: String = LxStrings.fmt(string_id, args) if not args.is_empty() else LxStrings.text(string_id)
	if _cues.size() >= 16: _cues.remove_at(0)
	_cues.append({"text": txt, "pos": world_pos, "is_world": true, "color": color_name, "t": 0.0, "dur": maxf(duration, 0.4)})
	queue_redraw()

func spawn_screen_cue(string_id: String, screen_pos: Vector2, color_name: String = "gold", duration: float = 1.4, args: Array = []) -> void:
	var txt: String = LxStrings.fmt(string_id, args) if not args.is_empty() else LxStrings.text(string_id)
	var kept: Array[Dictionary] = []
	for c: Dictionary in _cues:
		if bool(c["is_world"]) or absf((c["pos"] as Vector2).y - screen_pos.y) > 14.0: kept.append(c)
	_cues = kept
	if _cues.size() >= 16: _cues.remove_at(0)
	_cues.append({"text": txt, "pos": screen_pos, "is_world": false, "color": color_name, "t": 0.0, "dur": maxf(duration, 0.4)})
	queue_redraw()

func clear_cues() -> void: _cues.clear(); _notice_text = ""; _notice_t = 0.0; _challenge["active"] = false; _zip_cue_alpha = 0.0; queue_redraw()

func _on_beacon_lit(island_id: int, _beacon_id: String) -> void:
	if island_id == 1: return # D5: Bell Isle's beacon shows its own catch (the text sat over its crown)
	var ck: String = str(BEACON_CUES.get(island_id, "CUE_BEACON_LIT"))
	spawn_screen_cue(ck, Vector2(160.0, 34.0), LxBiomePalette.key(island_id, "glow"), 1.8)

func _on_waystone_lit(_island_id: int, _waystone_id: String) -> void:
	pass # the waystone's own title says WAYSTONE LIT! once, on the first light (a cue here doubled it, and said it on every rest)

func _on_move_unlocked(move_id: String) -> void:
	if not _has_lantern() or LxFinale.playing(): return # SKYFIX: no move card ever pops up in the finale
	var bw: float = LxBeaconCeremony.cards_wait_s() # D5: a beacon's gift card waits for its flame to catch and flare
	if bw > 0.0 and is_inside_tree(): get_tree().create_timer(bw, false).timeout.connect(_on_move_unlocked.bind(move_id)); return
	if move_id == "throw" and Lx.state != null and Lx.state.island_id == 1 and not Lx.state.has_move("dash"): return
	# D6 (blind round 4, item 6): the gap's own SHIFT keycap teaches the dash before the crossing; a card due after Wick
	# has already dashed over it would only cover him on the far side, with a foe in view.
	if move_id == "dash" and Lx.state != null and bool(Lx.state.story_flags.get("tut_dash_crossed", false)): return
	var name_key: String = str(Lx.get_move_data(move_id).get("name_key", "CUE_SHRINE_CLAIMED"))
	if LxHudFx.narration_has_title(): return
	ceremony.trigger_reward("move_" + move_id, name_key, str(MOVE_COLORS.get(move_id, "gold")), ["star"], move_id)

func _on_great_lamp_relit(island_id: int) -> void:
	ceremony.trigger_reward("crown", "MAP_DUNGEON_CLEAR", LxBiomePalette.key(island_id, "border"), ["isl_%d" % clampi(island_id, 1, 8), "lantern"])

func _on_boss_phase(boss_id: String, phase: int) -> void:
	if not boss_id.is_empty(): _boss_name_key = resolve_boss_name_key(boss_id)
	_boss_phase = maxi(1, phase)
	if phase >= 2:
		var isl_p: int = Lx.state.island_id if Lx.state != null else 1
		var p2_k: String = str(PHASE2_CUES.get(isl_p, "CUE_PHASE_2"))
		var p_cue: String = ("CUE_HUSH_P4" if phase >= 4 else "CUE_HUSH_P3") if (_boss_name_key == "BOSS_HUSH" and phase >= 3) else ("CUE_PHASE_3" if phase >= 3 else p2_k)
		spawn_screen_cue(p_cue, Vector2(160.0, 126.0), "coral", 1.8)
		if not _cues.is_empty(): _cues[_cues.size() - 1]["boss_callout"] = true

func _on_boss_defeated(boss_id: String, _island_id: int) -> void:
	if _boss_entries.size() > 1 and not boss_id.is_empty():
		var rem: Array[Dictionary] = []
		var removed_one: bool = false
		for be: Dictionary in _boss_entries:
			if not removed_one and str(be.get("id", "")) == boss_id: removed_one = true; continue
			rem.append(be)
		if not rem.is_empty():
			_boss_entries = rem; _boss_name_key = str(rem[0]["name_key"]); _boss_hp = float(rem[0]["hp"])
			_boss_max_hp = float(rem[0]["max_hp"]); _boss_trail_hp = float(rem[0]["trail_hp"]); _boss_phase = int(rem[0]["phase"])
			queue_redraw(); return
	hide_boss()
func _on_ember_piece(_total: int) -> void: pass # D10 HUDFLOW: the ember's named card says EMBER PIECE 3/8 (no float as well)
## D4I BUGS (clip 16): a chest or drop that says EMBER PIECE FOUND! as a title gets no second float from the HUD.
func _on_narration_cue(_id: String, _style: String = "", _secs: float = 0.0) -> void: pass # D10: no ember float to clear (the card names it)

func _on_enemy_hit(enemy: Object, _hit: Object, _result: int) -> void:
	if enemy is LxEnemyBrain and is_instance_valid(enemy) and ((enemy as LxEnemyBrain).is_boss or not (enemy as LxEnemyBrain).boss_id.is_empty()):
		enemy.set_meta(LxBossHud.BAR_ON, true) # D10 HUDFLOW: a boss's bar comes in at Wick's first blow, whatever it did
	_impact_t = 0.35
	# no combat words (Marwan, 2026-12-03: "dont have text just feedback"): a block, a glance or a swallowed bolt reads
	# through LxDeflectFx at the face that turned it, an opening through the foe's gold feet mark (D3_CLEAN.md)

func _on_lantern_stolen(_thief: Object, pos: Vector2) -> void:
	spawn_world_cue("CUE_LANTERN_STOLEN", pos, "coral", 1.6)


func tick_sim(delta: float) -> void:
	_sim_tick_frame = Engine.get_process_frames(); _tick_hud(delta)
	if objective_line != null: objective_line.tick_sim(delta)

func _process(delta: float) -> void:
	if _sim_tick_frame != Engine.get_process_frames(): _tick_hud(delta)

func _tick_hud(delta: float) -> void:
	LxInteractCue.tick(delta, visible) # INTERACT: glint far, use outline near, flash on E (luxel/world/interact_cue.gd)
	if not visible: _shard_ctr.sync_hidden(); return
	_blink_t += delta
	_hit_cue_cd = maxf(0.0, _hit_cue_cd - delta)
	_shard_ctr.tick(delta)
	if Lx.state != null: _juice.tick(delta, _count_island_beacons(Lx.state.island_id), _juice_keys(), LxHudFx.is_ceremony_active())
	_heart_pop_t = maxf(0.0, _heart_pop_t - delta); _heart_loss_t = maxf(0.0, _heart_loss_t - delta)
	if Lx.state != null:
		if _last_hearts >= 0.0 and not is_equal_approx(Lx.state.hearts, _last_hearts):
			_heart_pop_t = 0.24
			if Lx.state.hearts < _last_hearts: _heart_loss_t = 0.24; _impact_t = 0.35
			_moves_idle_t = 0.0
		_last_hearts = Lx.state.hearts
	_moves_idle_t = 0.0 if _boss_active else (_moves_idle_t + delta)
	_impact_t = maxf(0.0, _impact_t - delta); var calm_p: bool = _impact_t <= 0.0 and not HudJuice.threat_live()
	_prompt_a = move_toward(_prompt_a, 1.0 if calm_p else 0.0, delta * (3.0 if calm_p else 10.0))
	ceremony.tick(delta, _boss_active)
	if _boss_active:
		if _boss_trail_hp > _boss_hp: _boss_trail_hp = maxf(_boss_hp, _boss_trail_hp - _boss_max_hp * 0.45 * delta)
		for be: Dictionary in _boss_entries:
			var b_hp: float = float(be["hp"]); var b_tr: float = float(be["trail_hp"]); var b_hold: float = float(be.get("hold", 0.0))
			be["hold"] = maxf(0.0, b_hold - delta); be["in_t"] = float(be.get("in_t", 0.0)) + delta
			if b_tr > b_hp and b_hold <= 0.0: be["trail_hp"] = maxf(b_hp, b_tr - float(be["max_hp"]) * 0.45 * delta)
			_tick_bar_band(be, delta, _boss_entries.size() == 1)
		if not _boss_entries.is_empty(): _boss_bar_top = bool(_boss_entries[0].get("top", false))
	if not _cues.is_empty():
		var kept: Array[Dictionary] = []
		for cue: Dictionary in _cues:
			cue["t"] = float(cue["t"]) + delta
			if float(cue["t"]) < float(cue["dur"]): kept.append(cue)
		_cues = kept
	if not _notice_text.is_empty():
		_notice_t += delta
		if _notice_t >= _notice_dur: _notice_text = ""
	var want_zip: bool = _prompt_a > 0.6 and not _boss_active and not LxHudFx.is_ceremony_active() and _has_lantern() and Lx.state != null and Lx.state.has_move("throw") and Lx.player != null \
			and LxIsland1TutorialFlow.zip_cue_allowed() # D7 ONBOARD3: no ZIP plate in the first fight; the demo teaches zip at Pip's nest
	if want_zip:
		var lo: Variant = Lx.player.get("lantern")
		want_zip = lo is Object and (lo as Object).has_method("is_lure_active") and bool((lo as Object).call("is_lure_active"))
	_zip_cue_alpha = clampf(_zip_cue_alpha + (delta * 7.5 if want_zip else -delta * 5.5), 0.0, 1.0)
	_sync_player_ember()
	LxHudFx.sync_reticle_visibility(self)
	queue_redraw()

## D11 UXBUGS item 4 (blind round 7: the boss bar covered the Keeper standing under it, see-through or not): a lone bar
## whose boss has stood under it BAR_FLIP_S (and isn't under the other band) moves to the other band in a quick slide,
## at most once per BAR_FLIP_CD (the D6 bar that followed the Keeper north and south of Wick flipped too often).
const BAR_FLIP_S: float = 0.4
const BAR_FLIP_CD: float = 2.0
func _tick_bar_band(be: Dictionary, delta: float, single: bool) -> void:
	if single and bool(be.get("flips", false)):
		be["flip_cd"] = maxf(0.0, float(be.get("flip_cd", 0.0)) - delta)
		be["under_t"] = (float(be.get("under_t", 0.0)) + delta) if bool(be.get("under", false)) else 0.0
		if float(be["under_t"]) >= BAR_FLIP_S and float(be["flip_cd"]) <= 0.0 and not bool(be.get("under_o", false)):
			be["top"] = not bool(be.get("top", false)); be["under_t"] = 0.0; be["flip_cd"] = BAR_FLIP_CD; be["under"] = false
	var ty: float = (26.0 + LxView.hud_top()) if bool(be.get("top", false)) else (148.0 + LxView.hud_bottom()) # wide look: at the real edges
	be["bar_y"] = ty if LxHudFx.flash_reduced() else move_toward(float(be.get("bar_y", ty)), ty, delta * 900.0)

func _sync_player_ember() -> void:
	if Lx.state == null or not Lx.state.has_move("sunflare"): return
	_ember_max = maxf(1.0, Lx.state.get_effective_ember_max())
	if Lx.player != null and Lx.player.has_method("get_ember"):
		_ember_val = clampf(float(Lx.player.call("get_ember")), 0.0, _ember_max)

func _draw() -> void:
	if Lx.state == null: return
	LxHudFx.sync_reticle_visibility(self)
	var vis: Dictionary = LxSold.current().get_hud_visibility()
	var show_hearts: bool = bool(vis.get("show_hearts", true))
	var show_minimap: bool = bool(vis.get("show_minimap", true)) and not LxSkyFinale.running()
	var show_ember: bool = bool(vis.get("show_ember", true)) and not LxFists.active() and not LxSuperLantern.is_enabled()
	var notice_col: Color = _notice_color()
	var notice_r: Rect2 = _compute_notice_rect() if notice_col.a > 0.0 else Rect2()
	var hl := Vector2(LxView.hud_left(), LxView.hud_top()) # wide mode / wide look: corner groups at the real (safe) screen edges
	var hr := Vector2(LxView.hud_right(), LxView.hud_top())
	var hlb := Vector2(LxView.hud_left(), LxView.hud_bottom()) # bottom corners (the same as hl / hr unless the wide look)
	var hrb := Vector2(LxView.hud_right(), LxView.hud_bottom())
	draw_set_transform(hl)
	if show_hearts: _draw_hearts(Vector2(5.0, 5.0)); _juice.draw_hearts(self, Vector2(5.0, 5.0))
	LxHudOverlays.draw_temper_mark(self, Vector2(5.0, 5.0), clampi(Lx.state.max_hearts, 4, 12), show_hearts)
	draw_set_transform(Vector2.ZERO)
	var in_dng: bool = Lx.world != null and Lx.world.get("is_dungeon") == true
	var cer: bool = LxHudFx.hides_hud() # letterboxed scenes and ceremonies: no map, kit or meters (D6: not a small count card)
	# The Keeper sprite disappears during the clash. Keep the map and move tray off the maw and its hold prompt.
	if LxSkyFinale.running() and LxSkyFinale.current.stage == "clash": cer = true
	var show_beacon: bool = not _boss_active and not in_dng and Lx.state.island_id > 0 and _notice_text.is_empty() and not cer
	draw_set_transform(Vector2(0.0, LxView.hud_top()))
	if show_beacon: _draw_beacon_gauge(160.0, 2.0); _juice.draw_beacons(self, 160.0, 2.0)
	if bool(_challenge.get("active", false)):
		LxHudOverlays.draw_challenge_timer(self, _challenge, _blink_t, 16.0 if (show_beacon or notice_r.has_area()) else 4.0)
	draw_set_transform(hr)
	var keys_shown: bool = _draw_shards_and_keys(Vector2(315.0, 5.0))
	if keys_shown: _juice.draw_keys(self, Vector2(315.0, 5.0))
	draw_set_transform(hlb)
	if not cer: _draw_moves_tray(Vector2(5.0, 158.0)); _juice.draw_moves(self, Vector2(5.0, 158.0))
	if not _boss_active: _draw_zip_cue(Vector2(5.0, 146.0))
	draw_set_transform(hr)
	var mm_o := Vector2(263.0, 22.0 if keys_shown else 16.0) # D11 item 5: the map steps aside off a world text (r9's plaques)
	if show_minimap and Lx.world != null and not _boss_active and not cer and LxHudPrompt.clear_of(Rect2(hr + mm_o - Vector2(2.0, 2.0), Vector2(56.0, 42.0))):
		var mg: String = LxStrings.sanitize(Lx.input.get_glyph("lx_map"), 6) if Lx.input != null else "-"
		var mw: float = float(LxPixelFont.width(LxStrings.fmt("HUD_MAP_HINT", [mg if not mg.is_empty() else "-"]), 1))
		draw_rect(Rect2(mm_o.x + 50.0 - mw, mm_o.y + 30.0, mw + 4.0, 9.0), Color(LxPalette.PAL["void"] as Color, 0.72))
		LxMinimap.draw_minimap(self, mm_o, _blink_t)
	draw_set_transform(hrb)
	if show_ember and not cer and Lx.state.has_move("sunflare"): _draw_ember_meter(Vector2(246.0, 166.0))
	draw_set_transform(Vector2.ZERO)
	if _boss_active: _draw_boss_bar()
	var prompt_r: Rect2 = LxHudPrompt.draw(self, notice_r, _prompt_a, _boss_active, _boss_yard)
	LxHudFx.draw_cues(self, _cues, prompt_r, notice_r)
	if notice_r.has_area(): _draw_notice(notice_r, notice_col)
	LxHudFx.draw_indicators(self, _blink_t, _boss_active, _boss_phase)
	ceremony.draw(self)
	if show_hearts and bool(ceremony.boss_intro.get("active", false)): # the name card's letterbox hid the first heart row
		draw_set_transform(hl); _draw_hearts(Vector2(5.0, 5.0)); draw_set_transform(Vector2.ZERO) # (blind review: the second row read as stray)

func _draw_hearts(origin: Vector2) -> void: # D4M: bigger hearts (luxel/ui/hud_hearts.gd)
	var max_h: int = clampi(Lx.state.max_hearts, 4, 12); var cur_h: float = clampf(Lx.state.hearts, 0.0, float(max_h))
	var fred: bool = LxHudFx.flash_reduced()
	var shake: float = 0.0 # a lost heart shakes the row for 0.24 s (1 px, every other frame)
	if _heart_loss_t > 0.0 and not fred: shake = 1.0 if int(_heart_loss_t * 40.0) % 2 == 0 else -1.0
	var last: bool = cur_h > 0.0 and cur_h <= 1.0
	var breath: bool = last and (fred or fmod(_blink_t, 1.6) < 0.8) # the last heart breathes slowly
	var void_c: Color = LxPalette.PAL["void"] as Color
	for i: int in range(max_h):
		var lift: float = maxf(_juice.heart_settle(i), 1.0 if (_heart_pop_t > 0.0 and _heart_loss_t <= 0.0 and i == maxi(0, ceili(cur_h) - 1)) else 0.0)
		var pos: Vector2 = LxHudHearts.slot_pos(origin, i) + Vector2(shake, -lift)
		var fill_amt: float = cur_h - float(i)
		var rim: Color = (LxPalette.PAL["rose"] as Color) if (breath and i == 0) else void_c
		LxHudHearts.draw_heart(self, pos, 1.0 if fill_amt >= 0.75 else (0.5 if fill_amt >= 0.25 else 0.0), rim)
	LxHudOverlays.draw_heart_extras(self, origin, max_h, _blink_t)
	if last and (fred or sin(_blink_t * 3.0) > -0.5):
		var lh_x: float = origin.x + LxHudHearts.row_w(max_h) + 3.0
		var has_top_extra: bool = Lx.state.half_lanterns > 0 or (Lx.state.get_upgrade_rank("spare_wick") > 0 and Lx.state.is_spare_wick_allowed())
		var lh_y: float = origin.y + (9.0 if has_top_extra else 1.0)
		LxPixelFont.draw_left(self, LxStrings.text("HUD_LAST_HEART"), Vector2(lh_x, lh_y), LxPalette.PAL["coral"], 1)


func _draw_beacon_gauge(cx: float, y: float) -> void:
	LxHudOverlays.draw_beacon_gauge(self, cx, y, Lx.state.island_id, _count_island_beacons(Lx.state.island_id), LANTERN_FRAME)

func _draw_shards_and_keys(top_right: Vector2) -> bool:
	var shard_str: String = LxStrings.fmt("HUD_SHARDS_FMT", [_shard_ctr.value()])
	var tw: float = float(LxPixelFont.width(shard_str, 1))
	var icon_x: float = top_right.x - tw - 8.0
	var _shard_pop_t: float = _shard_ctr.pop_t
	var y: float = top_right.y - (1.0 if _shard_pop_t > 0.0 else 0.0)
	var shard_dim: bool = _shard_ctr.idle_t > 4.0 and _shard_pop_t <= 0.0 and _shard_ctr.jack_t <= 0.0
	draw_rect(Rect2(icon_x - 2.0, y - 2.0, tw + 12.0, 9.0), Color(LxPalette.PAL["void"] as Color, 0.45 if shard_dim else 0.72))
	_shard_ctr.draw_extras(self, Rect2(icon_x - 2.0, y - 2.0, tw + 12.0, 9.0))
	draw_rect(Rect2(icon_x, y - 1.0, 5.0, 7.0), LxPalette.PAL["night"])
	draw_rect(Rect2(icon_x + 2.0, y, 1.0, 5.0), LxPalette.PAL["cream"] if _shard_pop_t > 0.0 else (LxPalette.PAL["apricot"] if shard_dim else LxPalette.PAL["gold"]))
	draw_rect(Rect2(icon_x + 1.0, y + 1.0, 3.0, 3.0), LxPalette.PAL["apricot"] if shard_dim else LxPalette.PAL["gold"])
	draw_rect(Rect2(icon_x + 2.0, y + 1.0, 1.0, 2.0), LxPalette.PAL["stone"] if shard_dim else LxPalette.PAL["cream"])
	LxPixelFont.draw_right(self, shard_str, top_right.x, y, LxPalette.PAL["cream"] if _shard_pop_t > 0.0 else (LxPalette.PAL["stone"] if shard_dim else LxPalette.PAL["gold"]), 1)
	if Lx.state.region_id != "overworld" or not Lx.state.room_id.is_empty():
		var dung_id: String = Lx.packs.dungeon_of(Lx.state.island_id, Lx.state.region_id) if Lx.packs != null else ""
		if dung_id.is_empty(): dung_id = str(Lx.get_island_data(Lx.state.island_id).get("dungeon_id", ""))
		if not dung_id.is_empty():
			return LxHudOverlays.draw_dungeon_keys(self, top_right, Lx.state.get_key_count(dung_id, "wick_key"), Lx.state.get_key_count(dung_id, "keepers_flame"))
	return false


## The wick-key count shown in this place, or -1 when no key counter is drawn (HUD juice watches it rise).
func _juice_keys() -> int:
	if Lx.state.region_id == "overworld" and Lx.state.room_id.is_empty(): return -1
	var dung_id: String = Lx.packs.dungeon_of(Lx.state.island_id, Lx.state.region_id) if Lx.packs != null else ""
	if dung_id.is_empty(): dung_id = str(Lx.get_island_data(Lx.state.island_id).get("dungeon_id", ""))
	return Lx.state.get_key_count(dung_id, "wick_key") if not dung_id.is_empty() else -1

func _draw_moves_tray(origin: Vector2) -> void:
	if LxFists.active() or _has_lantern():
		LxHudOverlays.draw_moves_tray(self, origin, MOVE_COLORS, _blink_t, _ember_val, _ember_max, _moves_idle_t > 5.0 and not _boss_active)

func _draw_zip_cue(origin: Vector2) -> void:
	if Lx.state != null and bool(Lx.state.story_flags.get("tut_zip_done", false)): return
	LxHudOverlays.draw_zip_cue(self, _zip_cue_origin(origin), _zip_cue_alpha)

## D6 (blind round 4, item 6): the ZIP! plate sits beside the parked lantern, where the eye already is, on the side away
## from Wick, until the first zip; the corner spot is the fallback when the lantern is off screen.
func _zip_cue_origin(fallback: Vector2) -> Vector2:
	if Lx.player == null or not is_instance_valid(Lx.player): return fallback
	var lo: Variant = Lx.player.get("lantern")
	if not (lo is Object) or not ((lo as Object).get("pos") is Vector2): return fallback
	var lsp: Vector2 = _world_to_screen((lo as Object).get("pos") as Vector2)
	var lo_x: float = -LxView.ui_pad(); var vw: float = LxView.BASE_W + LxView.ui_pad() # the centred UI layer's span
	var lo_y: float = -LxView.ui_pad_y(); var vh: float = LxView.BASE_H + LxView.ui_pad_y() # the wide look's taller span
	if lsp.x < lo_x + 6.0 or lsp.x > vw - 6.0 or lsp.y < lo_y + 10.0 or lsp.y > vh - 8.0: return fallback
	var wsp: Vector2 = _world_to_screen((Lx.player as Node2D).global_position) if Lx.player is Node2D else lsp
	var w: float = 44.0 # the plate's width with a LMB keycap; clamped below so it never leaves the screen
	var right: bool = wsp.x <= lsp.x # away from Wick
	var x: float = lsp.x + 9.0 if right else lsp.x - 9.0 - w
	if x + w > vw - 2.0: x = lsp.x - 9.0 - w
	if x < lo_x + 2.0: x = lsp.x + 9.0
	var at := Vector2(roundf(clampf(x, lo_x + 2.0, vw - w - 2.0)), roundf(clampf(lsp.y - 10.0, lo_y + 16.0, vh - 20.0)))
	return at - Vector2(LxView.hud_left(), LxView.hud_bottom()) # drawn under the bottom-left corner shift

func _draw_move_icon(move_id: String, at: Vector2, col: Color, dimmed: bool = false) -> void:
	LxHudOverlays.draw_move_icon(self, move_id, at, col, dimmed)

func _draw_ember_meter(at: Vector2) -> void:
	LxHudOverlays.draw_ember_meter(self, at, _ember_val, _ember_max, _blink_t, not _boss_active)

func _draw_boss_bar() -> void:
	if _boss_entries.is_empty():
		LxBossHud.draw_boss_bars(self, [{"id": _boss_name_key, "name_key": _boss_name_key, "hp": _boss_hp, "max_hp": _boss_max_hp, "trail_hp": _boss_trail_hp, "phase": _boss_phase}], _blink_t)
	else:
		LxBossHud.draw_boss_bars(self, _boss_entries, _blink_t)

## The touch USE button shows only while an interact prompt is drawn (luxel/ui/touch_controls.gd). The prompt itself:
## luxel/ui/hud_prompt.gd (LxHudPrompt, D11 UXBUGS split).
var touch_prompt: bool = false

func _notice_color() -> Color:
	if _notice_text.is_empty(): return Color(0.0, 0.0, 0.0, 0.0)
	var p: float = minf(_notice_t / 0.18, (_notice_dur - _notice_t) / 0.30)
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	return LxPalette.fade_step(maxf(p, 0.52) if _notice_t < 0.2 else p, LxBiomePalette.key(isl, "border"))

func _compute_notice_rect() -> Rect2:
	var w: float = float(LxPixelFont.width(_notice_text, 1)) + 30.0
	return Rect2(roundf(160.0 - w * 0.5), 3.0 + LxView.hud_top(), w, 11.0)

func _draw_notice(rect: Rect2, col: Color) -> void:
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	var ny: float = rect.position.y
	LxPixelFont.draw_panel(self, rect, "night", LxBiomePalette.key(isl, "border"), "void")
	LxHudFx.draw_biome_crest(self, isl, Vector2(rect.position.x + 7.0, ny + 5.0), col, LxPalette.PAL["cream"] as Color)
	LxHudFx.draw_biome_crest(self, isl, Vector2(rect.end.x - 8.0, ny + 5.0), col, LxPalette.PAL["cream"] as Color)
	LxPixelFont.draw_centered(self, _notice_text, 160.0, ny + 3.0, col, 1, Color(0.0, 0.0, 0.0, 0.0))


func _world_to_screen(world_pos: Vector2) -> Vector2:
	return LxView.world_to_ui(self, world_pos) # classic: world - camera + (160, 90); the UI scale: the real screen point

func _count_island_beacons(island_id: int) -> int:
	var p1: String = "isl%d_" % island_id; var p2: String = "%d:" % island_id
	var p3: String = "beacon_%d_" % island_id; var p4: String = "beacon_isl%d_" % island_id
	var count: int = 0
	for bid: String in Lx.state.lit_beacons:
		if bid.begins_with(p1) or bid.begins_with(p2) or bid.begins_with(p3) or bid.begins_with(p4) or (island_id == 1 and bid in ["beacon_orchard", "beacon_observatory", "beacon_bridge"]):
			count += 1
	return mini(count, 3)

static func _has_lantern() -> bool:
	if LxFists.active(): return false
	if Lx.state == null: return true
	if Lx.state.has_method("has_lantern"): return bool(Lx.state.call("has_lantern"))
	if bool(Lx.state.story_flags.get("lantern_picked_up", false)): return true
	if Lx.world != null and Lx.world.has_method("find_interactable"): return Lx.world.call("find_interactable", "lantern_pickup_1") == null
	return true

static func _prop_bool(obj: Object, prop: String) -> bool:
	var v: Variant = obj.get(prop)
	return v is bool and bool(v)
