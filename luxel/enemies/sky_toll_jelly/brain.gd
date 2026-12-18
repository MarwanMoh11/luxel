class_name LxSkyTollJellyBrain
extends LxBroodBrain
## sky_toll_jelly, "the Toll Jelly" (FINALE2, session SKY2; notes docs/fullgame/opengame/notes/FINALE2_SKY.md): a
## jellyfish of the high cold whose bell is one of the Keeper's bronze handbells, a gold clapper of stolen light inside.
## His bell calls it into the sky fight. Its own routine: it drifts at its post, pulsing, tentacles trailing; its tic
## is the clapper knocking about inside. It never chases.
## Its attack, the Toll: 0.85 s contracting while the clapper swings back and glows (the ring it will send is drawn on
## the air, with its gaps, from the first frame; it locks 0.3 s before), then it flares and tolls: a shock ring spreads
## from it to 130 px with three gaps in it. Slip into a gap or dash through the ring; it hangs open 1.3 s after.

const RING_SPEED: float = 86.0
const RING_MAX: float = 130.0
const RING_START: float = 10.0
const RING_BAND: float = 4.0
const GAPS: int = 3
const GAP_W: float = 0.42         # radians each gap spans (about 24 degrees: one Wick wide at 60 px)
const HOVER_BOB: float = 2.0

var gaps: PackedFloat32Array = PackedFloat32Array()
var rings: Array[Dictionary] = [] # {c, r, gaps, hit}


func _init() -> void:
	kind = "sky_toll_jelly"
	island_id = 1
	max_hp = 9.0
	hp = max_hp
	body_radius = 8.0
	routine_speed = 34.0
	leash_radius = 260.0
	notice_radius = 240.0
	tell_time = 0.85
	recover_time = 1.3
	give_up_time = 3.0
	shard_drop = 0
	attack_damage = 1.0
	post_distance = 16.0
	attack_range = 125.0


func is_flying() -> bool:
	return true


func _turn_rate() -> float: return 4.0


func _pick_attack(dist: float) -> String:
	return "toll" if dist <= attack_range else ""


func _lock_at(_a: String) -> float: return 0.3


## The gaps are chosen once, as the tell starts, and drawn from then on: one opens beside Wick's line.
func _tell_step(_dt: float) -> void:
	if gaps.is_empty():
		var toward: float = (_get_wick_pos() - pos).angle()
		gaps = PackedFloat32Array()
		var first: float = toward + (0.62 if _randf_range(0.0, 1.0) < 0.5 else -0.62)
		for i: int in GAPS:
			gaps.append(wrapf(first + TAU * float(i) / float(GAPS) + _randf_range(-0.25, 0.25), -PI, PI))


func _begin_commit() -> void:
	if gaps.is_empty():
		_tell_step(0.0)
	rings.append({"c": pos, "r": RING_START, "gaps": gaps, "hit": false})
	gaps = PackedFloat32Array()
	_emit_sfx("sky_toll_jelly_toll")


func _commit_step(_dt: float) -> bool:
	return atk_t >= 0.25


func _step_brain(dt: float) -> void:
	super._step_brain(dt)
	_tick_rings(dt)


func _move_step(step_vec: Vector2, _flying: bool = false) -> void:
	pos += step_vec
	_clamp_to_leash()


static func in_gap(ang: float, g: PackedFloat32Array) -> bool:
	for a: float in g:
		if absf(angle_difference(ang, a)) <= GAP_W * 0.5:
			return true
	return false


func _tick_rings(dt: float) -> void:
	var wp: Vector2 = _get_wick_pos()
	for i: int in range(rings.size() - 1, -1, -1):
		var ring: Dictionary = rings[i]
		var r0: float = float(ring["r"])
		var r1: float = r0 + RING_SPEED * dt
		ring["r"] = r1
		var cpos: Vector2 = ring["c"]
		var d: float = wp.distance_to(cpos)
		if not bool(ring["hit"]) and _has_player() and d >= r0 - RING_BAND and d <= r1 + RING_BAND \
				and not in_gap((wp - cpos).angle(), ring["gaps"] as PackedFloat32Array):
			ring["hit"] = true
			stats["hits"] = int(stats["hits"]) + 1
			_emit_player_hit(wp - cpos)
		if r1 >= RING_MAX:
			rings.remove_at(i)
	if not rings.is_empty():
		queue_redraw()


func _die(hit: Object) -> void:
	rings.clear()
	super._die(hit)


func _visual_offset() -> Vector2:
	if state == State.TELL:
		return Vector2(0.0, -1.0)
	return Vector2(0.0, roundf(sin(anim_t * 2.2) * HOVER_BOB))


func pip_open() -> bool:
	return state == State.RECOVER or state == State.STAGGER


func _draw_extra(_off: Vector2) -> void:
	for ring: Dictionary in rings:
		_draw_ring((ring["c"] as Vector2) - position, float(ring["r"]), ring["gaps"] as PackedFloat32Array, 1.0, true)
	if state == State.TELL and not gaps.is_empty():
		var prog: float = LxTellFx.tell_prog(self)
		# the ring it will send, drawn on the air with its gaps: faint, closing in as the toll comes
		_draw_ring(Vector2.ZERO, RING_START + 14.0 + 30.0 * (1.0 - prog), gaps, 0.55 + 0.45 * prog, false)
		_draw_ring(Vector2.ZERO, RING_START + 44.0 + 40.0 * (1.0 - prog), gaps, 0.35 + 0.45 * prog, false)


func _draw_ring(ctr: Vector2, r: float, g: PackedFloat32Array, a: float, live: bool) -> void:
	var n: int = clampi(int(r * 1.6), 16, 260)
	var last := Vector2.INF
	var fade: float = 1.0 - clampf((r - RING_MAX * 0.75) / (RING_MAX * 0.25), 0.0, 1.0) if live else 1.0
	for i: int in n:
		var ang: float = TAU * float(i) / float(n)
		if in_gap(ang, g):
			continue
		var q: Vector2 = (ctr + Vector2.from_angle(ang) * r).round()
		if q == last:
			continue
		last = q
		if live:
			draw_rect(Rect2(q - Vector2.ONE, Vector2(2, 2)), Color(LxPalette.color("wine"), a * fade))
			var o: Vector2 = (ctr + Vector2.from_angle(ang) * (r + 2.0)).round()
			draw_rect(Rect2(o - Vector2.ONE, Vector2(2, 2)), Color(LxPalette.color("rose"), a * fade))
		else: # the warning: a dashed ring of the same colours, every other run of dots
			if int(float(i) / 3.0) % 2 == 0:
				draw_rect(Rect2(q - Vector2.ONE, Vector2(2, 2)), Color(LxPalette.color("rose"), a))
	# the gaps' edges, marked in cream so the way through reads
	for ga: float in g:
		for s: float in [-1.0, 1.0]:
			var e: Vector2 = (ctr + Vector2.from_angle(ga + s * GAP_W * 0.5) * r).round()
			draw_rect(Rect2(e - Vector2.ONE, Vector2(2, 2)), Color(LxPalette.color("cream"), a * (fade if live else 1.0)))
