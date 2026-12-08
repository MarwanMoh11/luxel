extends RefCounted
## D4J: breaking a guy chain is an ordeal (docs/fullgame/compete/work/D4J_CHANDELIER.md). Each guy chain carries three
## shackle links (30 / 55 / 80 % from the crown to its pillar). The bells drive it, one job each:
##   War   the chains go brittle (b.brittle_t); while brittle and lit, every bolt on a chain cracks its nearest
##         unbroken link a step (LINK_HP bolts a link; the cracks stay).
##   (her) she re-forges: every few seconds a bead of hot wax runs from her crown down the most cracked chain and seals
##         a link (BEAD_HEAL); one bolt pops the bead on the way.
##   slack all three links cracked through: she lets that chain go slack (it sags; it can't snap while slack).
##   Dusk  brings the night (every sconce out, she has no snuff move of her own) and brakes the pillar pulleys
##         (BRAKE_S): a cracked-through chain is hauled taut, and she answers at once with a big move: when it commits
##         she tears that chain herself (its line was warned as a danger lane all through the move's tell).
##   Dawn  relights the sconces (the pillars hear it themselves); a dark room can't be cracked.
## On the king chain alone each bell's song climbs it as a band (KING_BAND_S); all three bands at once shatter it.
## State lives in the brain's chain dicts ("links", "slack_t") and here; drawing is draw_chain.gd's.

const LINK_U: Array[float] = [0.30, 0.55, 0.80]
const LINK_HP: float = 3.0 # bolts to crack one link through (9 a chain)
const VAULT_CRACK: float = 1.0 # the vault's chain: each link starts one bolt cracked (6 bolts for that chain, not 9)
const REFORGE_S: Array[float] = [6.5, 6.5, 6.5, 6.0, 6.0] # by dance level (late levels 6.0 / 5.5 -> 6.5 / 6.0: the 70-90 s target)
const BEAD_S: float = 1.6
const BEAD_HEAL: float = 2.0
const BEAD_HIT_PX: float = 6.0
const BRAKE_S: float = 6.0 # Assist-scaled
const KING_BAND_S: float = 6.5 # Assist-scaled: ring, run, ring (the three bells stand at three corners); 5.0 -> 6.5 cut the retries
const BIG_MOVES: PackedStringArray = ["swing", "galop", "plunge", "promenade", "pirouette"]
const FIRST_CHAIN_NO_BRAKE: bool = false # Marwan's fallback: the first chain tears on her next big move without Dusk
const TONES: PackedStringArray = ["war", "dawn", "dusk"]
const UI := preload("res://luxel/bosses/chandelier/chandelier_ui.gd")

var braked_t: float = 0.0
var clock: float = 0.0 ## D7: a clock that never resets (anim_t does, at phase resets): the bar icons' stamps
var reforge_t: float = 0.0
var bead: Dictionary = {} # {c (chain dict), li, t, dur}
var bands: Dictionary = {"war": 0.0, "dawn": 0.0, "dusk": 0.0}
var tear_chain: Dictionary = {}
var force_big: bool = false
var strain_t: float = 0.0
var now_key: String = "" ## D8 CHANDUI: the "what now" pictogram's target, and since when (its pop)
var now_at: float = -99.0
var tear_fly: Dictionary = {} ## D8 CHANDUI: {from (world), at, lo, hi}: a torn chain's link flying into her bar
var stats: Dictionary = {"cracks": 0, "pops": 0, "seals": 0, "tears": 0, "brakes": 0, "throughs": 0}


func reset() -> void:
	braked_t = 0.0; reforge_t = 0.0; bead = {}; tear_chain = {}; force_big = false; strain_t = 0.0; tear_fly = {}
	for t: String in TONES: bands[t] = 0.0
	for k: String in stats.keys(): stats[k] = 0


## `vault`: the chain the Velvet Vault worked loose (the right verdict) starts with each link cracked VAULT_CRACK.
static func init_chain(c: Dictionary, vault: bool = false) -> void:
	var v: float = VAULT_CRACK if vault else 0.0
	c["links"] = [v, v, v]
	c["slack_t"] = 0.0
	c["seal_t"] = [0.0, 0.0, 0.0]


static func stage_of(v: float) -> int:
	if v <= 0.0: return 0
	if v < LINK_HP * 0.5: return 1
	if v < LINK_HP: return 2
	return 3


static func through(c: Dictionary) -> bool:
	if bool(c.get("cut", false)) or not c.has("links"): return false
	for v: Variant in (c["links"] as Array):
		if float(v) < LINK_HP: return false
	return true


static func damage(c: Dictionary) -> float:
	var s: float = 0.0
	for v: Variant in (c.get("links", []) as Array): s += float(v)
	return s


## A link's place on the chain as drawn now (a slack chain sags; see sag()).
static func link_pos(b: LxChandelierBoss, c: Dictionary, li: int) -> Vector2:
	var u: float = LINK_U[li]
	return chain_point(b, c, u)


static func chain_point(b: LxChandelierBoss, c: Dictionary, u: float) -> Vector2:
	var a: Vector2 = b.hook_point()
	var e: Vector2 = c["anchor"] as Vector2
	return a.lerp(e, u) + Vector2(0.0, sag(b, c) * sin(PI * u))


## How far a slack chain hangs below its line (px): it eases in as it goes slack and is hauled taut by the brake.
static func sag(b: LxChandelierBoss, c: Dictionary) -> float:
	if not through(c): return 0.0
	var k: float = clampf(float(c.get("slack_t", 0.0)) / 0.5, 0.0, 1.0)
	if b.ordeal != null and b.ordeal.braked_t > 0.0: return 0.0
	return 11.0 * k


func is_braked() -> bool: return braked_t > 0.0


func any_through(b: LxChandelierBoss) -> bool:
	for c: Dictionary in b.chains:
		if through(c): return true
	return false


## A chain her next big move will tear: cracked through and braked (or, with the fallback on, the very first chain).
func tearable(b: LxChandelierBoss) -> Dictionary:
	var first: bool = FIRST_CHAIN_NO_BRAKE and b.corners_left() == b.corners_start
	if braked_t <= 0.0 and not first: return {}
	for c: Dictionary in b.chains:
		if through(c): return c
	return {}


# ---- bolts --------------------------------------------------------------------------------------------------------

## A bolt struck chain c at p while it was brittle and lit: crack the unbroken link nearest the strike one step.
func crack_at(b: LxChandelierBoss, c: Dictionary, p: Vector2, dir: Vector2 = Vector2.ZERO) -> bool:
	if through(c): return false
	var links: Array = c["links"] as Array
	var best: int = -1
	var bd: float = INF
	for li: int in range(links.size()):
		if float(links[li]) >= LINK_HP: continue
		var d: float = link_pos(b, c, li).distance_to(p)
		if d < bd:
			bd = d; best = li
	if best < 0: return false
	var before: int = stage_of(float(links[best]))
	links[best] = minf(LINK_HP, float(links[best]) + 1.0)
	c["hit_at"] = clock; c["hit_li"] = best # D7: the bar's icon for this chain pulses (bar_pips)
	var after: int = stage_of(float(links[best]))
	stats["cracks"] = int(stats["cracks"]) + 1
	var at: Vector2 = link_pos(b, c, best)
	if after != before:
		b.stage.play_sfx("d4j_chand_link_crack%d" % clampi(after, 1, 3), at)
	b.cues.crack(b, c, best, after, at, dir if dir != Vector2.ZERO else (at - p).normalized()) # D4J feedback: sparks, pips
	if through(c):
		stats["throughs"] = int(stats["throughs"]) + 1
		c["slack_t"] = 0.0
		b.stage.play_sfx("d4j_chand_link_through", at)
		b.stage.play_sfx("d4j_chand_slack", c["anchor"] as Vector2)
		b.stage.shake(0.08)
		if bead.get("c") == c: bead = {}
		_thread(b, "dusk", c["anchor"] as Vector2, 1.4) # the Dusk bell answers: the wordless teach
		b.cues.slack(b, c)
	return true


## A bolt at p: does it pop the running bead?
func pop_bead_at(b: LxChandelierBoss, p: Vector2) -> bool:
	if bead.is_empty(): return false
	if bead_pos(b).distance_to(p) > BEAD_HIT_PX: return false
	stats["pops"] = int(stats["pops"]) + 1
	b.stage.play_sfx("d4j_chand_bead_pop", p)
	b.cues.pop(p)
	if is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"):
		Lx.player.call("spawn_sparks", p, Vector2.UP, 4, LxPalette.PAL["apricot"] as Color, 20.0, 60.0, 0.25)
	bead = {}
	reforge_t = _period(b)
	return true


func bead_pos(b: LxChandelierBoss) -> Vector2:
	if bead.is_empty(): return Vector2.INF
	var c: Dictionary = bead["c"] as Dictionary
	var k: float = clampf(float(bead["t"]) / float(bead["dur"]), 0.0, 1.0)
	return chain_point(b, c, LINK_U[int(bead["li"])] * k)


func _period(b: LxChandelierBoss) -> float:
	return REFORGE_S[clampi(b.dance_level(), 0, REFORGE_S.size() - 1)]


# ---- the tick -----------------------------------------------------------------------------------------------------

func tick(b: LxChandelierBoss, dt: float) -> void:
	clock += dt
	for t: String in TONES:
		bands[t] = maxf(0.0, float(bands[t]) - dt)
	if braked_t > 0.0:
		braked_t = maxf(0.0, braked_t - dt)
		if braked_t <= 0.0:
			for p: LxInteractable in b._pillars(): p.call("set_braked", false)
	strain_t = maxf(0.0, strain_t - dt)
	for c: Dictionary in b.chains:
		if through(c): c["slack_t"] = float(c.get("slack_t", 0.0)) + dt
		var st: Array = c.get("seal_t", []) as Array
		for i: int in range(st.size()): st[i] = maxf(0.0, float(st[i]) - dt)
	if not b.engaged or b.grounded or b.chord_done or b.boss_state == LxBossBase.BossState.DEATH:
		bead = {}
		return
	if not bead.is_empty():
		var c2: Dictionary = bead["c"] as Dictionary
		if bool(c2.get("cut", false)):
			bead = {}
		else:
			bead["t"] = float(bead["t"]) + dt
			if float(bead["t"]) >= float(bead["dur"]):
				_seal(b, c2, int(bead["li"]))
				bead = {}
				reforge_t = _period(b)
		return
	if braked_t > 0.0 or b.boss_state in [LxBossBase.BossState.INTRO, LxBossBase.BossState.STAGGER, LxBossBase.BossState.PHASE_SHIFT]:
		return # the brake holds the chains still; she can't pour wax while she is down
	reforge_t -= dt
	if reforge_t > 0.0: return
	var pick: Dictionary = {}
	var pd: float = 0.0
	for c: Dictionary in b.chains:
		if bool(c["cut"]): continue
		var d: float = damage(c)
		if d > pd:
			pd = d; pick = c
	if pick.is_empty():
		reforge_t = 1.0
		return
	var links: Array = pick["links"] as Array
	var li: int = 0
	for i: int in range(links.size()):
		if float(links[i]) > float(links[li]): li = i
	bead = {"c": pick, "li": li, "t": 0.0, "dur": BEAD_S * b.get_tell_scale()}
	b.stage.play_sfx("d4j_chand_bead_drip", b.hook_point())


func _seal(b: LxChandelierBoss, c: Dictionary, li: int) -> void:
	var links: Array = c["links"] as Array
	var was_through: bool = through(c)
	links[li] = maxf(0.0, float(links[li]) - BEAD_HEAL)
	(c["seal_t"] as Array)[li] = 1.2
	c["seal_at"] = clock; c["seal_li"] = li # D8 CHANDUI: the chain's bar shows the wax put back
	stats["seals"] = int(stats["seals"]) + 1
	if was_through: c["slack_t"] = 0.0
	b.stage.play_sfx("d4j_chand_bead_seal", link_pos(b, c, li))
	b.cues.seal(link_pos(b, c, li))


# ---- the bells ----------------------------------------------------------------------------------------------------

## A bell's wave reached her. Returns true when it was taken (the brain does nothing more with it).
func on_ring(b: LxChandelierBoss, tone: String) -> void:
	if b.king_ready():
		b.cues.on_bell(b, tone)
		bands[tone] = KING_BAND_S * b.get_tell_scale()
		b.stage.play_sfx("d4j_chand_band_" + tone, b.hook_point())
		var all_on: bool = true
		for t: String in TONES:
			if float(bands[t]) <= 0.0: all_on = false
		if all_on:
			b._chord()
		if tone == "dusk": b._snuff_all()
		return
	match tone:
		"war":
			if b.corners_left() <= 0: return
			b.cues.on_bell(b, tone) # D4J feedback: each link flashes hot as the song reaches it
			if b.boss_state == LxBossBase.BossState.INTRO:
				b.demo_brittle_t = b.state_timer + 0.5 # the intro's lesson: watch, don't crack
				b._song_to_chains("war")
				return
			b._song_to_chains("war")
			b.brittle_t = b.HANG_BRITTLE_S * b.get_tell_scale()
			if b.boss_state == LxBossBase.BossState.READY: b.cooldown = 0.0 # she answers the bell at once
			b.stage.shake(0.10)
			b.stage.play_sfx("harbor_creak", b.pos)
		"dusk":
			if b.boss_state == LxBossBase.BossState.INTRO: return
			b.cues.on_bell(b, tone) # D4J feedback: the clamps bite as the song reaches the pillars
			b._snuff_all()
			b.floor_fx.douse_all(b)
			b._song_to_chains("dusk")
			braked_t = BRAKE_S * b.get_tell_scale()
			stats["brakes"] = int(stats["brakes"]) + 1
			for p: LxInteractable in b._pillars(): p.call("set_braked", true, b.cues.front_delay(b, p.call("chain_anchor") as Vector2)) # as the wave reaches it
			b.stage.play_sfx("d4j_chand_brake", b.hook_point())
			bead = {}
			if not tearable(b).is_empty():
				force_big = true
				strain_t = braked_t
				b.stage.play_sfx("d4j_chand_strain", b.hook_point())
				if b.boss_state == LxBossBase.BossState.READY: b.cooldown = 0.0
		"dawn":
			b.cues.on_bell(b, tone) # the pillars relight themselves (each with its burst); the Dawn song stuns the brood


func _thread(b: LxChandelierBoss, tone: String, to: Vector2, dur: float) -> void:
	var bl: LxInteractable = b.bell_of(tone)
	if bl == null: return
	b.link_fx.append({"a": bl.pos + Vector2(0.0, -10.0), "b": to, "t": 0.0, "dur": dur, "col": col_of(tone)})
	if "_swing_t" in bl: bl.set("_swing_t", 0.6)


static func col_of(tone: String) -> String:
	return "coral" if tone == "war" else ("gold" if tone == "dawn" else "sky")


# ---- her moves --------------------------------------------------------------------------------------------------

## A big move's tell starts: if a chain is ready to tear, its line is warned as a danger lane for the whole tell.
func on_tell(b: LxChandelierBoss, id: String) -> void:
	tear_chain = {}
	if not BIG_MOVES.has(id): return
	var c: Dictionary = tearable(b)
	if c.is_empty(): return
	tear_chain = c
	force_big = false
	b.ground.warn_lane(b.hook_point(), c["anchor"] as Vector2, 6.0, b._base_tell(), 1.0, "coral", "cream")


## Her move commits: the chain she hauls on parts under her weight.
func on_commit(b: LxChandelierBoss, _id: String) -> void:
	if tear_chain.is_empty(): return
	var c: Dictionary = tear_chain
	tear_chain = {}
	if bool(c.get("cut", false)) or not through(c): return
	stats["tears"] = int(stats["tears"]) + 1
	braked_t = 0.0
	strain_t = 0.0
	for p: LxInteractable in b._pillars(): p.call("set_braked", false)
	var from: Vector2 = chain_point(b, c, 0.55)
	b._tear(c)
	var mh: float = maxf(1.0, b.max_hp)
	var fl: float = b._hp_floor()
	tear_fly = {"from": from, "at": clock, "lo": fl / mh, "hi": (fl + b.HP_FLOOR_SPAN / maxf(1.0, float(b.corners_start))) / mh}


## The bells that answer the fight right now (edge pips, Pip): Dawn in the dark (unless a braked chain is about to tear),
## Dusk for a cracked-through chain, War when nothing is brittle; on the king chain every band that is missing.
func answer_tones(b: LxChandelierBoss) -> Array[String]:
	var out: Array[String] = []
	if not b.engaged or b.grounded or b.chord_done:
		return out
	if b.king_ready():
		for t: String in TONES:
			if float(bands[t]) <= 0.0: out.append(t)
		return out
	if not b.room_lit():
		if tearable(b).is_empty(): out.append("dawn")
		return out
	if any_through(b) and braked_t <= 0.0:
		out.append("dusk")
	elif b.corners_left() > 0 and b.brittle_t <= 0.0:
		out.append("war")
	return out


## D6 (blind round 4: "four chain pips on her bar, so early shots visibly count"); D7 CHANDCLAR (blind round 5, C #1:
## "the boss bar ... gives almost no feedback during the first chain sequence"): the bar's payload (boss_hud.gd draws
## it). One dict a guy chain, left to right by its pillar: v 0 untouched .. 0.9 every link cracked through, 1.0 torn;
## links (each 0..LINK_HP), hit / hit_li (s since its last crack, which link), dull (s since a bolt clinked off it),
## cut_age (s since it tore), through, braked. `floor`: the share of her life the chains still hold (_hp_floor), so
## the bar draws that part chained; `open`: her heart is open now; `window`: War's crack window is running.
static func bar_pips(b: LxChandelierBoss) -> Dictionary:
	var cs: Array = b.chains.duplicate()
	cs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return (x["anchor"] as Vector2).x < (y["anchor"] as Vector2).x)
	var out: Array = []
	for c: Dictionary in cs:
		out.append(pip_of(b, c))
	var mh: float = maxf(1.0, b.max_hp)
	var now: Array[Dictionary] = UI.now_targets(b)
	if b.ordeal != null:
		var key: String = ",".join(now.map(func(e: Dictionary) -> String: return str(e["k"]) + str(e.get("tone", ""))))
		if key != b.ordeal.now_key: b.ordeal.now_key = key; b.ordeal.now_at = b.ordeal.clock
	var tf: Dictionary = b.ordeal.tear_fly if b.ordeal != null else {}
	var seg: Array = [] if tf.is_empty() else [float(tf["lo"]), float(tf["hi"]), b.ordeal.clock - float(tf["at"]) - UI.FLY_S]
	return {"torn": b.corners_start - b.corners_left(), "total": b.corners_start, "held": clampf(b._hp_floor() / mh, 0.0, 1.0), "seg_flash": seg, "now": now, "now_age": (b.ordeal.clock - b.ordeal.now_at) if b.ordeal != null else 99.0, "chains": out, "floor": clampf(b._hp_floor() / mh, 0.0, 1.0),
		"step": (b.HP_FLOOR_SPAN / maxf(1.0, float(b.corners_start))) / mh if b.corners_start > 0 else 0.0,
		"open": b.heart_open() and b.boss_state != LxBossBase.BossState.DEATH,
		"window": b.brittle_t > 0.0 and b.can_crack() and b.room_lit(), "king": b.king_ready(),
		"v2": UI.on(), "notches": UI.floor_notches(b)} # D8 CHANDUI: a plain bar, one tick a chain (`-- chandui=0`: D7)


## One chain's state for its shackle icon (the bar's, and the one by its pillar: draw.gd).
static func pip_of(b: LxChandelierBoss, c: Dictionary) -> Dictionary:
	var now: float = b.ordeal.clock if b.ordeal != null else 0.0
	var tot: float = 0.0
	var lv: Array = []
	for v: Variant in (c.get("links", []) as Array):
		tot += clampf(float(v), 0.0, LINK_HP)
		lv.append(clampf(float(v), 0.0, LINK_HP) / LINK_HP)
	var cut: bool = bool(c.get("cut", false))
	return {"v": 1.0 if cut else 0.9 * tot / (LINK_HP * 3.0), "links": lv, "cut": cut,
		"hit": now - float(c.get("hit_at", -99.0)), "hit_li": int(c.get("hit_li", -1)),
		"dull": now - float(c.get("dull_at", -99.0)), "cut_age": now - float(c.get("cut_at", -99.0)),
		"through": through(c), "braked": through(c) and b.ordeal != null and b.ordeal.is_braked(),
		"corner": corner_of(b, c), "dark": not b.room_lit()}


## Which corner of the ballroom a chain's pillar stands in (signs of x and y from the middle of the four anchors): the
## icon marks that corner, so its slot on the bar and its icon in the room name the same pillar (Codex, D7: "all four
## empty badges look identical").
static func corner_of(b: LxChandelierBoss, c: Dictionary) -> Vector2:
	var mid := Vector2.ZERO
	for o: Dictionary in b.chains: mid += o["anchor"] as Vector2
	mid /= maxf(1.0, float(b.chains.size()))
	var d: Vector2 = (c["anchor"] as Vector2) - mid
	return Vector2(-1.0 if d.x < 0.0 else 1.0, -1.0 if d.y < 0.0 else 1.0)
