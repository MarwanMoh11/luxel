extends RefCounted
## Clean-room base brain for Arcade light-thieves (luxel/arcade/foes/).
## Every foe obeys DEMO_STANDARDS.md sections 6-7:
## - Its own routine (never straight-line chasing Wick).
## - Single committing attacker at a time via host attack tokens.
## - Painted ground tell (wine fill, rose edge, cream lock) -> committed moving attack -> recover / open window.
## - Quiet 2-frame hit flash + visible knockback on non-bosses (never mid-tell/commit, never on bosses, no squash).
## - Guarded hits still chip (never zero feedback) with a metallic spark + tink.
## - Answers every property/method December Arcade code reads on a brain (arcade_targets, elites, bosses, view, pickups).

enum State { ROUTINE, TELL, COMMIT, RECOVER, STAGGER }

const PAL: Dictionary = LxPalette.PAL
const DEATH_LIFE := 0.35
const FLASH_SECS := 0.05 # 2-3 frames at 60 Hz
const HP_BAR_SECS := 2.0
const DEFLECT_SECS := 0.14
const PUSH_DECAY := 420.0

var host ## foe_host.gd
var run ## arcade_run.gd
var id := ""
var kind := 0
var phase := 0
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing := Vector2.DOWN
var hover_y := 0.0
var hp := 40
var max_hp := 40
var dead := false
var gone := false
var listed := true
var hit_stop := 0.0
var leave_after := 1.0e9
var node: Node2D = null

var state: int = State.ROUTINE
var state_t := 0.0
var state_len := 0.0
var tell_locked := false
var anim_name := "routine"
var anim_t := 0.0
var flash_t := 0.0
var hp_bar_t := 0.0
var deflect_t := 0.0
var deflect_at := Vector2.ZERO
var push_vel := Vector2.ZERO
var death_t := 0.0
var open_now := false
var tell := {"kind": "none"}

var _age := 0.0
var _stagger_count := 0
var _poise_t := 0.0


func setup(h, r, anchor: Vector2, foe_id := "") -> void:
	host = h
	run = r
	pos = anchor
	if foe_id != "":
		id = foe_id
	_on_spawn()
	if run != null and run.director != null and run.director.has_method("hp"):
		hp = maxi(int(run.director.hp(id)), 1)
	max_hp = hp
	var to_w := wick_feet() - pos
	if to_w.length_squared() > 1.0:
		facing = to_w.normalized()


func _on_spawn() -> void:
	pass


# ---- Contract with arcade_targets, elites, bosses, arcade_view, pickup_effects ------------------------------------

func flyer() -> bool:
	return false


func aimable() -> bool:
	return not dead and listed


func reach() -> float:
	return 9.0


func centre_y() -> float:
	return 10.0


func shadow_width() -> float:
	return 12.0


func sheet_id() -> String:
	return id


func draw_scale() -> float:
	return float(get_meta("lx_scale", 1.0))


func centre() -> Vector2:
	return pos - Vector2(0.0, centre_y() + hover_y)


func body_key() -> int:
	return -1 # always redraw walker node cleanly on sync


func redraw_body() -> void:
	if node != null:
		node.queue_redraw()


func draw_shadow(ci: CanvasItem) -> void:
	if host != null and host.drawer != null:
		host.drawer.draw_shadow(ci, self)


func draw_body(ci: CanvasItem) -> void:
	if host != null and host.drawer != null:
		host.drawer.draw_body(ci, self, flyer())


func draw_extra(_ci: CanvasItem) -> void:
	pass


func rim_color() -> Color:
	if state == State.TELL:
		return PAL["cream"] if tell_locked else PAL["rose"]
	if state == State.COMMIT:
		return PAL["cream"]
	return Color(PAL["plum"], 0.65)


func eye_glint_color() -> Color:
	if state == State.TELL or state == State.COMMIT:
		return PAL["coral"]
	return PAL["ice"]


func eye_offset() -> Vector2:
	var flip := -1.0 if facing.x < 0.0 else 1.0
	return Vector2(2.0 * flip, -centre_y() - 3.0)


func blocks(_from: Vector2) -> bool:
	return false


func block_chip() -> float:
	return 0.35


func damage_mult() -> float:
	return 1.0


func touches(body: Vector2, body_r: float) -> bool:
	if dead or not aimable():
		return false
	var s := draw_scale()
	var rr := reach() * 0.80 * s + body_r
	var c := pos + (centre() - pos) * s
	if body.distance_squared_to(c) < rr * rr:
		return true
	if not flyer():
		var low := pos - Vector2(0.0, 5.5 * s)
		if body.distance_squared_to(low) < rr * rr:
			return true
	return false


func on_wick_touch() -> void:
	pass


# ---- Stepping -----------------------------------------------------------------------------------------------------

func step(dt: float) -> void:
	if dead:
		death_t += dt
		if death_t >= DEATH_LIFE:
			gone = true
		return
	var tempo := float(run.enemy_tempo) if run != null else 1.0
	var edt := dt * tempo
	flash_t = maxf(flash_t - dt, 0.0)
	hp_bar_t = maxf(hp_bar_t - dt, 0.0)
	deflect_t = maxf(deflect_t - dt, 0.0)
	_poise_t = maxf(_poise_t - dt, 0.0)
	if hit_stop > 0.0:
		hit_stop = maxf(hit_stop - dt, 0.0)
		return
	_age += edt
	anim_t += edt
	state_t += edt
	if push_vel.length_squared() > 4.0:
		if state != State.TELL and state != State.COMMIT and not is_boss():
			pos = _walk_step(push_vel * dt)
		push_vel = push_vel.move_toward(Vector2.ZERO, PUSH_DECAY * dt)
	else:
		push_vel = Vector2.ZERO
	_step_ai(edt)
	if _age >= leave_after and not is_boss():
		drop_token()
		gone = true


func _step_ai(_dt: float) -> void:
	pass


# ---- Taking hits --------------------------------------------------------------------------------------------------

func take_hit(dmg: int, push: Vector2, from: Vector2) -> bool:
	if dead or dmg <= 0:
		return false
	var guarded := from != Vector2.INF and blocks(from)
	var applied := maxi(1, roundi(float(dmg) * block_chip())) if guarded else dmg
	hp -= applied
	hp_bar_t = HP_BAR_SECS
	if guarded:
		deflect_t = DEFLECT_SECS
		var hit_dir := (from - centre()).normalized() if from != Vector2.INF and from != centre() else -facing
		deflect_at = centre() + hit_dir * (reach() * draw_scale() * 0.7)
		play_sfx("toad_block")
	else:
		flash_t = FLASH_SECS
		if not is_boss() and state != State.TELL and state != State.COMMIT and push.length_squared() > 1.0:
			push_vel = push.limit_length(95.0)
	_on_hit(applied, guarded, from)
	if hp <= 0:
		hp = 0
		dead = true
		open_now = false
		tell = {"kind": "none"}
		set_meta("lx_wick_lock", false)
		drop_token()
		_on_death()
		return true
	return false


func _on_hit(_dmg: int, _guarded: bool, _from: Vector2) -> void:
	pass


func _on_death() -> void:
	pass


func stagger(secs: float) -> void:
	if dead or _poise_t > 0.0:
		return
	var mult := 1.0 if _stagger_count == 0 else (0.6 if _stagger_count == 1 else 0.35)
	_stagger_count += 1
	_poise_t = 2.5 if not is_boss() else 3.5
	enter_state(State.STAGGER, secs * mult, "stagger")
	drop_token()


func enter_state(next: int, length := 0.0, anim := "") -> void:
	state = next
	state_t = 0.0
	state_len = length
	tell_locked = false
	if anim != "":
		anim_name = anim
		anim_t = 0.0
	if next != State.TELL:
		set_meta("lx_wick_lock", false)
	if next != State.TELL and next != State.COMMIT:
		tell = {"kind": "none"}


# ---- Shared helpers (movement, tokens, lamps, audio) --------------------------------------------------------------

func is_boss() -> bool:
	return bool(get_meta("lx_boss", false))


func wick_feet() -> Vector2:
	return run.wick_feet() if run != null else Vector2.ZERO


func wick_body() -> Vector2:
	return run.wick_body() if run != null else Vector2.ZERO


func wick_dashing() -> bool:
	return run != null and run.player != null and float(run.player.dash_t) > 0.0


func _walk_step(delta: Vector2) -> Vector2:
	if run == null:
		return pos + delta
	return run.walk(self, delta, flyer())


func move_dir(dir: Vector2, speed: float, dt: float, use_sep := true) -> void:
	var step_v := dir * speed
	if use_sep and run != null:
		step_v += run.separation(self)
	if step_v.length_squared() > 0.01:
		pos = _walk_step(step_v * dt)
		vel = step_v
		if dir.length_squared() > 0.01:
			facing = dir.normalized()
	else:
		vel = Vector2.ZERO


func ask_token() -> bool:
	return host != null and host.request_token(self)


func has_token() -> bool:
	return host != null and host.has_token(self)


func drop_token() -> void:
	if host != null:
		host.release_token(self)


func lamps():
	return run.get("lamps") if run != null else null


func in_lamplight(p: Vector2) -> bool:
	var lm = lamps()
	if lm != null:
		return int(lm.lit_at(p)) >= 0
	# Pre-MAP fallback: check Wick's lantern proximity so Grate Hound hot/cold works before MAP lands.
	return run != null and p.distance_to(run.lantern()) < 54.0


func nearest_lit_lamp(p: Vector2) -> int:
	var lm = lamps()
	if lm == null:
		return -1
	return int(lm.nearest(p, true))


func play_sfx(sfx: String) -> void:
	if run != null:
		run.enemy_sound(sfx)
