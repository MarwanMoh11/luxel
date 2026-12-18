class_name LxHudCeremony
extends RefCounted
## Short skippable Boss Intro Cards, Reward Ceremonies, "Previously..." continue icon bar,
## and the soft diegetic "Next Light" mote cue (idle outdoors every 6-8 s, toggleable in Options).

const BOSS_INTRO_DUR: float = 2.0
const REWARD_DUR: float = 1.9
const PREV_DUR: float = 4.6
const IDLE_BEFORE_MOTE_S: float = 1.2
const MOTE_INTERVAL_S: float = 6.8
const MOTE_FLIGHT_S: float = 1.45
## D4M (blind round 2, item 6): a learned move's card names its key (boxed keycap, DEMO_STANDARDS 6) and shows what
## the move does as a looping pictogram, wordless; it stays up a little longer to be read.
const MOVE_CARD_DUR: float = 3.0
const MOVE_ACTIONS: Dictionary = {"bolt": "lx_fire", "dash": "lx_dash", "throw": "lx_throw", "beam": "lx_beam", "wings": "lx_dash", "lens": "lx_lens", "sunflare": "lx_sunflare"}

var boss_intro: Dictionary = {"active": false, "t": 0.0, "dur": BOSS_INTRO_DUR, "name": "", "boss_id": "", "island": 1, "phases": 2}
var reward_card: Dictionary = {"active": false, "t": 0.0, "dur": REWARD_DUR, "icon": "lantern", "title": "", "accent": "gold", "sub_icons": []}
var prev_bar: Dictionary = {"active": false, "t": 0.0, "dur": PREV_DUR, "icons": []}
var named: LxRewardCard = LxRewardCard.new() # D10 HUDFLOW: the named reward cards (luxel/ui/reward_card.gd)

var _idle_s: float = 0.0
var _mote_cd: float = 1.0
var _mote_t: float = -1.0
var _mote_dir: Vector2 = Vector2.ZERO
var _mote_origin: Vector2 = Vector2.ZERO
var _last_player_pos: Vector2 = Vector2.ZERO
var _boss_sheets: Dictionary = {}


func reset() -> void:
	boss_intro["active"] = false
	reward_card["active"] = false
	prev_bar["active"] = false
	named.reset()
	_idle_s = 0.0
	_mote_t = -1.0
	_mote_cd = 1.5


## `boss_sy`: the boss's feet on screen (y, 0..180) when the card opens; -1 = unknown. D6 (blind round 4: "the title
## card covers his wake-up"): the card opens in the band the boss is not in, so its wake-up plays in view.
func trigger_boss_intro(boss_id: String, name_key: String, phase_count: int = 2, boss_sy: float = -1.0) -> void:
	var nm: String = LxFolkData.tr_id(name_key) if LxFolkData.has_str(name_key) else LxStrings.sanitize(boss_id, 22)
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	boss_intro = {
		"active": true, "t": 0.0, "dur": BOSS_INTRO_DUR,
		"name": nm, "boss_id": boss_id, "island": isl, "phases": maxi(1, phase_count),
		"card_y": card_y_for(boss_sy),
	}


## Top of the boss card (46 px tall): below a boss in the upper part of the screen, above one in the lower part
## (clear of the boss bar's name at 138 and the letterbox), centred when the boss is unknown.
static func card_y_for(boss_sy: float) -> float:
	if boss_sy < 0.0:
		return 57.0
	return 90.0 if boss_sy < 100.0 else 24.0


func trigger_reward(icon_id: String, title_id: String, accent_col: String = "gold", sub_icons: Array[String] = [], move_id: String = "") -> void:
	var txt: String = LxFolkData.tr_id(title_id) if LxFolkData.has_str(title_id) else LxStrings.sanitize(title_id, 26)
	var is_move: bool = MOVE_ACTIONS.has(move_id)
	named.close_now() # never two cards at once
	reward_card = {
		"active": true, "t": 0.0, "dur": MOVE_CARD_DUR if is_move else REWARD_DUR, "move": move_id if is_move else "",
		"icon": icon_id, "title": txt,
		"accent": accent_col if LxPalette.is_valid_color(accent_col) else "gold",
		"sub_icons": sub_icons.duplicate(),
	}


func trigger_previously(icons: Array[String]) -> void:
	if icons.is_empty():
		return
	prev_bar = {"active": true, "t": 0.0, "dur": PREV_DUR, "icons": icons.duplicate()}


func trigger_mote_now(dir: Vector2, screen_origin: Vector2) -> void:
	if dir.length_squared() < 0.01:
		return
	_mote_dir = dir.normalized()
	_mote_origin = screen_origin
	_mote_t = 0.0
	_mote_cd = MOTE_INTERVAL_S


func is_ceremony_active() -> bool:
	return bool(boss_intro.get("active", false)) or bool(reward_card.get("active", false)) or named.is_active()


func has_skippable() -> bool:
	return is_ceremony_active() or bool(prev_bar.get("active", false))


func try_skip(event: InputEvent) -> bool:
	if not has_skippable():
		return false
	var is_press: bool = false
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).keycode
		is_press = kc in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE, KEY_E]
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		is_press = (event as InputEventJoypadButton).button_index in [JOY_BUTTON_A, JOY_BUTTON_B]
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		is_press = true
	if not is_press:
		return false
	if named.try_skip():
		return true
	if bool(boss_intro.get("active", false)) and float(boss_intro.get("t", 0.0)) >= 0.25:
		boss_intro["active"] = false
		return true
	if bool(reward_card.get("active", false)) and float(reward_card.get("t", 0.0)) >= 0.22:
		reward_card["active"] = false
		return true
	if bool(prev_bar.get("active", false)) and float(prev_bar.get("t", 0.0)) >= 0.35:
		prev_bar["active"] = false
		return true
	return false


func tick(delta: float, boss_active: bool) -> void:
	named.tick(delta)
	if bool(boss_intro.get("active", false)):
		boss_intro["t"] = float(boss_intro["t"]) + delta
		if float(boss_intro["t"]) >= float(boss_intro["dur"]):
			boss_intro["active"] = false
	if bool(reward_card.get("active", false)):
		reward_card["t"] = float(reward_card["t"]) + delta
		if float(reward_card["t"]) >= float(reward_card["dur"]):
			reward_card["active"] = false
	if bool(prev_bar.get("active", false)):
		prev_bar["t"] = float(prev_bar["t"]) + delta
		if float(prev_bar["t"]) >= float(prev_bar["dur"]):
			prev_bar["active"] = false
	_tick_next_light_mote(delta, boss_active)


func _tick_next_light_mote(delta: float, boss_active: bool) -> void:
	if _mote_t >= 0.0:
		_mote_t += delta
		if _mote_t >= MOTE_FLIGHT_S:
			_mote_t = -1.0
	if boss_active or not LxUiNav.is_next_light_cue_enabled():
		_idle_s = 0.0
		return
	if Lx.player == null or not is_instance_valid(Lx.player) or not (Lx.player is Node2D):
		return
	var ppos: Vector2 = (Lx.player as Node2D).global_position
	if ppos.distance_squared_to(_last_player_pos) > 1.0:
		_last_player_pos = ppos
		_idle_s = 0.0
		return
	_idle_s += delta
	_mote_cd = maxf(0.0, _mote_cd - delta)
	if _idle_s >= IDLE_BEFORE_MOTE_S and _mote_cd <= 0.0 and _mote_t < 0.0:
		var dir: Vector2 = LxUiNav.compute_pin_world_dir()
		if dir.length_squared() > 0.01:
			var sp: Vector2 = (LxView.world_to_ui(Lx.ui.hud if Lx.ui != null else null, ppos) if Lx.camera != null else Vector2(160.0, 90.0))
			trigger_mote_now(dir, sp)


func draw(ci: CanvasItem) -> void:
	_draw_next_light_mote(ci)
	if bool(prev_bar.get("active", false)):
		_draw_previously_bar(ci)
	if bool(reward_card.get("active", false)):
		_draw_reward_ceremony(ci)
	if bool(boss_intro.get("active", false)):
		_draw_boss_intro(ci)
	named.draw(ci)


func _draw_next_light_mote(ci: CanvasItem) -> void:
	if _mote_t < 0.0 or _mote_t >= MOTE_FLIGHT_S:
		return
	var u: float = clampf(_mote_t / MOTE_FLIGHT_S, 0.0, 1.0)
	var fade: float = minf(u / 0.22, (1.0 - u) / 0.30)
	var col: Color = LxPalette.fade_step(fade, "gold")
	if col.a <= 0.0:
		return
	var fr: bool = LxHudFx.flash_reduced()
	var perp := Vector2(-_mote_dir.y, _mote_dir.x)
	var sway: float = 0.0 if fr else sin(u * TAU * 1.5) * 2.5
	var dist: float = lerpf(10.0, 38.0, 1.0 - pow(1.0 - u, 2.0))
	var head: Vector2 = (_mote_origin + _mote_dir * dist + perp * sway).round()
	# Soft trailing dust flecks
	for ti: int in range(1, 4):
		var tu: float = maxf(0.0, u - float(ti) * 0.09)
		var td: float = lerpf(10.0, 38.0, 1.0 - pow(1.0 - tu, 2.0))
		var tsway: float = 0.0 if fr else sin(tu * TAU * 1.5) * 2.5
		var tp: Vector2 = (_mote_origin + _mote_dir * td + perp * tsway).round()
		var tc: Color = LxPalette.fade_step(fade * (1.0 - float(ti) * 0.24), "apricot")
		if tc.a > 0.0:
			ci.draw_rect(Rect2(tp, Vector2.ONE), tc)
	ci.draw_rect(Rect2(head - Vector2.ONE, Vector2(4.0, 4.0)), Color(LxPalette.PAL["void"] as Color, 0.45))
	ci.draw_rect(Rect2(head, Vector2(2.0, 2.0)), col)
	if fade > 0.45:
		ci.draw_rect(Rect2(head, Vector2.ONE), LxPalette.PAL["cream"] as Color)


func _draw_boss_intro(ci: CanvasItem) -> void:
	var t: float = float(boss_intro["t"])
	var dur: float = float(boss_intro["dur"])
	var fade: float = minf(t / 0.22, (dur - t) / 0.30)
	var isl: int = clampi(int(boss_intro.get("island", 1)), 1, 8)
	var pal: Dictionary = LxPalette.PAL
	var bar_h: float = roundf(12.0 * clampf(fade * 1.4, 0.0, 1.0))
	if bar_h > 0.0:
		ci.draw_rect(LxView.edge_band(ci, true, bar_h), pal["void"] as Color) # at the real edges (the wide look)
		ci.draw_rect(LxView.edge_band(ci, false, bar_h), pal["void"] as Color)
	# D4M (blind round 2, item 4): the card opens and closes as a band about its middle and its words go with it, so
	# no empty frame lingers (the name used to fade out 0.3 s before the box).
	var full := Rect2(44.0, float(boss_intro.get("card_y", 57.0)), 232.0, 46.0)
	var card: Rect2 = _band_rect(full, _band_open(t, dur, 0.16, 0.20))
	if card.size.y < 3.0:
		return
	var open: bool = card.size.y >= full.size.y - 0.5
	ci.draw_rect(Rect2(card.position + Vector2(2.0, 2.0), card.size), pal["void"] as Color)
	LxPixelFont.draw_panel(ci, card, "night", LxBiomePalette.key(isl, "border"), "void")
	var glow: Color = LxBiomePalette.col(isl, "glow")
	if open:
		ci.draw_rect(Rect2(card.position.x + 12.0, card.position.y + 4.0, card.size.x - 24.0, 1.0), glow)
		ci.draw_rect(Rect2(card.position.x + 12.0, card.end.y - 4.0, card.size.x - 24.0, 1.0), glow)
		LxHudFx.draw_biome_crest(ci, isl, Vector2(card.position.x + 14.0, card.get_center().y - 2.0), glow, pal["cream"] as Color)
		LxHudFx.draw_biome_crest(ci, isl, Vector2(card.end.x - 15.0, card.get_center().y - 2.0), glow, pal["cream"] as Color)
	var nm: String = str(boss_intro.get("name", ""))
	var sc: int = 2 if nm.length() <= 14 else 1
	var ny: float = full.position.y + (9.0 if sc == 2 else 13.0)
	# The name and its phase pips show and leave together (agy: pips left alone on a closing band read as orphans).
	var pip_y: float = full.position.y + 28.0
	var words: bool = _band_holds(card, ny - 1.0, pip_y + 4.0)
	if words:
		LxPixelFont.draw_centered(ci, nm, 160.0, ny, pal["gold"] as Color, sc)
	# Phase pips under the boss name: void-backed 5x5 diamonds (two flat bars read as a "--" placeholder subtitle).
	var ph: int = clampi(int(boss_intro.get("phases", 2)), 1, 4)
	var px0: float = roundf(160.0 - float(ph * 9 - 4) * 0.5)
	if words:
		for pi: int in range(ph):
			var dc: Vector2 = Vector2(px0 + float(pi * 9) + 2.0, pip_y)
			for row: int in range(-3, 4):
				var hw: int = 3 - absi(row)
				ci.draw_rect(Rect2(dc.x - float(hw), dc.y + float(row), float(hw * 2 + 1), 1.0), pal["void"] as Color)
			for row: int in range(-2, 3):
				var w: int = 2 - absi(row)
				ci.draw_rect(Rect2(dc.x - float(w), dc.y + float(row), float(w * 2 + 1), 1.0), pal["coral"] as Color)
			ci.draw_rect(Rect2(dc.x, dc.y - 1.0, 1.0, 1.0), pal["cream"] as Color)
	if open and t >= 0.30:
		LxPixelFont.draw_right(ci, LxTouchUi.hint("INTRO_SKIP"), card.end.x - 6.0, card.end.y - 10.0, pal["mauve"] as Color, 1)


## How far a card is open (0..1): it opens over `open_s`, holds, and closes over the last `close_s` of its time.
static func _band_open(t: float, dur: float, open_s: float, close_s: float) -> float:
	var u: float = clampf(minf(t / open_s, (dur - t) / close_s), 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)


## The card's rect at that openness: a band about its middle row (whole pixels).
static func _band_rect(full: Rect2, k: float) -> Rect2:
	var h: float = roundf(full.size.y * clampf(k, 0.0, 1.0) * 0.5) * 2.0
	var cy: float = roundf(full.get_center().y)
	return Rect2(full.position.x, cy - h * 0.5, full.size.x, h)


## True while the band's inside (1 px border in) covers rows y0..y1: words show only where the box is.
static func _band_holds(card: Rect2, y0: float, y1: float) -> bool:
	return card.position.y + 2.0 <= y0 and card.end.y - 2.0 >= y1


func _draw_reward_ceremony(ci: CanvasItem) -> void:
	var t: float = float(reward_card["t"])
	var dur: float = float(reward_card["dur"])
	var fade: float = minf(t / 0.18, (dur - t) / 0.28)
	var pal: Dictionary = LxPalette.PAL
	var acc_k: String = str(reward_card.get("accent", "gold"))
	var acc_c: Color = LxPalette.color(acc_k, "gold")
	var title_s: String = str(reward_card.get("title", ""))
	var skip_s: String = LxTouchUi.hint("INTRO_SKIP")
	var skip_w: float = float(LxPixelFont.width(skip_s, 1))
	var min_w: float = maxf(192.0, 20.0 + 2.0 * (skip_w + 28.0))
	var box_w: float = roundf(clampf(maxf(float(LxPixelFont.width(title_s, 1)) + 44.0, min_w), 192.0, 268.0))
	var move_id: String = str(reward_card.get("move", ""))
	var full_box := Rect2(roundf(160.0 - box_w * 0.5), 48.0 if not move_id.is_empty() else 52.0, box_w, 64.0 if not move_id.is_empty() else 40.0)
	# D11 UXBUGS item 2 (blind round 7: a card opening about its middle read as an empty box for a few frames): the card
	# arrives whole, its contents in the first frame, 2 px low and settling; it leaves whole.
	if not LxHudFx.flash_reduced(): full_box.position.y += roundf(2.0 * clampf(1.0 - t / 0.1, 0.0, 1.0))
	ci.draw_rect(Rect2(full_box.position + Vector2(2.0, 2.0), full_box.size), pal["void"] as Color)
	LxPixelFont.draw_panel(ci, full_box, "night", acc_k, "void")
	var box: Rect2 = full_box
	# Crisp 1 px inner corner accents & subtle filigree wings flanking the medallion
	for cp: Vector2 in [
		Vector2(box.position.x + 2.0, box.position.y + 2.0),
		Vector2(box.end.x - 3.0, box.position.y + 2.0),
		Vector2(box.position.x + 2.0, box.end.y - 3.0),
		Vector2(box.end.x - 3.0, box.end.y - 3.0),
	]:
		ci.draw_rect(Rect2(cp, Vector2.ONE), acc_c)
	var fy: float = box.position.y + 13.0
	ci.draw_rect(Rect2(132.0, fy, 10.0, 1.0), pal["dusk"] as Color)
	ci.draw_rect(Rect2(178.0, fy, 10.0, 1.0), pal["dusk"] as Color)
	ci.draw_rect(Rect2(140.0, fy, 2.0, 1.0), acc_c)
	ci.draw_rect(Rect2(178.0, fy, 2.0, 1.0), acc_c)
	# Subtle radial pixel sparks (static when flash_reduced)
	var fr: bool = LxHudFx.flash_reduced()
	for si: int in range(6):
		var ang: float = TAU * float(si) / 6.0 + (0.0 if fr else t * 1.4)
		var sp: Vector2 = (Vector2(160.0, fy) + Vector2(cos(ang) * 14.0, sin(ang) * 7.0)).round()
		ci.draw_rect(Rect2(sp, Vector2.ONE), (pal["cream"] if si % 2 == 0 else acc_c) as Color)
	# Centered 2x icon medallion with crisp rim corner glints
	var ic_box := Rect2(150.0, box.position.y + 4.0, 20.0, 20.0)
	ci.draw_rect(ic_box, pal["void"] as Color)
	ci.draw_rect(ic_box, acc_c, false, 1.0)
	if fade > 0.35:
		var glint_c: Color = pal["cream"] as Color
		for mc: Vector2 in [
			ic_box.position,
			Vector2(ic_box.end.x - 1.0, ic_box.position.y),
			Vector2(ic_box.position.x, ic_box.end.y - 1.0),
			ic_box.end - Vector2.ONE,
		]:
			ci.draw_rect(Rect2(mc, Vector2.ONE), glint_c)
	LxBubble.draw_icon(ci, str(reward_card.get("icon", "lantern")), Vector2(151.0, box.position.y + 5.0), 2.0)
	LxPixelFont.draw_centered(ci, title_s, 160.0, box.position.y + 27.0, acc_c, 1)
	var subs: Array = reward_card.get("sub_icons", []) as Array
	for k: int in range(mini(subs.size(), 3)):
		LxBubble.draw_icon(ci, str(subs[k]), Vector2(box.position.x + 6.0 + float(k * 11), box.position.y + 8.0), 1.0)
	if not move_id.is_empty():
		_draw_move_howto(ci, move_id, Vector2(160.0, box.position.y + 49.0), t, acc_c)
	if t >= 0.25:
		LxPixelFont.draw_right(ci, skip_s, box.end.x - 5.0, box.position.y + 5.0, pal["mauve"] as Color, 1)


## The key and what the move does, wordless: [KEY] then a loop drawn at 2x (agy: 1x was too small to read):
## dash: Wick passes through a coral strike; throw: the lantern arcs out and comes back; bolt: shots into a mark.
func _draw_move_howto(ci: CanvasItem, move_id: String, c: Vector2, t: float, acc: Color) -> void:
	var pal: Dictionary = LxPalette.PAL
	var act: String = str(MOVE_ACTIONS.get(move_id, ""))
	var glyph: String = LxStrings.sanitize(Lx.input.get_glyph(act), 10) if (Lx.input != null and not act.is_empty()) else ""
	var kr: Rect2 = LxCueFx.keycap(ci, Vector2(c.x - 44.0, c.y), glyph, true, 1.0)
	var o := Vector2(roundf(maxf(kr.end.x + 8.0, c.x - 30.0)), roundf(c.y))
	var u: float = fmod(t, 1.2) / 1.2 if not LxHudFx.flash_reduced() else 0.62
	var cream: Color = pal["cream"] as Color
	var px := func(x: float, y: float, w: float, h: float, col: Color) -> void:
		ci.draw_rect(Rect2(o.x + roundf(x) * 2.0, o.y + roundf(y) * 2.0, w * 2.0, h * 2.0), col)
	match move_id:
		"dash", "wings":
			px.call(16.0, -4.0, 6.0, 9.0, pal["coral"] as Color) # the strike Wick passes through
			px.call(17.0, -3.0, 4.0, 7.0, pal["wine"] as Color)
			var hx: float = roundf(lerpf(0.0, 38.0, u))
			for k: int in range(1, 4):
				var ax: float = hx - float(k) * 4.0
				if ax >= 0.0:
					px.call(ax, -1.0, 2.0, 2.0, Color(acc, 1.0 - float(k) * 0.28))
			px.call(hx - 1.0, -2.0, 3.0, 3.0, pal["void"] as Color)
			px.call(hx, -1.0, 2.0, 2.0, cream)
		"throw":
			px.call(0.0, -1.0, 2.0, 3.0, cream) # Wick
			var back: bool = u > 0.6
			var k2: float = (u / 0.6) if not back else (1.0 - (u - 0.6) / 0.4)
			var lx: float = roundf(lerpf(3.0, 36.0, k2))
			var ly: float = roundf(-sin(k2 * PI) * (5.0 if not back else 0.0))
			for dx: int in range(0, 34, 4):
				px.call(4.0 + float(dx), 3.0, 2.0, 1.0, pal["dusk"] as Color)
			px.call(34.0, 2.0, 5.0, 1.0, acc) # where it lands
			px.call(lx - 1.0, ly - 1.0, 3.0, 3.0, pal["void"] as Color)
			px.call(lx, ly, 2.0, 2.0, pal["gold"] as Color)
		"bolt", "beam":
			px.call(0.0, -1.0, 2.0, 3.0, cream)
			for k3: int in range(3):
				px.call(roundf(4.0 + fmod(u * 34.0 + float(k3) * 11.0, 32.0)), 0.0, 3.0, 1.0, pal["gold"] as Color)
			px.call(37.0, -3.0, 1.0, 7.0, pal["coral"] as Color)
			px.call(36.0, 0.0, 3.0, 1.0, pal["coral"] as Color)


func _draw_previously_bar(ci: CanvasItem) -> void:
	var t: float = float(prev_bar["t"])
	var dur: float = float(prev_bar["dur"])
	var fade: float = minf(t / 0.25, (dur - t) / 0.45)
	if fade <= 0.08:
		return
	var icons: Array = prev_bar.get("icons", []) as Array
	if icons.is_empty():
		return
	var lbl: String = LxUiNav.tr_any("HUD_PREVIOUSLY", "SLOT_CONTINUE")
	var lw: float = float(LxPixelFont.width(lbl, 1))
	var strip_w: float = float(icons.size()) * 11.0 + 4.0
	var box_w: float = roundf(lw + strip_w + 18.0)
	var box := Rect2(roundf(160.0 - box_w * 0.5), 31.0, box_w, 16.0)
	LxPixelFont.draw_panel(ci, box, "night", "gold", "void")
	LxPixelFont.draw_left(ci, lbl, box.position + Vector2(6.0, 5.0), LxPalette.fade_step(fade, "gold"), 1)
	var ix: float = roundf(box.position.x + lw + 12.0)
	for i: int in range(icons.size()):
		LxBubble.draw_icon(ci, str(icons[i]), Vector2(ix + float(i * 11), box.position.y + 3.0), 1.0)
