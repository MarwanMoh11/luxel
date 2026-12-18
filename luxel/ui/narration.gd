class_name LxNarration
extends Node2D
## 16 px void letterbox bars, bottom narration lines with palette-stepped fades,
## and one-line key-glyph prompts (SWARM_SPEC 2.5, 3.4, STORY.md 0).

const BAR_HEIGHT: float = 16.0
const FADE_SECS: float = 0.3
const VIEW_RECT := Rect2(0.0, 0.0, 320.0, 180.0)
const STYLE_COLORS: Dictionary = {
	"title": "gold",
	"warning": "coral",
	"ominous": "ice",
	"narration": "cream",
}
const PROMPT_ACTIONS: Dictionary = {
	"PROMPT_AIM_SHOOT": "lx_fire",
	"PROMPT_DASH": "lx_dash",
	"PROMPT_THROW": "lx_throw",
	"PROMPT_ZIP": "lx_fire",
	"PROMPT_BEAM": "lx_beam",
	"PROMPT_WINGS": "lx_dash",
	"PROMPT_LENS": "lx_lens",
	"PROMPT_SUNFLARE": "lx_sunflare",
	"PROMPT_IGNITE": "lx_interact",
	"HUD_ZIP_CUE": "lx_fire",
	"HUD_MAP_HINT": "lx_map",
}

var _bar: float = 0.0
var _bar_from: float = 0.0
var _bar_to: float = 0.0
var _bar_t: float = 0.0
var _bar_dur: float = 0.4

var _slots: Dictionary = {} # slot_name -> {lines, colour, y, scale, t, secs}
var _prompt_text: String = ""
var _prompt_t: float = 0.0
var _prompt_dur: float = 0.0
var _bound: bool = false
var _bound_events: Object = null
var _sim_tick_frame: int = -1
var _queue: Array[Dictionary] = [] # D4M: lines waiting for a held clue to be read
var _calm_t: float = 9.0 # D6: seconds since a foe near Wick was last fighting him (pickup titles wait for calm)
const PICKUP_CALM_S: float = 1.2


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bind_events()


func _exit_tree() -> void:
	if is_instance_valid(_bound_events):
		if _bound_events.narration_requested.is_connected(_on_narration_requested):
			_bound_events.narration_requested.disconnect(_on_narration_requested)
		if _bound_events.prompt_requested.is_connected(_on_prompt_requested):
			_bound_events.prompt_requested.disconnect(_on_prompt_requested)
	_bound = false
	_bound_events = null


func bind_events() -> void:
	if _bound or Lx.events == null:
		return
	_bound = true
	_bound_events = Lx.events
	if not Lx.events.narration_requested.is_connected(_on_narration_requested):
		Lx.events.narration_requested.connect(_on_narration_requested)
	if not Lx.events.prompt_requested.is_connected(_on_prompt_requested):
		Lx.events.prompt_requested.connect(_on_prompt_requested)


func set_letterbox(on: bool, secs: float = 0.4) -> void:
	_bar_from = _bar
	_bar_to = 1.0 if on else 0.0
	_bar_t = 0.0
	_bar_dur = maxf(secs, 0.0)
	if _bar_dur <= 0.0:
		_bar = _bar_to
	queue_redraw()


func is_letterbox_on() -> bool:
	return _bar_to > 0.5


func say_id(
	string_id: String,
	style: String = "cream",
	secs: float = 3.5,
	y: float = -1.0,
	scale: int = 1,
	slot: String = "main",
	action_id: String = ""
) -> void:
	var line: String = LxStrings.text(string_id)
	if line.find("%s") >= 0:
		var act: String = action_id if not action_id.is_empty() else str(PROMPT_ACTIONS.get(string_id, "lx_interact"))
		var glyph: String = LxStrings.sanitize(Lx.input.get_glyph(act), 12) if Lx.input != null else "-"
		if glyph.is_empty():
			glyph = "-"
		line = LxStrings.fmt(string_id, [glyph])
	say_lines(PackedStringArray([line]), style, secs, y, scale, slot)


func say_lines(
	lines: PackedStringArray,
	style: String = "cream",
	secs: float = 3.5,
	y: float = -1.0,
	scale: int = 1,
	slot: String = "main"
) -> void:
	var mapped: String = str(STYLE_COLORS.get(style, style))
	var col: String = mapped if LxPalette.is_valid_color(mapped) else "cream"
	_slots[slot] = {
		"lines": lines,
		"colour": col,
		"y": y,
		"scale": clampi(scale, 1, 5),
		"t": 0.0,
		"secs": maxf(secs, FADE_SECS * 2.0 + 0.1),
		"slot": slot,
	}
	queue_redraw()


func show_prompt(string_id: String, action_id: String = "", secs: float = 4.0) -> void:
	if string_id.is_empty():
		clear_prompt()
		return
	var raw: String = LxStrings.text(string_id)
	var eff_act: String = action_id
	if eff_act.is_empty() and raw.find("%s") >= 0:
		eff_act = str(PROMPT_ACTIONS.get(string_id, "lx_interact"))
	if eff_act.is_empty():
		_prompt_text = raw
	else:
		var glyph: String = "-"
		if Lx.input != null:
			glyph = LxStrings.sanitize(Lx.input.get_glyph(eff_act), 12)
		if raw.find("%s") >= 0:
			_prompt_text = LxStrings.fmt(string_id, [glyph])
		else:
			_prompt_text = LxStrings.fmt("HUD_KEY_PROMPT_FMT", [glyph, raw])
	_prompt_t = 0.0
	_prompt_dur = maxf(secs, FADE_SECS * 2.0 + 0.2)
	queue_redraw()


func clear_prompt() -> void:
	_prompt_text = ""
	_prompt_t = 0.0
	_prompt_dur = 0.0
	queue_redraw()


func is_saying(slot: String = "main") -> bool:
	return _slots.has(slot)


## D6 POLISH (Codex r2: "the card still temporarily hides the minimap and ability icons"): a collectible's small count
## card (LOST MOTH 2/4, EMBER PIECE 3/8) is a title, but not a ceremony: the HUD keeps its map, kit and meters under it.
func is_saying_ceremony_title() -> bool:
	if not _slots.has("title"):
		return false
	return str((_slots["title"] as Dictionary).get("id", "")) not in SMALL_CARDS


const SMALL_CARDS: PackedStringArray = ["MOTH_CAUGHT", "CUE_EMBER_FOUND"]


func has_active_prompt() -> bool:
	return not _prompt_text.is_empty()


func unsay(slot: String = "main") -> void:
	_slots.erase(slot)
	queue_redraw()


func clear_overworld_caption() -> void:
	if is_letterbox_on() or not _slots.has("main"):
		return
	_slots.erase("main")
	queue_redraw()


func clear_transient() -> void:
	if is_letterbox_on():
		return
	_slots.erase("title")
	_slots.erase("main")
	_slots.erase("story")
	_queue.clear()
	clear_prompt()
	queue_redraw()


func clear_all() -> void:
	_slots.clear()
	_queue.clear()
	clear_prompt()
	queue_redraw()


## A boss's own name (BOSS_*, MINIBOSS_*, ISL<n>_BOSS_*): the room's entry used to title it over the live arena.
static func is_boss_name_id(string_id: String) -> bool:
	return string_id.begins_with("BOSS_") or string_id.begins_with("MINIBOSS_") or (string_id.begins_with("ISL") and string_id.substr(4, 6) == "_BOSS_")


static func _is_zone_or_chapter_id(string_id: String) -> bool:
	if string_id.begins_with("ZONE_") or string_id.begins_with("DUNGEON_"):
		return true
	return string_id.begins_with("CH") and string_id.ends_with("_TITLE")


func _on_narration_requested(string_id: String, style: String, duration: float) -> void:
	if LxRewardCard.claims(string_id): return # D10 HUDFLOW: a key pickup is named on its card instead (luxel/ui/reward_card.gd)
	if style == "title" and is_boss_name_id(string_id): return # D10 HUDFLOW (GAP #9): a boss's name sits in its bar, never over the arena
	var counted: String = LxCollectCount.counted(string_id) # D4M item 9: LOST MOTH 2/4, EMBER PIECE 3/8
	var resolved: String = counted if not counted.is_empty() else LxStrings.text(string_id)
	var hud: Node = Lx.ui.get("hud") as Node if (Lx.ui != null and Lx.ui.get("hud") != null) else null
	var cur_notice: String = str(hud.get("_notice_text")) if hud != null else ""
	if _is_zone_or_chapter_id(string_id):
		if hud != null and hud.has_method("show_notice") and cur_notice != resolved:
			hud.call("show_notice", string_id, duration)
		return
	if not cur_notice.is_empty() and resolved == cur_notice:
		return
	if (style == "title" or style == "narration") and _is_duplicate_boss_title(hud, string_id, resolved):
		return
	var slot_name: String = "title" if (style == "title" or style == "warning") else "main"
	var eff_dur: float = minf(duration, 2.6) if (slot_name == "main" and style == "narration" and not is_letterbox_on()) else duration
	# D4M (blind round 2, items 5-6): a clue or a lore line the player stopped to read keeps its reading time (it was cut
	# to 2.6 s), the same line asked again while it shows is not popped twice, and a title that would land on an unread
	# clue waits for it (KEY FOUND! used to replace the r3 clue after about 1.5 s).
	var held: bool = _is_read_line(string_id)
	if held:
		eff_dur = maxf(duration, read_secs(resolved))
	if _showing_text(slot_name, resolved):
		var cur: Dictionary = _slots[slot_name] as Dictionary
		cur["secs"] = maxf(float(cur["secs"]), float(cur["t"]) + eff_dur)
		return
	# D6 (blind round 4, item 6): an optional find (a Lost Moth) never interrupts a fight; its title waits for calm.
	if _waits_for_calm(string_id) and not is_letterbox_on() and fight_near():
		for q: Dictionary in _queue:
			if str(q.get("id", "")) == string_id:
				return
		_queue.append({"id": string_id, "style": style, "dur": eff_dur, "slot": slot_name, "held": held, "text": counted, "calm": true})
		return
	if not is_letterbox_on() and _blocked_by_unread(slot_name):
		for q: Dictionary in _queue:
			if str(q.get("id", "")) == string_id:
				return
		_queue.append({"id": string_id, "style": style, "dur": eff_dur, "slot": slot_name, "held": held, "text": counted})
		return
	if slot_name == "title": _requeue_cut_title()
	_say_now(string_id, style, eff_dur, slot_name, held, counted)


## D7 BUGS4 (blind round 5: the boss-death banner overwrote HALF LANTERN FOUND! after 0.2 s): a title cut short by a new
## one goes back in the queue and shows after it, with what was left of its time (at least TITLE_RESUME_S).
const TITLE_RESUME_S: float = 1.8
func _requeue_cut_title() -> void:
	if not _slots.has("title"): return
	var cur: Dictionary = _slots["title"] as Dictionary
	var left: float = float(cur.get("secs", 0.0)) - float(cur.get("t", 0.0))
	var cid: String = str(cur.get("id", ""))
	if left < 0.8 or cid.is_empty(): return
	for q: Dictionary in _queue:
		if str(q.get("id", "")) == cid: return
	var lines: PackedStringArray = cur.get("lines", PackedStringArray()) as PackedStringArray
	_queue.push_front({"id": cid, "style": str(cur.get("colour", "gold")), "dur": maxf(TITLE_RESUME_S, left), "slot": "title",
		"held": false, "text": lines[0] if lines.size() == 1 else "", "after_title": true})


## Lines the player reads on purpose (a case, a clue, a plaque): they keep a reading time and hold the next title back.
static func _is_read_line(string_id: String) -> bool:
	return string_id.find("_CLUE_") >= 0 or string_id.find("_LORE_") >= 0 or string_id.begins_with("LORE_")


## Seconds to read a line in the 3x5 font: 1.4 s plus 0.075 s a letter (a 36-letter clue gets about 4 s).
static func read_secs(text: String) -> float:
	return clampf(1.4 + 0.075 * float(text.length()), 2.6, 6.5)


func _say_now(string_id: String, style: String, secs: float, slot_name: String, held: bool, text: String = "") -> void:
	if text.is_empty():
		say_id(string_id, style, secs, -1.0, 1, slot_name)
	else:
		say_lines(PackedStringArray([text]), style, secs, -1.0, 1, slot_name)
	if held and _slots.has(slot_name):
		(_slots[slot_name] as Dictionary)["held"] = true
	if _slots.has(slot_name):
		(_slots[slot_name] as Dictionary)["id"] = string_id


func _showing_text(slot_name: String, text: String) -> bool:
	if not _slots.has(slot_name):
		return false
	var lines: PackedStringArray = (_slots[slot_name] as Dictionary).get("lines", PackedStringArray()) as PackedStringArray
	return lines.size() == 1 and lines[0] == text


## A held (clue / lore) line still on screen blocks a new line in its own slot and a title over it.
func _blocked_by_unread(slot_name: String) -> bool:
	if _slots.has("main") and bool((_slots["main"] as Dictionary).get("held", false)):
		return slot_name == "main" or slot_name == "title"
	return false


func _flush_queue() -> void:
	var i: int = 0
	while i < _queue.size():
		var q: Dictionary = _queue[i]
		if bool(q.get("after_title", false)) and _slots.has("title"):
			i += 1; continue # a cut title waits for the title slot; lines for other slots may pass it
		if i > 0 and str(q.get("slot", "main")) == "title":
			return # a queued title never jumps the cut one
		if _blocked_by_unread(str(q.get("slot", "main"))):
			return
		if bool(q.get("calm", false)) and _calm_t < PICKUP_CALM_S:
			return
		_queue.remove_at(i)
		_say_now(str(q["id"]), str(q["style"]), float(q["dur"]), str(q["slot"]), bool(q.get("held", false)), str(q.get("text", "")))


static func _waits_for_calm(string_id: String) -> bool:
	return string_id == "MOTH_CAUGHT"


## Any live foe within a screen of Wick that is fighting him (noticing, closing in, waiting its turn, telling, striking
## or recovering); a foe on its round, walking home or held in a stagger is not (same test as the foyer bell board).
static func fight_near() -> bool:
	if Lx.world == null or not Lx.world.has_method("get_enemies") or not (Lx.player is Node2D) or not is_instance_valid(Lx.player):
		return false
	var wp: Vector2 = (Lx.player as Node2D).global_position
	for e_v: Variant in Lx.world.call("get_enemies"):
		if not is_instance_valid(e_v) or not (e_v is LxEnemyBrain):
			continue
		var e: LxEnemyBrain = e_v as LxEnemyBrain
		if not e.is_alive() or not e.visible or e.global_position.distance_to(wp) > 230.0:
			continue
		if e.state in [LxEnemyBrain.State.NOTICE, LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN,
				LxEnemyBrain.State.TELL, LxEnemyBrain.State.COMMIT, LxEnemyBrain.State.RECOVER]:
			return true
	return false


func queued_count() -> int:
	return _queue.size()


static func _is_duplicate_boss_title(hud: Node, string_id: String, resolved: String) -> bool:
	var has_boss: bool = (hud != null and hud.get("_boss_active") == true) or (Lx.world != null and LxBossHud.region_has_live_boss(Lx.world))
	if not has_boss:
		return false
	if string_id.begins_with("BOSS_") or string_id.begins_with("MINIBOSS_"):
		return true
	if hud == null:
		return false
	var entries_v: Variant = hud.get("_boss_entries")
	if entries_v is Array:
		for be_v: Variant in (entries_v as Array):
			if be_v is Dictionary:
				var rk: String = LxBossHud.resolve_name_key(str((be_v as Dictionary).get("name_key", "")))
				if not rk.is_empty() and LxStrings.text(rk) == resolved:
					return true
	var nk: String = str(hud.get("_boss_name_key"))
	return not nk.is_empty() and LxStrings.text(LxBossHud.resolve_name_key(nk)) == resolved


func _on_prompt_requested(string_id: String, action_id: String, duration: float) -> void:
	show_prompt(string_id, action_id, duration)


func tick_sim(delta: float) -> void:
	_sim_tick_frame = Engine.get_process_frames()
	_tick_narration(delta)


var _was_modal_paused: bool = false


func _process(delta: float) -> void:
	if _sim_tick_frame == Engine.get_process_frames():
		return
	_tick_narration(delta)


func _tick_narration(delta: float) -> void:
	var dirty: bool = false
	if _bar != _bar_to:
		_bar_t += delta
		_bar = lerpf(_bar_from, _bar_to, clampf(_bar_t / _bar_dur, 0.0, 1.0)) if _bar_dur > 0.0 else _bar_to
		dirty = true
	var modal_paused: bool = (
		not is_letterbox_on()
		and Lx.ui != null
		and Lx.ui.has_method("is_modal_open")
		and bool(Lx.ui.call("is_modal_open"))
	)
	if modal_paused != _was_modal_paused:
		# Repaint on the modal edge so a prompt never stays frozen behind (or after) a menu.
		_was_modal_paused = modal_paused
		dirty = true
	if not modal_paused:
		if not _slots.is_empty():
			for key: Variant in _slots.keys():
				var slot_name: String = str(key)
				var entry: Dictionary = _slots[slot_name] as Dictionary
				entry["t"] = float(entry["t"]) + delta
				if float(entry["t"]) >= float(entry["secs"]):
					_slots.erase(slot_name)
				dirty = true
		if not _queue.is_empty():
			_calm_t = 0.0 if fight_near() else _calm_t + delta
			_flush_queue()
		if not _prompt_text.is_empty():
			_prompt_t += delta
			if _prompt_t >= _prompt_dur:
				_prompt_text = ""
			dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	var sr: Rect2 = _screen_rect()
	if _bar > 0.0:
		var top_y: float = lerpf(sr.position.y, sr.position.y + BAR_HEIGHT, _bar) # the bars at the real edges (wide look)
		var bot_y: float = lerpf(sr.end.y, sr.end.y - BAR_HEIGHT, _bar)
		draw_rect(Rect2(sr.position.x, sr.position.y, sr.size.x, top_y - sr.position.y).abs(), LxPalette.PAL["void"])
		draw_rect(Rect2(sr.position.x, bot_y, sr.size.x, sr.end.y - bot_y).abs(), LxPalette.PAL["void"])
		if _bar > 0.5:
			var isl_lb: int = Lx.state.island_id if Lx.state != null else 1
			var trim_c: Color = Color(LxBiomePalette.col(isl_lb, "dark"), 0.72)
			draw_rect(Rect2(sr.position.x, roundf(top_y - 1.0), sr.size.x, 1.0), trim_c)
			draw_rect(Rect2(sr.position.x, roundf(bot_y), sr.size.x, 1.0), trim_c)

	if not is_letterbox_on() and Lx.ui != null and Lx.ui.has_method("is_modal_open") and bool(Lx.ui.call("is_modal_open")):
		return

	for val: Variant in _slots.values():
		_draw_slot(val as Dictionary)

	if not _prompt_text.is_empty():
		_draw_prompt()


func _draw_slot(s: Dictionary) -> void:
	var t: float = float(s["t"])
	var secs: float = float(s["secs"])
	var p: float = minf(t, secs - t) / FADE_SECS
	var col: Color = LxPalette.fade_step(p, str(s["colour"]))
	if col.a <= 0.0:
		return
	var lines: PackedStringArray = s["lines"] as PackedStringArray
	var sc: int = int(s["scale"])
	var y: float = float(s["y"])
	var slot_name: String = str(s.get("slot", "main"))
	var gap: float = 7.0 * float(sc)
	if y < 0.0:
		if is_letterbox_on():
			y = 166.0 if lines.size() == 1 else 165.0
			if LxView.look: y += _screen_rect().end.y - LxView.BASE_H # in the real bottom bar (the wide look's UI view)
		else:
			var many_moves: bool = _unlocked_move_count() >= 4
			var boss_bar: bool = _is_boss_bar_active()
			var base_y: float = (118.0 if has_active_prompt() else 122.0) if boss_bar else ((129.0 if has_active_prompt() else 132.0) if many_moves else 146.0)
			if slot_name == "title":
				base_y -= 13.0 if _slots.has("main") else 2.0
			y = base_y - gap * float(lines.size() - 1)
			if LxView.look: y += LxView.hud_bottom() # over the bottom HUD row where it really is (round 2 UI.md)
		var rc: LxRewardCard = LxRewardCard.live() # D11 UXBUGS: a line never crosses an open reward card; it sits just above it
		if rc != null and rc.is_active() and not is_letterbox_on():
			var ct: float = float(rc.current().get("y", LxRewardCard.Y))
			if y + gap * float(lines.size()) + 2.0 > ct and y - 2.0 < ct + LxRewardCard.H: y = ct - 4.0 - gap * float(lines.size())
	var no_motion: bool = LxHudFx.flash_reduced()
	if not is_letterbox_on() and not no_motion and t < 0.22:
		var ep: float = 1.0 - clampf(t / 0.22, 0.0, 1.0)
		y += roundf(2.0 * ep * ep)
	if not is_letterbox_on() and not lines.is_empty():
		var max_w: float = 0.0
		for ln: String in lines:
			max_w = maxf(max_w, float(LxPixelFont.width(ln, sc)))
		var is_title: bool = slot_name == "title"
		var isl: int = Lx.state.island_id if Lx.state != null else 1
		var pad_x: float = 14.0 if is_title else 6.0
		var box_h: float = gap * float(lines.size()) + 4.0
		var col_key: String = str(s.get("colour", "cream"))
		var border_k: String = "coral" if col_key == "coral" else (LxBiomePalette.key(isl, "border") if is_title else "dusk")
		var rect := Rect2(roundf(160.0 - max_w * 0.5 - pad_x), roundf(y - 3.0), roundf(max_w + pad_x * 2.0), roundf(box_h))
		LxPixelFont.draw_panel(self, rect, "night", border_k, "void")
		if is_title:
			var fin_c: Color = LxPalette.PAL["coral"] if col_key == "coral" else LxBiomePalette.col(isl, "glow")
			var hi_c: Color = LxPalette.PAL["cream"] as Color
			var cy_t: float = roundf(rect.position.y + rect.size.y * 0.5)
			LxHudFx.draw_biome_crest(self, isl, Vector2(rect.position.x + 7.0, cy_t), fin_c, hi_c)
			LxHudFx.draw_biome_crest(self, isl, Vector2(rect.end.x - 8.0, cy_t), fin_c, hi_c)
	for i: int in range(lines.size()):
		LxPixelFont.draw_centered(self, lines[i], 160.0, y + gap * float(i), col, sc)


func _draw_prompt() -> void:
	var p: float = minf(_prompt_t, _prompt_dur - _prompt_t) / FADE_SECS
	var col: Color = LxPalette.fade_step(p, "cream")
	if col.a <= 0.0:
		return
	var tw: float = float(LxPixelFont.width(_prompt_text, 1))
	var box_w: float = tw + 12.0
	var box_h: float = 11.0
	var lift_prompt: bool = is_letterbox_on() or _unlocked_move_count() >= 4
	var y: float = 145.0 if lift_prompt else 164.0
	var no_motion: bool = LxHudFx.flash_reduced()
	if not no_motion and _prompt_t < 0.20:
		var pp: float = 1.0 - clampf(_prompt_t / 0.20, 0.0, 1.0)
		y += roundf(2.0 * pp * pp)
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	var rect := Rect2(roundf(160.0 - box_w * 0.5), y, box_w, box_h)
	LxPixelFont.draw_panel(self, rect, "dusk", LxBiomePalette.key(isl, "border"), "night")
	var pin_c: Color = LxPalette.fade_step(p, LxBiomePalette.key(isl, "hi"))
	for cp: Vector2 in [
		Vector2(rect.position.x + 1.0, rect.position.y + 1.0), Vector2(rect.end.x - 2.0, rect.position.y + 1.0),
		Vector2(rect.position.x + 1.0, rect.end.y - 2.0), Vector2(rect.end.x - 2.0, rect.end.y - 2.0),
	]:
		draw_rect(Rect2(cp, Vector2.ONE), pin_c)
	LxPixelFont.draw_centered(self, _prompt_text, 160.0, y + 3.0, col, 1)


func _is_boss_bar_active() -> bool:
	if Lx.ui != null and Lx.ui.get("hud") != null:
		var hud: Node = Lx.ui.get("hud") as Node
		if hud != null and hud.get("_boss_active") == true and hud.get("_boss_bar_top") != true: # a top-band bar leaves the bottom free
			return true
	return false


func _unlocked_move_count() -> int:
	if Lx.state == null:
		return 0
	var count: int = 0
	for v: Variant in Lx.state.unlocked_moves.values():
		if bool(v):
			count += 1
	return count


func _screen_rect() -> Rect2:
	var disp: Node = get_node_or_null("/root/Display")
	if disp != null and disp.has_method("screen_rect"):
		return disp.call("screen_rect") as Rect2
	return LxView.screen_rect(self) if LxView.centred() else VIEW_RECT
