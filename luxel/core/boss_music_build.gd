extends RefCounted
## D7 BOSSMUSIC: the Curfew Keeper's and the Clockwork Valet's fight music builds in steps, the way the
## Chandelier's does. The fights still ask for their usual cues (keeper_dread / keeper_dread_p2 from the Keeper's
## dread.gd; isl1_boss_minor_p1 / _p2 from the Valet's boss kit, the shared Manor boss cue); route() turns a request
## into the step the fight has reached, and tick() steps up on the next bar line when the boss crosses a threshold.
## Every step of a build is the same loop length and bar grid, so a step change carries the playback position and
## cross-fades (AudioMix.carry_xfade_s, 0.35 s), starting LEAD_S before the bar line. A build never steps down
## mid-fight; a fresh start (from dead air, another cue or a reload) begins at the step the boss is at.
## Each file is mastered inside the loudness audit (-16 +-1 LUFS); TRIM_DB (read by AudioMix.cue_trim_db) makes the
## climb. Writers: docs/fullgame/swarm/tools/audio/keeper_dread.py and valet_wind.py; notes work/D7_BOSSMUSIC.md.
## Time steps too (Marwan, 2026-12-06: "steps by health AND by time"): a fight that hasn't stepped by health steps up
## at TIME_STEPS_S of fight (the step reached is the higher of the two), so even a loss before his first quarter builds.
## The fight clock runs while his music plays, the boss is in the room and the game isn't paused; it starts at 0 with
## the music, except the hunt's Keeper, who carries it from room to room (his HP and phase carry too).

const KEEPER_STEPS: Array[String] = ["keeper_dread_l0", "keeper_dread", "keeper_dread_p2", "keeper_dread_p3"]
const VALET_STEPS: Array[String] = ["valet_wind_1", "valet_wind_2", "valet_wind_3"]
## Runtime level per step (dB on top of the file's own master; the files sit at -16.8 / -16.4 / -15.3 / -15.1 and
## -16.5 / -16.5 / -15.4 LUFS): about 9 LU from his first quarter to his last stretch, 8 LU over the Valet's three.
const TRIM_DB: Dictionary = {
	"keeper_dread_l0": -6.0, "keeper_dread": -3.5, "keeper_dread_p2": -1.0, "keeper_dread_p3": 1.0,
	"valet_wind_1": -5.5, "valet_wind_2": -2.5, "valet_wind_3": 1.0,
}
const BAR_S: float = 4.0 * 60.0 / 144.0 # both builds: 144 BPM, 4/4
## Where bar 1 falls in each build's files (keeper_dread.py rotates its loops to the quietest seam: file time t is
## loop time t + GRID_S; metrics in docs/fullgame/epic/showcase/curfew_keeper/dread_audio/metrics_d7.json).
const GRID_S: Dictionary = {"keeper": 5.577029, "valet": 0.0}
const LEAD_S: float = 0.18
const KEEPER_KIND: String = "curfew_keeper"
const KEEPER_L1_FRAC: float = 0.75 # phase 1: the dread until he has lost a quarter, then the full phase-1 loop
const KEEPER_L3_FRAC: float = 0.2 # phase 2: the last stretch from a fifth of his HP
const VALET_KIND: String = "clockwork_valet"
const VALET_ROOM: String = "1:manor_r5"
const NO_STEPS: Array[String] = []
const VALET_CUES: Dictionary = {"isl1_boss_minor_p1": [0, 0], "isl1_boss_minor_p2": [1, 2]}
const TIME_STEPS_S: Array[float] = [20.0, 40.0] # fight seconds: at least step 1, then step 2 (never the Keeper's last stretch)

static var _log: bool = "music_log" in OS.get_cmdline_user_args() # `-- music_log`: print every step
static var elapsed: Dictionary = {} # build -> fight seconds so far (time steps)
var _alive: bool = false
var build: String = ""
var level: int = -1
var pending: int = -1
var _firing: bool = false
var _poll_t: float = 0.0
var _last_rem: float = 99.0


static func steps_of(b: String) -> Array[String]:
	return KEEPER_STEPS if b == "keeper" else (VALET_STEPS if b == "valet" else NO_STEPS)


static func build_of(cue: String) -> String:
	if cue in KEEPER_STEPS: return "keeper"
	if cue in VALET_STEPS: return "valet"
	return ""


static func trim_db(cue: String) -> float:
	return float(TRIM_DB.get(cue, 0.0))


static func same_build(a: String, b: String) -> bool:
	var ba: String = build_of(a)
	return not ba.is_empty() and a != b and ba == build_of(b)


static func is_build_cue(cue: String) -> bool:
	return not build_of(cue).is_empty()


## [build, lowest step, highest step] this request may play, or [] when it is not one of the builds.
static func _request(cue: String) -> Array:
	if cue == "keeper_dread": return ["keeper", 0, 1]
	if cue == "keeper_dread_p2": return ["keeper", 2, 3]
	var b: String = build_of(cue)
	if not b.is_empty():
		var i: int = steps_of(b).find(cue)
		return [b, i, i]
	if VALET_CUES.has(cue) and Lx.state != null and "%d:%s" % [Lx.state.island_id, Lx.state.region_id] == VALET_ROOM:
		var r: Array = VALET_CUES[cue]
		return ["valet", r[0], r[1]]
	return []


## The build's live boss in the room, or null.
static func live_boss(b: String) -> LxEnemyBrain:
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("get_enemies"):
		return null
	var want_kind: String = KEEPER_KIND if b == "keeper" else VALET_KIND
	var enemies: Variant = Lx.world.call("get_enemies")
	if not (enemies is Array):
		return null
	for e: Variant in (enemies as Array):
		if e is LxEnemyBrain and is_instance_valid(e) and (e as LxEnemyBrain).kind == want_kind and (e as LxEnemyBrain).hp > 0.0:
			return e as LxEnemyBrain
	return null


## The step the live boss has reached by health, or -1 when he is not in the room.
static func live_level(b: String) -> int:
	var br: LxEnemyBrain = live_boss(b)
	if br == null:
		return -1
	var frac: float = br.hp / maxf(br.max_hp, 0.001)
	if b == "valet":
		return clampi(br.phase - 1, 0, 2)
	if br.phase >= 2:
		return 3 if frac <= KEEPER_L3_FRAC else 2
	return 0 if frac > KEEPER_L1_FRAC else 1


## The step the fight's clock has earned (0, 1 at 20 s, 2 at 40 s).
static func time_level(b: String) -> int:
	var t: float = float(elapsed.get(b, 0.0))
	var n: int = 0
	for s: float in TIME_STEPS_S:
		if t >= s: n += 1
	return mini(n, steps_of(b).size() - 1)


## The step this fight has reached: health or time, whichever is higher (-1: no boss in the room).
static func reached_level(b: String) -> int:
	var live: int = live_level(b)
	return maxi(live, time_level(b)) if live >= 0 else -1


## A fresh start restarts the clock (a new fight, a retry after a death, the post re-entered), except the hunt's Keeper:
## the hunt is one fight that walks from room to room. (Not "full HP": the Valet's music starts after the back hit.)
static func _start_clock(b: String) -> void:
	var br: LxEnemyBrain = live_boss(b)
	if br == null or not br.has_meta(&"lx_hunt"):
		elapsed[b] = 0.0


## The cue play_cue should start, or "" to keep the current step (a step up waits for the bar line).
func route(cue: String, svc: Node) -> String:
	if _firing:
		return cue
	var req: Array = _request(cue)
	if req.is_empty():
		build = ""; level = -1; pending = -1
		return cue
	var b: String = str(req[0])
	var steps: Array[String] = steps_of(b)
	var cur: String = str(svc.get("current_track_group"))
	var fresh: bool = build != b or level < 0 or build_of(cur) != b
	if fresh:
		_start_clock(b)
	var live: int = reached_level(b)
	var want: int = clampi(live, int(req[1]), maxi(int(req[2]), time_level(b))) if live >= 0 else int(req[1])
	if fresh:
		build = b; level = want; pending = -1; _last_rem = 99.0; _poll_t = 0.0; _alive = live >= 0
		if _log: print("BOSS MUSIC start %s (asked %s, live %d)" % [steps[want], cue, live])
		return steps[want]
	if want > level:
		pending = maxi(pending, want)
		if _log: print("BOSS MUSIC queue %s (asked %s)" % [steps[pending], cue])
	return steps[level]


## Called every frame by LxAudioService.tick: polls the boss 4x a second and steps up on the bar line.
func tick(dt: float, svc: Node) -> void:
	if build.is_empty():
		return
	if build_of(str(svc.get("current_track_group"))) != build:
		build = ""; level = -1; pending = -1
		return
	var steps: Array[String] = steps_of(build)
	if _alive and not (svc.is_inside_tree() and svc.get_tree().paused):
		elapsed[build] = float(elapsed.get(build, 0.0)) + dt
	_poll_t -= dt
	if _poll_t <= 0.0:
		_poll_t = 0.25
		var live: int = reached_level(build)
		_alive = live >= 0
		if live > level:
			pending = maxi(pending, mini(live, steps.size() - 1))
	if pending <= level:
		pending = -1; _last_rem = 99.0
		return
	# dead air on purpose (his dread cut, a death, the steal): never bring the music back for a step
	if float(svc.get("_music_fade_target")) < 0.5 or not bool(svc.call("is_music_playing")):
		return
	var pos: float = float(svc.call("get_music_position"))
	var rem: float = BAR_S - fposmod(pos + float(GRID_S.get(build, 0.0)), BAR_S)
	var fire: bool = rem <= LEAD_S or rem > _last_rem + 0.05 # at the lead, or a long frame carried us past the line
	_last_rem = rem
	if not fire:
		return
	level = pending; pending = -1; _last_rem = 99.0
	if _log: print("BOSS MUSIC step %s at %.3f s (%.3f s before the bar line)" % [steps[level], pos, rem])
	_firing = true
	svc.call("play_cue", steps[level])
	_firing = false
