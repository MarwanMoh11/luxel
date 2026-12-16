extends RefCounted
## Wick's body in the Arcade: his feet on the arena's walk grid, hearts and mercy after a hit, the dash, and the stat
## block the build hands him (speed, hearts, ward, regen, revivals). With run.autopilot the check bot steers.

const PASSIVES := preload("res://luxel/arcade/run/kit/passives.gd")
const TRAITS := preload("res://luxel/arcade/meta/char_traits.gd")
const CHARS := preload("res://luxel/arcade/meta/characters.gd")
const PAL: Dictionary = LxPalette.PAL

const BASE_HP := 6
const MAX_HP := 10
const BODY_RADIUS := 3.5
const BODY_LIFT := 3.5 ## the body's centre above the feet
const WALK := 86.0 ## px/s
const ACCEL := 950.0 ## px/s^2
const MERCY := 2.0 ## s untouchable after a hit
const DASH_SPEED := 300.0
const DASH_SECS := 0.16
const DASH_GUARD := 0.30 ## s untouchable from a dash's start
const DASH_COOLDOWN := 1.6
const DASH_COOLDOWN_MIN := 0.6
const GHOST_LIFE := 0.22
const WARD_MERCY := 1.0
const REVIVE_MERCY := 2.5
const REVIVE_CLEAR := 80.0 ## px of swarm a revival burns away
const SUBSTEP := 2.0 ## px per collision step
const SLIP := 7 ## px a blocked walk may slide round a corner
const PROBES: Array[Vector2] = [Vector2.ZERO, Vector2(-3.0, 0.0), Vector2(3.0, 0.0), Vector2(0.0, -1.8), Vector2(0.0, 1.8)]
const DEAD_ZONE := 0.25

var run ## arcade_run.gd
var feet := Vector2.ZERO
var vel := Vector2.ZERO
var hp := BASE_HP
var max_hp := BASE_HP
var invuln := 0.0
var dash_t := 0.0 ## s left of a dash
var dash_cd := 0.0
var dash_factor := 1.0
var dash_dir := Vector2.RIGHT
var dashes := 0
var vs := false ## the build's stat block applies
var speed_mult := 1.0
var ward_rank := 0
var ward_t := 0.0 ## s until the ward is charged again (0 = charged)
var regen_rate := 0.0 ## hearts a second
var revivals := 0
var traits: TRAITS ## the night's character trait (char_traits.gd)

var _facing := Vector2.DOWN
var _want_dash := false
var _regen_acc := 0.0
var _ghosts: Array = [] ## [feet, age]
var _ids := PackedInt64Array()


var _stats_ref: Dictionary = {} # the build's stat block the trait's might rides on
var _might_applied := 1.0


func setup(owner_run) -> void:
	run = owner_run
	_ids.resize(512)
	traits = TRAITS.new()
	traits.setup(owner_run)


func reset() -> void:
	feet = Vector2(run.island.spawn)
	vel = Vector2()
	_place()
	max_hp = BASE_HP
	hp = BASE_HP
	invuln = 0.0
	dash_t = 0.0
	dash_cd = 0.0
	dash_factor = 1.0
	dash_dir = Vector2.RIGHT
	dashes = 0
	vs = false
	speed_mult = 1.0
	ward_rank = 0
	ward_t = 0.0
	regen_rate = 0.0
	revivals = 0
	_facing = Vector2.DOWN
	_want_dash = false
	_regen_acc = 0.0
	_ghosts.clear()
	_stats_ref = {}
	_might_applied = 1.0
	var lo: Variant = run.get("loadout")
	traits.begin(CHARS.trait_of(str((lo as Dictionary).get("character", "wick"))) if lo is Dictionary and bool(run.get("started")) else "")
	_publish()


func request_dash() -> void:
	_want_dash = true


func dash_cooldown() -> float:
	return maxf(DASH_COOLDOWN * dash_factor, DASH_COOLDOWN_MIN)


## 0..1: how ready the dash is.
func dash_ready() -> float:
	return 1.0 - clampf(dash_cd / dash_cooldown(), 0.0, 1.0)


func step(dt: float) -> void:
	vel = run.player_vel # a foe's shove may have changed it
	if vs:
		_step_vs(dt)
	var move := _input()
	if move != Vector2.ZERO:
		_facing = move.normalized()
	dash_cd = maxf(dash_cd - dt, 0.0)
	var bot = run.bot
	if run.autopilot and bot != null and bot.has_method("wants_dash") and bot.wants_dash(run):
		_want_dash = true
	if _want_dash and dash_cd <= 0.0 and dash_t <= 0.0:
		dash_dir = move.normalized() if move != Vector2.ZERO else _facing
		dash_t = DASH_SECS
		dash_cd = dash_cooldown()
		invuln = maxf(invuln, DASH_GUARD)
		dashes += 1
		run.on_dash(feet, dash_dir)
		traits.on_dash(feet)
	_want_dash = false
	var dashing := dash_t > 0.0
	if dashing:
		dash_t = maxf(dash_t - dt, 0.0)
		vel = dash_dir * DASH_SPEED
		_ghosts.append([feet, 0.0])
	else:
		var top := WALK * speed_mult * float(run.view.ground_speed(feet))
		vel = vel.move_toward(move * top, ACCEL * speed_mult * dt)
	var from := feet
	_travel(vel * dt, dashing, move)
	if not dashing and dt > 0.0:
		vel = (feet - from) / dt
	invuln = maxf(0.0, invuln - dt)
	var i := 0
	while i < _ghosts.size():
		var g: Array = _ghosts[i]
		g[1] = float(g[1]) + dt
		if float(g[1]) >= GHOST_LIFE:
			_ghosts.remove_at(i)
		else:
			i += 1
	traits.step(dt, feet, vel)
	_apply_trait_might()
	if run.wick != null:
		run.wick.alt = traits.spent()
	_place()
	_publish()


## The trait's damage factor rides on the build's might (recompute() hands a fresh block, so it is re-applied).
func _apply_trait_might() -> void:
	if _stats_ref.is_empty():
		return
	var f := traits.might_factor()
	if is_equal_approx(f, _might_applied):
		return
	_stats_ref["might"] = float(_stats_ref.get("might", 1.0)) / _might_applied * f
	_might_applied = f


## True if Wick's feet can stand at `p`.
func fits(p: Vector2) -> bool:
	for o in PROBES:
		if run.view.blocked_fast(p + o):
			return false
	return true


func hittable() -> bool:
	return invuln <= 0.0 and not run.immortal and not run.levelup_pending()


## A blow lands (or the ward eats it). True when a heart went.
func hurt() -> bool:
	var can_take := hittable()
	if not can_take:
		return false
	if vs and ward_rank > 0 and ward_t <= 0.0:
		ward_t = PASSIVES.ward_period(ward_rank)
		invuln = WARD_MERCY
		run.fx.play("toad_block", 0.05, 1.3)
		run.stat("ward_blocks")
		return false
	if traits.blocks():
		invuln = WARD_MERCY
		run.stat("umbrella_blocks")
		return false
	invuln = MERCY
	hp -= 1
	if hp <= 0 and revivals > 0:
		revivals -= 1
		hp = maxi(ceili(max_hp / 2.0), 1)
		invuln = REVIVE_MERCY
		run.stat("revivals")
		run.fx.play("star_home")
		_burn_round(body_centre(), REVIVE_CLEAR)
	return true


## Hands Wick the build's stats (`on` false: none apply).
func apply_stats(stats: Dictionary, on: bool) -> void:
	vs = on
	_stats_ref = stats
	_might_applied = 1.0
	if not on:
		return
	var new_max := BASE_HP + int(stats.get("max_hearts", 0))
	if new_max > max_hp:
		hp += new_max - max_hp
	max_hp = new_max
	hp = clampi(hp, 0, max_hp)
	speed_mult = float(stats.get("speed", 1.0))
	dash_factor = float(stats.get("dash", 1.0))
	var armor := int(stats.get("armor", 0))
	if armor > 0 and ward_rank == 0:
		ward_t = 0.0
	ward_rank = armor
	regen_rate = float(stats.get("regen", 0.0))
	if float(run.run_time) <= 0.0:
		revivals = int(stats.get("revival", 0))


func ward_ready() -> bool:
	return vs and ward_rank > 0 and ward_t <= 0.0


func heal(hearts: int) -> void:
	hp = clampi(hearts + hp, 0, max_hp)


func body_centre() -> Vector2:
	return feet - Vector2(0.0, BODY_LIFT)


## The fallback steering when no bot is attached: away from near brains, a weak pull home.
func dodge_dir() -> Vector2:
	var push := Vector2.ZERO
	for foe in run.enemies:
		var off: Vector2 = feet - foe.pos
		var d2 := off.length_squared()
		if d2 < 3600.0 and d2 > 0.01:
			push += off / d2
	push += (run.island.spawn - feet) / 4000.0
	return push.normalized()


## The after-images of a dash: flat ovals under his body, warm while fresh.
func draw_dash_trail(ci: CanvasItem) -> void:
	for g: Array in _ghosts:
		var u := float(g[1]) / GHOST_LIFE
		var w := 6.0 if u < 0.5 else 4.0
		var c: Color = PAL["gold"] if u < 0.35 else (PAL["apricot"] if u < 0.7 else PAL["wine"])
		var at: Vector2 = (g[0] as Vector2).round() - Vector2(0.0, BODY_LIFT)
		ci.draw_rect(Rect2(at + Vector2(-w * 0.5, -1.0), Vector2(w, 2.0)), c)
		ci.draw_rect(Rect2(at + Vector2(-w * 0.5 + 1.0, -2.0), Vector2(w - 2.0, 1.0)), c)


# ---- inside ----------------------------------------------------------------------------------------------------

func _input() -> Vector2:
	if run.autopilot:
		var bot = run.bot
		if bot != null and bot.has_method("dir"):
			return _clip(bot.dir(run))
		return dodge_dir()
	var v := Vector2(
		float(Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)))
	if v == Vector2.ZERO:
		v = LxArcade.touch_move
	if v == Vector2.ZERO and InputMap.has_action("lx_move_left"):
		v = Input.get_vector("lx_move_left", "lx_move_right", "lx_move_up", "lx_move_down", DEAD_ZONE)
	return _clip(v)


static func _clip(v: Vector2) -> Vector2:
	return v.normalized() if v.length_squared() > 1.0 else v


func _travel(motion: Vector2, dashing: bool, move: Vector2) -> void:
	var n := maxi(ceili(motion.length() / SUBSTEP), 1)
	var part := motion / float(n)
	for i in n:
		if fits(feet + part):
			feet += part
		elif fits(feet + Vector2(part.x, 0.0)):
			feet.x += part.x
		elif fits(feet + Vector2(0.0, part.y)):
			feet.y += part.y
		elif not dashing and move != Vector2.ZERO:
			if not _slip(part):
				return
		else:
			return


## A blocked step tries a sidestep of up to SLIP px that frees it; moves 1 px that way.
func _slip(part: Vector2) -> bool:
	var side := Vector2(-part.y, part.x).normalized()
	for d in range(1, SLIP + 1):
		for s in [1.0, -1.0]:
			var off: Vector2 = side * float(d) * s
			if fits(feet + off) and fits(feet + off + part):
				feet += side * s
				return true
	return false


## The build's slow effects: the ward recharging, regen healing.
func _step_vs(dt: float) -> void:
	_tick_ward(dt)
	_tick_regen(dt)


func _tick_ward(dt: float) -> void:
	if ward_rank <= 0 or ward_t <= 0.0:
		return
	ward_t = maxf(ward_t - dt, 0.0)
	if ward_t <= 0.0:
		run.fx.play("star_chime", 0.0, 1.5)


func _tick_regen(dt: float) -> void:
	if regen_rate <= 0.0 or hp <= 0 or hp >= max_hp:
		_regen_acc = 0.0
		return
	_regen_acc += regen_rate * dt
	while _regen_acc >= 1.0 and hp < max_hp:
		_regen_acc -= 1.0
		hp += 1


func _burn_round(at: Vector2, r: float) -> void:
	if run.targets == null:
		return
	var n: int = run.targets.in_circle(at, r, _ids)
	for i in n:
		var uid := int(_ids[i])
		if uid > 0:
			run.targets.damage(uid, 1000000, Vector2.ZERO, Vector2.INF, "revival")


func _place() -> void:
	if run.view != null:
		run.view.place_wick(feet)


func _publish() -> void:
	run.player_vel = vel
	run.player_pos = body_centre()
