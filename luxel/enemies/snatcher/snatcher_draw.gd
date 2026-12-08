class_name LxSnatcherDraw
extends RefCounted
## The Magpie Snatcher's drawing, split out of snatcher/brain.gd (2026-12-01): the flight lift of the Light Thief, the
## carried lantern, the gulp, and the motion pass (M1): hops on every step, a perch idle that bobs and hops round, the
## crouch before the run, the tug of the grab, the baffled head-shake, wingbeats in flight. Drawing only.
## D4E (the Collector, tools/epic/creatures/snatcher.py): the sheet has its own poses beside the brain's five, picked
## here through the base draw's `anim_override` (never over a Dusk-held pose, kind "snatcher" only: the moonshade and
## gull sheets keep their own five). The wingbeats and the counting tic are in the frames now.

const _OWN: StringName = &"lx_sn_anim" # the override this file set last (so it never clears someone else's)


## The pose for this frame: the brain's state names the five base anims; the bird's own moments get their own.
static func sync_anim(b: LxSnatcherBrain) -> void:
	if b.kind != "snatcher" or b.has_meta(&"lx_pose_hold"):
		return
	var want: String = ""
	match b.pip_beat:
		LxSnatcherBrain.PipBeat.SWOOP:
			want = "commit" # the dive at Pip, fingers out
		LxSnatcherBrain.PipBeat.CARRY:
			want = "pip_carry"
		LxSnatcherBrain.PipBeat.PERCHED:
			want = "pip_perch"
	if want.is_empty():
		match b.sub_state:
			LxSnatcherBrain.SubState.PERCH:
				want = "gulp" if b.gulp_t > 0.0 else ""
			LxSnatcherBrain.SubState.SHIFT:
				want = "gulp" if b.gulp_t > 0.0 else "hop"
			LxSnatcherBrain.SubState.SHY:
				want = "flit"
			LxSnatcherBrain.SubState.CARRY:
				want = "carry"
			LxSnatcherBrain.SubState.BAFFLED:
				want = "baffled"
	var cur: Variant = b.get_meta(&"anim_override") if b.has_meta(&"anim_override") else null
	var mine: bool = cur != null and b.has_meta(_OWN) and str(cur) == str(b.get_meta(_OWN))
	if cur != null and not mine:
		return # someone else's pose (a stun) holds it
	if want.is_empty():
		if mine:
			b.remove_meta(&"anim_override")
			b.remove_meta(_OWN)
		return
	b.set_meta(&"anim_override", want)
	b.set_meta(_OWN, want)

static func flight_offset(b: LxSnatcherBrain) -> Vector2:
	if b.pip_beat == LxSnatcherBrain.PipBeat.SWOOP:
		return Vector2(0.0, -minf(18.0, b.pos.distance_to(b._pip_grab_at) * 0.26))
	if b.pip_beat == LxSnatcherBrain.PipBeat.CARRY:
		var lift: float = minf(14.0, b.pos.distance_to(b.pip_perch()) * 0.5)
		if b.pip_leg == 0 and b._pip_wp < 10:
			lift = minf(lift, 3.0 + float(b._pip_wp)) # the low taunting loop round Wick's head, then up and away
		return Vector2(0.0, -lift)
	return Vector2.ZERO


static func motion(b: LxSnatcherBrain) -> Array:
	var fred: bool = LxHudFx.flash_reduced()
	var moved: float = b.pos.distance_to(b._mo_prev)
	b._mo_prev = b.pos
	if b.kind != "snatcher":
		return [Vector2.ZERO, Vector2.ONE]
	var fwd: Vector2 = Vector2.from_angle(b.facing)
	var horiz: bool = absf(fwd.x) >= absf(fwd.y)
	var off := Vector2.ZERO
	var sc := Vector2.ONE
	if b.gulp_t > 0.0: # the swallowed bolt goes down: a bulge and back
		var gp: float = sin((1.0 - clampf(b.gulp_t / LxSnatcherBrain.GULP_TIME, 0.0, 1.0)) * PI)
		sc = Vector2(1.0 + 0.14 * gp, 1.0 - 0.08 * gp)
	if b.pip_beat in [LxSnatcherBrain.PipBeat.SWOOP, LxSnatcherBrain.PipBeat.CARRY]:
		var w: float = 0.0 if fred else sin(b.anim_t * 11.0)
		return [Vector2(0.0, roundf(w * 1.0)), sc] # the wingbeats are in the frames (D4E); the body rides them
	if b.pip_beat == LxSnatcherBrain.PipBeat.PERCHED:
		var tug: float = 0.0 if fred else sin(b.anim_t * 6.0) # Pip struggles in its talons
		return [Vector2(roundf(tug * 0.8), 0.0), sc * Vector2(1.0 + 0.03 * tug, 1.0 - 0.03 * tug)]
	match b.state:
		LxEnemyBrain.State.TELL:
			var prog: float = 1.0 - clampf(b.state_timer / maxf(b.last_tell_duration, 0.05), 0.0, 1.0)
			return [-fwd * roundf(3.0 * prog), sc * Vector2(1.0 + 0.05 * prog, 1.0 - 0.06 * prog)] # crouched to spring (the crouch is in the frames)
		LxEnemyBrain.State.RECOVER:
			if b.sub_state == LxSnatcherBrain.SubState.GRAB: # tugging the lantern off its hook
				var t: float = 0.0 if fred else sin(b.anim_t * 14.0)
				return [fwd * roundf(1.5 * t), sc * (Vector2(1.0 + 0.05 * t, 1.0) if horiz else Vector2(1.0, 1.0 + 0.05 * t))]
			var shake: float = 0.0 if fred else sin(b.anim_t * 18.0) * 1.2 # baffled: a head-shake
			return [Vector2(roundf(shake), 0.0), sc]
		LxEnemyBrain.State.STAGGER:
			var wob: float = 0.0 if fred else sin(b.anim_t * 24.0) * 1.5
			return [Vector2(roundf(wob), 0.0), sc * Vector2(0.94, 1.04)]
	if moved > 0.05: # magpies hop: every step leaves the ground
		b._mo_hop += moved * (0.20 if b.state == LxEnemyBrain.State.COMMIT else 0.26)
		var h: float = absf(sin(b._mo_hop))
		var lean: Vector2 = Vector2(1.10, 0.92) if (b.state == LxEnemyBrain.State.COMMIT and horiz) else Vector2(1.0 - 0.05 * h, 1.0 + 0.07 * h)
		return [Vector2(0.0, -roundf(h * (2.0 if b.state == LxEnemyBrain.State.COMMIT else 3.0))), sc * lean]
	b._mo_hop = 0.0
	# Perched: it bobs, and every few seconds hops round on the spot.
	var ph: float = fmod(b.anim_t + b._mo_seed, 3.1)
	var hop: float = sin(ph / 0.24 * PI) * 3.0 if ph < 0.24 else 0.0
	var br: float = 0.0 if fred else sin(b.anim_t * 3.0)
	return [Vector2(0.0, -roundf(hop)), sc * Vector2(1.0 - 0.02 * br, 1.0 + 0.03 * br)]


static func draw_extra(b: LxSnatcherBrain, off: Vector2) -> void:
	var c := Vector2(roundf(off.x), roundf(off.y))
	if b.carrying_lantern:
		var sway: float = roundf(sin(b.anim_t * 10.0) * 1.5)
		var lx: float = c.x + sway
		var ly: float = c.y + 5.0
		b.draw_rect(Rect2(lx, ly - 5.0, 1.0, 1.0), LxPalette.PAL["night"] as Color, true)
		b.draw_rect(Rect2(lx - 1.0, ly - 4.0, 3.0, 1.0), LxPalette.PAL["apricot"] as Color, true)
		b.draw_rect(Rect2(lx - 3.0, ly - 3.0, 7.0, 7.0), LxPalette.PAL["void"] as Color, true)
		b.draw_rect(Rect2(lx - 2.0, ly - 2.0, 5.0, 5.0), LxPalette.PAL["night"] as Color, true)
		b.draw_rect(Rect2(lx - 2.0, ly - 3.0, 5.0, 1.0), LxPalette.PAL["apricot"] as Color, true)
		b.draw_rect(Rect2(lx - 2.0, ly + 3.0, 5.0, 1.0), LxPalette.PAL["apricot"] as Color, true)
		b.draw_rect(Rect2(lx - 1.0, ly - 1.0, 3.0, 3.0), LxPalette.PAL["gold"] as Color, true)
		var flick: float = 0.0 if (LxHudFx.flash_reduced() or int(b.anim_t * 14.0) % 2 == 0) else -1.0
		b.draw_rect(Rect2(lx, ly + flick, 1.0, 2.0), LxPalette.PAL["cream"] as Color, true)
		var back: Vector2 = -Vector2.from_angle(b.facing)
		for ti: int in range(2):
			var tp: float = fmod(b.anim_t * 2.4 + float(ti) * 0.5, 1.0)
			var mx: float = roundf(lx + back.x * (4.0 + tp * 6.0) + sin(b.anim_t * 9.0 + float(ti) * 2.5) * 1.5)
			var my: float = roundf(ly + back.y * (4.0 + tp * 6.0) - tp * 2.0)
			b.draw_rect(Rect2(mx, my, 1.0, 1.0), (LxPalette.PAL["cream"] as Color) if ti == 0 else (LxPalette.PAL["gold"] as Color), true)
	if b.gulp_t > 0.0:
		var gp: float = 1.0 - clampf(b.gulp_t / LxSnatcherBrain.GULP_TIME, 0.0, 1.0)
		var gr: float = roundf(b.body_radius + 2.5 + gp * 5.0)
		LxTellFx.arc(b, c, gr, 0.0, TAU, LxPalette.PAL["gold"] as Color, 1.0 - 0.6 * gp, 2.0) # the bolt swallowed: one thin ring
