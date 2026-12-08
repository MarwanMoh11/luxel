class_name LxHudJuice
extends RefCounted
## HUD juice (D4B_E1, 2026-12-04): every counter on the HUD answers a change the way the shard counter does (D3_S1):
## a short pop or settle on the thing that changed and a note on the D harmonic minor scale (LxUiJuice, UI bus, under
## the pickup sounds). Hearts: a gained heart fills with a cream rim and a rising spark, notes climb with the heart's
## place; a lost heart drops out of its slot as two halves (no sound: the hurt sound is the world's). A new heart slot
## (max hearts up) rings gold. Moves tray: a newly learned move's slot is found by a dotted ring closing on it, four
## sparks and an arpeggio, once its ceremony is over. Beacon gauge: the brazier that caught flares up (rising embers).
## Keys: a glint rises off the key count. No flash longer than 0.06 s, nothing blinks, flash reduction respected.

const P: Dictionary = LxPalette.PAL
const THREAT_R: float = 120.0 # D10 HUDFLOW: a foe this near Wick in its tell or strike makes the prompts step back


## D10 HUDFLOW (round 6 B #1, C #5, C #10: E: HANG LANTERN / LMB ZIP! sat over live wind-ups and impacts): true while a
## foe near Wick is winding up or striking (a boss counts a little further out). Recoveries and rounds don't count.
static func threat_live() -> bool:
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("get_enemies") or not (Lx.player is Node2D) or not is_instance_valid(Lx.player):
		return false
	var wp: Vector2 = (Lx.player as Node2D).global_position
	for e_v: Variant in Lx.world.call("get_enemies"):
		if not is_instance_valid(e_v) or not (e_v is LxEnemyBrain):
			continue
		var e: LxEnemyBrain = e_v as LxEnemyBrain
		var boss: bool = e.is_boss or not e.boss_id.is_empty()
		if not e.is_alive() or e.global_position.distance_to(wp) > THREAT_R * (1.4 if boss else 1.0):
			continue
		if e.state == LxEnemyBrain.State.TELL or e.state == LxEnemyBrain.State.COMMIT:
			return true
		if e is LxBossBase and (e as LxBossBase).boss_state in [LxBossBase.BossState.TELL, LxBossBase.BossState.COMMIT]:
			return true
	return false
const UiJuice := preload("res://luxel/ui/ui_juice.gd")
const CueFx := preload("res://luxel/ui/cue_fx.gd")
const GAIN_S: float = 0.45
const LOSS_S: float = 0.5
const MOVE_S: float = 0.9
const BEACON_S: float = 0.9
const KEY_S: float = 0.6

var _hearts: float = -1.0
var _max_h: int = -1
var _heart_fx: Array[Dictionary] = [] # {i, kind: "gain"|"loss"|"slot", t}
var _moves: Array[String] = []
var _moves_ready: bool = false
var _move_pending: Array[String] = []
var _move_fx: Dictionary = {} # move id -> t left
var _beacons: int = -1
var _beacon_isl: int = -1
var _beacon_fx: Dictionary = {} # index -> t left
var _keys: int = -1
var _key_fx: float = 0.0
var _clock: float = 0.0
var _wj: Object = null # the LxWorldJuice we listen to (its key / ember flyers land on our counters)


func reset() -> void:
	_hearts = -1.0; _max_h = -1; _heart_fx.clear(); _moves.clear(); _moves_ready = false; _move_pending.clear()
	_move_fx.clear(); _beacons = -1; _beacon_isl = -1; _beacon_fx.clear(); _keys = -1; _key_fx = 0.0


## Called from LxHud._tick_hud with the HUD's beacon count and key count for this place (-1 = none shown).
func tick(delta: float, beacons: int, keys: int, ceremony_on: bool) -> void:
	_clock += delta
	if Lx.state == null: return
	_hook_world_juice()
	_tick_hearts(delta)
	LxBossDeathBeat.tick_hud(delta) # D11 HITLAND: a boss's death beat runs on the HUD's clock too (cards wait on it)
	_tick_moves(delta, ceremony_on)
	var isl: int = Lx.state.island_id
	if isl != _beacon_isl: _beacon_isl = isl; _beacons = beacons
	if beacons > _beacons and _beacons >= 0:
		for i: int in range(_beacons, mini(beacons, 3)):
			_beacon_fx[i] = BEACON_S
			UiJuice.arp("shard_gem", [i * 2, i * 2 + 2, i * 2 + 4], 0.08, 0.35, -1.0) # after the world's own beacon sound
	_beacons = beacons
	for k: Variant in _beacon_fx.keys():
		_beacon_fx[k] = float(_beacon_fx[k]) - delta
		if float(_beacon_fx[k]) <= 0.0: _beacon_fx.erase(k)
	if keys > _keys and _keys >= 0:
		_key_fx = KEY_S
		UiJuice.arp("shard_tick", [4, 7], 0.07, 0.12, -2.0)
	_keys = keys
	_key_fx = maxf(0.0, _key_fx - delta)


## D4B coordinator: a world key / ember flyer (LxWorldJuice, E4) pops its counter on arrival (the flyer plays the chime).
func _hook_world_juice() -> void:
	var wj: LxWorldJuice = LxWorldJuice.instance()
	if wj == null or wj == _wj: return
	_wj = wj
	if not wj.reward_landed.is_connected(_on_reward_landed): wj.reward_landed.connect(_on_reward_landed)


func _on_reward_landed(what: String) -> void:
	if what == "key": _key_fx = KEY_S
	elif what == "ember" and _max_h > 0: _heart_fx.append({"i": _max_h - 1, "kind": "slot", "t": GAIN_S * 1.6})


func _tick_hearts(delta: float) -> void:
	var cur: float = Lx.state.hearts
	var mx: int = clampi(Lx.state.max_hearts, 4, 12)
	if _hearts < 0.0:
		_hearts = cur; _max_h = mx; return
	if mx > _max_h:
		for i: int in range(_max_h, mx):
			_heart_fx.append({"i": i, "kind": "slot", "t": GAIN_S * 1.6})
		UiJuice.arp("shard_crystal", [0, 2, 4, 7], 0.07, 0.0, -2.0)
	_max_h = mx
	if cur > _hearts + 0.01:
		var first: int = floori(_hearts + 0.25)
		var last: int = ceili(cur - 0.25)
		var n: int = 0
		for i: int in range(first, mini(last, mx)):
			_heart_fx.append({"i": i, "kind": "gain", "t": GAIN_S + 0.05 * float(n)})
			UiJuice.note("shard_gem", 2 + i, 0.05 * float(n), -3.0) # each refilled heart a step higher
			n += 1
	elif cur < _hearts - 0.01:
		for i: int in range(maxi(0, ceili(cur - 0.25)), mini(ceili(_hearts - 0.25), mx)):
			_heart_fx.append({"i": i, "kind": "loss", "t": LOSS_S})
	_hearts = cur
	var kept: Array[Dictionary] = []
	for f: Dictionary in _heart_fx:
		f["t"] = float(f["t"]) - delta
		if float(f["t"]) > 0.0: kept.append(f)
	_heart_fx = kept


func _tick_moves(delta: float, ceremony_on: bool) -> void:
	if Lx.data_moves.is_empty(): return
	var now: Array[String] = []
	for item: Variant in (Lx.data_moves.get("order", []) as Array):
		if LxHudOverlays.tray_shows(str(item)): now.append(str(item)) # D7: the slot lights when the tray shows it
	if not _moves_ready:
		_moves = now; _moves_ready = true; return
	for m: String in now:
		if not (m in _moves) and not (m in _move_pending): _move_pending.append(m)
	_moves = now
	if not ceremony_on and not _move_pending.is_empty(): # the slot lights after the reward card, not under it
		var m0: String = _move_pending.pop_front()
		_move_fx[m0] = MOVE_S
		UiJuice.arp("shard_crystal", [0, 2, 4, 7, 9], 0.06, 0.0, -1.0)
	for k: Variant in _move_fx.keys():
		_move_fx[k] = float(_move_fx[k]) - delta
		if float(_move_fx[k]) <= 0.0: _move_fx.erase(k)


func heart_settle(i: int) -> float: # px the heart in slot i rises this frame (a gained heart lifts, then settles)
	for f: Dictionary in _heart_fx:
		if int(f["i"]) == i and str(f["kind"]) != "loss":
			return 1.0 if float(f["t"]) > GAIN_S * 0.5 else 0.0
	return 0.0


## Hearts row (drawn in the HUD's left-corner transform, after the hearts).
func draw_hearts(ci: CanvasItem, origin: Vector2) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	for f: Dictionary in _heart_fx:
		var i: int = int(f["i"])
		var pos: Vector2 = LxHudHearts.slot_pos(origin, i) # D4M: the bigger hearts' slots (hud_hearts.gd)
		var t: float = float(f["t"])
		match str(f["kind"]):
			"gain", "slot":
				var dur: float = GAIN_S * (1.6 if str(f["kind"]) == "slot" else 1.0)
				var u: float = 1.0 - clampf(t / dur, 0.0, 1.0)
				var rim: Color = (P["gold"] if str(f["kind"]) == "slot" else P["cream"]) as Color
				if u < 0.12 and not fred: # the cream rim, one short frame-run (<= 0.06 s)
					for r: Rect2 in LxHudHearts.outline_rects(): ci.draw_rect(Rect2(pos + r.position, r.size), rim)
				var sp: Vector2 = (pos + Vector2(3.0, -1.0 - roundf(u * 6.0))).round() # a spark rises off it
				ci.draw_rect(Rect2(sp, Vector2.ONE), Color(rim, 1.0 - u))
				if str(f["kind"]) == "slot":
					CueFx.ring(ci, pos + Vector2(4.0, 3.0), 4.0 + u * 6.0, rim, 1.0 - u)
			"loss":
				if LxHitLand.enabled(): # D11 HITLAND: the heart breaks out of its slot (as it does over Wick)
					LxWickHurtBeat.draw_heart_break(ci, pos, LOSS_S - t, fred, LOSS_S); continue
				var u2: float = 1.0 - clampf(t / LOSS_S, 0.0, 1.0)
				var flash: bool = u2 < 0.14 and not fred # the hit: a cream heart for ~0.07 s before it breaks
				if flash:
					for r: Rect2 in LxHudHearts.fill_rects(): ci.draw_rect(Rect2(pos + r.position, r.size), P["cream"] as Color)
				var dy: float = roundf(u2 * u2 * 8.0)
				var dx: float = roundf(u2 * 3.0)
				var a: float = 1.0 - u2
				for r: Rect2 in (LxHudHearts.fill_rects() if not flash else [] as Array[Rect2]): # two halves fall apart
					for half: int in 2:
						var x0: float = r.position.x if half == 0 else maxf(r.position.x, 4.0)
						var x1: float = minf(r.end.x, 4.0) if half == 0 else r.end.x
						if x1 <= x0: continue
						var off := Vector2(-dx if half == 0 else dx, dy + (0.0 if half == 0 else 1.0))
						ci.draw_rect(Rect2(pos + Vector2(x0, r.position.y) + off, Vector2(x1 - x0, 1.0)), Color(P["coral"] as Color, a * 0.85))


## Moves tray (left-corner transform, after the tray): the new move's slot found by a closing dotted ring.
func draw_moves(ci: CanvasItem, origin: Vector2) -> void:
	if _move_fx.is_empty(): return
	for mid: Variant in _move_fx.keys():
		var idx: int = _moves.find(str(mid))
		if idx < 0: continue
		var u: float = 1.0 - clampf(float(_move_fx[mid]) / MOVE_S, 0.0, 1.0)
		var c: Vector2 = origin + Vector2(float(idx) * 21.0 + 7.5, 6.5)
		var col: Color = P["gold"] as Color
		CueFx.ring(ci, c, lerpf(18.0, 9.0, minf(1.0, u * 1.6)), col, 1.0 - u * 0.6)
		for k: int in 4: # four sparks out from the corners as the ring lands
			if u < 0.45: continue
			var d: Vector2 = Vector2(1.0 if k % 2 == 0 else -1.0, 1.0 if k < 2 else -1.0)
			var sp: Vector2 = (c + d * (8.0 + (u - 0.45) * 14.0)).round()
			ci.draw_rect(Rect2(sp, Vector2.ONE), Color(P["cream"] as Color, 1.0 - u))
		if u > 0.4 and u < 0.47 and not LxHudFx.flash_reduced(): # the slot's rim catches once
			ci.draw_rect(Rect2(origin + Vector2(float(idx) * 21.0, -1.0), Vector2(15.0, 1.0)), P["cream"] as Color)


## Beacon gauge (screen space, gauge centred at cx): embers rise off the brazier that caught.
func draw_beacons(ci: CanvasItem, cx: float, y: float) -> void:
	if _beacon_fx.is_empty(): return
	var x: float = roundf(cx - 13.5)
	for k: Variant in _beacon_fx.keys():
		var i: int = int(k)
		var u: float = 1.0 - clampf(float(_beacon_fx[k]) / BEACON_S, 0.0, 1.0)
		var b := Vector2(x + 4.0 + float(i) * 7.0 + 2.0, roundf(y) + 2.0)
		for e: int in 3:
			var eu: float = clampf(u * 1.4 - float(e) * 0.15, 0.0, 1.0)
			if eu <= 0.0 or eu >= 1.0: continue
			var ep := Vector2(b.x + float(e - 1) * 2.0 + roundf(sin(eu * 6.0 + float(e)) * 1.0), b.y + 10.0 + roundf(eu * 8.0))
			ci.draw_rect(Rect2(ep, Vector2.ONE), Color((P["gold"] if e != 1 else P["cream"]) as Color, 1.0 - eu))
		if u < 0.07 and not LxHudFx.flash_reduced():
			ci.draw_rect(Rect2(b + Vector2(-3.0, -1.0), Vector2(7.0, 1.0)), P["cream"] as Color)


## Key counter (right-corner transform): a glint rises off the key count.
func draw_keys(ci: CanvasItem, top_right: Vector2) -> void:
	if _key_fx <= 0.0: return
	var u: float = 1.0 - _key_fx / KEY_S
	var gx: Vector2 = Vector2(top_right.x + 2.0, top_right.y + 9.0 - roundf(u * 4.0))
	ci.draw_rect(Rect2(gx, Vector2.ONE), Color(P["cream"] as Color, 1.0 - u))
	ci.draw_rect(Rect2(gx + Vector2(-1.0, 1.0), Vector2(3.0, 1.0)), Color(P["gold"] as Color, (1.0 - u) * 0.6))
