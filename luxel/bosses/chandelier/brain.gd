class_name LxChandelierBoss
extends LxBossBase
## Island 1 major boss: the Chandelier, the Last Dancer (1:manor_r11, the Grand Ballroom). Design and the D4J rebuild:
## docs/fullgame/compete/work/D4J_CHANDELIER.md (and docs/fullgame/level_qa/manor_r11_review.md before it).
## She hangs from the ceiling rose by her king chain, steadied by four guy chains to the capitals of the four ballroom
## pillars (`mb_pillar`, which carry the sconces too); after a right verdict (`chandelier_chain_cut`) the vault's chain
## (the pillar with `verdict_cut`) starts cracked (Marwan, 2026-12-05: "all ropes connected starting off").
## Her iron cage turns every hit while she hangs; cold chains only clink. You beat her by conducting the ballroom:
##   War   cracks: the chains go brittle and bolts crack their shackle links (three a chain; she re-forges them with
##         beads of wax, one bolt pops a bead) until a chain is cracked through and goes slack;
##   Dusk  brakes the pulleys and brings the night (her own blackout is gone: the dark is the player's choice); she
##         answers at once with a big move and tears the braked chain herself (its line warned all through the tell);
##         she drops, her heart open;
##   Dawn  brings the light back (a dark room can't be cracked);
##   king  on the king chain alone, the three songs together shatter it (chandelier_ordeal.gd).
## Each lost chain frees her into a wilder dance (chandelier_dance.gd: minuet, waltz, galop, pirouette, the Last Dance),
## the floor joins in (chandelier_floor.gd: wax pools; the lean) and her brood comes in waves (chandelier_brood.gd).
## All damage is warned on the floor (LxBossGround decals, chandelier_zones.gd's bands and candle rows); one hit per
## attack (emit_boss_damage below).

const Draw := preload("res://luxel/bosses/chandelier/draw.gd")
const Brood := preload("res://luxel/bosses/chandelier/chandelier_brood.gd") # the candle rings a snapped chain shakes loose
const Chains := preload("res://luxel/bosses/chandelier/chandelier_chains.gd") # bolts on the chains: snap, clink
const Retry := preload("res://luxel/bosses/chandelier/chandelier_retry.gd") # a death in the visit keeps snapped chains
const Motion := preload("res://luxel/bosses/chandelier/chandelier_motion.gd") # sway, anticipation, follow-through
const Pend := preload("res://luxel/bosses/chandelier/chandelier_pendulum.gd") # D4H: she swings from her tiara
const Hurt := preload("res://luxel/bosses/chandelier/chandelier_hurt.gd") # damage per phase, hurt pose, impact
const Ordeal := preload("res://luxel/bosses/chandelier/chandelier_ordeal.gd") # D4J: links, beads, slack, brake, tear, chord
const Dance := preload("res://luxel/bosses/chandelier/chandelier_dance.gd") # D4J: her moves by dance level
const Floor := preload("res://luxel/bosses/chandelier/chandelier_floor.gd") # D4J: wax pools and the lean
const Zones := preload("res://luxel/bosses/chandelier/chandelier_zones.gd") # D4J: promenade bands, candle rows
const Poses := preload("res://luxel/bosses/chandelier/chandelier_poses.gd") # D4J: strain, torn, drink, new commits
const Turns := preload("res://luxel/bosses/chandelier/chandelier_turns.gd") # D4J: her minions strike in her gaps
const Scar := preload("res://luxel/bosses/chandelier/chandelier_scar.gd") # D4J: the vault's cracked chain, its glint
const Cues := preload("res://luxel/bosses/chandelier/chandelier_cues.gd") # D4J: every cause -> effect, shown

const HANG_BRITTLE_S: float = 7.0 # D4J: one War ring is about one chain's worth of cracking (5.5 -> 7.0: the 70-90 s target)
const SNAP_DROP_S: float = 2.7 # D4J (2026-12-05): 3.0 -> 2.7, the 4-chain fight to ~90 s (the stagger after a tear)
const FALL_S: float = 0.7
const GROUNDED_STUN_S: float = 1.4
const DRINK_S: float = 1.6 # the Last Dance's opening (she drinks every light)
const CHAIN_HIT_PX: float = 5.0
const SWING_R: Array[float] = [150.0, 132.0, 104.0, 84.0, 64.0] # by guy chains left: 0 (king alone) .. 4
const HP_FLOOR_BASE: float = 4.0 # D4J (2026-12-05): each open-heart window takes ~9 of her 40 (was 20 + 20: 5 a window, 20 left
const HP_FLOOR_SPAN: float = 36.0 # after the chord), so once the chains are down she falls fast: the ordeal is the chains
const HANG_H: float = 44.0 # the crown ring, where the chains meet (sprite anchor 62 px below the frame top)

var rose: Vector2 = Vector2.ZERO
var chains: Array[Dictionary] = [] # {id, anchor (pillar capital), pillar_id, cut, flash_t}
var corners_start: int = 4
var brittle_t: float = 0.0
var grounded: bool = false
var falling_t: float = 0.0
var chord_done: bool = false
var drop_y: float = 0.0
var _pending_phase: int = 0
var _pillar_cache: Array[LxInteractable] = []
var _overlay_layer: CanvasLayer = null
var _overlay: Node2D = null
var _chain_node: Node2D = null
var _floor_node: Node2D = null
var _clinks: int = 0
var _king_flash: float = 0.0
var _dark_base: float = -1.0
var veil_amt: float = 0.0 # the blackout veil (0..1), drawn by Draw.draw_overlay above the darkness layer
var _sweep_a: Vector2 = Vector2.ZERO
var _sweep_b: Vector2 = Vector2.ZERO
var _plunge_c: Vector2 = Vector2.ZERO
var _x2_a: Vector2 = Vector2.ZERO; var _x2_b: Vector2 = Vector2.ZERO # the figure of eight's second line
var _arc_r: float = 0.0; var _arc_a0: float = 0.0; var _arc_a1: float = 0.0 # the promenade
var _lean_side: float = 1.0
var _attack_serial: int = 0
var _hit_serial: int = -1
var _level_seen: int = -1
var _drink_snuff_t: float = 0.0
var ordeal := Ordeal.new()
var floor_fx := Floor.new()
var zones := Zones.new()
var poses := Poses.new()
var song_fx: Array[Dictionary] = [] # beads running along a chain: {a, b, t, delay, dur, col}
var link_fx: Array[Dictionary] = [] # a dotted thread from a bell to what it moves: {a, b, t, dur, col}
var demo_brittle_t: float = 0.0 # the intro's lesson: chains look brittle but can't snap
var cage_flash_t: float = 0.0
var cage_at: Vector2 = Vector2.ZERO # where the cage last turned a bolt (world; draw.gd's glint)
var _cage_clink_cd: float = 0.0; var _cage_call_cd: float = 0.0
var _bells: Dictionary = {}
var _link_cd: float = 0.0
var brood := Brood.new()
var turns := Turns.new() # the room's one attack turn, lent to a ready minion once her strike is spent
var candle_vis: float = 1.0 # the painted candles (draw.gd), faded out while a tilting pose plays
var hurt_fx := Hurt.new()
var pend := Pend.new() # the pendulum swing (drawing only)
var scar := Scar.new() # the chain the vault cracked: its one glint (drawing only)
var cues := Cues.new() # the feedback pass: bells, hits, wax, slack, brake, tear, the lantern pool (look and sound only)
var clock := LxAnimClock.new() # one-shot anims from frame 0; gait() for the drift and sway (kit/anim_clock.gd)
var ball := preload("res://luxel/bosses/chandelier/chandelier_ball.gd").new() # CUT BALL: her first entrance, once a save


func _init() -> void:
	super._init()
	kind = "chandelier"
	boss_id = "chandelier"
	boss_name_key = "ISL1_BOSS_CHAND"
	island_id = 1
	is_miniboss = false
	reward_heart = "none" # pack heart "half" is paid once by LxBossHud
	music_cue = "isl1_boss_minor_p1"
	music_p2_cue = "isl1_boss_minor_p2"
	max_hp = 40.0
	hp = 40.0
	body_radius = 12.5
	move_speed = 40.0
	stagger_threshold = 999.0 # it only staggers when a chain snaps
	stagger_duration = SNAP_DROP_S
	post_stagger_immunity = 0.0
	owed_max = 6.0 # it attacks slowly: a snapped chain waits for its next swing (no snap after snap)
	post_recover_cd = 0.35
	intro_duration = 2.0 # long enough to watch the War bell's song crack the chains and cool again
	phase_shift_duration = 0.9
	death_duration = 2.2
	shard_drop = 34
	set_meta(&"has_damage_art", true) # its sheets show the damage per phase: no generic cracks (hit_react)
	set_meta(&"no_phase_sigil", true) # D4C N4: no rune ring at its feet in phase 2+ (damage_fx.draw_phase_sigil, once it reads this)


func is_flying() -> bool: return not grounded


func _configure_boss(spec: Dictionary) -> void:
	configure_phases([0.66, 0.33]) # three phases; driven by the chains, not by hp (see _check_phase_thresholds)
	set_meta(&"lx_foe_rim", true) # D4H: READABLE's moon rim over the darkness (luxel/world/foe_lights.gd), as every dark foe
	set_meta(&"lx_foe_read", true) # D9 INTEGRATE: FOEREAD lifts her drawn art above the night (luxel/world/foe_read.gd); visual only
	var pr: Dictionary = spec.get("props", {}) as Dictionary if spec.get("props") is Dictionary else {}
	var rv: Variant = pr.get("rose", null)
	rose = Vector2(float((rv as Array)[0]), float((rv as Array)[1])) if rv is Array and (rv as Array).size() >= 2 else arena_rect.get_center()
	Dance.register(self)

## The kit's decals scale their own duration by Assist; pass the base tell so decal and commit end together.
func _base_tell() -> float:
	return last_tell_duration / maxf(0.01, get_tell_scale())


func _clamp_swing(p: Vector2) -> Vector2:
	var r: float = swing_radius()
	var off: Vector2 = p - rose
	return rose + off.limit_length(r)


func swing_radius() -> float:
	return SWING_R[clampi(corners_left(), 0, SWING_R.size() - 1)]


func _on_reset_encounter() -> void:
	var pre_cut: bool = Lx.state != null and bool(Lx.state.story_flags.get("chandelier_chain_cut", false))
	brittle_t = 0.0; grounded = false; falling_t = 0.0; chord_done = false
	drop_y = ball.pre_drop(); _pending_phase = 0; _clinks = 0; _attack_serial = 0; _hit_serial = -1; _level_seen = -1; _drink_snuff_t = 0.0
	song_fx.clear(); link_fx.clear(); demo_brittle_t = 0.0; cage_flash_t = 0.0; _bells.clear(); brood.clear(self)
	ordeal.reset(); floor_fx.clear(); zones.clear(); poses.reset(self); turns.reset()
	pos = home; position = pos.round()
	_pillar_cache.clear(); _build_chains(pre_cut); hurt_fx.reset(self); pend.reset(); scar.reset(); cues.reset()
	for p2: LxInteractable in _pillars():
		p2.call("relight", false); p2.call("set_braked", false)
	_ensure_nodes()

## Pillars may spawn after the boss: built again on the first tick that finds them.
func _build_chains(pre_cut: bool) -> void:
	chains.clear()
	var pl: Array[LxInteractable] = _pillars()
	corners_start = 4 if not pl.is_empty() else 0
	for p: LxInteractable in pl:
		var vault: bool = pre_cut and bool(p.props.get("verdict_cut", false))
		var c: Dictionary = {"id": "chain_%s" % p.id, "anchor": p.call("chain_anchor") as Vector2, "pillar": p, "cut": false, "vault": vault, "flash_t": 0.0}
		Ordeal.init_chain(c, vault) # the vault's chain starts with every link cracked once (Ordeal.VAULT_CRACK)
		chains.append(c)
	if not pl.is_empty(): Retry.apply(self)
	for c2: Dictionary in chains: (c2["pillar"] as Object).call("set_chain_cut", bool(c2["cut"])) # the pillar's hanging end matches (a retry's kept snaps too)

func _pillars() -> Array[LxInteractable]:
	if not _pillar_cache.is_empty() and is_instance_valid(_pillar_cache[0]):
		return _pillar_cache
	_pillar_cache.clear()
	if world_ctx != null and is_instance_valid(world_ctx) and world_ctx.has_method("get_interactables"):
		for it_v: Variant in (world_ctx.call("get_interactables") as Array):
			if is_instance_valid(it_v) and it_v is LxInteractable and str((it_v as LxInteractable).kind) == "mb_pillar":
				_pillar_cache.append(it_v as LxInteractable)
	_pillar_cache.sort_custom(func(a: LxInteractable, b: LxInteractable) -> bool: return a.id < b.id)
	return _pillar_cache


# ---- the public reading of the fight (HUD, tests, captures) -------------------------------------------------------

func corners_left() -> int:
	var n: int = 0
	for c: Dictionary in chains:
		if not bool(c["cut"]): n += 1
	return n


func chains_left() -> int:
	return corners_left() + (0 if (chord_done or grounded) else 1)


func room_lit() -> bool:
	var pl: Array[LxInteractable] = _pillars()
	if pl.is_empty(): return true
	for p: LxInteractable in pl:
		if not bool(p.get("lit")): return false
	return true


func brittle_left() -> float: return brittle_t
func brittle_look() -> float: return maxf(brittle_t, demo_brittle_t)
func heart_open() -> bool: return grounded or boss_state == BossState.STAGGER
func is_grounded() -> bool: return grounded
func king_ready() -> bool: return corners_left() == 0 and not chord_done and not grounded and not chains.is_empty()
func get_hum_tone() -> String: # the first king band now singing (old API: the bots and Pip read the bands now)
	for t: String in Ordeal.TONES:
		if float(ordeal.bands[t]) > 0.0: return t
	return ""
func king_bands() -> Dictionary: return ordeal.bands.duplicate()
func dance_level() -> int: return clampi(4 - corners_left(), 0, 4) if not chains.is_empty() else 0
func is_braked() -> bool: return ordeal.is_braked()
func can_crack() -> bool: return not (boss_state in [BossState.INTRO, BossState.DEATH])
func bead_pos() -> Vector2: return ordeal.bead_pos(self)
func answer_tones() -> Array[String]: return ordeal.answer_tones(self)
func attack_commit_time(id: String) -> float: return float((_attacks.get(id, {}) as Dictionary).get("commit", 0.3))
func hook_point() -> Vector2: return pos + Vector2(0.0, -HANG_H + drop_y) + Motion.offset(self) # the drawn crown
func clink_count() -> int: return _clinks
func pip_hint(wick: LxWick) -> Dictionary: return preload("res://luxel/islands/1/ballroom/mb_pip_hint.gd").hint(self, wick) # Pip's beats


## Chains as seen: a from the chandelier's crown, b at the pillar capital. Shootable only in light.
func chain_list() -> Array:
	var out: Array = []
	var lit: bool = room_lit()
	for c: Dictionary in chains:
		if bool(c["cut"]): continue
		var links: Array = []
		for li: int in range(3):
			links.append({"pos": Ordeal.link_pos(self, c, li), "dmg": float((c["links"] as Array)[li]), "stage": Ordeal.stage_of(float((c["links"] as Array)[li]))})
		out.append({"id": c["id"], "a": hook_point(), "b": c["anchor"], "brittle": brittle_t > 0.0, "shootable": lit and not grounded,
			"links": links, "through": Ordeal.through(c), "damage": Ordeal.damage(c)})
	return out

## The drawn danger zones (bots and the FAIR check read the same decals the player sees).
func danger_zones() -> Array:
	var out: Array = []
	for d: Dictionary in ground._decals:
		if float(d["damage"]) <= 0.0: continue
		var left: float = float(d["dur"]) - float(d["elapsed"])
		if str(d["kind"]) == "ring":
			out.append({"type": "ring", "c": d["pos"], "r": float(d["radius"]), "t_left": left})
		elif str(d["kind"]) == "lane":
			out.append({"type": "lane", "a": d["pos"], "b": d["to"], "w": float(d["half_w"]), "t_left": left})
	return out + zones.zones() + brood.zones(self)

## QA hook (boss_check's reset test): reach phase n the way the fight does, by parting guy chains.
func qa_force_phase(n: int) -> void:
	for c: Dictionary in chains:
		if _phase_for_chains() >= n: break
		c["cut"] = true
	_enter_phase(_phase_for_chains())

## A hit through the open heart: its own hurt pose (hit_react's flash and sparks stay on top).
func _emit_enemy_hit(hit: Object, result: int) -> void:
	super._emit_enemy_hit(hit, result)
	if result >= HitResult.CHIPPED and hit != null: hurt_fx.on_landed(self)


## hit_react's per-boss impact hook (landed hits): crystal, wax, brass at its contact point, in place of the generic star and sparks.
func hit_impact(hr: Node2D, contact: Vector2, _centre: Vector2, dir: Vector2, _power: float, _big: bool, _killed: bool) -> bool:
	hurt_fx.add_impact(self, hr.get_global_transform() * contact, dir)
	return true


func _check_phase_thresholds() -> bool:
	return false # phases follow the chains


func _enter_phase(n: int) -> void:
	if n <= phase: return
	phase = n
	if not phases_reached.has(phase): phases_reached.append(phase)
	_release_token(); active_attack_id = ""; ground.clear(); zones.clear(); floor_fx.end_lean()
	var shift: float = phase_shift_duration
	if phase >= 3: # the Last Dance: she drinks every light in the room (the one blackout of her own)
		shift = DRINK_S
		poses.play(self, "drink", DRINK_S)
		for p: LxInteractable in _pillars(): p.call("draw_toward", pos, 1.0) # every sconce's flame streams into her
		_drink_snuff_t = 1.0
		floor_fx.rush_rise()
		stage.play_sfx("d4j_chand_drink", pos)
	_set_boss_state(BossState.PHASE_SHIFT, shift)
	if Lx.events != null: Lx.events.boss_phase_changed.emit(boss_id, phase)
	LxDamageFx.trigger_boss_phase_reset(self, phase)
	if phase == 2 and not music_p2_cue.is_empty(): stage.set_music(music_p2_cue)
	phase_changed.emit(phase)

func _phase_for_chains() -> int:
	var c: int = corners_left()
	if c == 0: return 3
	if c <= 2: return 2
	return 1


func _pick_next_attack(_dist: float) -> String:
	return Dance.pick(self)

func _step_boss_reposition(dt: float, target: Vector2) -> void:
	if grounded:
		if target.distance_to(pos) > 40.0:
			move_boss((target - pos).normalized() * 16.0 * dt, false)
		return
	var want: Vector2 = _clamp_swing(rose + (target - rose) * 0.55 + Vector2(sin(clock.gait(self) * 0.9) * 18.0, 0.0))
	pos = pos.move_toward(want, move_speed * dt)
	position = pos.round()


# ---- the bells -----------------------------------------------------------------------------------------------------

func on_ring(tone: String, _dir: Vector2) -> void:
	brood.on_ring(self, tone)
	if boss_state == BossState.DEATH or grounded: return
	var t: String = tone.strip_edges().to_lower()
	if not engaged and _has_player() and arena_rect.has_point(_get_wick_pos()): engage()
	if not engaged or not Ordeal.TONES.has(t): return
	ordeal.on_ring(self, t)

func bell_of(tone: String) -> LxInteractable:
	var bl: Variant = _bells.get(tone)
	if bl is LxInteractable and is_instance_valid(bl): return bl as LxInteractable
	if world_ctx != null and is_instance_valid(world_ctx) and world_ctx.has_method("get_interactables"):
		for it_v: Variant in (world_ctx.call("get_interactables") as Array):
			if is_instance_valid(it_v) and it_v is LxInteractable and str((it_v as LxInteractable).kind) == "bell" \
					and str((it_v as LxInteractable).props.get("tone", "")) == tone:
				_bells[tone] = it_v
				return it_v as LxInteractable
	return null


## Its arrival jolts the War bell: every attempt shows the song cracking the chains (The Ball first, once: chandelier_ball.gd).
func _on_engage() -> void:
	if not ball.begin(self): jolt_war()

func jolt_war() -> void:
	var bl: LxInteractable = bell_of("war")
	if bl != null and bl.has_method("ring") and corners_left() > 0:
		stage.shake(0.18); bl.call("ring")


## The song arrives at the crown and runs out along every guy chain to its pillar: they crack as it passes.
func _song_to_chains(tone: String) -> void:
	var crown: Vector2 = hook_point()
	for c: Dictionary in chains:
		if not bool(c["cut"]):
			song_fx.append({"a": crown, "b": c["anchor"], "t": 0.0, "delay": 0.0, "dur": 0.38, "col": Ordeal.col_of(tone)})
	stage.play_sfx("golem_armour_crack" if tone == "war" else "prop_chime", crown)

func _tick_fx(dt: float) -> void:
	demo_brittle_t = maxf(0.0, demo_brittle_t - dt); cage_flash_t = maxf(0.0, cage_flash_t - dt); _link_cd = maxf(0.0, _link_cd - dt)
	_cage_clink_cd = maxf(0.0, _cage_clink_cd - dt); _cage_call_cd = maxf(0.0, _cage_call_cd - dt)
	for arr: Array[Dictionary] in [song_fx, link_fx]:
		for i: int in range(arr.size() - 1, -1, -1):
			arr[i]["t"] = float(arr[i]["t"]) + dt
			if float(arr[i]["t"]) > float(arr[i].get("delay", 0.0)) + float(arr[i]["dur"]) + 0.2: arr.remove_at(i)


func _chord() -> void:
	chord_done = true
	for t: String in Ordeal.TONES: ordeal.bands[t] = 0.0
	_release_token(); active_attack_id = ""; ground.clear(); zones.clear(); floor_fx.end_lean()
	stage.play_sfx("d4j_chand_chord", hook_point())
	stage.play_sfx("seal_shatter_heavy", hook_point())
	stage.shake(0.40)
	LxDamageFx.boss_impact(hook_point(), 0.30, 96.0, 90.0, 120.0, 1.5, 0.5)
	falling_t = FALL_S
	_set_boss_state(BossState.STAGGER, FALL_S + GROUNDED_STUN_S)

func _snuff_all() -> void:
	for p: LxInteractable in _pillars(): p.call("snuff", cues.snuff_delay(self, p)) # a Dusk ring: each goes out as its wave arrives
	stage.play_sfx("chandelier_blackout", pos)

# ---- chains and bolts -------------------------------------------------------------------------------------------

func _tear(c: Dictionary) -> void:
	c["cut"] = true
	c["cut_at"] = ordeal.clock # D7: the bar's icon snaps (chandelier_ordeal.bar_pips)
	brittle_t = 0.0
	var mid: Vector2 = hook_point().lerp(c["anchor"] as Vector2, 0.5)
	stage.play_sfx("d4j_chand_tear", mid)
	stage.play_sfx("chandelier_chain_snap", mid)
	stage.shake(0.32); cues.tear(self, c)
	LxDamageFx.boss_impact(mid, 0.22, 80.0, 80.0, 80.0, 1.4, 0.34)
	var pl: Variant = c.get("pillar")
	if pl is Object and is_instance_valid(pl) and (pl as Object).has_method("chain_snapped"): (pl as Object).call("chain_snapped")
	_release_token(); active_attack_id = ""
	var drop_s: float = SNAP_DROP_S + LxGuardChip.take_dent_bonus(self) # a dented cage hangs open a little longer (D4B_E3)
	_set_boss_state(BossState.STAGGER, drop_s)
	poses.play(self, "torn", 0.6)
	staggered.emit(drop_s); brood.on_snap(self, c, dance_level()); Retry.note_snap(self)
	var np: int = _phase_for_chains()
	if np > phase: _pending_phase = np

func _hp_floor() -> float:
	if grounded or corners_start <= 0: return 0.0
	return HP_FLOOR_BASE + HP_FLOOR_SPAN * float(corners_left()) / float(corners_start)


func _modify_incoming_damage(_hit: LxHit, dmg: float) -> float:
	if not heart_open():
		cage_flash_t = 0.12
		Chains.cage_clink(self, _hit) # D4H: the deflect reads on the bar (spark, glint, clink) and the bell calls
		return 0.0 # the iron cage turns it
	return clampf(dmg, 0.0, maxf(0.0, hp - _hp_floor()))


# ---- the tick -------------------------------------------------------------------------------------------------------

func _on_boss_tick(dt: float, _target: Vector2) -> void:
	if chains.is_empty() and not _pillars().is_empty():
		_build_chains(Lx.state != null and bool(Lx.state.story_flags.get("chandelier_chain_cut", false)))
	Chains.tick(self, dt)
	if brittle_t > 0.0: brittle_t = maxf(0.0, brittle_t - dt)
	ordeal.tick(self, dt); zones.tick(self, dt); floor_fx.tick(self, dt); poses.tick(self, dt)
	if _drink_snuff_t > 0.0:
		_drink_snuff_t -= dt
		if _drink_snuff_t <= 0.0: _snuff_all() # the Last Dance: she has drunk every light in the room
	var lv: int = dance_level()
	if lv != _level_seen:
		if _level_seen >= 0: _level_music(lv)
		_level_seen = lv
	if falling_t > 0.0:
		falling_t = maxf(0.0, falling_t - dt)
		drop_y = lerpf(14.0, 0.0, falling_t / FALL_S)
		if falling_t <= 0.0:
			grounded = true
			stage.play_sfx("bell_slam", pos)
			stage.shake(0.45)
			LxDamageFx.boss_impact(pos, 0.34, 110.0, 100.0, 110.0, 1.5, 0.45)
	elif boss_state == BossState.STAGGER and not grounded:
		var left: float = state_timer
		drop_y = move_toward(drop_y, 10.0 if left > 0.45 else 0.0, 60.0 * dt)
	elif boss_state != BossState.COMMIT and boss_state != BossState.RECOVER and not grounded:
		drop_y = move_toward(drop_y, 0.0, 30.0 * dt)
	if boss_state == BossState.READY and _pending_phase > phase:
		var np: int = _pending_phase
		_pending_phase = 0
		_enter_phase(np)
	if grounded and boss_state == BossState.READY:
		drop_y = 14.0
	ball.tick(self, dt) # CUT BALL: her descent, the flames, the curtsey (her INTRO only)
	_tick_darkness(dt); brood.tick(self, dt); Motion.tick(self, dt)
	move_speed = 34.0 if phase == 1 else (40.0 if phase == 2 else 48.0)
	_ensure_nodes()
	if _chain_node != null: _chain_node.queue_redraw()
	if _overlay != null: _overlay.queue_redraw()
	if _floor_node != null: _floor_node.queue_redraw()


## The waltz loses a voice per lost chain: a level's own cue if its file exists (the art session's audition first).
func _level_music(lv: int) -> void:
	var cue: String = "d4j_chand_last_dance" if lv >= 4 else "isl1_boss_minor_l%d" % lv
	if ResourceLoader.exists("res://luxel/audio/music/%s.ogg" % cue): stage.set_music(cue)


# ---- the attacks' hooks (D4J) ---------------------------------------------------------------------------------------

func _on_attack_tell_start(attack_id: String, _target: Vector2) -> void:
	_attack_serial += 1
	ordeal.on_tell(self, attack_id)


func _on_attack_commit_start(attack_id: String, _target: Vector2) -> void:
	ordeal.on_commit(self, attack_id)


## One hit per attack, whatever drew it (her move, a galop's return, the whip of a torn chain, a candle row): a Wick
## standing where two of one move's zones overlap loses one heart, never two (FAIR: double = 0).
func emit_boss_damage(hit_dir: Vector2, dmg: float, src: String = "", from_pos: Vector2 = Vector2.ZERO, telegraphed: bool = true) -> void:
	if _hit_serial == _attack_serial and _attack_serial > 0: return
	_hit_serial = _attack_serial
	super.emit_boss_damage(hit_dir, dmg, src, from_pos, telegraphed)


## Her minions take a turn in her gaps (chandelier_turns.gd): while a lend is open she doesn't claim the turn back.
func _can_claim_token(ignore_gap: bool = false) -> bool:
	return false if turns.holds_back(self) else super._can_claim_token(ignore_gap)


func _claim_token(ignore_gap: bool = false) -> bool:
	return false if turns.holds_back(self) else super._claim_token(ignore_gap)


## Held still under a card (LxFairness.frozen skips the whole tick) she is still drawn: redraw so the body a bolt can
## hit stays the one on screen (LxHurtShape treats a record older than 6 frames as gone).
func tick(dt: float) -> void:
	if LxFairness.frozen(self): queue_redraw()
	super.tick(dt)


func _step_brain(dt: float) -> void:
	super._step_brain(dt)
	_tick_fx(dt); hurt_fx.tick(self, dt)
	clock.step(self, active_attack_id)
	turns.tick(self, dt); scar.tick(self, dt); cues.tick(self, dt) # scar: the vault's cut; cues: the feedback pass
	set_meta(&"lx_bar_pips", Ordeal.bar_pips(self)) # D6: four chain pips on her bar (boss_hud.gd), so early shots count
	if not engaged:
		if chains.is_empty() and not _pillars().is_empty():
			_build_chains(Lx.state != null and bool(Lx.state.story_flags.get("chandelier_chain_cut", false)))
		_ensure_nodes(); drop_y = ball.pre_drop() # CUT BALL: before her first entrance she waits up in the dark
		if _chain_node != null: _chain_node.queue_redraw()
		if _overlay != null: _overlay.queue_redraw()
		if _floor_node != null: _floor_node.queue_redraw()


## The blackout is real: with every sconce out the darkness veil closes to near black round the lantern and the
## Chandelier's candles; relit, it eases back to the room's own night.
func _tick_darkness(dt: float) -> void:
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if dl == null or not is_instance_valid(dl): return
	if _dark_base < 0.0: _dark_base = dl.darkness_strength
	var op: bool = heart_open() and boss_state != BossState.DEATH # D6: her opening is never swallowed by the dark (blind r4)
	var dark: bool = ball.dark() or (engaged and not ball.active and not room_lit() and boss_state != BossState.DEATH and not cues.night_pending(self) and not op) # Dusk's dark rides its wave
	veil_amt = move_toward(veil_amt, 1.0 if dark else 0.0, dt * (2.5 if dark else (7.0 if op else 1.6)))
	dl.set_darkness(move_toward(dl.darkness_strength, 1.0 if dark else _dark_base, dt * (2.2 if dark else (6.0 if op else 1.2))))
	if op and Engine.get_process_frames() % 6 == 0: dl.add_burst_light(hook_point() + Vector2(0.0, 18.0), 72.0, 1.1, 0.16) # her lit heart


func _restore_darkness() -> void:
	veil_amt = 0.0
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if _dark_base >= 0.0 and dl != null and is_instance_valid(dl): dl.set_darkness(_dark_base)


func _visual_offset() -> Vector2:
	pend.sync_clock(self) # the base draw asks for this just before it picks the frame: the swing's frame (drawing only)
	poses.sync(self) # D4J: strain / torn / drink win over the pendulum while they play
	return Motion.offset(self) + Vector2(cues.finale.tremble(LxHudFx.flash_reduced()), roundf(drop_y)) # finale: she trembles


func _on_death_start() -> void:
	_restore_darkness()
	var wave: Object = _relight_toy() # D4J: the ballroom relights in a wave from where she fell (mb_relight.gd)
	for p: LxInteractable in _pillars(): p.call("hold_for_wave") if wave != null else p.call("relight", true)
	if wave != null: wave.call("start", pos)
	chord_done = true; brood.clear(self, true); Retry.clear()
	zones.clear(); floor_fx.end_lean(); floor_fx.douse_all(self)
	for p2: LxInteractable in _pillars(): p2.call("set_braked", false)
	stage.play_sfx("boss_victory", pos); stage.shake(0.3)


func _relight_toy() -> Object:
	if world_ctx == null or not is_instance_valid(world_ctx) or not world_ctx.has_method("get_interactables"): return null
	for it_v: Variant in (world_ctx.call("get_interactables") as Array):
		if is_instance_valid(it_v) and it_v is LxInteractable and str((it_v as LxInteractable).kind) == "mb_relight": return it_v
	return null


func _exit_tree() -> void:
	_restore_darkness()
	if _overlay_layer != null and is_instance_valid(_overlay_layer): _overlay_layer.queue_free()


# ---- drawing --------------------------------------------------------------------------------------------------------

func _ensure_nodes() -> void:
	if not is_inside_tree(): return
	if _chain_node == null or not is_instance_valid(_chain_node):
		_chain_node = Node2D.new()
		_chain_node.name = "ChandelierChains"
		_chain_node.top_level = true
		_chain_node.z_as_relative = false
		_chain_node.z_index = 40
		add_child(_chain_node)
		_chain_node.draw.connect(func() -> void: Draw.draw_chains(_chain_node, self))
	if _floor_node == null or not is_instance_valid(_floor_node):
		_floor_node = Node2D.new() # D4J: the wax pools, the lean and the moving zones, on the floor under the actors
		_floor_node.name = "ChandelierFloor"
		_floor_node.top_level = true
		_floor_node.z_as_relative = false
		_floor_node.z_index = -2
		add_child(_floor_node)
		_floor_node.draw.connect(func() -> void: Draw.draw_floor(_floor_node, self))
	if _overlay_layer == null or not is_instance_valid(_overlay_layer):
		_overlay_layer = CanvasLayer.new()
		_overlay_layer.name = "GazeOverlay" # the world-overlay name the capture tools keep visible
		_overlay_layer.layer = 6
		_overlay_layer.follow_viewport_enabled = true
		add_child(_overlay_layer)
		_overlay = Node2D.new()
		_overlay_layer.add_child(_overlay)
		_overlay.draw.connect(func() -> void: Draw.draw_overlay(_overlay, self))


func _body_color() -> Color:
	return (PAL["coral"] if grounded else (PAL["wine"] if phase >= 2 else PAL["apricot"])) as Color


func _draw_boss_extra(off: Vector2) -> void:
	Draw.draw_body_extra(self, off)
