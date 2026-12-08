extends RefCounted
## D4J (Marwan, 2026-12-05, "boss view: edge markers only"): the camera stays locked on Wick, so anything important in
## her fight that is off screen gets a small wordless badge at the screen's edge, pointing at it, in the look of the
## Manor's off-screen puzzle badges (mn_link_cue._draw_edge: a void plate with an accent rim and a glyph, behind a
## pulsing 2 px chevron), so the game has one look for "over there":
##   tear    the braked chain her big move is about to tear (while her tell runs)      rose (danger)    a chain
##   rise    a wax waltzer about to rise (a bulging pool) or just risen               rose (danger)    a wax drop
##   bell    the bell to ring next (the answer: War, Dusk or Dawn)                     the bell's colour a bell
##   reseal  the link her wax bead is running down to seal                             apricot (wax)    a chain
## Sparse: at most MAX_SHOWN at once, the most urgent first; each fades in, and fades out as its target comes on
## screen or its moment ends. Drawing only (ticked and drawn by chandelier_cues.gd).

const PAL: Dictionary = LxPalette.PAL
const Ordeal := preload("res://luxel/bosses/chandelier/chandelier_ordeal.gd")
const Floor := preload("res://luxel/bosses/chandelier/chandelier_floor.gd")
const MAX_SHOWN: int = 2
const FADE_S: float = 0.25
const RISEN_S: float = 1.5 ## a waltzer that just rose keeps its badge this long
const PRIO: Dictionary = {"tear": 0, "rise": 1, "bell": 2, "reseal": 3}

var shown: Array[String] = [] ## QA: the badges wanted on screen now (keys), at most MAX_SHOWN
var _alpha: Dictionary = {} ## key -> 0..1
var _last: Dictionary = {} ## key -> the badge's last wanted entry (so it can fade where it was)
var _risen: Array[Dictionary] = [] ## {p, t}
var _rises_prev: int = 0
var _clock: float = 0.0


func reset() -> void:
	shown.clear(); _alpha.clear(); _last.clear(); _risen.clear(); _rises_prev = 0; _clock = 0.0


## What could want a badge now: [{key, kind, to (world), col}].
func wanted(b: LxChandelierBoss) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not b.engaged or b.boss_state == LxBossBase.BossState.DEATH: return out
	var tc: Dictionary = b.ordeal.tear_chain
	if not tc.is_empty() and not bool(tc.get("cut", false)) and b.boss_state == LxBossBase.BossState.TELL:
		out.append({"key": "tear", "kind": "tear", "to": b.hook_point().lerp(tc["anchor"] as Vector2, 0.55), "col": PAL["rose"]})
	var lvl2: bool = b.dance_level() >= 2
	for i: int in range(b.floor_fx.pools.size()):
		var pl: Dictionary = b.floor_fx.pools[i]
		if lvl2 and not bool(pl["doused"]) and float(pl["t"]) >= Floor.POOL_RISE_S - Floor.POOL_BULGE_S:
			out.append({"key": "rise:%d" % int((pl["p"] as Vector2).x * 1000.0 + (pl["p"] as Vector2).y), "kind": "rise", "to": pl["p"] as Vector2, "col": PAL["rose"]})
	for r: Dictionary in _risen:
		out.append({"key": "risen:%d" % int((r["p"] as Vector2).x * 1000.0 + (r["p"] as Vector2).y), "kind": "rise", "to": r["p"] as Vector2, "col": PAL["rose"]})
	for tone: String in b.answer_tones():
		var bl: LxInteractable = b.bell_of(tone)
		if bl != null:
			out.append({"key": "bell:" + tone, "kind": "bell", "to": bl.pos + Vector2(0.0, -8.0), "col": PAL[Ordeal.col_of(tone)],
				"body": bell_body(bl)}) # D8: no badge while any of the bell shows (Codex: badges "repeat a bell already visible")
	var bead: Dictionary = b.ordeal.bead
	if not bead.is_empty():
		out.append({"key": "reseal", "kind": "reseal", "to": Ordeal.link_pos(b, bead["c"] as Dictionary, int(bead["li"])), "col": PAL["apricot"]})
	return out


func tick(b: LxChandelierBoss, dt: float) -> void:
	_clock += dt
	if b.floor_fx.rises > _rises_prev: # a waltzer just rose: where its pool was (the last pool that went)
		for e: LxEnemyBrain in b.brood.alive(b):
			if e.kind == "wax_waltzer" and e.anim_t < 0.5: _risen.append({"p": e.pos, "t": 0.0})
	_rises_prev = b.floor_fx.rises
	for i: int in range(_risen.size() - 1, -1, -1):
		_risen[i]["t"] = float(_risen[i]["t"]) + dt
		if float(_risen[i]["t"]) > RISEN_S: _risen.remove_at(i)
	var view: Rect2 = _view()
	var off: Array[Dictionary] = []
	for w: Dictionary in wanted(b):
		_last[w["key"]] = w
		var seen: bool = view.grow(-2.0).intersects(w["body"] as Rect2) if w.has("body") else view.grow(-2.0).has_point(w["to"] as Vector2)
		if view.has_area() and not seen: off.append(w)
	off.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(PRIO[x["kind"]]) < int(PRIO[y["kind"]]))
	shown.clear()
	for k: int in range(mini(MAX_SHOWN, off.size())): shown.append(str(off[k]["key"]))
	for key: String in _last.keys():
		var up: bool = shown.has(key)
		var a: float = move_toward(float(_alpha.get(key, 0.0)), 1.0 if up else 0.0, dt / FADE_S)
		if a <= 0.0 and not up:
			_alpha.erase(key); _last.erase(key)
		else:
			_alpha[key] = a


## A bell's drawn body (its frame, crown to lip) in the world: on screen if any of it shows.
static func bell_body(bl: LxInteractable) -> Rect2:
	return Rect2(bl.pos + Vector2(-6.0, -20.0), Vector2(12.0, 20.0))


static func _view() -> Rect2:
	if Lx.camera == null or not is_instance_valid(Lx.camera): return Rect2()
	var half: Vector2 = LxView.half()
	return Rect2(Lx.camera.global_position - half, half * 2.0)


## Above the night (the overlay): each badge at the view's edge, toward its target.
func draw(ci: CanvasItem, view: Rect2) -> void:
	if not view.has_area(): return
	var fred: bool = LxHudFx.flash_reduced()
	for key: String in _alpha.keys():
		var a: float = float(_alpha[key])
		if a <= 0.01 or not _last.has(key): continue
		var w: Dictionary = _last[key]
		_badge(ci, view, w["to"] as Vector2, str(w["kind"]), w["col"] as Color, a, fred)


## mn_link_cue's edge badge: an 11 px void plate with a 1 px accent rim and the glyph in cream, a 2 px chevron (three
## offset 1 px chevrons: void, accent, cream) bobbing toward the target, a slow pulse (still with Reduced flashes).
func _badge(ci: CanvasItem, view: Rect2, to: Vector2, kind: String, acc: Color, out: float, fred: bool) -> void:
	var inner: Rect2 = view.grow(-12.0)
	var c: Vector2 = view.get_center()
	var d: Vector2 = to - c
	var s: float = 1.0
	if absf(d.x) > 0.001: s = minf(s, (inner.size.x * 0.5) / absf(d.x))
	if absf(d.y) > 0.001: s = minf(s, (inner.size.y * 0.5) / absf(d.y))
	var p: Vector2 = (c + d * s).round()
	var dn: Vector2 = d.normalized()
	var bob: float = 0.0 if fred else roundf(sin(_clock * TAU * 1.2) * 1.5)
	var tip: Vector2 = (p + dn * (4.0 + bob)).round()
	var pulse: float = 0.75 + 0.25 * sin(_clock * TAU * 1.2)
	var a: float = out * (0.9 if fred else pulse)
	var c_void: Color = PAL["void"] as Color
	var cream: Color = PAL["cream"] as Color
	var plate_c: Vector2 = (p - dn * 5.0).round()
	ci.draw_rect(Rect2(plate_c - Vector2(5.0, 5.0), Vector2(11.0, 11.0)), Color(c_void, 0.85 * out))
	ci.draw_rect(Rect2(plate_c - Vector2(5.0, 5.0), Vector2(11.0, 11.0)), Color(acc, a), false, 1.0)
	_glyph(ci, plate_c, kind, Color(cream, a), Color(acc, a))
	LxCueFx.chevron(ci, tip + dn.round(), d, c_void, 0.8 * out, 5)
	LxCueFx.chevron(ci, tip, d, acc, a, 4)
	LxCueFx.chevron(ci, tip - dn.round(), d, cream, a, 3)


func _glyph(ci: CanvasItem, c: Vector2, kind: String, cc: Color, acc: Color) -> void:
	match kind:
		"bell": # a bell: crown, body, lip, clapper
			ci.draw_rect(Rect2(c + Vector2(-1.0, -3.0), Vector2(3.0, 1.0)), cc)
			ci.draw_rect(Rect2(c + Vector2(-2.0, -2.0), Vector2(5.0, 3.0)), cc)
			ci.draw_rect(Rect2(c + Vector2(-3.0, 1.0), Vector2(7.0, 1.0)), cc)
			ci.draw_rect(Rect2(c + Vector2(0.0, 2.0), Vector2.ONE), acc)
		"rise": # a drop of wax rising
			ci.draw_rect(Rect2(c + Vector2(0.0, -3.0), Vector2.ONE), cc)
			ci.draw_rect(Rect2(c + Vector2(-1.0, -2.0), Vector2(3.0, 2.0)), cc)
			ci.draw_rect(Rect2(c + Vector2(-2.0, 0.0), Vector2(5.0, 3.0)), cc)
			ci.draw_rect(Rect2(c + Vector2(-1.0, 1.0), Vector2.ONE), acc)
		_: # "tear" / "reseal": mn_link_cue's chain (three links on a diagonal); a tear parts in the middle
			for k: int in 3:
				if kind == "tear" and k == 1: continue
				var o: Vector2 = c + Vector2(-3.0 + float(k) * 3.0, -3.0 + float(k) * 3.0)
				ci.draw_rect(Rect2(o - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), cc, false, 1.0)
			if kind == "tear":
				ci.draw_rect(Rect2(c + Vector2(1.0, -2.0), Vector2.ONE), acc)
				ci.draw_rect(Rect2(c + Vector2(-2.0, 1.0), Vector2.ONE), acc)
