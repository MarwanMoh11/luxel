extends RefCounted
## The Chandelier's brood (1:manor_r11): the fight's own events make its minions, the `chandelet`
## (luxel/enemies/chandelet; docs/fullgame/level_qa/room_foes/manor_r11.md).
## One idea, taught by the room: **a snapped guy chain shakes a candle ring loose**. The ring tumbles from the crown
## along the parted chain and crashes down beside that chain's pillar (a drawn fall, a thin landing mark), gutters
## a moment and wakes as a chandelet that guards its pillar's corner (leash 170 px from where it landed). The War bell,
## the song that cracks the chains, cracks their crystal too: as its wave passes a chandelet it reels open (stagger)
## with one bolt's worth of glass left. In the blackout their candles are drawn above the veil with their landing
## marks, so their light shows where they are and no leap is ever unseen.
## D4J: the brood comes in WAVES: a torn chain shakes loose as many candle rings as her new dance level (1 / 2 / 3), and
## from the galop on, a wax pool left un-doused rises as a WAX WALTZER (luxel/enemies/wax_waltzer; chandelier_floor.gd).
## War cracks both kinds open (one bolt left); the Dawn song stuns both (the shared light-bell rule).
## Rules: at most 3 alive (live + falling + rising, both kinds), never landing within 75 px of Wick, a visible fall before each wakes,
## spawned through the boss's LxBossAdds (the room's one director: one attacker at a time; cleared on the boss's
## reset and death by the kit). The boss hooks: on_snap (a chain parts), on_ring (a bell's wave reached it), tick,
## clear (reset / death), zones (bots read them as the boss's danger zones), draw_overlay (above the blackout veil).

const PAL: Dictionary = LxPalette.PAL
const MAX_ALIVE: int = 3
const KINDS: PackedStringArray = ["chandelet", "wax_waltzer"]
const RISE_WAKE_S: float = 1.2 # a waltzer rising out of its pool: no attack before it stands (Assist-scaled)
const MIN_WICK_D: float = 75.0 # the landing is never closer to Wick than this
const PICK_WICK_D: float = 130.0 # chosen this far when it can be, so a fall never ends at his feet
const SEP_D: float = 48.0 # from another chandelet or falling ring
const FALL_S: float = 0.85 # Assist-scaled
const WAKE_S: float = 0.9 # guttering on the floor before it may attack (Assist-scaled)
const PILLAR_OFF: float = 30.0
const WAR_CRACK_S: float = 1.6 # Assist-scaled
const WAR_HP: float = 0.3 # left after War cracks it: one bolt
const WAVE_SPEED: float = 135.0 # LxBell's default wave speed (the ballroom bells use it)
const WAVE_MAX: float = 440.0
const LIGHT_PERIOD: float = 0.06
const LAND_HIT_R: float = 16.0
const LEAP_TIME: float = 0.4

var falls: Array[Dictionary] = [] # {a, b, t, dur}
var landings: Array[Dictionary] = [] # QA: {snap_t, land_t, at, wick_d}
var cracks: Dictionary = {} # chandelet instance id -> seconds of drawn cracks left
var _war: Dictionary = {} # {origin, r, ids}
var _clock: float = 0.0
var _light_t: float = 0.0
var _last_pos: Dictionary = {} # chandelet instance id -> last position (the snuff puff on clear)
var _serial: int = 0
var risen: int = 0 # QA: waltzers risen this fight


var _fall_sheet: LxSpriteSheet = null # the chandelet's sheet, for its `fall` pose (drawing only)

func alive(b: LxBossBase) -> Array[LxEnemyBrain]:
	var out: Array[LxEnemyBrain] = []
	if b == null or b.adds == null: return out
	for e: LxEnemyBrain in b.adds.get_adds():
		if is_instance_valid(e) and e.is_alive() and KINDS.has(e.kind): out.append(e)
	return out


func count(b: LxBossBase) -> int:
	return alive(b).size() + falls.size()


## A guy chain was torn: shake `n` candle rings loose (the first toward that chain's pillar), up to the cap.
func on_snap(b: LxChandelierBoss, c: Dictionary, n: int = 1) -> void:
	var pl: Variant = c.get("pillar")
	var own: LxInteractable = pl as LxInteractable if pl is LxInteractable and is_instance_valid(pl) else null
	var crown: Vector2 = b.hook_point()
	for i: int in range(maxi(1, n)):
		if count(b) >= MAX_ALIVE: return
		var land: Vector2 = _pick(b, own if i == 0 else null)
		falls.append({"a": crown, "b": land, "t": 0.0, "dur": (FALL_S + 0.18 * float(i)) * b.get_tell_scale(), "snap_t": _clock})
	b.stage.play_sfx("prop_chime", crown)


## A wax pool rises as a waltzer (chandelier_floor.gd asks): false when the room already has its cap.
func rise(b: LxChandelierBoss, at: Vector2) -> bool:
	if count(b) >= MAX_ALIVE or not b.is_alive() or b.boss_state == LxBossBase.BossState.DEATH: return false
	_serial += 1
	var spec: Dictionary = {"id": "wax_waltzer_r11_%d" % _serial, "kind": "wax_waltzer", "pos": [at.x, at.y],
		"home": [at.x, at.y], "zone": b.zone, "notice_radius": 260.0}
	var before: int = b.adds.get_adds().size()
	b.adds.call("_spawn_now", spec, b.world_ctx)
	var adds: Array[LxEnemyBrain] = b.adds.get_adds()
	if adds.size() <= before: return false
	var e: LxEnemyBrain = adds[adds.size() - 1]
	var wake: float = RISE_WAKE_S * b.get_tell_scale()
	e.pos = at; e.position = at.round(); e.home = at
	e.state = LxEnemyBrain.State.NOTICE; e.state_timer = wake; e.cooldown = wake + 0.3; e.alert_t = 0.6
	if e.has_method("begin_rise"): e.call("begin_rise", wake)
	risen += 1
	return true


func _spots_of(b: LxChandelierBoss, p: LxInteractable) -> Array[Vector2]:
	var dir: Vector2 = (b.rose - p.pos).normalized() if b.rose.distance_to(p.pos) > 1.0 else Vector2.DOWN
	return [p.pos + dir * PILLAR_OFF, p.pos + dir.rotated(0.7) * (PILLAR_OFF + 6.0), p.pos + dir.rotated(-0.7) * (PILLAR_OFF + 6.0)]


func _spot_ok(b: LxChandelierBoss, s: Vector2, wp: Vector2, need: float) -> bool:
	if not b.arena_rect.grow(-20.0).has_point(s) or s.distance_to(wp) < need: return false
	var w: Node = b.world_ctx
	if w != null and is_instance_valid(w) and w.has_method("is_point_safe") and not bool(w.call("is_point_safe", s)): return false
	for e: LxEnemyBrain in alive(b):
		if e.pos.distance_to(s) < SEP_D: return false
	for f: Dictionary in falls:
		if (f["b"] as Vector2).distance_to(s) < SEP_D: return false
	return true


## Beside the parted chain's own pillar if Wick is far from it, else beside the pillar farthest from him.
func _pick(b: LxChandelierBoss, own: LxInteractable) -> Vector2:
	var wp: Vector2 = b._get_wick_pos()
	var order: Array[LxInteractable] = []
	if own != null: order.append(own)
	var rest: Array[LxInteractable] = b._pillars().duplicate()
	rest.sort_custom(func(p: LxInteractable, q: LxInteractable) -> bool: return p.pos.distance_to(wp) > q.pos.distance_to(wp))
	for p: LxInteractable in rest:
		if p != own: order.append(p)
	var best: Vector2 = b.rose
	var best_d: float = -1.0
	for need: float in [PICK_WICK_D, MIN_WICK_D + 10.0]:
		for p: LxInteractable in order:
			for s: Vector2 in _spots_of(b, p):
				if _spot_ok(b, s, wp, need): return s.round()
				if s.distance_to(wp) > best_d and b.arena_rect.grow(-20.0).has_point(s):
					best_d = s.distance_to(wp); best = s
	return best.round()


## A bell's wave reached the Chandelier: a War wave runs on from the War bell and cracks each chandelet it passes.
func on_ring(b: LxChandelierBoss, tone: String) -> void:
	if tone.strip_edges().to_lower() != "war": return
	var bl: LxInteractable = b.bell_of("war")
	var origin: Vector2 = bl.pos if bl != null else b.pos
	_war = {"origin": origin, "r": origin.distance_to(b.pos), "ids": {}}


func _crack(b: LxChandelierBoss, e: LxEnemyBrain) -> void:
	e.call("_release_token")
	e.state = LxEnemyBrain.State.STAGGER
	e.state_timer = WAR_CRACK_S * b.get_tell_scale()
	LxPoise.designed(e) # the bell's opening, not a blow: poise (no stagger lock) leaves it be
	e.hp = minf(e.hp, WAR_HP)
	e.flash_t = 0.12
	cracks[e.get_instance_id()] = e.state_timer
	b.stage.play_sfx("golem_armour_crack", e.pos)


func tick(b: LxChandelierBoss, dt: float) -> void:
	_clock += dt
	for i: int in range(falls.size() - 1, -1, -1):
		var f: Dictionary = falls[i]
		f["t"] = float(f["t"]) + dt
		if float(f["t"]) >= float(f["dur"]):
			falls.remove_at(i)
			_land(b, f)
	if not _war.is_empty():
		_war["r"] = float(_war["r"]) + WAVE_SPEED * dt
		for e: LxEnemyBrain in alive(b):
			var id: int = e.get_instance_id()
			if not (_war["ids"] as Dictionary).has(id) and e.pos.distance_to(_war["origin"] as Vector2) <= float(_war["r"]):
				(_war["ids"] as Dictionary)[id] = true
				_crack(b, e)
		if float(_war["r"]) > WAVE_MAX: _war = {}
	for k: Variant in cracks.keys():
		cracks[k] = float(cracks[k]) - dt
		if float(cracks[k]) <= 0.0: cracks.erase(k)
	var live: Array[LxEnemyBrain] = alive(b)
	_last_pos.clear()
	for e: LxEnemyBrain in live: _last_pos[e.get_instance_id()] = e.pos
	_light_t -= dt
	if _light_t <= 0.0:
		_light_t = LIGHT_PERIOD
		var dl: LxDarknessLayer = LxDarknessLayer.active_instance
		if dl != null and is_instance_valid(dl):
			var dark: bool = not b.room_lit()
			for e: LxEnemyBrain in live:
				dl.add_burst_light(e.pos + Vector2(0.0, -12.0), 44.0 if dark else 32.0, 1.0 if dark else 0.8, LIGHT_PERIOD * 2.0)


func _land(b: LxChandelierBoss, f: Dictionary) -> void:
	if not b.is_alive() or b.boss_state == LxBossBase.BossState.DEATH: return
	var at: Vector2 = f["b"] as Vector2
	var wp: Vector2 = b._get_wick_pos()
	if at.distance_to(wp) < MIN_WICK_D: # he ran under it: it bounces clear of him
		var away: Vector2 = (at - wp).normalized() if at.distance_to(wp) > 0.5 else (b.rose - wp).normalized()
		at = b.clamp_to_arena(wp + away * (MIN_WICK_D + 2.0))
		if at.distance_to(wp) < MIN_WICK_D: at = _pick(b, null)
	_serial += 1
	var spec: Dictionary = {"id": "chandelet_r11_brood_%d" % _serial, "kind": "chandelet", "pos": [at.x, at.y],
		"home": [at.x, at.y], "zone": b.zone, "notice_radius": 260.0}
	var before: int = b.adds.get_adds().size()
	b.adds.call("_spawn_now", spec, b.world_ctx)
	var adds: Array[LxEnemyBrain] = b.adds.get_adds()
	if adds.size() > before:
		var e: LxEnemyBrain = adds[adds.size() - 1]
		var wake: float = WAKE_S * b.get_tell_scale()
		e.pos = at; e.position = at.round(); e.home = at
		e.state = LxEnemyBrain.State.NOTICE; e.state_timer = wake; e.cooldown = wake + 0.2; e.alert_t = 0.6
		landings.append({"snap_t": float(f["snap_t"]), "land_t": _clock, "at": at, "wick_d": at.distance_to(b._get_wick_pos())})
	b.stage.play_sfx("crystal_clank", at)
	b.stage.shake(0.06)


## Reset or the boss's death: no ring keeps falling; on death the live ones (already removed by the kit) gutter out.
func clear(b: LxBossBase, puff: bool = false) -> void:
	falls.clear(); _war = {}; cracks.clear()
	if not puff: risen = 0
	if puff and not _last_pos.is_empty():
		if b != null and b.stage != null: b.stage.play_sfx("crystal_clank", b.pos)
		if is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"):
			for p: Variant in _last_pos.values():
				Lx.player.call("spawn_sparks", p as Vector2, Vector2.UP, 3, PAL["apricot"] as Color, 20.0, 50.0, 0.4)
	_last_pos.clear()


## Their leaps as the boss's own danger zones (the bots read one list).
func zones(b: LxBossBase) -> Array:
	var out: Array = []
	for e: LxEnemyBrain in alive(b):
		if e.kind == "wax_waltzer":
			if e.state == LxEnemyBrain.State.TELL or e.state == LxEnemyBrain.State.COMMIT:
				out.append({"type": "lane", "a": e.pos, "b": e.get("lunge_to"), "w": 9.0, "t_left": e.state_timer if e.state == LxEnemyBrain.State.TELL else 0.0, "src": "brood"})
			continue
		if e.state == LxEnemyBrain.State.TELL:
			out.append({"type": "ring", "c": e.get("land_at"), "r": LAND_HIT_R, "t_left": e.state_timer + LEAP_TIME, "src": "brood"})
		elif e.state == LxEnemyBrain.State.COMMIT:
			out.append({"type": "ring", "c": e.get("land_at"), "r": LAND_HIT_R, "t_left": maxf(0.0, LEAP_TIME - float(e.get("leap_t"))), "src": "brood"})
	return out


# ---- drawing (above the blackout veil, world coordinates) -----------------------------------------------------------

func draw_overlay(ci: Node2D, b: LxChandelierBoss) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	var t: float = b.anim_t
	for f: Dictionary in falls:
		_draw_fall(ci, f, t, fred)
	var dark: float = clampf(b.veil_amt, 0.0, 1.0)
	for e: LxEnemyBrain in alive(b):
		# D4E_CHANDELET: its flames exactly where its sprite has them this frame (they move with every pose); snuffed
		# flames are not returned
		var fpts: Array = e.call("flame_points") as Array if e.has_method("flame_points") else []
		var ck: float = float(cracks.get(e.get_instance_id(), 0.0))
		if ck > 0.0: # War's crack across its wax face (one bolt left): one coral zigzag, on the head's candle line
			var fx: float = (e.position.x + (fpts[1] as Vector3).x) if fpts.size() >= 2 else e.position.x
			var p: Vector2 = Vector2(roundf(fx) - 1.0, e.position.y - 13.0)
			ci.draw_line(p, p + Vector2(2.0, 3.0), PAL["coral"] as Color, 1.0)
			ci.draw_line(p + Vector2(2.0, 3.0), p + Vector2(0.0, 6.0), PAL["coral"] as Color, 1.0)
		if dark <= 0.01: continue
		# in the dark: its flames (its own light) and its landing mark, never hidden
		for v: Variant in fpts:
			_flame(ci, (e.position + Vector2((v as Vector3).x, (v as Vector3).y)).round(), (v as Vector3).z, dark)
		if e.kind == "wax_waltzer":
			if e.has_method("draw_lane_world"): e.call("draw_lane_world", ci, dark)
			continue
		if e.state == LxEnemyBrain.State.TELL or e.state == LxEnemyBrain.State.COMMIT: # its landing zone over the veil (D4H)
			var tl: bool = e.state == LxEnemyBrain.State.TELL
			LxTellFx.zone_ring(ci, (e.get("land_at") as Vector2).round(), LAND_HIT_R, PAL["coral"] as Color, dark, LxTellFx.tell_prog(e) if tl else 1.0, bool(e.get("aim_locked")) or not tl)
		elif e.state == LxEnemyBrain.State.RECOVER and float(e.get("last_recover_duration")) - e.state_timer < 0.18: # its crash flash too
			LxTellFx.strike_ring(ci, e.position.round(), LAND_HIT_R, dark * LxTellFx.strike_alpha(e, float(e.get("last_recover_duration")), 0.18))


## One chandelet flame over the veil, by size (D4E_CHANDELET.md: the sprite's own flame shapes).
func _flame(ci: Node2D, p: Vector2, z: float, a: float) -> void:
	ci.draw_rect(Rect2(p + Vector2(0.0, 1.0), Vector2.ONE), Color(PAL["void"] as Color, 0.6 * a))
	var col: Callable = func(k: String) -> Color: return Color(PAL[k] as Color, a)
	if z < 0.45:
		ci.draw_rect(Rect2(p, Vector2.ONE), col.call("coral"))
	elif z < 1.25:
		ci.draw_rect(Rect2(p, Vector2.ONE), col.call("apricot"))
		ci.draw_rect(Rect2(p + Vector2(0.0, -1.0), Vector2.ONE), col.call("cream"))
	elif z < 1.7:
		ci.draw_rect(Rect2(p, Vector2.ONE), col.call("apricot"))
		ci.draw_rect(Rect2(p + Vector2(0.0, -1.0), Vector2.ONE), col.call("gold"))
		ci.draw_rect(Rect2(p + Vector2(0.0, -2.0), Vector2.ONE), col.call("cream"))
	else:
		ci.draw_rect(Rect2(p, Vector2.ONE), col.call("coral"))
		ci.draw_rect(Rect2(p + Vector2(0.0, -1.0), Vector2.ONE), col.call("apricot"))
		ci.draw_rect(Rect2(p + Vector2(0.0, -2.0), Vector2.ONE), col.call("gold"))
		ci.draw_rect(Rect2(p + Vector2(0.0, -3.0), Vector2.ONE), col.call("cream"))
		ci.draw_rect(Rect2(p + Vector2(-1.0, -1.0), Vector2.ONE), col.call("apricot"))
		ci.draw_rect(Rect2(p + Vector2(1.0, -1.0), Vector2.ONE), col.call("apricot"))
		ci.draw_rect(Rect2(p + Vector2(-1.0, 0.0), Vector2.ONE), col.call("coral"))
		ci.draw_rect(Rect2(p + Vector2(1.0, 0.0), Vector2.ONE), col.call("coral"))


## A chandelet tumbling from the crown (it accelerates as it falls), its shadow and a thin mark where it lands.
func _draw_fall(ci: Node2D, f: Dictionary, t: float, fred: bool) -> void:
	var u: float = clampf(float(f["t"]) / maxf(0.05, float(f["dur"])), 0.0, 1.0)
	var a: Vector2 = f["a"] as Vector2
	var land: Vector2 = f["b"] as Vector2
	var p: Vector2 = Vector2(lerpf(a.x, land.x, u), lerpf(a.y - 10.0, land.y, u * u)).round() # its feet
	_dashed_ring(ci, land, roundf(11.0 - 3.0 * u), PAL["rose"] as Color, 0.5 + 0.5 * u, 0.0 if fred else t)
	var sh: float = roundf(2.0 + 4.0 * u)
	ci.draw_line(land + Vector2(-sh, 1.0), land + Vector2(sh, 1.0), PAL["void"] as Color, 1.0)
	# D4E_CHANDELET: the chandelet itself, curled and tumbling (its own `fall` anim, flames streaming up); it lands
	# into its `wake` pose (its brain plays that once it is spawned)
	if _fall_sheet == null:
		_fall_sheet = LxSpriteSheet.load_sheet("res://luxel/art/enemies/chandelet.json")
	if _fall_sheet != null and _fall_sheet.draw_actor(ci, p, "fall", Vector2.DOWN, 0.0 if fred else float(f["t"])):
		return
	ci.draw_circle(p + Vector2(0.0, -5.0), 4.0, PAL["night"] as Color) # fallback: a dark ball and its three flames
	for dx: float in [-3.0, 0.0, 3.0]:
		ci.draw_rect(Rect2(p + Vector2(dx, -11.0), Vector2(1.0, 2.0)), PAL["apricot"] as Color)


func _dashed_ring(ci: Node2D, c: Vector2, r: float, col: Color, alpha: float, t: float) -> void:
	for k: int in range(12):
		var a0: float = float(k) * TAU / 12.0 + t * 0.8
		ci.draw_arc(c + Vector2(0.0, 1.0), r, a0, a0 + TAU / 24.0, 3, Color(PAL["void"] as Color, alpha), 1.0)
		ci.draw_arc(c, r, a0, a0 + TAU / 24.0, 3, Color(col, alpha), 1.0)
