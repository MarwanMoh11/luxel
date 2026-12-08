class_name LxPipDemo
extends RefCounted
## Bell Isle demo: The Light Thief, Pip's rescue as a mission (beats, numbers: docs/fullgame/level_qa/pip_mission.md).
## Wordless. Marwan's story: the bird grabs Pip; the thrown lantern makes it let go and go for the light; Wick kills
## it; Pip is grateful and becomes his companion. Beats (flag that marks each, saved):
##   LIFT    Wick lifts the fallen lantern; Pip blinks beside it.                             STARTED_FLAG
##   FROG    the plaza frog wakes; Pip hides behind the gnomon until it falls.                FROG_FLAG
##   SNATCH  Pip comes out to Wick; the thief dives from the night sky, takes it, buzzes one low loop round Wick's
##           head and flies east (bolts? it swallows them).                                    GRABBED_FLAG (leg 0)
##   TRAIL   Pip sheds seeds of light along the flight (LxPipTrail): the path, west over the crack bridge into the
##           Orchard. The thief perches over the two Orchard frogs and waits until both fall and Wick comes near
##           (GUARDS: the first parasol breaks), then flies on to its nest.
##   ROOST   its nest on the open lawn below the Orchard trees, a few steps west of the beacon (V20B PIPNEST: in the
##           open so the whole rescue reads on one screen). A bait thrown by the nest makes
##           it drop Pip and go for the light (Pip pecks at it).                              LEG_FLAGS[1]
## Motion pass (M1, 2026-12-01): the chase was cut from three perches to two. First five minutes (F1, 2026-12-03,
## docs/fullgame/compete/work/D3_F1.md): the chase flies west into the Orchard instead of east to the bench and the
## waterfall, so it runs toward the next goal: the Orchard frogs it hides behind are the first parasol breaks, and the
## beacon (the dash) is lit seconds after Pip joins, with no walk back across the island. The thief belongs to the
## Orchard zone, so the beacon waits for the rescue (one beat at a time).
##   ZIP     Wick zips to the bait and the thief falls.                                        RESCUED_FLAG
##   THANKS  the wordless thank-you (_reunite), then Pip joins.
## The full game is untouched: everything here runs only while applies() (the demo, Bell Isle, Pip not yet joined).

const LANTERN_ID: String = "lantern_pickup_1"
const BIRD_ID: String = "snatcher_pip_plaza"
const STARTED_FLAG: String = "pip_demo_rescue_started"
const RESCUED_FLAG: String = "pip_demo_rescued"
const GRABBED_FLAG: String = "pip_demo_grabbed"     # the thief has Pip: the chase is on (leg 0, to the Orchard perch)
const FROG_FLAG: String = "pip_demo_frog_down"      # the plaza frog fell: the thief's beat may come
const FROG_ID: String = "warden_plaza_0"
## The Orchard frogs: the thief keeps its first perch while either stands (pip_hold names the first one still up).
const GUARDS: Array[String] = ["warden_orchard_0", "warden_orchard_1"]
## With both down it waits this long before it can fly on (the last frog's fall reads first; it never takes off on the
## kill's hit-stop frame, which left Pip off its talons through the freeze).
const TAKEOFF_S: float = 0.5
## The leg the thief flies or sits at the end of; a reload puts it on that leg's perch.
const LEG_FLAGS: Array[String] = [GRABBED_FLAG, "pip_demo_leg_roost"]
const LEGACY_LEG_FLAG: String = "pip_demo_leg_cliff" # an older save mid-way to the old cliff perch resumes on the nest
const OWL_HELD: String = "owl_cliff_0" # it never wakes while Pip's rescue runs (the chase stays short)
const HIDE_SPOT := Vector2(668.0, 330.0)
const COME_OUT_S: float = 1.1
const COME_OUT_R: float = 150.0
const LANTERN_SPOT := Vector2(640.0, 366.0)
## The flight. Leg 0 is built at the snatch: a low loop round Wick's head, then LEG_OUT west along the Orchard road
## (every point on walkable ground, so the seeds lie where Wick can take them): the plaza's west road, the crack
## bridge, the Orchard road, then the perch on the lawn 49 px from the first Orchard frog.
const PERCH_ORCHARD := Vector2(408.0, 188.0)
## V20B PIPNEST (Marwan, 2026-12-08: "the nest should be in the open area below the trees so it's very clear that we
## saved Pip"): was (232,184) among the trunks; now the clear lawn between the west tree and the beacon's paving,
## 17 px above the cliff lip, with no canopy over the thief, Pip, the bait or the zip.
const NEST := Vector2(240.0, 246.0)
const LEG_OUT: Array[Vector2] = [Vector2(584.0, 346.0), Vector2(520.0, 340.0), Vector2(472.0, 330.0),
		Vector2(464.0, 292.0), Vector2(456.0, 252.0), Vector2(424.0, 224.0), PERCH_ORCHARD]
## Perch to nest in one flight down across the Orchard lawn, over the beacon's shoulder (every point on open ground).
const LEG_ROOST: Array[Vector2] = [Vector2(370.0, 212.0), Vector2(330.0, 216.0), Vector2(290.0, 224.0), Vector2(264.0, 238.0), NEST]
const SWOOP_OFF := Vector2(176.0, -132.0) # it dives in from the north-east night, relative to Wick
const LOOP_R := Vector2(30.0, 18.0)
const SAFE_SPOT := NEST + Vector2(8.0, -14.0) # over the open lawn, clear of the trees' canopies
const SEED_GAP: float = 14.0
const CALL_EVERY: float = 2.4
const THIEF_SPEC: Dictionary = {
	"id": BIRD_ID, "kind": "snatcher", "pos": [240, 246], "zone": "orchard", "leash": 110.0,
	"perches": [[240, 246], [208, 242], [268, 240]], "shy_r": 34.0, "run_speed": 140.0, "grab_time": 2.2,
	"purpose": "The Light Thief: snatches Pip off the plaza and leads Wick west into the Orchard, perches over its frogs, then nests on the open lawn below the trees, by the beacon; it swallows bolts and only lets go for a bait thrown by its nest. Orchard zone: the beacon waits for the rescue.",
}
const FLOCK: Array[Dictionary] = [] # the thief nests alone (its mate was cut: Marwan, 2026-12-01, "remove the extra bird")

static var seeds: Array[Dictionary] = [] # {from, pos, t, take_t}: drawn by LxPipTrail
static var _resume: bool = false
static var _reunion_t: float = -1.0
static var _yelp_cd: float = 0.0
static var _call_cd: float = 0.0
static var _out_t: float = -1.0
static var _leg_seen: int = -1
static var _beat_seen: int = -1
static var _foes_up: bool = false
static var _last_seed: Vector2 = Vector2.INF
static var _guards_down_t: float = 0.0
## D6 PIPKEEP: while carried Pip fights: it wriggles harder, breaks half loose toward Wick (a flash, a call down the
## trail) and is snatched back. Look only: the thief's route, perches and timings are untouched; Pip's drawn spot
## is drawn at most STRUGGLE_REACH px off the talon for ~0.6 s (pip.pos itself stays in the talons).
const STRUGGLE_EVERY: float = 3.0
const STRUGGLE_REACH: float = 7.0
static var _struggle_c: float = 0.0
static var call_pulse_t: float = -1.0 # LxPipTrail runs a call down the seeds toward Wick from Pip's break-loose
## D4I LEGIBLE 5.3: a bait thrown at the thief on its guarded perch (the Orchard frogs still up) used to be ignored with
## no sign why. Now it visibly refuses: Pip yelps in its talons and dotted threads run from the thief to each frog still
## standing for REFUSE_S (LxPipTrail draws them): the frogs are why it won't let go yet. Rules unchanged.
const REFUSE_S: float = 2.6
static var refuse_t: float = 0.0
static var refusals: int = 0 # checks read it
static var _bait_seen: bool = false
## ONB-10, lost the thief: Wick more than LOST_R from the trail and the thief for LOST_S, a run of lime sparks leaves
## him toward the thief's perch (again every LOST_AGAIN s while he stays lost). Wordless.
const LOST_R: float = 300.0
const LOST_S: float = 20.0
const LOST_AGAIN: float = 6.0
const LOST_RUN_S: float = 1.2
static var lost_pulses: int = 0 # checks read it
static var _lost_t: float = 0.0
static var _lost_run: float = -1.0


static func applies() -> bool:
	return LxDemo.active() and Lx.state != null and Lx.state.island_id == 1 and not LxFireflyState.is_joined()


## Pip is in the thief's talons (the objective line stays quiet: the trail is the guide).
static func mission_active() -> bool:
	return applies() and _flag(GRABBED_FLAG) and not _flag(RESCUED_FLAG)


## The objective line stays quiet through Pip's beat: from the plaza frog's fall to the end of the thank-you (a reload
## after the kill shows it again: Pip waits by the nest, in the Orchard the line names). tutorial_flow reads it.
static func line_quiet() -> bool:
	return applies() and (not _flag(RESCUED_FLAG) or _reunion_t >= 0.0)


## D7 ONBOARD3: zip is first taught at the nest (Marwan, 2026-12-06): the HUD's ZIP plate and every zip mark wait
## until the thief sits on its nest with Pip (or has let go of it, or fallen).
static func zip_lesson_open() -> bool:
	if not applies() or _flag(RESCUED_FLAG):
		return true
	if leg() < LEG_FLAGS.size() - 1:
		return false
	var region: LxRegionLoader = Lx.world as LxRegionLoader if (Lx.world != null and is_instance_valid(Lx.world)) else null
	var b: LxSnatcherBrain = _find_bird(region) if region != null else null
	return b == null or not b.is_alive() or b.pip_roosting()


## D7 ONBOARD3: Pip is free and on show (LxPipTrail draws its light above the canopy and the night): let go at the
## nest, then the thank-you until the heart bubble.
static func free_mark_on() -> bool:
	if not LxDemo.active() or Lx.state == null or Lx.state.island_id != 1:
		return false
	if _reunion_t >= 0.0:
		return _reunion_t < T_THANK
	if not mission_active():
		return false
	var region: LxRegionLoader = Lx.world as LxRegionLoader if (Lx.world != null and is_instance_valid(Lx.world)) else null
	var b: LxSnatcherBrain = _find_bird(region) if region != null else null
	return b != null and b.pip_beat == LxSnatcherBrain.PipBeat.RELEASED


static func nest_visible() -> bool:
	return LxDemo.active() and Lx.state != null and Lx.state.island_id == 1 and _flag(GRABBED_FLAG)


## Where Pip is while the thief holds it (INF otherwise): LxPipTrail points at it from the edge of view.
static func captive_pos() -> Vector2:
	var region: LxRegionLoader = Lx.world as LxRegionLoader if (Lx.world != null and is_instance_valid(Lx.world)) else null
	var b: LxSnatcherBrain = _find_bird(region) if region != null and mission_active() else null
	if b == null or not b.is_alive() or not (b.pip_beat in [LxSnatcherBrain.PipBeat.CARRY, LxSnatcherBrain.PipBeat.PERCHED]):
		return Vector2.INF
	return b.pip_talon_pos()


static func leg() -> int:
	if _flag(LEGACY_LEG_FLAG):
		return LEG_FLAGS.size() - 1
	for i: int in range(LEG_FLAGS.size() - 1, -1, -1):
		if _flag(LEG_FLAGS[i]):
			return i
	return 0


static func on_pickup(pickup_id: String) -> void:
	# The pickup writes its save after this signal. A legacy save with a lantern has no rescue flag.
	if applies() and Lx.state.region_id == "overworld" and pickup_id == LANTERN_ID:
		Lx.state.story_flags[STARTED_FLAG] = true


static func on_bird_killed(bird: LxSnatcherBrain) -> void:
	if not applies() or not bird.is_pip_rescue() or bird.enemy_id != BIRD_ID:
		return
	_reunion_t = 0.0
	Lx.state.story_flags["tut_bait_done"] = true
	Lx.state.story_flags["tut_snatcher_killed"] = true
	LxIsland1TutorialFlow.learn(RESCUED_FLAG)


static func on_room(pip: LxFireflyCompanion, at_pos: Vector2) -> void:
	_resume = _flag(GRABBED_FLAG)
	_reunion_t = -1.0
	_yelp_cd = 0.0
	_call_cd = 0.0
	_out_t = -1.0
	_leg_seen = leg() if _resume else -1
	_beat_seen = -1
	_foes_up = false
	_last_seed = Vector2.INF
	_guards_down_t = 0.0
	refuse_t = 0.0
	_bait_seen = false
	_lost_t = 0.0
	_lost_run = -1.0
	seeds.clear()
	if Lx.state.has_lantern() and not _flag(STARTED_FLAG):
		LxFireflyState.mark_joined()
		pip.state = LxFireflyCompanion.State.FOLLOW
		pip.visible = true
		pip.pos = at_pos + Vector2(-10.0, -10.0)
	elif Lx.state.region_id != "overworld":
		pip.state = LxFireflyCompanion.State.ABSENT
		pip.visible = false
		pip.pos = at_pos
	else:
		pip.state = LxFireflyCompanion.State.MEET
		pip.visible = true
		if _resume and not _flag(RESCUED_FLAG):
			_rebuild_seeds(_leg_seen)
		pip.pos = SAFE_SPOT if _flag(RESCUED_FLAG) else (_leg_perch(_leg_seen) + Vector2(0.0, 5.0) if _resume else (
				HIDE_SPOT if _flag(STARTED_FLAG) else LANTERN_SPOT + Vector2(9.0, -6.0)))


static func drive(pip: LxFireflyCompanion, dt: float, wick: LxWick, world: Node) -> void:
	var region: LxRegionLoader = world as LxRegionLoader
	if region == null or wick == null or wick.dead:
		return
	_hold_owl(region)
	if not Lx.state.has_lantern():
		var pickup: LxInteractable = region.find_interactable(LANTERN_ID)
		var spot: Vector2 = pickup.global_position if pickup != null else LANTERN_SPOT
		pip._tick_organic_hover(dt, spot + Vector2(10.0, -4.0), Vector2.ZERO, false)
		pip.pos = pip.pos.clamp(spot + Vector2(-16.0, -22.0), spot + Vector2(22.0, 4.0))
	elif _flag(RESCUED_FLAG):
		_reunite(pip, wick, dt)
	elif not _flag(GRABBED_FLAG) and not _frog_beat(pip, wick, region, dt):
		pass # the frog's fight first; the thief comes after
	else:
		LxPipTrail.mount(region)
		var bird: LxSnatcherBrain = _find_bird(region)
		if bird == null:
			var spec: Dictionary = THIEF_SPEC.duplicate(true)
			bird = region.spawn_enemy(spec) as LxSnatcherBrain
			if bird == null:
				return
			var from: Vector2 = wick.global_position + SWOOP_OFF
			bird.start_pip_rescue(from, pip.pos, _resume, _route(wick.global_position, pip.pos), leg())
			if not _resume:
				pip._emit_sfx("pip_yelp", pip.pos, true)
				pip._spawn_ring(pip.pos, 2.0, 12.0, 0.35, "coral", 1.0)
		# It keeps its Orchard perch while a frog stands (the first parasol breaks, ONB-6), then TAKEOFF_S more (held by
		# its own id: _pip_guarded reads "this enemy is alive").
		var guard: String = _guard_up(region)
		_guards_down_t = 0.0 if not guard.is_empty() else _guards_down_t + dt
		bird.pip_hold = {0: guard if not guard.is_empty() else (BIRD_ID if _guards_down_t < TAKEOFF_S else "")}
		if not _foes_up:
			_foes_up = true
			for f: Dictionary in FLOCK:
				if not _has_enemy(region, str(f["id"])):
					region.spawn_enemy(f.duplicate(true))
		_show_rescue(pip, wick, bird, dt)
	pip.vel = (pip.pos - pip.prev_pos) / maxf(dt, 0.0001)


## The plaza frog's beat. Pip hides behind the gnomon, trembling while the frog lives; once it is down and Wick is near,
## Pip comes out to him for COME_OUT_S, then the thief's beat starts (returns true that frame).
static func _frog_beat(pip: LxFireflyCompanion, wick: LxWick, region: LxRegionLoader, dt: float) -> bool:
	if not _flag(FROG_FLAG):
		if _has_enemy(region, FROG_ID, wick):
			pip.pose = LxFireflyCompanion.Pose.NORMAL
			pip.pos = pip.pos.move_toward(HIDE_SPOT + _tremble(pip._anim_t, 1.0), 90.0 * dt)
			_out_t = -1.0
			return false
		Lx.state.story_flags[FROG_FLAG] = true
	if _out_t < 0.0:
		if wick.global_position.distance_to(HIDE_SPOT) > COME_OUT_R:
			pip._tick_organic_hover(dt, HIDE_SPOT, Vector2.ZERO, false) # calm now, waiting for him by the sundial
			return false
		_out_t = 0.0
		pip._emit_sfx("pip_chirp", pip.pos, false)
		pip._spawn_ring(pip.pos, 2.0, 10.0, 0.4, "lime", 1.0)
	_out_t += dt
	var toward: Vector2 = wick.global_position + Vector2(0.0, -14.0)
	var goal: Vector2 = HIDE_SPOT + (toward - HIDE_SPOT).limit_length(60.0)
	pip.pos = pip.pos.move_toward(goal + Vector2(0.0, sin(pip._anim_t * 5.0) * 2.0), 55.0 * dt)
	if _out_t < COME_OUT_S:
		return false
	LxIsland1TutorialFlow.learn(GRABBED_FLAG)
	_out_t = -1.0
	_resume = false
	_leg_seen = 0
	return true


## Leg 0: one low loop round Wick's head from where Pip was taken, then out along the east road.
static func _route(wick_at: Vector2, grab_at: Vector2) -> Array[PackedVector2Array]:
	var c: Vector2 = wick_at + Vector2(0.0, -8.0)
	var a0: float = (grab_at - c).angle()
	var out := PackedVector2Array()
	for i: int in range(1, 11):
		var a: float = a0 + TAU * float(i) / 10.0
		out.append(c + Vector2(cos(a) * LOOP_R.x, sin(a) * LOOP_R.y))
	for p: Vector2 in LEG_OUT:
		out.append(p)
	var legs: Array[PackedVector2Array] = [out, PackedVector2Array(LEG_ROOST)]
	return legs


static func _leg_perch(i: int) -> Vector2:
	return [PERCH_ORCHARD, NEST][clampi(i, 0, 1)] as Vector2


## The first Orchard frog still standing ("" once both are down: the thief flies on when Wick comes near).
static func _guard_up(region: LxRegionLoader) -> String:
	for gid: String in GUARDS:
		if _has_enemy(region, gid):
			return gid
	return ""


## A reload: the legs already flown lie lit (leg 0 from Pip's hiding place).
static func _rebuild_seeds(upto: int) -> void:
	var pts: Array[Vector2] = [HIDE_SPOT + Vector2(-4.0, 30.0)]
	pts.append_array(LEG_OUT)
	if upto >= 1: pts.append_array(LEG_ROOST)
	var carry: float = 0.0
	for i: int in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var d: float = a.distance_to(b)
		var s: float = SEED_GAP - carry
		while s <= d:
			var p: Vector2 = a.lerp(b, s / d).round()
			seeds.append({"from": p, "pos": p, "t": 9.0, "take_t": -1.0})
			s += SEED_GAP
		carry = d - (s - SEED_GAP)
	_last_seed = pts[pts.size() - 1]


static func trail_length() -> float:
	var total: float = 0.0
	for i: int in range(1, seeds.size()):
		total += (seeds[i - 1]["pos"] as Vector2).distance_to(seeds[i]["pos"] as Vector2)
	return total


static func _find_bird(region: LxRegionLoader) -> LxSnatcherBrain:
	for foe: LxEnemyBrain in region.get_enemies():
		if foe is LxSnatcherBrain and foe.enemy_id == BIRD_ID:
			return foe as LxSnatcherBrain
	return null


static func _has_enemy(region: LxRegionLoader, eid: String, wick: LxWick = null) -> bool:
	for foe: LxEnemyBrain in region.get_enemies():
		if foe.enemy_id == eid and (foe.is_alive() if wick == null else wick.is_entity_alive(foe)):
			return true
	return false


static func _show_rescue(pip: LxFireflyCompanion, wick: LxWick, bird: LxSnatcherBrain, dt: float) -> void:
	var near_w: bool = wick.global_position.distance_to(pip.pos) <= 130.0
	if bird.pip_leg != _leg_seen and bird.is_pip_rescue():
		_leg_seen = bird.pip_leg
		LxIsland1TutorialFlow.learn(LEG_FLAGS[clampi(_leg_seen, 0, LEG_FLAGS.size() - 1)])
	if bird.pip_beat != _beat_seen:
		if bird.pip_beat == LxSnatcherBrain.PipBeat.CARRY:
			_struggle_c = 0.1 # D6 PIPKEEP: each time it's carried off, it fights at once (half loose at 0.6 s), near Wick
		if bird.pip_beat == LxSnatcherBrain.PipBeat.CARRY and _beat_seen == LxSnatcherBrain.PipBeat.SWOOP:
			pip._emit_sfx("pip_yelp", pip.pos, true) # taken: talons shut, feathers fly
			pip._spawn_sparks(pip.pos, 8, "stone", 14.0, 40.0, 0.4)
			pip._spawn_ring(pip.pos, 2.0, 14.0, 0.3, "coral", 1.0)
			if wick.has_method("trigger_shake") and not LxHudFx.flash_reduced():
				wick.trigger_shake(0.08)
		elif bird.pip_beat == LxSnatcherBrain.PipBeat.CARRY and _beat_seen == LxSnatcherBrain.PipBeat.PERCHED:
			pip._emit_sfx("pip_yelp", pip.pos, true) # off again
			pip._spawn_sparks(pip.pos, 5, "lime", 12.0, 30.0, 0.3)
		elif bird.pip_beat == LxSnatcherBrain.PipBeat.PERCHED:
			_call_cd = 0.4
		_beat_seen = bird.pip_beat
	match bird.pip_beat:
		LxSnatcherBrain.PipBeat.SWOOP:
			pip.pose = LxFireflyCompanion.Pose.NORMAL # frozen, looking up at it
			pip.pos += _tremble(pip._anim_t, 0.6) * dt * 10.0
		LxSnatcherBrain.PipBeat.CARRY, LxSnatcherBrain.PipBeat.PERCHED:
			pip.pose = LxFireflyCompanion.Pose.BEAK
			pip.pos = bird.pip_talon_pos() + _tremble(pip._anim_t, 1.4)
			pip.set_meta(&"lx_struggle_off", _struggle(pip, wick, bird, dt)) # drawn only: Pip stays in the talons
			if bird.pip_beat == LxSnatcherBrain.PipBeat.CARRY and bird.pos.distance_to(_last_seed) >= SEED_GAP:
				_last_seed = bird.pos
				seeds.append({"from": pip.pos, "pos": (bird.pos + Vector2(0.0, 2.0)).round(), "t": 0.0, "take_t": -1.0})
			_yelp_cd -= dt
			if _yelp_cd <= 0.0 and near_w:
				_yelp_cd = 2.8
				pip._emit_sfx("pip_yelp", pip.pos, true)
				pip._spawn_sparks(pip.pos, 4, "lime", 12.0, 28.0, 0.24)
			_lost_guide(pip, wick, bird, dt)
			_refuse_bait(pip, wick, bird, dt)
			_call_cd -= dt
			if bird.pip_beat == LxSnatcherBrain.PipBeat.PERCHED and _call_cd <= 0.0:
				_call_cd = CALL_EVERY # here! a ring seen from across the lawn
				pip._spawn_ring(pip.pos, 3.0, 20.0, 0.6, "lime", 1.0)
			elif bird.pip_beat == LxSnatcherBrain.PipBeat.CARRY and _call_cd <= 0.0:
				_call_cd = 1.1 # D6: the flier is carrying someone: a smaller call ring rides along with it
				pip._spawn_ring(pip.pos, 2.0, 13.0, 0.45, "lime", 1.0)
		LxSnatcherBrain.PipBeat.RELEASED:
			if pip.pose == LxFireflyCompanion.Pose.BEAK:
				pip.pose = LxFireflyCompanion.Pose.NORMAL
				pip._spawn_sparks(pip.pos, 6, "cream", 18.0, 48.0, 0.36)
				pip._emit_sfx("pip_happy", pip.pos, false)
			var going: bool = bird.is_alive() and bird.sub_state in [LxSnatcherBrain.SubState.TELL, LxSnatcherBrain.SubState.RUN,
					LxSnatcherBrain.SubState.GRAB, LxSnatcherBrain.SubState.CARRY]
			if going:
				# Pip pecks at the thief while it goes for the light: darting loops round its head.
				var a: float = pip._anim_t * 9.0
				var goal: Vector2 = bird.pos + Vector2(cos(a) * 10.0, sin(a) * 6.0 - 9.0)
				pip.pos = pip.pos.move_toward(goal, 170.0 * dt)
				if not LxHudFx.flash_reduced() and fmod(pip._anim_t, 0.35) < dt:
					pip._spawn_sparks(pip.pos, 2, "lime", 10.0, 24.0, 0.22)
			else:
				var hide: Vector2 = wick.global_position + Vector2(-12.0, -16.0) if near_w else SAFE_SPOT
				pip.pos = pip.pos.move_toward(hide + _tremble(pip._anim_t, 1.6), 110.0 * dt)


## Pip's fight in the talons (see STRUGGLE_EVERY): 0-0.6 s it wriggles harder, 0.6-1.1 s it breaks half loose toward
## Wick, wings wide, reaching and crying out to him, 1.1-1.4 s the talons snatch it back; then it kicks and reaches until the next try.
## Sets metas lx_reach (unit vector to Wick), lx_struggle (0 carried, 1 wriggle, 2 loose, 3 snatched) and lx_struggle_k
## for LxFireflyDraw; returns the drawn offset off the talon (LxFireflyDraw applies it; pip.pos never leaves the talon).
static func _struggle(pip: LxFireflyCompanion, wick: LxWick, bird: LxSnatcherBrain, dt: float) -> Vector2:
	var prev: float = fmod(_struggle_c, STRUGGLE_EVERY)
	_struggle_c += dt
	var s: float = fmod(_struggle_c, STRUGGLE_EVERY)
	if call_pulse_t >= 0.0:
		call_pulse_t = call_pulse_t + dt if call_pulse_t < 4.0 else -1.0
	var to_w: Vector2 = (wick.global_position + Vector2(0.0, -8.0) - bird.pip_talon_pos()).normalized()
	pip.set_meta(&"lx_reach", to_w)
	var phase: int = 0
	var k: float = 0.0
	var off := Vector2.ZERO
	if s < 0.6:
		phase = 1
		k = s / 0.6
	elif s < 1.1:
		phase = 2
		k = (s - 0.6) / 0.5
		off = to_w * STRUGGLE_REACH * (1.0 - (1.0 - k) * (1.0 - k))
		if prev < 0.6: # half free: a flash, a cry, and its call runs down the seeds to Wick
			call_pulse_t = 0.0
			pip._spawn_ring(pip.pos, 2.0, 16.0, 0.35, "lime", 1.0)
			pip._spawn_sparks(pip.pos, 5, "cream", 12.0, 36.0, 0.3)
			if wick.global_position.distance_to(pip.pos) <= 170.0 and _yelp_cd < 2.2:
				pip._emit_sfx("pip_yelp", pip.pos, true)
	elif s < 1.4:
		phase = 3
		k = (s - 1.1) / 0.3
		off = to_w * STRUGGLE_REACH * (1.0 - k) * (1.0 - k)
		if prev < 1.1: # snatched back: feathers fly off the talons
			pip._spawn_sparks(bird.pip_talon_pos(), 5, "stone", 10.0, 30.0, 0.3)
	pip.set_meta(&"lx_struggle", phase)
	pip.set_meta(&"lx_struggle_k", k)
	return off.round()


## A bait by the thief on a perch it won't leave yet (mid-chase): it refuses, visibly (see refuse_t).
static func _refuse_bait(pip: LxFireflyCompanion, wick: LxWick, bird: LxSnatcherBrain, dt: float) -> void:
	refuse_t = maxf(0.0, refuse_t - dt)
	var lan: LxLantern = wick.lantern
	var near: bool = bird.pip_beat == LxSnatcherBrain.PipBeat.PERCHED and bird.pip_leg < bird.pip_route.size() - 1 \
			and lan != null and lan.is_hanging() and bird.pos.distance_to(lan.pos) <= LxSnatcherBrain.PIP_BAIT_RANGE
	if near and not _bait_seen:
		refuse_t = REFUSE_S
		refusals += 1
		pip._emit_sfx("pip_yelp", pip.pos, true)
		pip._spawn_sparks(pip.pos, 4, "lime", 12.0, 28.0, 0.24)
		bird._emit_sfx("snatcher_tell")
	_bait_seen = near


## The Orchard frogs still standing (where the refusal's threads run), empty when none or not refusing.
static func refusal_guards() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if refuse_t <= 0.0 or not (Lx.world is LxRegionLoader):
		return out
	for e: LxEnemyBrain in (Lx.world as LxRegionLoader).get_enemies():
		if is_instance_valid(e) and e.is_alive() and GUARDS.has(e.enemy_id):
			out.append(e.pos)
	return out


static func _lost_guide(pip: LxFireflyCompanion, wick: LxWick, bird: LxSnatcherBrain, dt: float) -> void:
	var w: Vector2 = wick.global_position
	var near: float = w.distance_to(bird.pos)
	for sd: Dictionary in seeds:
		near = minf(near, w.distance_to(sd["pos"] as Vector2))
	if near <= LOST_R:
		_lost_t = 0.0
		_lost_run = -1.0
		return
	_lost_t += dt
	if _lost_run < 0.0:
		if _lost_t < LOST_S:
			return
		_lost_run = 0.0
		lost_pulses += 1
	var prev: float = _lost_run
	_lost_run += dt
	if floorf(prev / 0.06) != floorf(_lost_run / 0.06):
		var dir: Vector2 = (bird.pip_perch() - w).normalized()
		if pip._sparks.size() >= 24:
			pip._sparks.pop_front()
		pip._sparks.append({"pos": (w + dir * (16.0 + _lost_run * 110.0) + Vector2(0.0, -6.0)).round(),
				"vel": dir * 8.0, "age": 0.0, "life": 0.9, "col": "lime"})
	if _lost_run >= LOST_RUN_S:
		_lost_run = -1.0
		_lost_t = LOST_S - LOST_AGAIN


## Saved: Pip thanks Wick and becomes his companion. Wordless, about 4 s, every position relative to Wick:
##   FLY    flutters up to his face (a happy chirp, gold sparks)
##   THANK  two small bows in front of him, a heart over Pip
##   NUZZLE bumps his cheek and back (a giggle)
##   JOY    loops round him trailing gold
##   BOND   settles on his lantern: the lantern flares, a lime and a gold ring; joined, the PIP name card
const T_FLY: float = 0.7
const T_THANK: float = 1.7
const T_NUZZLE: float = 2.2
const T_JOY: float = 3.4
const T_BOND: float = 4.1


static func _reunite(pip: LxFireflyCompanion, wick: LxWick, dt: float) -> void:
	pip.pose = LxFireflyCompanion.Pose.NORMAL
	# A live rescue starts at once. On a reload, Pip waits by the nest for Wick to come back.
	if _reunion_t < 0.0 and wick.global_position.distance_to(pip.pos) > 106.0:
		pip.pos = pip.pos.move_toward(SAFE_SPOT + _tremble(pip._anim_t, 0.8), 60.0 * dt)
		return
	if _reunion_t <= 0.0:
		_reunion_t = 0.0
		pip._emit_sfx("pip_happy", pip.pos, false)
		pip._spawn_sparks(pip.pos, 8, "gold", 16.0, 48.0, 0.40)
	var t0: float = _reunion_t
	_reunion_t += dt
	var t: float = _reunion_t
	var face: Vector2 = wick.global_position + Vector2(0.0, -19.0)
	var fred: bool = LxHudFx.flash_reduced()
	if t < T_FLY:
		pip.pos = pip.pos.move_toward(face, 150.0 * dt)
	elif t < T_THANK:
		if t0 < T_FLY:
			pip.show_icon_bubble("heart", 2.0)
			pip._emit_sfx("pip_chirp", pip.pos, false)
		var u: float = (t - T_FLY) / (T_THANK - T_FLY)
		var bow: float = maxf(0.0, sin(u * TAU * 2.0)) * 3.0 # two dips
		pip.pos = pip.pos.lerp(face + Vector2(0.0, bow), clampf(dt * 14.0, 0.0, 1.0))
		if not fred and fmod(t, 0.3) < dt:
			pip._sparks.append({"pos": pip.pos + Vector2(0.0, -4.0), "vel": Vector2(0.0, -12.0), "age": 0.0, "life": 0.6, "col": "coral"})
	elif t < T_NUZZLE:
		if t0 < T_THANK:
			pip._emit_sfx("pip_giggle", pip.pos, false)
		var v: float = sin((t - T_THANK) / (T_NUZZLE - T_THANK) * PI)
		pip.pos = pip.pos.lerp(face.lerp(wick.global_position + Vector2(5.0, -11.0), v), clampf(dt * 16.0, 0.0, 1.0))
		if t0 < T_THANK + 0.25 and t >= T_THANK + 0.25:
			pip._spawn_sparks(pip.pos, 5, "cream", 10.0, 26.0, 0.35)
	elif t < T_JOY:
		if t0 < T_NUZZLE:
			pip._emit_sfx("pip_happy", pip.pos, false)
		var a: float = (t - T_NUZZLE) / (T_JOY - T_NUZZLE) * TAU * 1.5
		var ring := Vector2(cos(a - PI * 0.5) * 17.0, sin(a - PI * 0.5) * 10.0 - 10.0)
		pip.pos = pip.pos.lerp(wick.global_position + ring, clampf(dt * 12.0, 0.0, 1.0))
		if fmod(t, 0.09 if not fred else 0.2) < dt:
			pip._sparks.append({"pos": pip.pos, "vel": Vector2(0.0, -9.0), "age": 0.0, "life": 0.55, "col": "gold"})
	else:
		var lamp: Vector2 = (wick.lantern.pos if wick.lantern != null and wick.lantern.state == LxLantern.State.IN_HAND else wick.global_position) + Vector2(0.0, -7.0)
		pip.pos = pip.pos.lerp(lamp, clampf(dt * 10.0, 0.0, 1.0))
		if t0 < T_JOY:
			pip._emit_sfx("pip_greet", pip.pos, false)
			pip._spawn_ring(lamp, 2.0, 22.0, 0.55, "lime", 2.0)
			pip._spawn_ring(lamp, 3.0, 30.0, 0.75, "gold", 1.0)
			pip._spawn_sparks(lamp, 10, "gold", 18.0, 52.0, 0.45)
			if wick.has_method("trigger_shake") and not fred:
				wick.trigger_shake(0.05)
		if t >= T_BOND:
			LxFireflyState.mark_joined()
			pip.state = LxFireflyCompanion.State.FOLLOW
			pip._spawn_ring(pip.pos, 2.0, 18.0, 0.42, "lime", 1.0)
			var region: Node = Lx.world
			var trail: Node = region.get_node_or_null(LxPipTrail.NODE_NAME) if region != null and is_instance_valid(region) else null
			if trail is LxPipTrail:
				(trail as LxPipTrail).fade_out() # the trail rises and goes out
			if Lx.events != null:
				Lx.events.narration_requested.emit("PIP_JOIN_TITLE", "title", 2.4)
				Lx.events.save_requested.emit("pip_joined")


## The cliff owl sits out the rescue (a short hold, renewed every frame this runs: once Pip has joined it lapses).
static func _hold_owl(region: LxRegionLoader) -> void:
	for foe: LxEnemyBrain in region.get_enemies():
		if foe is LxOwlBrain and foe.enemy_id == OWL_HELD:
			(foe as LxOwlBrain).hold_t = 0.3


static func _tremble(t: float, amplitude: float) -> Vector2:
	return Vector2.ZERO if LxHudFx.flash_reduced() else Vector2(sin(t * 47.0), cos(t * 41.0)) * amplitude


static func _flag(id: String) -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(id, false))
