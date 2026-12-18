class_name LxFists
extends RefCounted
## Wick's broken chain (FINALE2, session WICK; brief docs/fullgame/opengame/BRIEF_FINALE2.md "The chain kit"). The
## Keeper swallowed the lantern and the link snapped: until Wick finds it again he fights the Hollow's brood with the
## chain left in his hand (the class keeps round 1's name, LxFists, so every caller still works):
##   left click  = the lash: the loose end whips in an arc toward the mouse (~40 px), A, B, then a heavier overhead C
##                 that staggers (hold to keep lashing);
##   right click = wrap and yank: the end flies out along the aim (~70 px) and snares the first foe or Hollow prop it
##                 meets; a small foe is hauled in and struck, Wick is hauled to a heavy one; the strike breaks a
##                 Husk's guard (source "fist_heavy");
##   Lens        = catch an incoming hit in the chain (R, C or left shoulder).
##   Shift       = the dash, as always (it cancels a swing's recovery).
## Aimed at the mouse, no assist. Active only while LxFinale is on, the lantern is lost and not found again. Hooks:
## wick.gd (has_lantern, press_fire, press_throw, tick_sim, reset_for_room), wick_cloak.gd (the body drawing,
## LxFistsDraw). Hits go through the normal paths (LxFistsHit), the chain is drawn by LxFistsChain. Notes:
## docs/fullgame/opengame/notes/FINALE2_WICK.md.

enum Move { NONE, LASH_A, LASH_B, LASH_C, WRAP, YANK, PARRY, PARRY_SNAP }
enum Phase { WIND, ACTIVE, RECOVER }

const META: StringName = &"lx_fists"
## One swing's numbers: [wind-up s, active s, recover s, damage, reach px, half arc deg, lunge px, stagger, knock px/s].
## WRAP: active = the flight out, reach = how far the end flies. YANK: wind-up = the haul, then the strike.
const MOVES: Dictionary = {
	Move.LASH_A: [0.06, 0.10, 0.15, 0.6, 40.0, 55.0, 3.0, false, 55.0],
	Move.LASH_B: [0.05, 0.10, 0.15, 0.6, 40.0, 55.0, 3.0, false, 55.0],
	Move.LASH_C: [0.17, 0.11, 0.32, 1.3, 44.0, 24.0, 8.0, true, 150.0],
	Move.WRAP: [0.07, 0.20, 0.24, 0.0, 70.0, 0.0, 0.0, false, 0.0],
	Move.YANK: [0.20, 0.08, 0.30, 1.6, 26.0, 40.0, 6.0, true, 170.0],
}
const ANIMS: Dictionary = { Move.LASH_A: "lash_a", Move.LASH_B: "lash_b", Move.LASH_C: "lash_c", Move.WRAP: "wrap", Move.YANK: "yank" }
const CHAIN_WINDOW: float = 0.34   ## s after a swing's recovery in which the next click carries the combo on
const CANCEL_AT: float = 0.06      ## s into a recovery from which a queued swing starts
const BUFFER_S: float = 0.22       ## a click this early is kept for when the swing can start
const HEAVY_COOL: float = 0.40     ## s after a wrap's recovery before the next one
const PULL_SPEED: float = 230.0    ## px/s Wick is hauled toward a heavy snared foe
const STRIKE_GAP: float = 18.0     ## the yank's strike lands when the two are this close
static var _on_cache: int = -1


static func _enabled() -> bool:
	if _on_cache < 0:
		_on_cache = 1 if LxFinale.enabled() else 0
	return _on_cache == 1


static func active() -> bool:
	return _enabled() and LxFinale.flag(LxFinale.FLAG_LOST) and not LxFinale.flag(LxFinale.FLAG_FOUND)


static func _existing(w: Object) -> LxFistsState:
	return w.get_meta(META) as LxFistsState if w != null and w.has_meta(META) else null


## The kit's state on this Wick (created on first use).
static func st(w: Object) -> LxFistsState:
	if w == null:
		return null
	var s := _existing(w)
	if s == null:
		s = LxFistsState.new()
		w.set_meta(META, s)
	return s


static func reset(w: Object) -> void:
	var s := _existing(w)
	if s != null:
		s.clear()


## Plays a sheet row once over Wick's normal drawing (fists or not): the lantern pickup for HOLLOW, a sky pose.
static func pose(w: Object, anim: String, secs: float) -> void:
	if not _enabled():
		return
	var s: LxFistsState = st(w)
	if s != null:
		s.clear()
		s.pose_anim = anim
		s.pose_t = 0.0
		s.pose_len = maxf(0.05, secs)


## Is LxFistsDraw drawing Wick's body this frame?
static func drawing(w: Object) -> bool:
	if not _enabled():
		return false
	if active():
		return true
	var s := _existing(w)
	return s != null and s.pose_t < s.pose_len


## SKYFALL raises lx_float on the ascent. Throwing, shooting and dashing keep their action poses.
static func floating(w: LxWick, anim: String) -> bool:
	return _enabled() and (anim == "walk" or anim == "idle") and bool(w.get_meta(&"lx_float", false)) \
		and not LxFinale.flag(LxFinale.FLAG_DONE) and (w.lantern == null or w.lantern.is_in_hand())


static func aim_dir(w: LxWick) -> Vector2:
	if Lx.input == null or not w.is_inside_tree():
		return w.facing
	var mw: Vector2 = LxPresent.mouse_world(w)
	var d: Vector2 = Lx.input.get_aim_dir(w.global_position + Vector2(0.0, -6.0), mw)
	return d.normalized() if d.length_squared() > 0.0001 else w.facing


# --- Input (wick.gd press_fire / press_throw) ------------------------------------------------------------------

static func press_light(w: LxWick) -> bool:
	if not active() or w.dead or w.is_grabbing():
		return false
	var s: LxFistsState = st(w)
	s.buf_light = BUFFER_S
	s.buf_heavy = 0.0
	return _try_start(w, s)


static func press_heavy(w: LxWick) -> bool:
	if not active() or w.dead or w.is_grabbing():
		return false
	var s: LxFistsState = st(w)
	s.buf_heavy = BUFFER_S
	s.buf_light = 0.0
	return _try_start(w, s)


static func _next_light(s: LxFistsState) -> int:
	if s.move == Move.LASH_A or (s.move == Move.NONE and s.chain == Move.LASH_A):
		return Move.LASH_B
	if s.move == Move.LASH_B or (s.move == Move.NONE and s.chain == Move.LASH_B):
		return Move.LASH_C
	return Move.LASH_A


static func _can_start(w: LxWick, s: LxFistsState) -> bool:
	if w.is_dashing() or w.is_zipping() or w.is_launched() or s.pose_t < s.pose_len:
		return false
	if s.move == Move.NONE:
		return true
	if s.move == Move.PARRY:
		return false
	return s.phase == Phase.RECOVER and s.t >= CANCEL_AT and s.move != Move.WRAP and s.move != Move.YANK


static func _try_start(w: LxWick, s: LxFistsState) -> bool:
	if not _can_start(w, s):
		return false
	if s.buf_heavy > 0.0:
		if s.heavy_cool > 0.0:
			return false
		_start(w, s, Move.WRAP)
		return true
	if s.buf_light > 0.0:
		_start(w, s, _next_light(s))
		return true
	return false


static func _start(w: LxWick, s: LxFistsState, m: int) -> void:
	s.buf_light = 0.0
	s.buf_heavy = 0.0
	s.move = m
	s.phase = Phase.WIND
	s.t = 0.0
	s.move_t = 0.0
	s.dir = aim_dir(w)
	s.hit_ids.clear()
	s.landed = false
	s.struck_foe = false
	s.serial += 1
	s.chain = m if m == Move.LASH_A or m == Move.LASH_B else Move.NONE
	s.last_ang = LxFistsChain.sweep_angle(s, 0.0)
	w.facing = s.dir
	LxFistsHit.on_start(w, s)


## The wrap caught something: the haul starts at once (LxFistsHit.wrap_probe).
static func begin_yank(w: LxWick, s: LxFistsState, target: Object, at: Vector2, heavy: bool) -> void:
	s.move = Move.YANK
	s.phase = Phase.WIND
	s.t = 0.0
	s.move_t = 0.0
	s.snag = target
	s.haul_gap = w.global_position.distance_to(w.get_entity_pos(target))
	s.snag_pos = at
	s.snag_heavy = heavy
	s.hit_ids.clear()
	s.landed = false
	s.struck_foe = false
	s.heavy_cool = float((MOVES[Move.YANK] as Array)[0]) + float((MOVES[Move.YANK] as Array)[1]) + float((MOVES[Move.YANK] as Array)[2]) + HEAVY_COOL
	LxFistsHit.on_snag(w, s)


# --- Simulation (wick.gd tick_sim, after the inputs) -----------------------------------------------------------

static func tick(w: LxWick, dt: float) -> void:
	if dt <= 0.0 or not _enabled():
		return
	var bare := active()
	var fs := st(w) if bare else _existing(w)
	if fs == null:
		return
	if fs.pose_t < fs.pose_len:
		fs.pose_t += dt
		w.facing = aim_dir(w)
		return
	fs.age_fx(dt)
	if not bare:
		if is_instance_valid(fs.guard):
			fs.guard.get_parent().queue_free()
		w.remove_meta(META)
		return
	fs.buf_light = maxf(0.0, fs.buf_light - dt)
	fs.buf_heavy = maxf(0.0, fs.buf_heavy - dt)
	fs.heavy_cool = maxf(0.0, fs.heavy_cool - dt)
	fs.chain_t = maxf(0.0, fs.chain_t - dt)
	if fs.chain_t <= 0.0 and fs.move == Move.NONE:
		fs.chain = Move.NONE
	if not is_instance_valid(fs.guard):
		fs.guard = LxChainParry.attach(w, fs)
	fs.guard.step(dt)
	if w.dead or w.is_dashing() or w.is_zipping() or w.is_launched() or w.is_grabbing():
		if fs.move != Move.NONE:
			fs.clear_move() # the dash cancels a blow
		if not w.dead:
			w.facing = aim_dir(w) if not w.is_dashing() else w.facing
		return
	if fs.move in [Move.PARRY, Move.PARRY_SNAP]:
		fs.guard.advance(dt)
		return
	var held: bool = Lx.input != null and Lx.input.is_action_active("lx_fire")
	if fs.move == Move.NONE:
		w.facing = aim_dir(w)
		if held:
			fs.buf_light = BUFFER_S
		_try_start(w, fs)
		return
	var spec: Array = MOVES[fs.move] as Array
	fs.t += dt
	fs.move_t += dt
	w.facing = fs.dir
	match fs.phase:
		Phase.WIND:
			_root(w, fs, 0.0)
			if fs.move == Move.YANK:
				if LxFistsHit.haul(w, fs, dt) or fs.t >= float(spec[0]) + 0.25:
					fs.phase = Phase.ACTIVE
					fs.t = 0.0
					LxFistsHit.on_swing(w, fs)
					LxFistsHit.strike(w, fs)
			else:
				if fs.move == Move.LASH_C or fs.move == Move.WRAP:
					fs.dir = fs.dir.slerp(aim_dir(w), clampf(dt * 10.0, 0.0, 1.0)).normalized() # the wind-up still turns
					w.facing = fs.dir
				if fs.t >= float(spec[0]):
					fs.phase = Phase.ACTIVE
					fs.t = 0.0
					if fs.move == Move.WRAP:
						fs.heavy_cool = float(spec[1]) + float(spec[2]) + HEAVY_COOL
					LxFistsHit.on_swing(w, fs)
					if fs.move != Move.WRAP:
						fs.last_ang = LxFistsChain.sweep_angle(fs, 0.0)
						LxFistsHit.sweep(w, fs)
		Phase.ACTIVE:
			var lunge: float = float(spec[6]) / float(spec[1]) * clampf(1.0 - (fs.t - float(spec[1])) / dt, 0.0, 1.0)
			_root(w, fs, lunge)
			if fs.move == Move.WRAP:
				if LxFistsHit.wrap_probe(w, fs):
					return
			elif fs.move != Move.YANK:
				LxFistsHit.sweep(w, fs)
			if fs.t >= float(spec[1]):
				fs.phase = Phase.RECOVER
				fs.t = 0.0
				if not fs.landed:
					LxFistsHit.on_whiff(w, fs)
		Phase.RECOVER:
			if (fs.move == Move.LASH_C or fs.move == Move.YANK) and fs.t < 0.12:
				_root(w, fs, 0.0)
			if held and (fs.move == Move.LASH_A or fs.move == Move.LASH_B):
				fs.buf_light = maxf(fs.buf_light, 0.05)
			if (fs.buf_light > 0.0 or fs.buf_heavy > 0.0) and _try_start(w, fs):
				return
			if fs.t >= float(spec[2]):
				var was: int = fs.move
				fs.clear_move()
				fs.chain_t = CHAIN_WINDOW
				fs.chain = was if (was == Move.LASH_A or was == Move.LASH_B) else Move.NONE
				_try_start(w, fs)


## Holds Wick's own walking for this frame (a blow plants him) and adds the blow's lunge along its line.
static func _root(w: LxWick, _s: LxFistsState, lunge_px_s: float) -> void:
	w.bounce_t = maxf(w.bounce_t, 0.0001) # read by tick_sim's walk this frame, gone before next frame's dash press
	if lunge_px_s > 0.0:
		w.push_external(_s.dir * lunge_px_s, "fist")


## In the sky (lx_float): wings beating while he moves, the slower hover beat while still.
static func sky_anim(w: LxWick) -> String:
	if bool(w.get_meta(&"lx_clash_hold", false)): # BEAM2: the lantern held up by its handle in the clash
		return "clash_hold"
	# In the air his wings always beat (Marwan 2026-12-18): a full beat while he moves, the slower hover beat while
	# still; the wingless round 1 `float` row never plays in the air (tools/epic/creatures/wick_wings.py).
	return "fly" if w.velocity.length() > 10.0 else "glide"


## For the drawing and the checks: the current swing's anim and the time into it, or ["", 0]. The anim's frames are
## spread over the swing's own length so the arm moves with the simulation.
static func current_anim(w: Object) -> Array:
	var fs := _existing(w)
	if fs == null or fs.move == Move.NONE:
		return ["", 0.0]
	if fs.move == Move.PARRY:
		return ["parry", fs.move_t / (LxChainParry.WINDOW + LxChainParry.MISS)]
	if fs.move == Move.PARRY_SNAP:
		return ["parry_snap", fs.move_t / LxChainParry.SNAP]
	var spec: Array = MOVES[fs.move] as Array
	var total: float = float(spec[0]) + float(spec[1]) + float(spec[2])
	# Anchor the animation to the actual phase edges. A nearby target can
	# shorten the haul to one tick, a distant one may take twice as long.
	var elapsed := fs.t
	if fs.phase == Phase.WIND and fs.move == Move.YANK and w is LxWick:
		var gap := (w as LxWick).global_position.distance_to(fs.snag_pos)
		elapsed = clampf((fs.haul_gap - gap) / maxf(1.0, fs.haul_gap - STRIKE_GAP), 0.0, 0.99) * float(spec[0])
	elif fs.phase != Phase.WIND:
		elapsed += float(spec[0])
		if fs.phase == Phase.RECOVER:
			elapsed += float(spec[1])
	return [str(ANIMS[fs.move]), (elapsed + 0.0001) / total]
