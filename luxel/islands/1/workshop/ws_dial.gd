class_name LxWsDial
extends LxToy
## The Valet's clock face (1:manor_r5, D4J): the workshop floor round C is the dial of a great clock he winds.
## Design and art contract: docs/fullgame/compete/work/D4J_VALET.md. The boss drives it (valet_dial_ctl.gd); on its own
## it lies still, so the room is plain floor before the fight and after the win.
## - Hub r 0-28: never moves (his arbor). Inner ring r 28-64 and outer ring r 64-104 turn; whatever stands on a turning
##   ring is carried along it: Wick (the conveyor's push, never while he dashes, zips or is thrown), grounded minions,
##   a loose lantern, and the two dial hooks (lantern_hook toys whose `pos` the dial moves; a hung lantern rides round).
##   Never the Valet: it is his floor.
## - Wells: four on the outer ring (ring angles 0/90/180/270). One opens after a tell (plates lift, coral fill); a well
##   never opens under Wick (its plates shove him to the nearest plate, no harm). Walking into an open well: the teeth,
##   1 heart, set on the nearest plate. Dash and zip pass over. A minion carried into one is ground up. A lantern thrown
##   or dropped into one lodges in the cog: the dial jams (every ring stops) until the lantern leaves it.
## - The great hand (phase 3): a flat brass hand from C, sweeping, or pointed and locked where the boss says.
## Read by tests/luxel/manor_r5_check through `events` and `stats`.

const Draw := preload("res://luxel/islands/1/workshop/ws_dial_draw.gd")
const HUB_R: float = 28.0
const INNER_R: float = 64.0
const OUTER_R: float = 104.0
const HOOK_R: float = 46.0
const WELL_R0: float = 70.0
const WELL_R1: float = 100.0
const WELL_HALF: float = 14.0        # px of arc each side at the well's middle radius
const WELL_MID: float = 85.0
const SEAM: float = PI / 12.0        # 15 deg: a ratchet tick each time the faster ring passes one
const SPIN_RATE: float = 1.6         # rad/s per s: rings spin up and down, never snap (a jam stops them dead)
const TEETH_CD: float = 1.1
const HAND_CLEAR_RATE: float = 6.5   # rad/s: a parked hand clears a lunge lane within its 0.55 s tell (D10 VALET3)
enum Well { CLOSED, TELL, OPEN, CLOSING }

var ang_in: float = 0.0
var ang_out: float = 0.0
var w_in: float = 0.0               # current angular speeds (rad/s, + = clockwise on screen)
var w_out: float = 0.0
var want_in: float = 0.0
var want_out: float = 0.0
var running: bool = false
var wells: Array[Dictionary] = []
var hooks: Array[Dictionary] = []   # {"toy": LxInteractable, "a": ring angle}
var hand_on: bool = false
var hand_a: float = -PI * 0.5
var hand_want: float = -PI * 0.5
var hand_locked: bool = false
var hand_sweep: float = 0.35
var hand_hold: bool = false      # D10 VALET3: parked off a lunge's lane (no sweep) until the lunge has run
var jam_well: int = -1
var jam_t: float = 0.0
var hatches: Array[Dictionary] = [{"at": Vector2(104.0, 228.0), "t": 9.0}, {"at": Vector2(376.0, 92.0), "t": 9.0}]
var wake_t: float = 0.0              # > 0 while the dial wakes (drawing: the studs light from the hub out)
var stop_t: float = 0.0              # > 0 while it grinds to a stop (midnight)
var events: Array[Dictionary] = []
var stats: Dictionary = {}
var clock_t: float = 0.0
var _teeth_cd: float = 0.0
var _safe_t: float = 0.0
var _seam_acc: float = 0.0
var _light_t: float = 0.0
var _was_zipping: bool = false


func _toy_setup() -> void:
	kind = "ws_dial"
	radius = OUTER_R
	z_index = LxPhysDraw.floor_z(region, -4)
	_reset_state()


func _reset_state() -> void:
	ang_in = 0.0; ang_out = 0.0; w_in = 0.0; w_out = 0.0; want_in = 0.0; want_out = 0.0
	running = false; hand_on = false; hand_a = -PI * 0.5; hand_want = hand_a; hand_locked = false; hand_hold = false
	jam_well = -1; jam_t = 0.0; wake_t = 0.0; stop_t = 0.0; _teeth_cd = 0.0; _safe_t = 0.0; _seam_acc = 0.0
	wells.clear()
	for i: int in range(4):
		wells.append({"a": float(i) * PI * 0.5, "st": Well.CLOSED, "t": 0.0, "dur": 0.0, "open_t": 0.0, "k": 0.0})
	stats = {"teeth": 0, "grinds": 0, "jams": 0, "opens": 0, "shoves": 0}
	events.clear()
	hooks.clear()
	queue_redraw()


func reset_toy() -> void:
	_reset_state()
	_place_hooks()


# ---- the boss's controls ----------------------------------------------------------------------------------------

func wake(p_in: float, p_out: float) -> void:
	running = true; wake_t = 1.4; stop_t = 0.0
	set_speeds(p_in, p_out)
	_ev("wake")
	_emit_sfx("d4j_valet_dial_wake")


func set_speeds(p_in: float, p_out: float) -> void:
	want_in = p_in; want_out = p_out


func reverse() -> void:
	want_in = -want_in; want_out = -want_out
	_ev("reverse")


## His death: the rings grind to a stop, every well slams shut, the hand points at XII.
func midnight() -> void:
	running = false; want_in = 0.0; want_out = 0.0; stop_t = 1.6
	hand_want = -PI * 0.5; hand_locked = true; hand_hold = false
	for i: int in range(wells.size()):
		_close_now(i)
	_release_jam(false)
	_ev("midnight")


## Back to plain still floor (a reset: Wick died or left).
func rest() -> void:
	var keep: Array[Dictionary] = hooks.duplicate()
	_reset_state()
	hooks = keep
	_place_hooks()


## A footman's lift: the hatch at `at` cracks, opens and lifts (drawing; the boss spawns the footman).
func pop_hatch(at: Vector2) -> void:
	for hh: Dictionary in hatches:
		if (hh["at"] as Vector2).distance_to(at) < 6.0:
			hh["t"] = 0.0
	_ev("hatch", {"at": at})


func open_well(i: int, tell_s: float) -> void:
	var w: Dictionary = wells[i]
	if int(w["st"]) != Well.CLOSED:
		return
	w["st"] = Well.TELL; w["t"] = 0.0; w["dur"] = maxf(0.3, tell_s)
	_ev("well_tell", {"i": i, "dur": w["dur"]})
	_emit_sfx("d4j_valet_well_tell")


func close_well(i: int, tell_s: float = 0.6) -> void:
	var w: Dictionary = wells[i]
	if i == jam_well:
		return # the lantern holds it open
	if int(w["st"]) == Well.OPEN:
		w["st"] = Well.CLOSING; w["t"] = 0.0; w["dur"] = maxf(0.2, tell_s)
	elif int(w["st"]) == Well.TELL:
		w["st"] = Well.CLOSED; w["k"] = 0.0


func _close_now(i: int) -> void:
	wells[i]["st"] = Well.CLOSED; wells[i]["k"] = 0.0


func well_state(i: int) -> int: return int(wells[i]["st"])
func is_jammed() -> bool: return jam_well >= 0
func jam_pos() -> Vector2: return well_center(jam_well) if jam_well >= 0 else Vector2.INF
func well_center(i: int) -> Vector2: return pos + Vector2.from_angle(float(wells[i]["a"]) + ang_out) * WELL_MID


func point_hand(a: float, lock: bool) -> void:
	hand_on = true; hand_want = a; hand_locked = lock; hand_hold = false


## D10 VALET3 (blind round 6, B #1: "the hand and the lunge share a line"): the hand swings to `a` and holds there,
## unlit, while one of his other blows owns the floor; release_hand() lets it sweep on from there.
func park_hand(a: float) -> void:
	hand_on = true; hand_want = a; hand_locked = false; hand_hold = true


func release_hand() -> void:
	hand_hold = false


func hand_tip(len_px: float = OUTER_R) -> Vector2: return pos + Vector2.from_angle(hand_a) * len_px


## 0 off the dial, 1 hub, 2 inner ring, 3 outer ring.
func ring_at(p: Vector2) -> int:
	var r: float = p.distance_to(pos)
	if r < HUB_R: return 1
	if r < INNER_R: return 2
	if r < OUTER_R: return 3
	return 0


## The floor's velocity under p (px/s).
func carry_vel(p: Vector2) -> Vector2:
	var ring: int = ring_at(p)
	if ring < 2 or (not running and stop_t <= 0.0):
		return Vector2.ZERO
	var w: float = w_in if ring == 2 else w_out
	var rel: Vector2 = p - pos
	return Vector2(-rel.y, rel.x) * w


## The open well whose footprint holds p (pad grows it), or -1. `any` counts wells in their tell too.
func well_at(p: Vector2, pad: float = 0.0, any: bool = false) -> int:
	var rel: Vector2 = p - pos
	var r: float = rel.length()
	if r < WELL_R0 - pad or r > WELL_R1 + pad:
		return -1
	for i: int in range(wells.size()):
		var st: int = int(wells[i]["st"])
		if st == Well.OPEN or (any and st != Well.CLOSED):
			var da: float = absf(angle_difference(float(wells[i]["a"]) + ang_out, rel.angle()))
			if da * r <= WELL_HALF + pad:
				return i
	return -1


## The nearest plate point outside well i's footprint for p (back the way the ring came, or out into the bays).
func plate_outside(i: int, p: Vector2) -> Vector2:
	var rel: Vector2 = p - pos
	var r: float = clampf(rel.length(), WELL_R0, WELL_R1)
	var wa: float = float(wells[i]["a"]) + ang_out
	var side: float = signf(angle_difference(wa, rel.angle()))
	if side == 0.0: side = -signf(w_out) if w_out != 0.0 else 1.0
	var cands: Array[Vector2] = [
		pos + Vector2.from_angle(wa + side * (WELL_HALF + 9.0) / r) * r,
		pos + Vector2.from_angle(rel.angle()) * (WELL_R1 + 12.0),
		pos + Vector2.from_angle(rel.angle()) * (WELL_R0 - 10.0)]
	var best: Vector2 = cands[0]
	var bd: float = INF
	for c: Vector2 in cands:
		if region != null and not LxWickCombat.is_safe_ground(region, c):
			continue
		if well_at(c, 2.0, true) >= 0:
			continue
		var d: float = c.distance_to(p)
		if d < bd:
			bd = d; best = c
	return best


# ---- tick -------------------------------------------------------------------------------------------------------

func tick(dt: float) -> void:
	super.tick(dt)
	clock_t += dt
	if hooks.is_empty():
		_find_hooks()
	if LxFairness.cards_open():
		queue_redraw()
		return
	wake_t = maxf(0.0, wake_t - dt); stop_t = maxf(0.0, stop_t - dt)
	for hh: Dictionary in hatches:
		hh["t"] = float(hh["t"]) + dt
	_teeth_cd = maxf(0.0, _teeth_cd - dt); _safe_t = maxf(0.0, _safe_t - dt)
	if jam_well >= 0:
		jam_t += dt
		w_in = 0.0; w_out = 0.0
	else:
		w_in = move_toward(w_in, want_in if running else 0.0, SPIN_RATE * dt)
		w_out = move_toward(w_out, want_out if running else 0.0, SPIN_RATE * dt)
	ang_in = wrapf(ang_in + w_in * dt, -PI, PI)
	ang_out = wrapf(ang_out + w_out * dt, -PI, PI)
	_seam_acc += maxf(absf(w_in), absf(w_out)) * dt
	if _seam_acc >= SEAM:
		_seam_acc = fmod(_seam_acc, SEAM)
		_emit_sfx("d4j_valet_ratchet")
	if hand_on:
		if hand_locked:
			hand_a = rotate_toward(hand_a, hand_want, 9.0 * dt)
		elif hand_hold:
			hand_a = rotate_toward(hand_a, hand_want, HAND_CLEAR_RATE * dt)
		else:
			hand_want = wrapf(hand_want + hand_sweep * dt, -PI, PI)
			hand_a = rotate_toward(hand_a, hand_want, 3.0 * dt)
	_place_hooks()
	_tick_wells(dt)
	_carry(dt)
	_tick_lantern()
	_tick_wick()
	_tick_minions()
	_tick_lights(dt)
	queue_redraw()


func _tick_wells(dt: float) -> void:
	for i: int in range(wells.size()):
		var w: Dictionary = wells[i]
		var st: int = int(w["st"])
		w["t"] = float(w["t"]) + dt
		if st == Well.TELL:
			w["k"] = clampf(float(w["t"]) / float(w["dur"]), 0.0, 1.0) * 0.25
			if float(w["t"]) >= float(w["dur"]):
				w["st"] = Well.OPEN; w["t"] = 0.0; w["k"] = 1.0
				stats["opens"] = int(stats["opens"]) + 1
				_ev("well_open", {"i": i})
				_emit_sfx("d4j_valet_well_open")
				_shove_off(i)
		elif st == Well.CLOSING:
			w["k"] = 1.0 - clampf(float(w["t"]) / float(w["dur"]), 0.0, 1.0)
			if float(w["t"]) >= float(w["dur"]):
				w["st"] = Well.CLOSED; w["k"] = 0.0
				_emit_sfx("d4j_valet_well_close")


## A well never opens under anyone: its plates push Wick and minions onto the nearest plate.
func _shove_off(i: int) -> void:
	var w: LxWick = _wick()
	if w != null and well_at(w.global_position, 5.0) == i:
		var to: Vector2 = plate_outside(i, w.global_position)
		w.global_position = to; w.last_pos = to
		stats["shoves"] = int(stats["shoves"]) + 1
		_ev("shove", {"i": i})
	for e: LxEnemyBrain in _minions():
		if well_at(e.pos, 2.0) == i:
			e.pos = plate_outside(i, e.pos); e.global_position = e.pos


func _carry(dt: float) -> void:
	if w_in == 0.0 and w_out == 0.0:
		return
	var w: LxWick = _wick()
	if w != null and not w.dead and not w.is_dashing() and not w.is_zipping() and not w.is_launched() and not w.is_mounted():
		var v: Vector2 = carry_vel(w.global_position)
		if v != Vector2.ZERO:
			w.push_external(v, "dial")
	for e: LxEnemyBrain in _minions():
		var ve: Vector2 = carry_vel(e.pos)
		if ve != Vector2.ZERO:
			var nxt: Vector2 = e.pos + ve * dt
			if region != null and region.has_method("collide"):
				nxt = region.call("collide", nxt, 5.0, false, false) as Vector2
			e.pos = nxt; e.global_position = nxt
	var lan: LxLantern = _lantern()
	if lan != null and lan.state == LxLantern.State.HANGING and not _on_hook(lan) and jam_well < 0:
		var vl: Vector2 = carry_vel(lan.pos)
		if vl != Vector2.ZERO:
			lan.pos += vl * dt; lan.prev_pos = lan.pos; lan.global_position = lan.pos.round()


## A loose lantern in an open well lodges in the cog: the dial jams until it leaves (recalled, zipped to, pried out).
func _tick_lantern() -> void:
	var lan: LxLantern = _lantern()
	if jam_well >= 0:
		if lan == null or lan.state != LxLantern.State.HANGING:
			_release_jam(true)
			return
		var c: Vector2 = well_center(jam_well)
		lan.pos = c; lan.prev_pos = c; lan.global_position = c.round(); lan.vel = Vector2.ZERO
		lan.hang_timer = lan.hang_max
		return
	if lan == null or _on_hook(lan):
		return
	if lan.state != LxLantern.State.FLYING and lan.state != LxLantern.State.HANGING:
		return
	var i: int = well_at(lan.pos, 2.0)
	if i < 0:
		return
	jam_well = i; jam_t = 0.0
	lan.state = LxLantern.State.HANGING; lan.vel = Vector2.ZERO; lan.hang_timer = lan.hang_max
	stats["jams"] = int(stats["jams"]) + 1
	_ev("jam", {"i": i})
	_emit_sfx("d4j_valet_jam")
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.16 if LxHudFx.shake_enabled() else 0.0)


func _release_jam(restart: bool) -> void:
	if jam_well < 0:
		return
	var i: int = jam_well
	jam_well = -1
	_ev("jam_end", {"i": i, "secs": jam_t})
	_safe_t = 0.45 # a zip into the jam lands Wick on the rim, not in the teeth
	var w: LxWick = _wick()
	if w != null and well_at(w.global_position, 4.0) == i:
		var to: Vector2 = plate_outside(i, w.global_position)
		w.global_position = to; w.last_pos = to
	if restart:
		reverse()
		close_well(i, 0.6)


## The teeth: Wick's feet in an open well (not dashing, zipping or thrown) cost a heart and set him on the nearest plate.
func _tick_wick() -> void:
	var w: LxWick = _wick()
	if w == null or w.dead:
		return
	var zipping: bool = w.is_zipping()
	if _was_zipping and not zipping:
		_safe_t = maxf(_safe_t, 0.3)
	_was_zipping = zipping
	if zipping or w.is_dashing() or w.is_launched() or _safe_t > 0.0:
		return
	var i: int = well_at(w.global_position, -2.0)
	if i < 0:
		return
	var to: Vector2 = plate_outside(i, w.global_position)
	if _teeth_cd <= 0.0 and not w.is_invulnerable():
		_teeth_cd = TEETH_CD
		stats["teeth"] = int(stats["teeth"]) + 1
		_ev("teeth", {"i": i, "open_for": float(wells[i]["t"])})
		_emit_sfx("d4j_valet_teeth")
		w.take_damage(1.0, well_center(i), (to - w.global_position).normalized(), "hazard")
	w.global_position = to; w.last_pos = to


func _tick_minions() -> void:
	for e: LxEnemyBrain in _minions():
		var i: int = well_at(e.pos, -3.0)
		if i < 0:
			continue
		stats["grinds"] = int(stats["grinds"]) + 1
		_ev("grind", {"i": i, "kind": e.kind})
		_emit_sfx("d4j_valet_grind")
		var hit: LxHit = LxHit.make(LxHit.SOURCE_SUNFLARE, 999.0, (e.pos - pos).normalized(), e.pos)
		e.hp = 0.0
		e.call("_die", hit)


## Open wells glow from below (the machine's stolen light), so they read in the dark.
func _tick_lights(dt: float) -> void:
	_light_t -= dt
	if _light_t > 0.0 or LxDarknessLayer.active_instance == null:
		return
	_light_t = 0.12
	for i: int in range(wells.size()):
		var k: float = float(wells[i]["k"])
		if k > 0.2:
			LxDarknessLayer.active_instance.add_burst_light(well_center(i), 34.0 + 10.0 * k, 0.55 + 0.45 * k, 0.34)


func get_light_pool() -> Vector4:
	return Vector4(pos.x, pos.y, 40.0, 0.5) if running else Vector4.ZERO # the hub's backlight: he reads on his post


# ---- helpers ----------------------------------------------------------------------------------------------------

func _find_hooks() -> void:
	var ids: Array = props.get("hooks", []) as Array
	if ids.is_empty() or region == null or not region.has_method("find_interactable"):
		return
	for k: int in range(ids.size()):
		var t: LxInteractable = region.call("find_interactable", str(ids[k])) as LxInteractable
		if t != null:
			hooks.append({"toy": t, "a": PI * 0.5 + float(k) * PI})
	_place_hooks()


func _place_hooks() -> void:
	for hk: Dictionary in hooks:
		var t: LxInteractable = hk["toy"] as LxInteractable
		if t != null and is_instance_valid(t):
			t.pos = pos + Vector2.from_angle(float(hk["a"]) + ang_in) * HOOK_R
			t.position = t.pos.round()


func _on_hook(lan: LxLantern) -> bool:
	for hk: Dictionary in hooks:
		var t: Object = hk["toy"]
		if t != null and is_instance_valid(t) and bool(t.get("hooked")):
			return true
	return false


func _wick() -> LxWick:
	return Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null


func _lantern() -> LxLantern:
	var w: LxWick = _wick()
	return w.lantern if (w != null and w.lantern != null and is_instance_valid(w.lantern)) else null


func _minions() -> Array[LxEnemyBrain]:
	var out: Array[LxEnemyBrain] = []
	if region == null or not region.has_method("get_enemies"):
		return out
	for e_v: Variant in region.call("get_enemies") as Array:
		if e_v is LxEnemyBrain and is_instance_valid(e_v):
			var e: LxEnemyBrain = e_v as LxEnemyBrain
			if e.is_alive() and not e.is_boss and not e.is_flying() and ring_at(e.pos) >= 2:
				out.append(e)
	return out


func _ev(ev: String, extra: Dictionary = {}) -> void:
	var d: Dictionary = {"ev": ev, "t": clock_t}
	d.merge(extra)
	events.append(d)
	if events.size() > 400:
		events.pop_front()


func _draw() -> void:
	Draw.draw(self)
