class_name LxSkyKeeper
extends LxEnemyBrain
## The Curfew Keeper after Pip fused into the lantern (FINALE, SKYFALL): he can finally be hurt. A new brain over his
## own sheet (kind "curfew_keeper": same art, hurt shapes and lighting), so his old fight (brain.gd / moves.gd) stays
## byte-for-byte as it was. Spawned by LxSkyFinale in place of the hunt Keeper; it never dies on its own: at 0 HP it
## calls `on_beaten` and the controller runs the next set piece (the ground explodes, then the clash).
## Modes: "ground" (the Hollow's last room), "sky" (above Bell Isle), "hold" (a set piece poses him; no AI).
## Every hit on Wick goes through deal(), which logs whether its hazard was drawn first (FAIR, finale_sky_check).
## Moves: luxel/finale/sky/sky_moves.gd (ground) and sky_moves_air.gd (sky); hazards: sky_hazards.gd;
## drawing: sky_keeper_draw.gd.

const Moves := preload("res://luxel/finale/sky/sky_moves.gd")
const AirMoves := preload("res://luxel/finale/sky/sky_moves_air.gd")
const Draw := preload("res://luxel/finale/sky/sky_keeper_draw.gd")
const Heavy := preload("res://luxel/finale/sky/sky_moves_heavy.gd") # FINALE3: leap, sweep, summon

const GROUND_HP: float = 1320.0
const SKY_HP: float = 1820.0
const HIT_CAP: float = 2.5          # no single blow takes more than this (a super-lantern explosion stays a blow)
const MOTE_EVERY: float = 0.10      # a stolen light pops out of him every 10 % of the stretch's HP
# A tight volley can land five shots at once. The armour softens sustained
# crossfire, then opens fully on a stagger or during a committed recovery.
const ARMOUR_REGEN := 10.0
const ARMOUR_WINDOW := 17.0
var exposure := ARMOUR_WINDOW
var kit: LxSuperLantern
var tell_start := 0.0
var _reaction_cooldown := 0.0
## A shot-back chunk's flinch (sky_chunk.gd) at most once per FLINCH_GAP s: rapid fire shot every chunk he threw and
## kept him reeling, so his rush never came (Marwan, 2026-12-18: "too much bullets stagger him").
const FLINCH_GAP := 6.0
var _flinch_cd := 0.0
var chunks: Array[LxEnemyBrain] = []
const STALK: Vector2 = Vector2(70.0, 84.0)  # ground / sky
const KEEP_D: Vector2 = Vector2(96.0, 132.0) # sky: he stalks until Wick is this far (min, max)
const KEEP_D_GROUND: Vector2 = Vector2(58.0, 100.0) # FINALE3: on the ground he presses in
const CONTACT_R: float = 13.0

var mode: String = "hold"
var atk: String = ""
var mt: float = 0.0                 # time in the current move step
var step_id: String = ""            # the move's own sub-step
var mv: Dictionary = {}             # the move's scratch
var hazards: LxSkyHazards = LxSkyHazards.new()
var arena: Rect2 = Rect2()
var vis_t: float = 0.0              # his own clock (keeps the body animating under a letterbox)
var body_anim: String = ""          # set by the moves / set pieces; "" = by state
var body_t: float = -1.0            # seconds into body_anim (-1 = vis_t)
var lift: float = 0.0               # drawn this high above his feet (the sky, a dive, a leap)
var hidden_t: float = 0.0           # submerged in the clouds: not drawn, not hittable
var stage_hp: float = GROUND_HP
var on_beaten: Callable = Callable()
var beaten: bool = false
var dmg_taken: float = 0.0
var fair: Array[Dictionary] = []    # {t, kind, warned, dmg}
var clock: float = 0.0
var _next_mote: float = 0.0
var _plan: int = 0
var _brood_t: float = 0.0
var brood_ids: Array[String] = []
var stagger_mult: float = 1.0
var phase2: bool = false
var attacks: Dictionary = {}        # how often each move ran (finale_sky_check)
var detonations: int = 0
var shatters: int = 0
var yield_turn: bool = false       # one of his bell's minions has waited its turn: he lets it go first (sky_flow.gd)
var on_summon: Callable = Callable() # FINALE3: his toll calls the brood up out of his tar (sky_brood_call.gd)
var can_summon: Callable = Callable() # -> bool: room for more brood
var _last_pick: String = ""


func _init() -> void:
	kind = "curfew_keeper"; max_hp = GROUND_HP; hp = GROUND_HP; body_radius = 11.0; routine_speed = 70.0
	set_meta(&"no_hit_react", true); set_meta(&"no_damage_state", true)
	shard_drop = 0; attack_damage = 2.0; leash_radius = 9999.0; notice_radius = 9999.0
	tell_time = 0.7; recover_time = 1.0; give_up_time = 999.0


func setup_stage(p_mode: String, p_arena: Rect2, p_hp: float) -> void:
	_abort()
	_plan = 0
	_brood_t = 0.0
	hidden_t = 0.0
	lift = 10.0 if p_mode == "sky" else 0.0
	stagger_mult = 1.0
	exposure = ARMOUR_WINDOW
	cooldown = 0.0
	visible = true
	mode = p_mode
	arena = p_arena
	stage_hp = p_hp
	max_hp = p_hp; hp = p_hp
	beaten = false; phase2 = false; dmg_taken = 0.0
	_next_mote = p_hp * (1.0 - MOTE_EVERY)
	boss_id = LxCurfewKeeperBrain.NAME_KEY
	is_boss = true
	phase = 2
	hazards.clear()
	_enter_ready(0.8)


func hold(on: bool) -> void:
	if on:
		_abort()
		mode = "hold"
		clear_adds()
	state = State.POSITION


# ---- helpers the moves use ----------------------------------------------------------------------------------

func wick() -> LxWick:
	return Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null


func wpos() -> Vector2: return _get_real_wick_pos()
func tell(base: float) -> float: return _scaled_tell(base, false, 2.0)
func sky() -> bool: return mode == "sky"
func emit(id: String) -> void: _emit_sfx(id)


func clamp_arena(p: Vector2, pad: float = 14.0) -> Vector2:
	var r: Rect2 = arena.grow(-pad)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return p
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))


## A hit on Wick: logged for FAIR (warned = its hazard was on screen for at least the minimum tell first).
func deal(dmg: float, from_p: Vector2, src: String, lead: float, minimum: float) -> void:
	var w := wick()
	if w == null or w.dead or w.is_invulnerable():
		return
	var warned := lead + 0.001 >= minimum and minimum > 0.0
	fair.append({"t": clock, "kind": src, "lead": lead, "warned": warned, "dmg": dmg})
	if warned:
		_emit_player_hit(wpos() - from_p, dmg)


func is_targetable() -> bool:
	return is_alive() and not beaten and mode != "hold" and hidden_t <= 0.0 and not mv.get("submerged", false) \
		and not Heavy.airborne(self)


func is_flying() -> bool:
	return sky()


func lantern_pool() -> Vector2:
	# The pool around Wick himself is the target of the wave. Only a *second*
	# light shelters him. Orbiting the sun is a deliberate alternative to dashing.
	return kit.get_active_sun_bomb_pos()


func can_swallow_sun_bomb() -> bool:
	return atk == "inhale" and step_id == "pull"


func get_maw_pos() -> Vector2:
	return maw_point()


func on_sun_bomb_swallowed(_info: Dictionary) -> void:
	if can_swallow_sun_bomb():
		step_id = "swallow"
		mt = 0.0
		emit("keeper_bell_gulp")


func maw_point() -> Vector2:
	return pos + Vector2(0.0, -46.0 - lift)


# ---- the brain -------------------------------------------------------------------------------------------

func tick(dt: float) -> void:
	vis_t += dt
	_reaction_cooldown = maxf(0.0, _reaction_cooldown - dt)
	_flinch_cd = maxf(0.0, _flinch_cd - dt)
	exposure = minf(ARMOUR_WINDOW, exposure + ARMOUR_REGEN * dt)
	for i: int in range(chunks.size() - 1, -1, -1):
		var chunk := chunks[i]
		if not is_instance_valid(chunk) or chunk.is_queued_for_deletion():
			chunks.remove_at(i)
		elif chunk.state == State.DEAD:
			chunk.call("tick", dt)
			if beaten:
				return
	super.tick(dt)


func _step_brain(dt: float) -> void:
	clock += dt
	hidden_t = maxf(0.0, hidden_t - dt)
	if mode == "hold" or beaten:
		return
	if not phase2 and hp <= max_hp * 0.5:
		phase2 = true
		_plan = 0
		emit("keeper_phase")
	var wp: Vector2 = wpos()
	var hits: Array[Dictionary] = hazards.step(dt, wp, lantern_pool(), self)
	for e: Dictionary in hits:
		var h: Dictionary = e["h"]
		deal(h.dmg, e.from, h.get("src", h.kind), h.get("age", h.get("t", 0.0)), h.get("warn", LxSkyHazards.RING_ARM))
		if mode == "hold":
			return
	match state:
		State.POSITION, State.WAIT_TOKEN:
			_step_ready(dt, wp)
		State.TELL, State.COMMIT, State.RECOVER:
			mt += dt
			# FINALE3: on the ground his recovery hands the turn on: a minion may strike while he is open (the player
			# picks: punish him, or deal with it). Still one attacker at a time (the director's token).
			if state == State.RECOVER and not sky() and director != null and director.token_holder == self:
				_release_token()
			if atk in Heavy.NAMES: Heavy.step(self, dt)
			elif sky(): AirMoves.step(self, dt)
			else: Moves.step(self, dt)
		State.STAGGER:
			state_timer -= dt
			body_anim = "stagger_p2"; body_t = -1.0
			if state_timer <= 0.0:
				stagger_mult = 1.0
				_enter_ready(0.4)
	# Round 2: the brood come to his bell (sky_flow.gd tick_adds), never from his hem.
	pos = clamp_arena(pos, 12.0)
	position = pos.round()


func _enter_ready(gap: float) -> void:
	_release_token()
	state = State.POSITION
	cooldown = maxf(cooldown, gap)
	atk = ""; step_id = ""; mt = 0.0; mv = {}
	body_anim = ""; body_t = -1.0
	if not sky():
		lift = 0.0


func after_attack(gap: float = 0.35) -> void:
	if not (hazards.busy() if sky() else hazards.busy_fresh()):
		_enter_ready(gap)


func _abort() -> void:
	hazards.clear()
	_release_token()
	atk = ""; step_id = ""; mt = 0.0; mv = {}
	stagger_mult = 1.0


func _step_ready(dt: float, wp: Vector2) -> void:
	var to_w: Vector2 = wp - pos
	_turn_toward(to_w.angle(), 5.0, dt)
	var d: float = to_w.length()
	var spd: float = STALK.y if sky() else STALK.x
	var keep: Vector2 = KEEP_D if sky() else KEEP_D_GROUND
	if d > keep.y:
		_glide(to_w.normalized() * spd * dt)
	elif d < keep.x:
		_glide(-to_w.normalized() * spd * 0.6 * dt)
	if sky():
		lift = 10.0 + sin(vis_t * 2.1) * 3.0
	var hz: bool = hazards.busy() if sky() else hazards.busy_fresh() # FINALE3: on the ground he presses on
	if cooldown > 0.0 or hz or not chunks.is_empty() or yield_turn:
		return
	if director != null and director.token_holder != null and director.token_holder != self:
		state = State.WAIT_TOKEN
		return
	if not _claim_token(true):
		return
	var pick: String = _select(d)
	attacks[pick] = int(attacks.get(pick, 0)) + 1
	atk = pick; mt = 0.0; step_id = "tell"; mv = {}
	state = State.TELL
	tell_start = clock
	_emit_attack_started()
	if pick in Heavy.NAMES: Heavy.begin(self, pick)
	elif sky(): AirMoves.begin(self, pick)
	else: Moves.begin(self, pick)


func _glide(step: Vector2) -> void:
	if sky():
		pos = clamp_arena(pos + step, 16.0)
	else:
		_move_step(step, false)


## A fixed plan so every move is seen (Mina-style readable patterns), mixed once he is hurt.
func _select(d: float) -> String:
	var plan: Array[String] = []
	if sky():
		plan.assign(["hurl", "dive", "toll", "essence", "hurl", "rush"] if not phase2 else ["dive", "hurl", "toll_x", "essence", "hurl", "snuff", "dive", "rush"])
	else: # FINALE3: he summons first, then mixes the leap and the rush (the moves that come at Wick) with the rings
		plan.assign(["summon", "rush", "leap", "toll", "rush", "inhale", "leap", "summon", "rush", "toll"] if not phase2 \
			else ["summon", "leap", "rush", "snuff", "leap", "inhale", "rush", "summon", "toll", "leap", "rush"])
		if d < 54.0 and _last_pick != "sweep": # too close: the pole comes round first
			_last_pick = "sweep"
			return "sweep"
	var pick: String = plan[_plan % plan.size()]
	_plan += 1
	if pick == "summon" and (not can_summon.is_valid() or not bool(can_summon.call())):
		pick = plan[_plan % plan.size()]
		_plan += 1
	if pick == "rush" and d < 40.0:
		pick = "toll" if not sky() else "essence"
	_last_pick = pick
	return pick


# ---- being hurt ---------------------------------------------------------------------------------------------

func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null:
		return HitResult.GLANCED
	if not is_targetable():
		return HitResult.GLANCED
	if hit.get_meta(&"lx_sun_bomb_internal", false) and step_id == "swallow":
		Moves.detonate(self)
		_emit_enemy_hit(hit, HitResult.OPENED)
		return HitResult.OPENED
	var raw := minf(HIT_CAP, hit.damage)
	var opening := state == State.STAGGER or state == State.RECOVER
	var damage := raw * stagger_mult
	if not opening:
		var exposed := minf(exposure, raw)
		exposure -= exposed
		damage = exposed + (raw - exposed) * 0.22
	hurt(damage, hit.origin)
	var result := HitResult.OPENED if opening else HitResult.CHIPPED
	_emit_enemy_hit(hit, result)
	return result


func hurt(dmg: float, from_p: Vector2) -> void:
	if beaten:
		return
	hp = maxf(0.0, hp - dmg)
	dmg_taken += dmg
	if _reaction_cooldown <= 0.0:
		flash_t = 0.034
		_reaction_cooldown = 0.12
	while hp <= _next_mote and _next_mote > 0.0:
		_pop_mote(from_p)
		_next_mote -= stage_hp * MOTE_EVERY
	if hp <= 0.001:
		beaten = true
		_abort()
		clear_adds()
		state = State.POSITION
		if on_beaten.is_valid():
			on_beaten.call()


## The shrapnel's small stagger, rationed (FLINCH_GAP). True if he reeled.
func flinch(secs: float, mult: float) -> bool:
	if _flinch_cd > 0.0:
		return false
	_flinch_cd = FLINCH_GAP
	reel(secs, mult)
	return true


## The big stagger (the sun bomb in his maw, a shatter's shrapnel at its strongest): open and hurt more.
func reel(secs: float, mult: float = 1.6) -> void:
	_abort()
	state = State.STAGGER
	state_timer = secs
	stagger_mult = mult
	body_anim = "stagger_p2"
	LxDamageFx.boss_impact(pos, 0.12, 54.0, 64.0, 50.0, 1.2, 0.26)


# ---- what he ate: the stolen lights he spills -------------------------------------------------------------

func _pop_mote(_from_p: Vector2) -> void:
	var origin := clamp_arena(pos + Vector2.UP * (18.0 + lift), 16.0)
	kit.spawn_light_pickup(origin, origin.direction_to(wpos()), 25.0)


func clear_adds() -> void:
	for chunk: LxEnemyBrain in chunks:
		if is_instance_valid(chunk):
			chunk.visible = false
			chunk.queue_free()
	chunks.clear()
	if is_instance_valid(world_ctx) and not brood_ids.is_empty():
		for e: LxEnemyBrain in (world_ctx as LxRegionLoader).get_enemies():
			if is_instance_valid(e) and e.enemy_id in brood_ids:
				e.visible = false
				e._release_token()
				e.queue_free()
	brood_ids.clear()


# ---- brood from his hem (FISTS' shadow brood, when that kind exists) ---------------------------------------

func _tick_brood(dt: float) -> void:
	_brood_t += dt
	if _brood_t < 8.0 or state != State.POSITION or hazards.busy():
		return
	_brood_t = 0.0
	var alive: int = 0
	for e: LxEnemyBrain in (world_ctx.call("get_enemies") as Array[LxEnemyBrain] if world_ctx != null and world_ctx.has_method("get_enemies") else []):
		if is_instance_valid(e) and e.is_alive() and brood_ids.has(e.enemy_id):
			alive += 1
	if alive >= 2 or Lx.packs == null or Lx.packs.enemy_script("brood_wisp").is_empty():
		return
	var at: Vector2 = clamp_arena(pos + Vector2(randf_range(-14.0, 14.0), 8.0), 16.0)
	var id: String = "sky_brood_%d" % brood_ids.size()
	var b: LxEnemyBrain = world_ctx.call("spawn_enemy", {"kind": "brood_wisp", "id": id, "pos": [at.x, at.y], "shard_drop": 0, "zone": "finale"}) as LxEnemyBrain
	if b != null:
		brood_ids.append(id)
		var w: LxWick = wick()
		if w != null:
			w.spawn_sparks(at + Vector2(0.0, -6.0), Vector2.DOWN, 6, LxPalette.color("void"), 20.0, 60.0, 0.35)


func debug_state() -> Dictionary:
	var d: Dictionary = super.debug_state()
	d["atk"] = atk; d["step"] = step_id; d["mode"] = mode; d["hp"] = hp
	return d


func _draw() -> void:
	Draw.draw_keeper(self)
