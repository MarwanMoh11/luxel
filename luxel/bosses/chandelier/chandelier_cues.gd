extends RefCounted
## D4J feedback pass (Marwan, 2026-12-05, after playing her: "it is not obvious what the bells do at all and how they
## affect the lantern. The only clue I get is the rope turning red, and I don't even know whether I'm even hitting it or
## not visually"). Look and sound only: every cause -> effect the fight already has is shown at the moment it happens,
## where it happens. What draws here (the chains' own looks are draw_chain.gd's, the king chain's lights draw.gd's):
##   a bolt cracks a link   gold sparks and a flash on the link, chips, three pips by it fill one a bolt (its 3 states)
##   a bolt does nothing    (cold iron, a slack chain, the king chain) the dull grey-blue deflect and tink, the Keeper's
##   War's song on a link   the link flashes hot, cream fissures, steam
##   War's window ends      the chain cools: steam off every link
##   Dusk                   the sconces' light streams into the Dusk bell; the clamps bite the pulleys (sparks, a clank,
##                          a frost glint that stays above the night while they hold); Wick's lantern pool closes in
##   Dawn                   each sconce relights with a gold burst, a streak in from the Dawn bell; when the last is lit
##                          the night lifts and Wick's lantern pool opens out again
##   her wax                sealed: a ring hardens onto the link, steam; popped: an apricot splash
##   slack / tear           dust off the slumping chain; at the tear, links fly and the free end whips to its pillar
## Drawing and sound only: no rule, timer, hit or number reads any of it.

const PAL: Dictionary = LxPalette.PAL
const Ordeal := preload("res://luxel/bosses/chandelier/chandelier_ordeal.gd")
const Edge := preload("res://luxel/bosses/chandelier/chandelier_edge.gd")
const Finale := preload("res://luxel/bosses/chandelier/chandelier_finale.gd")
const UI := preload("res://luxel/bosses/chandelier/chandelier_ui.gd")
const MAX_FX: int = 48
const SONG_S: float = 0.38 ## the song's run from her crown to a pillar (brain._song_to_chains)
const PIP_S: float = 1.4 ## a hit link's pips stay this long
const TINK_GAP_S: float = 0.09

var fx: Array[Dictionary] = []
var edge := Edge.new() ## the off-screen badges (Marwan: "boss view: edge markers only")
var finale := Finale.new() ## the king chain's charge-up and BAM (Marwan: "charging up the bells and then bam")
var pips: Dictionary = {} ## "chain_id:li" -> {t, stage, c, li}
var war_t: float = 99.0 ## since War's song reached her (the gold spreads out along the chains with it)
var bite_t: float = 99.0 ## since the clamps bit
var counts: Dictionary = {} ## QA: cue kind -> how many
var _tone_t: Dictionary = {"war": 99.0, "dusk": 99.0, "dawn": 99.0}
var _lit_prev: Dictionary = {}
var _room_lit_prev: bool = true
var _brittle_prev: float = 0.0
var _dusk_prev: float = 0.0
var _pool_cd: float = 0.0
var _tink_cd: float = 0.0
var _bite_pending: float = -1.0
var _pass_cd: float = 0.0


func reset() -> void:
	edge.reset(); finale.reset()
	fx.clear(); pips.clear(); counts.clear(); _lit_prev.clear()
	war_t = 99.0; bite_t = 99.0; _room_lit_prev = true; _brittle_prev = 0.0; _dusk_prev = 0.0
	_pool_cd = 0.0; _tink_cd = 0.0; _bite_pending = -1.0; _pass_cd = 0.0
	for k: String in _tone_t.keys(): _tone_t[k] = 99.0


func _add(d: Dictionary) -> void:
	if fx.size() >= MAX_FX: fx.pop_front()
	d["t"] = -float(d.get("delay", 0.0))
	fx.append(d)
	counts[d["k"]] = int(counts.get(d["k"], 0)) + 1


static func _burst(at: Vector2, r: float, i: float, dur: float) -> void:
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if dl != null and is_instance_valid(dl): dl.add_burst_light(at, r, i * (0.65 if LxHudFx.flash_reduced() else 1.0), dur)


static func _sparks(at: Vector2, dir: Vector2, n: int, col: Color) -> void:
	if is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"):
		Lx.player.call("spawn_sparks", at, dir, n, col, 30.0, 90.0, 0.24)


# ---- causes (called by the ordeal, the chains and the brain) --------------------------------------------------------

## A bell's song reached her (ordeal.on_ring): War heats each link as its song runs out to it; Dusk's clamps bite as
## its song reaches the pillars.
func on_bell(b: LxChandelierBoss, tone: String) -> void:
	_tone_t[tone] = 0.0
	if tone == "war":
		war_t = 0.0
		for c: Dictionary in b.chains:
			if bool(c["cut"]): continue
			for li: int in range(3):
				_add({"k": "heat", "c": c, "li": li, "delay": Ordeal.LINK_U[li] * SONG_S, "life": 0.55})
		b.stage.play_sfx("d4j_chand_heat", b.hook_point())
	elif tone == "dusk": # the clamps bite as the Dusk wave itself reaches each pulley (Marwan: "the dark rides the wave")
		var first: float = 99.0
		for c: Dictionary in b.chains:
			if bool(c["cut"]): continue
			var dly: float = front_delay(b, c["anchor"] as Vector2)
			first = minf(first, dly)
			_add({"k": "bite", "at": c["anchor"] as Vector2, "delay": dly, "life": 0.5})
		_bite_pending = first if first < 90.0 else -1.0


## Seconds from now until the Dusk bell's running wave reaches `at` (0 where it passed already): its own radius and speed.
static func front_delay(b: LxChandelierBoss, at: Vector2) -> float:
	var bl: LxInteractable = b.bell_of("dusk")
	if bl == null: return 0.0
	var sp: float = maxf(24.0, float(bl.get("wave_speed"))) if "wave_speed" in bl else 135.0
	var r: float = bl.pos.distance_to(b.pos)
	var waves: Array = bl.get("_waves") as Array if "_waves" in bl else []
	if not waves.is_empty() and is_instance_valid(waves.back()): r = float((waves.back() as Object).get("radius"))
	return maxf(0.0, (bl.pos.distance_to(at) - r) / sp)


## A sconce snuffed by a Dusk ring (on_bell this tick) goes out when the wave reaches it; any other snuff (her Last
## Dance) at once.
func snuff_delay(b: LxChandelierBoss, p: LxInteractable) -> float:
	return front_delay(b, p.pos + Vector2(0.0, -21.0)) if float(_tone_t["dusk"]) < 0.1 else 0.0


## The Dusk bell's night is on its way but hasn't reached the lantern yet (darkness_layer rides it on the bell's wave):
## her blackout waits for it there, so the lantern's pool closes, the clamps bite and the dark falls on one front.
func night_pending(b: LxChandelierBoss) -> bool:
	if float(_tone_t["dusk"]) > 4.0: return false
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if dl == null or not is_instance_valid(dl): return false
	var arr: Variant = dl.get("_bell_lights")
	if not (arr is PackedVector4Array) or (arr as PackedVector4Array).size() < 2: return false
	var L: Vector4 = (arr as PackedVector4Array)[1]
	return L.w > 0.0 and Vector2(L.x, L.y).distance_to(_lantern_pos()) > L.z


## A bolt cracked link li of chain c a step (now `stage`, 1..3).
func crack(b: LxChandelierBoss, c: Dictionary, li: int, stage: int, at: Vector2, dir: Vector2) -> void:
	_add({"k": "crack", "at": at.round(), "dir": dir, "stage": stage, "life": 0.42})
	pips["%s:%d" % [str(c["id"]), li]] = {"t": 0.0, "stage": stage, "c": c, "li": li}
	_sparks(at, -dir, 3 + stage, PAL["ice"] as Color) # D6 HITFEEL: a clean hit is white-hot, never the bolt's gold
	LxBoltFx.slam(at, dir, stage >= 3) # D6 HITFEEL: the clean contact, the big one (the last crack rings coral)
	_burst(at, 12.0 + 4.0 * float(stage), 0.9, 0.10)


## A bolt that does nothing to the chain: the Keeper's dull deflect (keeper_swallow.gd's language), its tink.
func dull(b: LxChandelierBoss, at: Vector2, dir: Vector2) -> void:
	_add({"k": "dull", "at": at.round(), "dir": dir if dir.length_squared() > 0.01 else Vector2.RIGHT, "life": 0.26, "seq": int(counts.get("dull", 0))})
	LxDeflectFx.spawn(at, dir, LxDeflectFx.Mode.RICOCHET, false, Vector2.INF, false) # D6 HITFEEL: every guard's grey read (the bolt flies on)
	if _tink_cd <= 0.0:
		_tink_cd = TINK_GAP_S
		b.stage.play_sfx("d4j_chand_tink", at)
	_burst(at, 10.0, 0.7, 0.08)


## A bolt through a slack chain: it passes (the chain can't break like that): a cold ripple on it, and the Dusk bell
## threads to its pulley again (its brake is the answer).
func pass_slack(b: LxChandelierBoss, c: Dictionary, at: Vector2) -> void:
	if _pass_cd > 0.0: return
	_pass_cd = 0.5
	_add({"k": "ripple", "at": at.round(), "life": 0.3})
	if not b.ordeal.is_braked(): b.ordeal._thread(b, "dusk", c["anchor"] as Vector2, 1.0)


func seal(at: Vector2) -> void:
	_add({"k": "seal", "at": at.round(), "life": 0.6})


func pop(at: Vector2) -> void:
	_add({"k": "pop", "at": at.round(), "life": 0.32})


func slack(b: LxChandelierBoss, c: Dictionary) -> void:
	for li: int in range(3):
		_add({"k": "dust", "at": Ordeal.link_pos(b, c, li).round(), "life": 0.6, "seq": li})


## Her own move tore chain c: links fly from where it parted, the free end whips back to its pillar.
func tear(b: LxChandelierBoss, c: Dictionary) -> void:
	var a: Vector2 = b.hook_point()
	var e: Vector2 = c["anchor"] as Vector2
	var mid: Vector2 = a.lerp(e, 0.55)
	var away: Vector2 = (e - a).normalized()
	_add({"k": "snap", "at": mid.round(), "life": 0.55}) # D6 POLISH: 0.16 -> 0.55 s, the snap held long enough to read
	_add({"k": "opens", "at": mid.round(), "to": Finale.heart_pos(b).round(), "life": 0.7})
	for i: int in range(5):
		var v: Vector2 = away.rotated(float(i - 2) * 0.6 + 0.3) * (70.0 + 14.0 * float(i)) + Vector2(0.0, -50.0)
		_add({"k": "debris", "at": mid, "v": v, "life": 0.8, "seq": i})
	_add({"k": "whip", "at": e, "from": mid, "life": 0.6})
	_burst(mid, 40.0, 1.1, 0.25)


# ---- the tick: watch what changed ----------------------------------------------------------------------------------

func tick(b: LxChandelierBoss, dt: float) -> void:
	edge.tick(b, dt); finale.tick(b, dt)
	war_t += dt; bite_t += dt; _pool_cd = maxf(0.0, _pool_cd - dt); _tink_cd = maxf(0.0, _tink_cd - dt); _pass_cd = maxf(0.0, _pass_cd - dt)
	for k: String in _tone_t.keys(): _tone_t[k] = float(_tone_t[k]) + dt
	for i: int in range(fx.size() - 1, -1, -1):
		fx[i]["t"] = float(fx[i]["t"]) + dt
		if float(fx[i]["t"]) > float(fx[i]["life"]): fx.remove_at(i)
	for key: String in pips.keys():
		pips[key]["t"] = float(pips[key]["t"]) + dt
		if float(pips[key]["t"]) > PIP_S: pips.erase(key)
	if _bite_pending >= 0.0:
		_bite_pending -= dt
		if _bite_pending < 0.0:
			bite_t = 0.0
			b.stage.play_sfx("d4j_chand_clamp", b.hook_point())
			for c: Dictionary in b.chains:
				if not bool(c["cut"]): _burst(c["anchor"] as Vector2, 22.0, 0.9, 0.2)
	var dying: bool = b.boss_state == LxBossBase.BossState.DEATH
	# the sconces: a snuff streams its light to whoever took it (the Dusk bell, or her in the Last Dance); a relight
	# by Dawn bursts gold with a streak in from the Dawn bell
	for p: LxInteractable in b._pillars():
		var lit: bool = bool(p.call("flame_shown")) if p.has_method("flame_shown") else bool(p.get("lit"))
		var was: bool = bool(_lit_prev.get(p.id, lit))
		_lit_prev[p.id] = lit
		if lit == was or dying: continue
		var sc: Vector2 = p.pos + Vector2(0.0, -21.0)
		if not lit:
			var dk: LxInteractable = b.bell_of("dusk")
			var to: Vector2 = dk.pos + Vector2(0.0, -10.0) if (dk != null and float(_tone_t["dusk"]) < 3.0) else b.hook_point() + Vector2(0.0, 18.0)
			_add({"k": "pull", "at": sc, "to": to, "life": 0.7, "seq": p.id.hash() % 5})
		else:
			var dw: LxInteractable = b.bell_of("dawn")
			var from: Vector2 = dw.pos + Vector2(0.0, -10.0) if (dw != null and float(_tone_t["dawn"]) < 3.0) else sc + Vector2(0.0, -30.0)
			_add({"k": "relit", "at": sc, "from": from, "life": 0.6})
			_burst(sc, 30.0, 1.0, 0.3)
	# Wick's lantern pool: the Dusk song's night closes it in (darkness.gdshader shrinks it while the night passes him);
	# the room's dark (the blackout veil) does too; Dawn's last sconce lifts it and it opens out
	var lit_now: bool = b.room_lit()
	var dusk_k: float = _dusk_at_lantern()
	if (dusk_k > 0.2 and _dusk_prev <= 0.2) or (not lit_now and _room_lit_prev and b.engaged and float(_tone_t["dusk"]) > 3.0):
		if _pool_cd <= 0.0:
			_pool_cd = 1.0
			_add({"k": "pool", "close": true, "life": 0.6})
			b.stage.play_sfx("d4j_chand_pool_close", _lantern_pos())
	elif (lit_now and not _room_lit_prev) or (dusk_k <= 0.2 and _dusk_prev > 0.2 and lit_now):
		if _pool_cd <= 0.0:
			_pool_cd = 1.0
			_add({"k": "pool", "close": false, "life": 0.7})
			b.stage.play_sfx("d4j_chand_pool_open", _lantern_pos())
	_room_lit_prev = lit_now
	_dusk_prev = dusk_k
	# War's window ran out: the hot links cool (steam), not when a tear or the dark ended it
	if _brittle_prev > 0.0 and b.brittle_t <= 0.0 and lit_now and not dying:
		for c: Dictionary in b.chains:
			if bool(c["cut"]) or Ordeal.through(c): continue
			for li: int in range(3):
				_add({"k": "steam", "at": Ordeal.link_pos(b, c, li).round(), "life": 0.7, "seq": li})
	_brittle_prev = b.brittle_t


static func _lantern_pos() -> Vector2:
	if not (is_instance_valid(Lx.player) and Lx.player is LxWick): return Vector2.ZERO
	var w: LxWick = Lx.player as LxWick
	if w.lantern != null and is_instance_valid(w.lantern): return w.lantern.pos
	return w.global_position + Vector2(0.0, -6.0)


## How deep the Dusk song's night is at the lantern now (the shader's bell_reach on its bell light).
static func _dusk_at_lantern() -> float:
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if dl == null or not is_instance_valid(dl): return 0.0
	var arr: Variant = dl.get("_bell_lights")
	if not (arr is PackedVector4Array) or (arr as PackedVector4Array).size() < 2: return 0.0
	var L: Vector4 = (arr as PackedVector4Array)[1]
	if L.w <= 0.0: return 0.0
	var d: float = Vector2(L.x, L.y).distance_to(_lantern_pos())
	return L.w * (1.0 - smoothstep(L.z - 48.0, L.z, d))


# ---- drawing -------------------------------------------------------------------------------------------------------

## On the chain node (over the actors, under the night): what happens on the chains themselves.
func draw_world(ci: CanvasItem, b: LxChandelierBoss) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	for d: Dictionary in fx:
		var t: float = float(d["t"])
		if t < 0.0: continue
		var u: float = clampf(t / float(d["life"]), 0.0, 1.0)
		match str(d["k"]):
			"heat": _draw_heat(ci, b, d, u, fred)
			"crack": _draw_crack(ci, d, t, u, fred)
			"steam", "dust": _draw_puff(ci, d, t, u)
			"seal": _draw_seal(ci, d, u)
			"pop": _draw_pop(ci, d, u)
			"ripple": ci.draw_arc(d["at"] as Vector2, roundf(2.0 + 5.0 * u), 0.0, TAU, 12, Color(PAL["sky"] as Color, 1.0 - u), 1.0)
	if UI.on(): return # D8 CHANDUI: the chain's own bar (chandelier_ui.gd) says how far along it is; no pips by the links
	for key: String in pips.keys():
		_draw_pips(ci, b, pips[key] as Dictionary)
	# while the chains can be cracked, a partly cracked link keeps its pips (how many more bolts it needs)
	if b.brittle_t > 0.0 and b.can_crack() and b.room_lit():
		for c: Dictionary in b.chains:
			if bool(c["cut"]) or Ordeal.through(c): continue
			for li: int in range(3):
				var st: int = Ordeal.stage_of(float((c["links"] as Array)[li]))
				if st >= 1 and st <= 2 and not pips.has("%s:%d" % [str(c["id"]), li]):
					_draw_pips(ci, b, {"t": 0.0, "stage": st, "c": c, "li": li})


## Above the night: the deflects, the clamps, the sconces' light, Wick's lantern pool.
func draw_over(ci: CanvasItem, b: LxChandelierBoss) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	for d: Dictionary in fx:
		var t: float = float(d["t"])
		if t < 0.0: continue
		var u: float = clampf(t / float(d["life"]), 0.0, 1.0)
		match str(d["k"]):
			"dull": pass # D6 HITFEEL: drawn by LxDeflectFx (the one grey guard read)
			"bite": _draw_bite(ci, d, u, fred)
			"pull": _draw_pull(ci, d, u)
			"relit": _draw_relit(ci, d, u, fred)
			"pool": _draw_pool(ci, d, u, fred)
			"debris": _draw_debris(ci, d, t, u) # the tear comes after Dusk, in the dark: above the night
			"snap": _draw_snap(ci, d, u, fred)
			"whip": _draw_whip(ci, d, u)
			"opens": _draw_opens(ci, d, u, fred)
	# the clamps holding: a frost glint on every braked pulley, above the night (the brake is why the room is dark)
	if b.ordeal.is_braked() and bite_t < 90.0:
		for c: Dictionary in b.chains:
			if bool(c["cut"]): continue
			var pl: Variant = c.get("pillar")
			if pl is Object and is_instance_valid(pl) and float((pl as Object).get("_brake_k")) < 0.99: continue # not bitten yet: the wave is on its way
			var cap: Vector2 = (c["anchor"] as Vector2).round()
			var al: float = 0.9 if fred else 0.7 + 0.3 * sin(b.anim_t * 3.0)
			for sd: float in [-1.0, 1.0]:
				ci.draw_rect(Rect2(cap + Vector2(sd * 3.0 - 2.0, -4.0), Vector2(4.0, 8.0)), Color(PAL["void"] as Color, 0.6))
				ci.draw_rect(Rect2(cap + Vector2(sd * 3.0 - 1.0, -3.0), Vector2(3.0, 6.0)), Color(PAL["sky"] as Color, al))
			ci.draw_rect(Rect2(cap + Vector2(-1.0, -5.0), Vector2(3.0, 1.0)), Color(PAL["ice"] as Color, al))


func _draw_heat(ci: CanvasItem, b: LxChandelierBoss, d: Dictionary, u: float, fred: bool) -> void:
	var c: Dictionary = d["c"] as Dictionary
	if bool(c.get("cut", false)): return
	var p: Vector2 = Ordeal.link_pos(b, c, int(d["li"])).round()
	if u < 0.35: # the link flashes hot: a cream core, gold round it
		var a: float = 1.0 - u / 0.35
		ci.draw_rect(Rect2(p - Vector2(3.0, 3.0), Vector2(7.0, 7.0)), Color(PAL["gold"] as Color, 0.55 * a))
		ci.draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), Color(PAL["cream"] as Color, a))
	if u < 0.6 and not fred: # bright fissures out of it
		var L: float = 2.0 + 4.0 * minf(1.0, u * 3.0)
		var a2: float = 1.0 - u / 0.6
		for dv: Vector2 in [Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			ci.draw_line(p, (p + dv.normalized() * L).round(), Color(PAL["cream"] as Color, a2), 1.0)
	_draw_puff(ci, {"at": p, "seq": int(d["li"])}, float(d["t"]), u)


func _draw_crack(ci: CanvasItem, d: Dictionary, t: float, u: float, fred: bool) -> void:
	var at: Vector2 = d["at"] as Vector2
	var st: int = int(d["stage"])
	if t < (0.06 if fred else 0.10): # the link flashes: a gold star, bigger each step
		var L: float = float(2 + st) - (1.0 if fred else 0.0)
		for i: int in range(4):
			var sd: Vector2 = Vector2.from_angle(float(i) * PI * 0.5)
			ci.draw_line((at + sd + Vector2(0.0, 1.0)).round(), (at + sd * (L + 1.0) + Vector2(0.0, 1.0)).round(), Color(PAL["void"] as Color, 0.7), 1.0)
			ci.draw_line((at + sd).round(), (at + sd * (L + 1.0)).round(), PAL["gold"] as Color, 1.0)
		ci.draw_rect(Rect2(at - Vector2.ONE, Vector2(3.0, 3.0)), PAL["cream"] as Color)
	var dir: Vector2 = d["dir"] as Vector2
	var n: int = 2 + st # chips off the link, iron then dark, falling
	for i: int in range(n):
		var a: float = (float(i) - float(n - 1) * 0.5) * 0.7
		var v: Vector2 = (-dir).rotated(a) * (40.0 + 12.0 * float(i % 2))
		var sp: Vector2 = at + v * t + Vector2(0.0, 90.0 * t * t)
		ci.draw_rect(Rect2(sp.round(), Vector2.ONE), Color((PAL["stone"] if i % 2 == 0 else PAL["cream"]) as Color, 1.0 - u))


## Three pips by a hit link: one per bolt it has taken (its three states), gold filled, iron empty.
func _draw_pips(ci: CanvasItem, b: LxChandelierBoss, pd: Dictionary) -> void:
	var c: Dictionary = pd["c"] as Dictionary
	if bool(c.get("cut", false)): return
	var li: int = int(pd["li"])
	var st: int = Ordeal.stage_of(float((c["links"] as Array)[li]))
	var p: Vector2 = Ordeal.link_pos(b, c, li)
	var along: Vector2 = ((c["anchor"] as Vector2) - b.hook_point()).normalized()
	var side: Vector2 = Vector2(-along.y, along.x)
	if side.y > 0.0: side = -side # always on the upper side of the chain
	var fade: float = clampf((PIP_S - float(pd["t"])) / 0.4, 0.0, 1.0)
	for k: int in range(3):
		var q: Vector2 = (p + side * 7.0 + along * float(k - 1) * 4.0).round()
		ci.draw_rect(Rect2(q - Vector2.ONE, Vector2(4.0, 4.0)), Color(PAL["void"] as Color, 0.8 * fade))
		ci.draw_rect(Rect2(q, Vector2(2.0, 2.0)), Color((PAL["gold"] if k < st else PAL["dusk"]) as Color, fade))
		if k < st and k == st - 1: ci.draw_rect(Rect2(q, Vector2.ONE), Color(PAL["cream"] as Color, fade))


func _draw_puff(ci: CanvasItem, d: Dictionary, t: float, u: float) -> void:
	var at: Vector2 = d["at"] as Vector2
	var sq: int = int(d.get("seq", 0))
	for i: int in range(3):
		var x: float = float(i - 1) * 2.0 + sin(t * 5.0 + float(i + sq)) * 1.5
		var p: Vector2 = (at + Vector2(x, -2.0 - t * (16.0 + 4.0 * float(i)))).round()
		ci.draw_rect(Rect2(p, Vector2.ONE), Color((PAL["cream"] if i == 1 else PAL["stone"]) as Color, 0.8 * (1.0 - u)))


func _draw_seal(ci: CanvasItem, d: Dictionary, u: float) -> void:
	var at: Vector2 = d["at"] as Vector2
	var r: float = roundf(lerpf(7.0, 3.0, minf(1.0, u * 2.0))) # wax hardening onto the link: apricot cooling to stone
	var col: Color = (PAL["apricot"] as Color).lerp(PAL["stone"] as Color, u)
	ci.draw_arc(at, r, 0.0, TAU, 12, Color(col, 1.0 - u * 0.6), 1.0)
	_draw_puff(ci, d, float(d["t"]), u)


func _draw_pop(ci: CanvasItem, d: Dictionary, u: float) -> void:
	var at: Vector2 = d["at"] as Vector2
	for i: int in range(6):
		var p: Vector2 = (at + Vector2.from_angle(float(i) * TAU / 6.0) * (2.0 + 8.0 * u) + Vector2(0.0, 6.0 * u * u)).round()
		ci.draw_rect(Rect2(p, Vector2.ONE), Color(PAL["apricot"] as Color, 1.0 - u))


## A link flung from the tear: a tumbling iron ring (on edge, then flat), falling.
func _draw_debris(ci: CanvasItem, d: Dictionary, t: float, u: float) -> void:
	var p: Vector2 = ((d["at"] as Vector2) + (d["v"] as Vector2) * t + Vector2(0.0, 160.0 * t * t)).round()
	var a: float = 1.0 - clampf((u - 0.6) / 0.4, 0.0, 1.0)
	var flat: bool = int(t * 14.0 + float(d["seq"])) % 2 == 0
	var sz: Vector2 = Vector2(5.0, 4.0) if flat else Vector2(4.0, 5.0)
	ci.draw_rect(Rect2(p - Vector2.ONE, sz + Vector2(2.0, 2.0)), Color(PAL["void"] as Color, 0.8 * a))
	ci.draw_rect(Rect2(p, sz), Color((PAL["stone"] if int(d["seq"]) % 2 == 0 else PAL["coral"]) as Color, a))
	ci.draw_rect(Rect2(p + Vector2.ONE, sz - Vector2(2.0, 2.0)), Color(PAL["night"] as Color, a))


## The chain parting (D6 POLISH, Codex: "the chain snap that opens her heart is quick"): a big cream star held for the
## first frames, an opening cream ring on a void band, then the star fading; 0.55 s in all (drawing only).
func _draw_snap(ci: CanvasItem, d: Dictionary, u: float, fred: bool) -> void:
	var at: Vector2 = d["at"] as Vector2
	var hold: float = clampf((u - 0.25) / 0.75, 0.0, 1.0)
	var L: float = (6.0 if fred else 12.0) * (1.0 - hold * 0.6)
	var a: float = 1.0 - hold
	for i: int in range(8):
		var sd: Vector2 = Vector2.from_angle(float(i) * PI * 0.25 + PI * 0.125)
		var len_i: float = L if i % 2 == 0 else L * 0.55
		ci.draw_line((at + sd + Vector2.ONE).round(), (at + sd * (len_i + 1.0) + Vector2.ONE).round(), Color(PAL["void"] as Color, 0.7 * a), 2.0)
		ci.draw_line((at + sd).round(), (at + sd * len_i).round(), Color(PAL["cream"] as Color, a), 2.0 if i % 2 == 0 else 1.0)
	ci.draw_rect(Rect2(at - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), Color(PAL["cream"] as Color, a))
	if not fred:
		var rr: float = roundf(lerpf(6.0, 30.0, u))
		ci.draw_arc(at, rr, 0.0, TAU, 32, Color(PAL["void"] as Color, 0.7 * (1.0 - u)), 4.0)
		ci.draw_arc(at, rr, 0.0, TAU, 32, Color(PAL["cream"] as Color, 1.0 - u), 2.0)


## The cause shown: from the parted link a gold run of beads flies to her heart, which the tear has just opened.
func _draw_opens(ci: CanvasItem, d: Dictionary, u: float, fred: bool) -> void:
	var a: Vector2 = d["at"] as Vector2
	var bpt: Vector2 = d["to"] as Vector2
	var run: float = clampf(u / 0.55, 0.0, 1.0)
	var head: Vector2 = a.lerp(bpt, 1.0 - pow(1.0 - run, 2.0))
	var fade: float = 1.0 - clampf((u - 0.7) / 0.3, 0.0, 1.0)
	LxCueFx.dots(ci, a, head, PAL["gold"] as Color, 0.9 * fade, 4.0)
	ci.draw_rect(Rect2(head.round() - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), Color(PAL["void"] as Color, 0.8 * fade))
	ci.draw_rect(Rect2(head.round() - Vector2.ONE, Vector2(3.0, 3.0)), Color(PAL["gold"] as Color, fade))
	if run >= 1.0 and not fred:
		var g: float = clampf((u - 0.55) / 0.45, 0.0, 1.0)
		ci.draw_arc(bpt, roundf(lerpf(5.0, 16.0, g)), 0.0, TAU, 24, Color(PAL["gold"] as Color, 1.0 - g), 2.0)


func _draw_whip(ci: CanvasItem, d: Dictionary, u: float) -> void:
	var e: Vector2 = d["at"] as Vector2
	var f: Vector2 = d["from"] as Vector2
	var tip: Vector2 = e + (f - e) * (1.0 - minf(1.0, u * 1.6)) * 0.6 # the free end snapping back to its pillar
	ci.draw_line(e.round() + Vector2.ONE, tip.round() + Vector2.ONE, Color(PAL["void"] as Color, 0.7 * (1.0 - u)), 3.0)
	ci.draw_line(e.round(), tip.round(), Color(PAL["stone"] as Color, 1.0 - u), 2.0)
	ci.draw_rect(Rect2(tip.round() - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(PAL["cream"] as Color, 1.0 - u))


func _draw_dull(ci: CanvasItem, d: Dictionary, t: float, u: float, fred: bool) -> void:
	var at: Vector2 = d["at"] as Vector2
	var dir: Vector2 = d["dir"] as Vector2
	var nrm: Vector2 = Vector2(-dir.y, dir.x)
	var void_c: Color = PAL["void"] as Color
	var sky: Color = PAL["sky"] as Color
	if u < 0.45: # the iron that turned it: a flat glint across it, ice then sky
		var gl: float = 5.0 - u * 6.0
		ci.draw_line((at - nrm * gl + Vector2(0.0, 1.0)).round(), (at + nrm * gl + Vector2(0.0, 1.0)).round(), Color(void_c, 0.6), 1.0)
		ci.draw_line((at - nrm * gl).round(), (at + nrm * gl).round(), Color(PAL["ice"] if (u < 0.12 and not fred) else sky, 1.0 - u * 1.6), 1.0)
	if t < (0.05 if fred else 0.08): # the spark: four short points, an ice core
		var L: float = 4.0 - (1.0 if fred else 0.0)
		for i: int in range(4):
			var sd: Vector2 = Vector2.from_angle(float(i) * PI * 0.5 + PI * 0.25)
			ci.draw_line((at + sd + Vector2.ONE).round(), (at + sd * (L + 1.0) + Vector2.ONE).round(), Color(void_c, 0.7), 1.0)
			ci.draw_line((at + sd).round(), (at + sd * (L + 1.0)).round(), sky, 1.0)
		ci.draw_rect(Rect2(at, Vector2.ONE), sky if fred else PAL["ice"] as Color)
	var side: float = 1.0 if int(d.get("seq", 0)) % 2 == 0 else -1.0
	for i: int in range(3): # chips kicked back, sky then stone
		var a: float = (float(i) - 1.0) * 0.55 + side * 0.3
		var sp: Vector2 = at + (-dir).rotated(a) * (70.0 + 18.0 * float(i % 2)) * t * (1.0 - u * 0.5) + Vector2(0.0, 30.0 * t * t)
		var sa: float = 1.0 - clampf((u - 0.3) / 0.7, 0.0, 1.0)
		var sz: Vector2 = Vector2(2.0, 2.0) if u < 0.5 else Vector2.ONE # kicked back at the shooter, big enough to see at 1x
		ci.draw_rect(Rect2(sp.round() - Vector2.ONE, sz + Vector2(2.0, 2.0)), Color(void_c, 0.5 * sa))
		ci.draw_rect(Rect2(sp.round(), sz), Color((sky if u < 0.5 else PAL["stone"] as Color), sa))


func _draw_bite(ci: CanvasItem, d: Dictionary, u: float, fred: bool) -> void:
	var cap: Vector2 = (d["at"] as Vector2).round()
	var gap: float = roundf(lerpf(8.0, 3.0, minf(1.0, u * 5.0))) # the two shoes slam shut on the pulley
	for sd: float in [-1.0, 1.0]:
		ci.draw_rect(Rect2(cap + Vector2(sd * gap - 2.0, -4.0), Vector2(4.0, 8.0)), Color(PAL["void"] as Color, 0.7))
		ci.draw_rect(Rect2(cap + Vector2(sd * gap - 1.0, -3.0), Vector2(3.0, 6.0)), PAL["sky"] as Color)
	if u < 0.45: # sparks off the bite
		var n: int = 4 if fred else 8
		for i: int in range(n):
			var p: Vector2 = (cap + Vector2.from_angle(float(i) * TAU / float(n) + 0.4) * (4.0 + 18.0 * u)).round()
			ci.draw_rect(Rect2(p, Vector2(2.0, 2.0) if i % 2 == 0 else Vector2.ONE), Color(PAL["ice"] as Color, 1.0 - u / 0.45))


func _draw_pull(ci: CanvasItem, d: Dictionary, u: float) -> void:
	var a: Vector2 = d["at"] as Vector2
	var e: Vector2 = d["to"] as Vector2
	for i: int in range(4): # the sconce's light, streamed off to whoever took it
		var k: float = clampf(u * 1.4 - float(i) * 0.12, 0.0, 1.0)
		if k <= 0.0 or k >= 1.0: continue
		var p: Vector2 = a.lerp(e, k * k) + Vector2(0.0, -sin(PI * k) * 10.0)
		ci.draw_rect(Rect2(p.round() - Vector2.ONE, Vector2(2.0, 2.0)), Color((PAL["apricot"] as Color).lerp(PAL["sky"] as Color, k), 1.0 - k * 0.5))


func _draw_relit(ci: CanvasItem, d: Dictionary, u: float, fred: bool) -> void:
	var at: Vector2 = (d["at"] as Vector2).round()
	var from: Vector2 = d["from"] as Vector2
	if u < 0.3: # the streak in from the Dawn bell (its last stretch)
		var k: float = u / 0.3
		var tail: Vector2 = at + (from - at).limit_length(40.0) * (1.0 - k)
		ci.draw_line(tail.round(), at, Color(PAL["gold"] as Color, 0.9), 1.0)
	else: # the sconce catches: a gold ring and rays out of it, a cream flare
		var k2: float = (u - 0.3) / 0.7
		ci.draw_arc(at, roundf(4.0 + 16.0 * k2), 0.0, TAU, 20, Color(PAL["gold"] as Color, 1.0 - k2), 2.0 if k2 < 0.4 else 1.0)
		if not fred:
			for i: int in range(6):
				var dv: Vector2 = Vector2.from_angle(TAU * float(i) / 6.0 + 0.3)
				ci.draw_line((at + dv * (5.0 + 10.0 * k2)).round(), (at + dv * (8.0 + 14.0 * k2)).round(), Color(PAL["apricot"] as Color, 1.0 - k2), 1.0)
		if k2 < 0.35:
			ci.draw_rect(Rect2(at - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), Color(PAL["cream"] as Color, (0.6 if fred else 1.0) * (1.0 - k2 / 0.35)))


## Wick's lantern pool closing in (sky, to the night's pool) or opening out (gold): a dotted ring that follows it.
func _draw_pool(ci: CanvasItem, d: Dictionary, u: float, fred: bool) -> void:
	var lp: Vector2 = _lantern_pos()
	var close: bool = bool(d["close"])
	var e: float = u * u * (3.0 - 2.0 * u)
	var r: float = lerpf(100.0, 66.0, e) if close else lerpf(66.0, 104.0, e)
	var col: Color = (PAL["sky"] if close else PAL["gold"]) as Color
	var a: float = (1.0 - u * u) * (0.6 if fred else 0.95)
	ci.draw_arc(lp.round(), roundf(r), 0.0, TAU, 48, Color(PAL["void"] as Color, 0.5 * a), 3.0)
	ci.draw_arc(lp.round(), roundf(r), 0.0, TAU, 48, Color(col, a), 1.0)
	ci.draw_arc(lp.round(), roundf(r + (5.0 if close else -5.0)), 0.0, TAU, 48, Color(col, 0.45 * a), 1.0) # its wake
	if close and u < 0.5: # the lantern's own glow pinched (a tight ring round the lantern)
		ci.draw_arc(lp.round(), 5.0, 0.0, TAU, 12, Color(PAL["sky"] as Color, 1.0 - u * 2.0), 1.0)
