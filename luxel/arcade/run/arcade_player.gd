extends RefCounted
## The arcade's Wick: a copy of the jam's scripts/game/run/player.gd (input, movement, collisions on the walk layer,
## hearts, mercy time) without the settings it sold (UP KEY, INPUT DELAY, MOVEMENT, the guarded last heart), plus a
## dash: a short burst the way Wick moves, untouchable while it lasts, on a cooldown the DASH pick shortens.
## Bots: with run.autopilot the direction (and the dash) come from run.bot (tests/luxel/arcade_check.gd).

const BASE_HP := 6 ## the jam's
const MAX_HP := 10 ## hearts at most (the HEART pick stops being offered there)
const FEET := Vector2(0, 3.5) # feet to the body circle's centre
const BODY_RADIUS := 3.5 # contact circle with enemies and hazards
const MERCY := 2.0 # s untouchable after a hit (INTEGRATE: the jam's 1.5 let a crowd land hits too close together)
const NUDGE_PX := 8 # px: walking head-on into a prop's edge this close to clearing it slides Wick around it
const NUDGE_SPEED := 0.6
const DASH_SPEED := 300.0 # px/s while dashing
const DASH_TIME := 0.16 # s
const DASH_IFRAMES := 0.30 # s untouchable from the dash's start (covers the slide after it; INTEGRATE, was 0.24)
const DASH_COOLDOWN := 1.6 # s between dashes (x the DASH picks' factor)
const DASH_MIN_COOLDOWN := 0.6
const TRAIL_LIFE := 0.22 # s an after-image lingers
const PAL: Dictionary = preload("res://scripts/game/ui/palette.gd").PAL
const WARD_MERCY := 1.0 # s untouchable after TIN WARD eats a hit
const REVIVE_MERCY := 2.5
const REVIVE_CLEAR := 80.0 # px of swarm a REVIVAL clears
const PASSIVES := preload("res://luxel/arcade/run/build/passives.gd")

var run ## the arcade run (arcade_run.gd), duck-typed
var feet := Vector2.ZERO ## the ground point under Wick (his body node's position)
var vel := Vector2.ZERO
var hp := 0
var max_hp := 0
var invuln := 0.0 ## seconds untouchable left (mercy or dash)
var dash_t := 0.0 ## seconds of the current dash left (0 = not dashing)
var dash_cd := 0.0 ## seconds until the next dash
var dash_factor := 1.0 ## x DASH_COOLDOWN (the DASH pick)
var dash_dir := Vector2.RIGHT
var dashes := 0 ## dashes this run (the results and the checks)
var vs := false ## the VS build runs this night (arcade_build.gd active): stats, ward, regen and revival apply
var speed_mult := 1.0 ## x the base speed (SWIFT WINGS, META's ranks)
var ward_rank := 0 ## TIN WARD's rank (0 = none)
var ward_t := 0.0 ## seconds until the ward is charged again (0 = charged)
var regen_rate := 0.0 ## hearts per second while hurt (EMBER HEART, META)
var revivals := 0 ## REVIVAL charges left this night
var _regen_acc := 0.0
var _face := Vector2.RIGHT
var _trail: Array[Dictionary] = [] # after-images: {pos, t}
var _dash_queued := false


## Keeps the back-reference to the run.
func setup(r) -> void:
	run = r


## Back to the run's start state (spawn point, full hearts, dash ready).
func reset() -> void:
	feet = run.island.spawn
	run.view.place_wick(feet)
	vel = Vector2.ZERO
	max_hp = BASE_HP + int(run.prog.hearts)
	hp = max_hp
	invuln = 0.0
	dash_t = 0.0
	dash_cd = 0.0
	dash_factor = 1.0
	dashes = 0
	vs = false
	speed_mult = 1.0
	ward_rank = 0
	ward_t = 0.0
	regen_rate = 0.0
	revivals = 0
	_regen_acc = 0.0
	_trail.clear()
	_dash_queued = false
	_sync()


## A dash press (the game forwards Space, Shift and the pad's dash): taken at the next step if the dash is ready.
func request_dash() -> void:
	_dash_queued = true


## Seconds between dashes now.
func dash_cooldown() -> float:
	return maxf(DASH_COOLDOWN * dash_factor, DASH_MIN_COOLDOWN)


## 0..1: how ready the dash is (1 = ready).
func dash_ready() -> float:
	return 1.0 - clampf(dash_cd / dash_cooldown(), 0.0, 1.0)


## Reads input, moves and collides Wick's feet (slower on rough ground), runs the dash. World seconds.
func step(dt: float) -> void:
	vel = run.player_vel # the toad's dome may have shoved Wick since the last step
	if vs:
		_step_vs(dt)
	var dir := _wanted()
	if dir != Vector2.ZERO:
		_face = dir
	dash_cd = maxf(dash_cd - dt, 0.0)
	if run.autopilot and run.bot != null and run.bot.has_method("wants_dash") and run.bot.wants_dash(run):
		_dash_queued = true
	if _dash_queued:
		_dash_queued = false
		if dash_cd <= 0.0 and dash_t <= 0.0:
			_start_dash(dir if dir != Vector2.ZERO else _face)
	var body: CharacterBody2D = run.view.body
	if dash_t > 0.0:
		dash_t = maxf(dash_t - dt, 0.0)
		vel = dash_dir * DASH_SPEED
		_trail.append({"pos": feet, "t": 0.0})
	else:
		vel = vel.move_toward(dir * run.prog.speed() * speed_mult * run.view.ground_speed(body.position),
			run.prog.accel() * speed_mult * dt)
	var before := body.position
	var motion := vel * dt
	for i in 3:
		var hit := body.move_and_collide(motion)
		if hit == null:
			break
		if i == 0 and dash_t <= 0.0:
			_nudge(body, hit.get_normal(), dir, dt)
		motion = hit.get_remainder().slide(hit.get_normal())
	feet = body.position
	if dt > 0.0 and dash_t <= 0.0:
		vel = (body.position - before) / dt
	invuln = maxf(invuln - dt, 0.0)
	for t: Dictionary in _trail:
		t["t"] = float(t["t"]) + dt
	while not _trail.is_empty() and float(_trail[0]["t"]) >= TRAIL_LIFE:
		_trail.pop_front()
	_sync()


func _start_dash(dir: Vector2) -> void:
	dash_dir = dir.normalized()
	dash_t = DASH_TIME
	dash_cd = dash_cooldown()
	invuln = maxf(invuln, DASH_IFRAMES)
	dashes += 1
	run.on_dash(feet, dash_dir)


## The dash's after-images: gold rings that fade, under Wick (the view's trail layer).
func draw_dash_trail(ci: CanvasItem) -> void:
	for t: Dictionary in _trail:
		var u: float = float(t["t"]) / TRAIL_LIFE
		var c: Color = PAL["gold"] if u < 0.35 else PAL["apricot"] if u < 0.7 else PAL["wine"]
		var p: Vector2 = (t["pos"] as Vector2 - FEET).round()
		var r := 3.0 if u < 0.5 else 2.0
		ci.draw_rect(Rect2(p - Vector2(r, r * 0.5), Vector2(r * 2.0, r)), c)


## Corner help: pushing straight into a wall while a sidestep of up to NUDGE_PX clears the way drifts Wick to that
## side, so stones, trunks and posts don't stop him dead (the jam's rule).
func _nudge(body: CharacterBody2D, normal: Vector2, dir: Vector2, dt: float) -> void:
	if dir.dot(-normal) < 0.9:
		return
	var side := normal.orthogonal()
	if dir.dot(side) < 0.0:
		side = -side
	for d in range(1, NUDGE_PX + 1):
		for s: Vector2 in [side, -side]:
			if not body.test_move(Transform2D(0.0, body.position + s * d), dir * 2.0):
				body.move_and_collide(s * minf(d, run.prog.speed() * NUDGE_SPEED * dt))
				return


## A contact can land now: not untouchable, not immortal (checks), not while a pick is about to open.
func hittable() -> bool:
	return invuln <= 0.0 and not run.immortal and not run.levelup_pending()


## Takes one heart (false if untouchable, or TIN WARD ate the hit); starts the mercy time. At 0 hearts a REVIVAL
## charge brings Wick back with half his hearts and clears the swarm round him.
func hurt() -> bool:
	if not hittable():
		return false
	if vs and ward_rank > 0 and ward_t <= 0.0:
		ward_t = PASSIVES.ward_period(ward_rank)
		invuln = WARD_MERCY
		run.fx.play("toad_block", 0.05, 1.3)
		run.stat("ward_blocks")
		return false
	invuln = MERCY
	hp -= 1
	if hp <= 0 and vs and revivals > 0:
		_revive()
	return true


func _revive() -> void:
	revivals -= 1
	hp = maxi(1, ceili(max_hp * 0.5))
	invuln = REVIVE_MERCY
	run.stat("revivals")
	run.fx.play("star_home", 0.0)
	var found := PackedInt64Array()
	var n: int = run.targets.in_circle(body_centre(), REVIVE_CLEAR, found)
	for i in n:
		if int(found[i]) > 0: # swarm only: elites and bosses stay
			run.targets.damage(int(found[i]), 1000000, Vector2.ZERO, Vector2.INF, "revival")


## The VS stat block (arcade_build.gd recompute): hearts, speed, dash, ward, regen, revival. `on` = the build runs.
func apply_stats(stats: Dictionary, on: bool) -> void:
	vs = on
	if not on:
		return
	var new_max: int = BASE_HP + int(run.prog.hearts) + int(stats.get("max_hearts", 0))
	if new_max > max_hp:
		hp += new_max - max_hp # new hearts come full
	max_hp = new_max
	hp = mini(hp, max_hp)
	speed_mult = float(stats.get("speed", 1.0))
	dash_factor = float(stats.get("dash", 1.0))
	var rank: int = int(stats.get("armor", 0))
	if rank > ward_rank and ward_rank == 0:
		ward_t = 0.0 # a new ward comes charged
	ward_rank = rank
	regen_rate = float(stats.get("regen", 0.0))
	if run.run_time <= 0.0:
		revivals = int(stats.get("revival", 0))


func _step_vs(dt: float) -> void:
	if ward_rank > 0 and ward_t > 0.0:
		ward_t = maxf(ward_t - dt, 0.0)
		if ward_t <= 0.0:
			run.fx.play("star_chime", 0.0, 1.5)
	if regen_rate > 0.0 and hp < max_hp and hp > 0:
		_regen_acc += regen_rate * dt
		if _regen_acc >= 1.0:
			_regen_acc -= 1.0
			heal(1)
	else:
		_regen_acc = 0.0


## TIN WARD is charged (the HUD's ward icon, the ring round Wick).
func ward_ready() -> bool:
	return vs and ward_rank > 0 and ward_t <= 0.0


## Restores `n` hearts up to max_hp.
func heal(n: int) -> void:
	hp = clampi(hp + n, 0, max_hp)


## The body circle's centre (contact with enemies and hazards).
func body_centre() -> Vector2:
	return feet - FEET


func _sync() -> void:
	run.player_vel = vel
	run.player_pos = feet - FEET


func _wanted() -> Vector2:
	if run.autopilot:
		return run.bot.dir(run) if run.bot != null else dodge_dir()
	var d := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		d.x -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		d.x += 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		d.y -= 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		d.y += 1
	if d == Vector2.ZERO:
		d = LxArcade.touch_move # the phone's stick (arcade_touch.gd)
	if d == Vector2.ZERO and InputMap.has_action("lx_move_left"): # the pad's stick and any rebinding
		d = Input.get_vector("lx_move_left", "lx_move_right", "lx_move_up", "lx_move_down", 0.25)
	return d.normalized() if d.length() > 1.0 else d


## The plain dodge bot: away from close enemies and harmful hazards, pulled toward the island's spawn.
func dodge_dir() -> Vector2:
	var away := Vector2.ZERO
	var body := body_centre()
	for e in run.enemies:
		var d: Vector2 = body - e.centre()
		var l2 := maxf(d.length_squared(), 1.0)
		if l2 < 3600.0:
			away += d / l2
	for h in run.hazards:
		var d: Vector2 = body - h.pos
		var l2 := maxf(d.length_squared(), 1.0)
		if h.harmful and l2 < 1600.0:
			away += d / l2 * 2.0
	return (away + (run.island.spawn - body) / 4000.0).normalized()
