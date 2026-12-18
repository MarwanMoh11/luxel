class_name LxMgRelay
extends LxToy
## The clean relay of the Manor gardens (1:manor_gardens): the only way into the Manor. An invisible controller.
## - A garden bell (mg_bell) rung counts while nobody has caught Wick since the relay began: its tassel lights, a gold
##   spark runs from the bell to the Manor's door and the Coral Hem arch lights that bell's rune; the bell board at the
##   top of the screen (four bells and the door's lock) fills in. There is no pedestal and no timer.
## - Caught (a butler's "?" fills: mg_butler): he whistles, the world holds, every counted bell goes dark, the board's
##   bells drain in coral and the door's lock rattles shut, the arch's runes gutter; then the staff show Wick out: a
##   fade, and he stands at the gate he came in by, the butlers back at the start of their rounds. Wick is not hurt.
## - All bells counted: the arch opens for good (flag manor_portico_open + door_mg_manor), the first time 45 shards and
##   the Manor clue (trial_relay_rewarded, clue_manor_relay, trial_relay_medal 1), and the staff go off duty.
## - Butlers answer bells through butler_heard(): a bell's slots (its props `watch`) are handed out in order.
## Props: bells [ids], butlers [ids], arch_id, door_id, shards.
## Leaving the room forgets an unfinished relay (persist false): the butlers start their rounds again on the next visit.

const OPEN_FLAG: String = "manor_portico_open"
const ALARM_S: float = 1.2
const FADE_OUT_S: float = 0.35
const BLACK_S: float = 0.3
const FADE_IN_S: float = 0.35
const MOTE_S: float = 1.0
const CALL_MOTE_MIN: float = 120.0 # a bell calling a butler at least this far away shows its spark to him

var bell_ids: Array[String] = []
var butler_ids: Array[String] = []
var counted: Dictionary = {}
var won: bool = false
var whistles: int = 0
var entry: Vector2 = Vector2.INF
var last_catch: String = ""                  # who caught Wick where (for the checks' traces)

var _phase: int = 0
var _phase_t: float = 0.0
var _holding: bool = false
var _drain_t: float = 0.0
var _connected_region: Node = null
var _motes: Array[Dictionary] = []
var _hud_layer: CanvasLayer = null
var _hud: Node2D = null
var _fx_layer: CanvasLayer = null
var _fx: Node2D = null
var _fade: ColorRect = null
var _chain: LxMgBellChain = null
var _last_bid: String = ""
## From this catch on, the bells already rung stay counted when Wick is shown out (Marwan, 2026-12-18: the gardens were
## too hard for people to reach the rest of the game). The first catches still void the relay, so the clean run is the
## puzzle; a player stuck on it keeps their progress.
const MERCY_AFTER: int = 3
## A bell with prop `dismiss` {butler, post, look}: once it is counted that butler leaves his round for the post (the
## gate bell sends the porter out of the court, so the doorbell can be reached; Marwan, 2026-12-18: "he is blocking
## everything"). Undone when a catch voids the relay.
var _dismissed: Dictionary = {}   ## butler id -> [route_pts, route_wait, route_looks] (his own round, to restore)


func _toy_setup() -> void:
	kind = "mg_relay"
	size = Vector2(8.0, 8.0)
	radius = 4.0
	persist = false
	visible = true
	bell_ids.assign(_str_list(props.get("bells", [])))
	butler_ids.assign(_str_list(props.get("butlers", [])))
	counted.clear()
	won = Lx.state != null and bool(Lx.state.story_flags.get(OPEN_FLAG, false))
	entry = Vector2.INF
	_phase = 0
	_bind_region()
	_ensure_layers()


func _ensure_layers() -> void:
	if _hud_layer == null:
		_hud_layer = CanvasLayer.new()
		_hud_layer.name = "MgBellBoard"
		_hud_layer.layer = 9
		add_child(_hud_layer)
		_fade = ColorRect.new()
		_fade.color = Color(PAL["void"] as Color, 0.0)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		_hud_layer.add_child(_fade)
		_hud = Node2D.new()
		_hud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_hud_layer.add_child(_hud)
		_hud.draw.connect(_draw_board)
	if _fx_layer == null:
		_fx_layer = CanvasLayer.new()
		_fx_layer.name = "GazeOverlayRelay"
		_fx_layer.layer = 6
		_fx_layer.follow_viewport_enabled = true
		add_child(_fx_layer)
		_fx = Node2D.new()
		_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_fx_layer.add_child(_fx)
		_fx.draw.connect(_draw_motes)


static func _str_list(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is Array:
		for x: Variant in (v as Array):
			out.append(str(x))
	return out


func _exit_tree() -> void:
	_release_hold()
	if _connected_region != null and is_instance_valid(_connected_region) \
			and _connected_region.is_connected("room_notified", _on_room_notified):
		_connected_region.disconnect("room_notified", _on_room_notified)
	_connected_region = null


func _bind_region() -> void:
	if region != null and is_instance_valid(region) and region != _connected_region and region.has_signal("room_notified"):
		if not region.is_connected("room_notified", _on_room_notified):
			region.connect("room_notified", _on_room_notified)
		_connected_region = region


func is_solid() -> bool:
	return false


func get_interact_prompt() -> String:
	return ""


## The arch's API (mn_coral_arch): a relay is running once a bell counts.
func is_running() -> bool:
	return not won and not counted.is_empty()


func is_rung(bell_id: String) -> bool:
	return counted.has(bell_id)


func is_showing_out() -> bool:
	return _phase != 0


func nudge() -> void:
	pass


func _find(id_s: String) -> Node:
	if region != null and is_instance_valid(region) and region.has_method("find_interactable"):
		var v: Variant = region.call("find_interactable", id_s)
		if v is Node and is_instance_valid(v):
			return v as Node
	return null


func butlers() -> Array[LxMgButler]:
	var out: Array[LxMgButler] = []
	for bid: String in butler_ids:
		var b: Node = _find(bid)
		if b is LxMgButler and (b as LxMgButler).active:
			out.append(b as LxMgButler)
	return out


func any_butler_sees(p: Vector2) -> bool:
	for b: LxMgButler in butlers():
		if b.sees_point(p):
			return true
	return false


func _on_room_notified(event_name: String, data: Dictionary) -> void:
	if event_name == "foe_noise":
		_heard_noise(data)
		return
	if event_name != "bell_rung" or won or _phase != 0:
		return
	var bid: String = str(data.get("id", ""))
	if not bell_ids.has(bid) or counted.has(bid):
		return
	counted[bid] = true
	var bell: Node = _find(bid)
	_dismiss_for(bell)
	if bell is LxMgBell:
		(bell as LxMgBell).set_counted(true)
		LxWorldJuice.progress((bell as LxMgBell).pos)   # D4B E4: each counted bell climbs the relay's run of notes
		var arch: Node = _find(str(props.get("arch_id", "arch_mg_manor")))
		if arch is Node2D:
			_motes.append({"a": (bell as LxMgBell).pos + Vector2(0.0, -6.0), "b": (arch as LxToy).pos + Vector2(0.0, -20.0), "t": 0.0})
	if counted.size() >= bell_ids.size():
		_last_bid = bid
		_win()


## A garden foe's thump (the thornhog crashing into a hedge, its death squeal; room event `foe_noise`): every butler
## on duty within its reach and in line with it (hedges and walls stop it) comes to look where it was. Seen there =
## caught, as ever. The foe draws its reach as a dashed ring, so the rule can be read.
func _heard_noise(data: Dictionary) -> void:
	if won or _phase != 0 or not (data.get("pos") is Vector2):
		return
	var at: Vector2 = data["pos"] as Vector2
	var r: float = float(data.get("r", 0.0))
	for b: LxMgButler in butlers():
		if not b.is_watching() or b.pos.distance_to(at) > r:
			continue
		if region != null and region.has_method("clear_view") and not bool(region.call("clear_view", at, b.pos)):
			continue
		var a: float = (at - b.pos).angle()
		b.investigate(at + (b.pos - at).limit_length(18.0), a, PackedFloat32Array([a, a + 0.8, a - 0.8]), "noise")


func butler_heard(butler: LxMgButler, bell_id: String) -> void:
	var bell: Node = _find(bell_id)
	if won or _phase != 0 or not (bell is LxMgBell) or not bell_ids.has(bell_id):
		return
	var mb: LxMgBell = bell as LxMgBell
	var slots: Array[Vector2] = mb.watch_slots()
	var taken: Dictionary = {}
	for other: LxMgButler in butlers():
		if other != butler and other.post_bell == bell_id:
			taken[other.target] = true
	var slot: Vector2 = slots[slots.size() - 1]
	if butler.post_bell == bell_id and slots.has(butler.target):
		slot = butler.target
	else:
		for s: Vector2 in slots:
			if not taken.has(s):
				slot = s
				break
	if butler.post_bell != bell_id and butler.pos.distance_to(mb.pos) > CALL_MOTE_MIN:
		# A far butler answers (the walk bell's song down at the court gate): a spark runs from the bell to him, so
		# the song is seen to reach someone off past the hedges before he comes into view.
		_motes.append({"a": mb.pos + Vector2(0.0, -6.0), "b": butler.pos + Vector2(0.0, -14.0), "t": 0.0})
	butler.investigate(slot, mb.watch_facing(slot), mb.search_looks(), bell_id)


## A butler is sure: the relay is void and Wick is shown out.
func caught(butler: LxMgButler, at: Vector2) -> void:
	if won or _phase != 0:
		return
	whistles += 1
	last_catch = "%s at %s (wick %s)" % [butler.id, str(butler.pos.round()), str(at.round())]
	for b: LxMgButler in butlers():
		if b != butler:
			b.sus = 0.0
	butler.alert_at(at)
	if whistles < MERCY_AFTER:
		if not counted.is_empty():
			_emit_sfx("denied")
		for bid: String in counted.keys():
			var bell: Node = _find(bid)
			if bell is LxMgBell:
				(bell as LxMgBell).set_counted(false)
		counted.clear()
		_drain_t = 1.0
		_restore_dismissed()
	_motes.clear()
	var arch: Node = _find(str(props.get("arch_id", "arch_mg_manor")))
	if arch != null and arch.has_method("lock_shut"):
		arch.call("lock_shut")
	if Lx.input != null and Lx.input.has_method("set_cinematic_hold"):
		Lx.input.set_cinematic_hold(true)
		_holding = true
	if Lx.player is LxWick:
		var wk: LxWick = Lx.player as LxWick
		wk.velocity = Vector2.ZERO
		if wk.is_grabbing():
			wk.release_grab(Lx.world)
		if wk.move_dash != null:
			wk.move_dash.cancel()
		if wk.move_throw != null:
			wk.move_throw.cancel_zip()
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.06 if LxHudFx.flash_reduced() else 0.14)
	if region != null and region.has_method("notify"):
		region.call("notify", "mg_spotted", {"by": butler.id, "pos": at})
	_set_phase(1)


## Kept for callers of the old API: being struck or seen is now the butler's own business (his "?").
func spotted(butler: LxMgButler, at: Vector2) -> void:
	caught(butler, at)


func _show_out() -> void:
	var at: Vector2 = entry
	if not at.is_finite() and region != null and region.get("region_data") is Dictionary:
		at = LxMapFormat.to_vec2((region.get("region_data") as Dictionary).get("spawn", null), pos)
	if Lx.player is LxWick:
		var wk: LxWick = Lx.player as LxWick
		wk.global_position = at
		wk.last_pos = at
		wk.velocity = Vector2.ZERO
		wk.knock = Vector2.ZERO
		if wk.lantern != null:
			wk.lantern.reset_to_hand(at)
		wk.queue_redraw()
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("snap_to"):
		Lx.camera.call("snap_to", at)
	for b: LxMgButler in butlers():
		b.reset_to_start()
	LxWorldJuice.failed()   # D4B E4: shown out is a reset, never the solve cadence
	_emit_sfx("door_open")


func _release_hold() -> void:
	if _holding and Lx.input != null and Lx.input.has_method("set_cinematic_hold"):
		Lx.input.set_cinematic_hold(false)
	_holding = false


func _set_phase(p: int) -> void:
	_phase = p
	_phase_t = 0.0


func _set_fade(a: float) -> void:
	if _fade != null:
		_fade.color = Color(PAL["void"] as Color, clampf(a, 0.0, 1.0))


func _win() -> void:
	won = true
	var first: bool = Lx.state != null and not bool(Lx.state.story_flags.get("trial_relay_rewarded", false))
	if Lx.state != null:
		Lx.state.story_flags[OPEN_FLAG] = true
		Lx.state.story_flags["trial_relay_rewarded"] = true
		Lx.state.story_flags["clue_manor_relay"] = true
		if int(Lx.state.story_flags.get("trial_relay_medal", 0)) < 1:
			Lx.state.story_flags["trial_relay_medal"] = 1
		if first:
			Lx.state.add_shards(int(props.get("shards", 45)))
	var arch: Node = _find(str(props.get("arch_id", "arch_mg_manor")))
	if arch != null and arch.has_method("open_portico"):
		arch.call("open_portico", false)
	var door: Node = _find(str(props.get("door_id", "door_mg_manor")))
	if door is LxDoor and not (door as LxDoor).opened:
		(door as LxDoor).on_signal(id, true)
	for b: LxMgButler in butlers():
		b.go_off_duty()
	_start_chain()
	set_powered(true)
	emit_power(true)
	_emit_sfx("shrine_unlock")
	if Lx.events != null:
		Lx.events.save_requested.emit("manor_portico_open")


func _dismiss_for(bell: Node) -> void:
	if not (bell is LxToy) or not ((bell as LxToy).props.get("dismiss") is Dictionary):
		return
	var d: Dictionary = (bell as LxToy).props["dismiss"] as Dictionary
	var b: Node = _find(str(d.get("butler", "")))
	if not (b is LxMgButler) or _dismissed.has((b as LxMgButler).id):
		return
	var mb: LxMgButler = b as LxMgButler
	_dismissed[mb.id] = [mb.route_pts.duplicate(), mb.route_wait.duplicate(), mb.route_looks.duplicate()]
	var post: Vector2 = LxMapFormat.to_vec2(d.get("post", null), mb.pos)
	var looks := PackedFloat32Array()
	for a: Variant in (d.get("look", [0]) as Array):
		looks.append(deg_to_rad(float(a)))
	mb.route_pts.assign([post])
	mb.route_wait.assign([float(d.get("wait", 3.0))])
	mb.route_looks.assign([looks])
	mb.ri = 0


func _restore_dismissed() -> void:
	for bid: Variant in _dismissed.keys():
		var b: Node = _find(str(bid))
		if b is LxMgButler:
			var r: Array = _dismissed[bid] as Array
			(b as LxMgButler).route_pts.assign(r[0])
			(b as LxMgButler).route_wait.assign(r[1])
			(b as LxMgButler).route_looks.assign(r[2])
			(b as LxMgButler).ri = 0
	_dismissed.clear()


## The finish: a chain of light rings every bell from the last one rung, then reaches each butler, who comes apart.
func _start_chain() -> void:
	if _fx_layer == null:
		return
	if _chain == null:
		_chain = LxMgBellChain.new()
		_chain.name = "BellChain"
		_chain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_fx_layer.add_child(_chain)
	var pts: Array[Vector2] = []
	var first: Node = _find(_last_bid)
	if first is LxMgBell:
		pts.append((first as LxMgBell).pos)
	for bid: String in bell_ids:
		var bell: Node = _find(bid)
		if bell is LxMgBell and bid != _last_bid:
			pts.append((bell as LxMgBell).pos)
	_chain.start(pts, butlers())


func tick(dt: float) -> void:
	super.tick(dt)
	_bind_region()
	if not entry.is_finite() and Lx.player != null and is_instance_valid(Lx.player):
		entry = wick_pos()                  # the gate Wick came in by: where the staff show him out to
	if _drain_t > 0.0:
		_drain_t = maxf(0.0, _drain_t - dt)
	for m: Dictionary in _motes:
		m["t"] = float(m["t"]) + dt / MOTE_S
	_motes = _motes.filter(func(m: Dictionary) -> bool: return float(m["t"]) < 1.0)
	if _phase != 0:
		_phase_t += dt
		match _phase:
			1:
				if _phase_t >= ALARM_S:
					_set_phase(2)
			2:
				_set_fade(_phase_t / FADE_OUT_S)
				if _phase_t >= FADE_OUT_S:
					_show_out()
					_set_phase(3)
			3:
				_set_fade(1.0)
				if _phase_t >= BLACK_S:
					_set_phase(4)
			4:
				_set_fade(1.0 - _phase_t / FADE_IN_S)
				if _phase_t >= FADE_IN_S:
					_set_fade(0.0)
					_release_hold()
					_set_phase(0)
	if _hud != null:
		_hud.visible = not won or _phase != 0
		_hud.queue_redraw()
	if _fx != null:
		_fx.queue_redraw()


func _draw() -> void:
	pass


# ---------------------------------------------------------------------------------------------------- drawing
## A gold spark from a counted bell to the Manor's door: the bells belong to the door.
func _draw_motes() -> void:
	for m: Dictionary in _motes:
		var t: float = float(m["t"])
		var a: Vector2 = m["a"]
		var b: Vector2 = m["b"]
		var lift: float = sin(t * PI) * minf(60.0, a.distance_to(b) * 0.25)
		var p: Vector2 = (a.lerp(b, t * t * (3.0 - 2.0 * t)) + Vector2(0.0, -lift)).round()
		for k: int in range(4):
			var tk: float = maxf(0.0, t - 0.03 * float(k + 1))
			var q: Vector2 = (a.lerp(b, tk * tk * (3.0 - 2.0 * tk)) + Vector2(0.0, -sin(tk * PI) * minf(60.0, a.distance_to(b) * 0.25))).round()
			_fx.draw_rect(Rect2(q, Vector2.ONE), Color(PAL["apricot"] as Color, 0.7 - 0.15 * float(k)))
		_fx.draw_rect(Rect2(p - Vector2.ONE, Vector2(3.0, 3.0)), PAL["gold"] as Color)
		_fx.draw_rect(Rect2(p, Vector2.ONE), PAL["cream"] as Color)
	_draw_search_pips()


## D4M (Marwan via the coordinator, the gardens' waiting, option 5): a searching butler shows the looks he has left as
## a row of 2 px pips over his "?", so the wait reads as his routine running out. Gold pips for the looks to come; the
## look he is holding drains to apricot as its time runs out. Above the dark (this layer). Look only: his search
## directions and SEARCH_HOLD are unchanged.
func _draw_search_pips() -> void:
	for b: LxMgButler in butlers():
		if not b.active or b.phase_name() != "search":
			continue
		var looks: PackedFloat32Array = b.get("_looks") as PackedFloat32Array
		var left: int = looks.size() - int(b.get("_look_i"))
		if left <= 0:
			continue
		var hold: float = maxf(0.01, float(b.get("_look_hold")))
		var held: float = clampf(float(b.get("_look_t")) / hold, 0.0, 1.0)
		var w: float = float(left) * 3.0 - 1.0
		var o: Vector2 = (b.pos + Vector2(-w * 0.5, -47.0)).round()
		_fx.draw_rect(Rect2(o - Vector2(1.0, 1.0), Vector2(w + 2.0, 4.0)), Color(PAL["void"] as Color, 0.8))
		for i: int in range(left):
			var q: Vector2 = o + Vector2(float(i) * 3.0, 0.0)
			if i == 0:
				# the look he is holding: its gold drains away, left to right
				_fx.draw_rect(Rect2(q, Vector2(2.0, 2.0)), PAL["apricot"] as Color)
				if held < 0.5:
					_fx.draw_rect(Rect2(q + Vector2(1.0 if held >= 0.25 else 0.0, 0.0), Vector2(1.0 if held >= 0.25 else 2.0, 2.0)), PAL["gold"] as Color)
			else:
				_fx.draw_rect(Rect2(q, Vector2(2.0, 2.0)), PAL["gold"] as Color)


const _BELL: Array[String] = ["..#..", ".###.", ".###.", "#####", "..#.."]
const _LOCK: Array[String] = [".###.", "#...#", "#####", "##.##", "#####"]
const _OPEN: Array[String] = [".###.", "#....", "#####", "##.##", "#####"]


## The bell board: four bells, an arrow, the door's lock. Gold = that bell counts; all four = the lock opens. Caught:
## the bells drain coral and the lock rattles.
func _draw_board() -> void:
	if won and _phase == 0:
		return
	var n: int = bell_ids.size()
	var w: float = float(n) * 8.0 + 16.0
	var x0: float = roundf(160.0 - w * 0.5)
	var y0: float = 17.0 # under the HUD's beacon gauge (top centre, y 2-13): they overlapped at y 3
	var red: bool = LxHudFx.flash_reduced()
	var bp: Rect2 = Rect2(x0 - 3.0, y0 - 2.0, w + 5.0, 16.0) # a dark pill, a 1 px rule on top (the HUD's look: D3_UI.md)
	_hud.draw_rect(Rect2(bp.position + Vector2(1.0, 0.0), bp.size - Vector2(2.0, 0.0)), Color(PAL["void"] as Color, 0.78))
	_hud.draw_rect(Rect2(bp.position + Vector2(0.0, 1.0), bp.size - Vector2(0.0, 2.0)), Color(PAL["void"] as Color, 0.78))
	_hud.draw_rect(Rect2(bp.position + Vector2(2.0, 0.0), Vector2(bp.size.x - 4.0, 1.0)), Color((PAL["coral"] if _drain_t > 0.0 else PAL["dusk"]) as Color, 0.8))
	for i: int in range(n):
		var lit: bool = counted.has(bell_ids[i])
		var col: Color = (PAL["gold"] if lit else PAL["dusk"]) as Color
		if _drain_t > 0.0 and not lit:
			col = PAL["coral"] as Color # drained, steady (was a 4 Hz flicker)
		_glyph(_BELL, Vector2(x0 + float(i) * 8.0, y0), col)
		# D4M: the bell's place under it, the same sign as on its plaque in the garden (gold once it counts)
		var b: Node = _find(bell_ids[i])
		var m: String = str(b.get("mark")) if b != null and b.get("mark") != null else ""
		if not m.is_empty():
			LxMgBell.draw_mark_glyph(_hud, m, Vector2(x0 + float(i) * 8.0, y0 + 7.0), (PAL["gold"] if lit else PAL["stone"]) as Color)
	var ax: float = x0 + float(n) * 8.0
	_hud.draw_rect(Rect2(ax, y0 + 5.0, 3.0, 1.0), PAL["mauve"] as Color)
	_hud.draw_rect(Rect2(ax + 2.0, y0 + 4.0, 1.0, 3.0), PAL["mauve"] as Color)
	var shake: float = 0.0 if (red or _drain_t <= 0.0) else roundf(sin(_drain_t * 18.0) * 1.0) # the lock rattles, slower
	var all_lit: bool = counted.size() >= n
	_glyph(_OPEN if (won or all_lit) else _LOCK, Vector2(ax + 6.0 + shake, y0 + 3.0),
		(PAL["gold"] if (won or all_lit) else (PAL["coral"] if _drain_t > 0.0 else PAL["stone"])) as Color)


func _glyph(rows: Array[String], at: Vector2, col: Color) -> void:
	for y: int in range(rows.size()):
		for x: int in range(rows[y].length()):
			if rows[y][x] == "#":
				_hud.draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), col)
