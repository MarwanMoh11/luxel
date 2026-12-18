class_name LxWickJuice
extends Node2D
## D4B E5 (2026-12-04, Marwan: "Up the juice overall. The shards are very addictive and nice; everything else in the
## game should follow."). Wick's own actions and the kill moment, on the shard bar: exact pitches on D harmonic minor,
## rhythm, anticipation and payoff. Hits stay quiet (DEMO_STANDARDS 6): nothing here reacts to a landed or blocked hit;
## it plays on Wick's actions (shots, throw, hang, recall, catch, perfect dodge, heal, learning a move, dying, coming
## back) and on kills. Own voice pool on the SFX bus (like LxShardAudio) so pitches are exact, not jittered.
## Sounds: docs/fullgame/compete/work/d4b_e5/gen_e5_sfx.py (samples on D). Notes: D4B_E5.md.

const VOICES: int = 8
const DHM: Array[int] = [0, 2, 3, 5, 7, 8, 11]
## Held fire: a four-shot groove instead of random jitter (pitch ratio, gain dB); the first shot of a burst is the
## accent and gets a low body under it.
const STREAM_PITCH: Array[float] = [1.0, 1.03, 0.99, 1.045]
const STREAM_DB: Array[float] = [0.0, -1.2, -0.6, -1.2]
const BOLT_DB: float = -5.0          # router gave -6.5; +1.5 dB after the listen pass ("a touch shy")
const BOLT_LEAD_DB: float = -13.0    # ~3 dB under the pew (measured rms50)
const BURST_GAP_S: float = 0.34      # a pause longer than this starts a new burst (cooldown is 0.18 s)
const KILL_GAP_S: float = 1.5        # kills closer than this climb the scale
const KILL_STEPS: int = 9            # D5 .. E6, then holds on the top two notes
const KILL_DB: float = -7.5          # the bright layer, ~6 dB under enemy_kill
## "learn" sits low: shrines and beacons also play their stinger (main.gd), this is the glitter on top.
const GAINS: Dictionary = {"snap": -4.0, "hum": -6.0, "ding": -6.0, "heal": -7.0, "learn": -10.0, "snuff": -4.0,
	"rekindle": -5.0, "perfect": -5.0}
const TAKES: Dictionary = {
	"bolt": ["bolt_fire", "bolt_fire_2", "bolt_fire_3"], "lead": ["e5_bolt_lead", "e5_bolt_lead_2"],
	"pop": ["e5_kill_pop", "e5_kill_pop_2", "e5_kill_pop_3"], "snap": ["e5_catch_snap", "e5_catch_snap_2"],
	"hum": ["e5_recall_hum"], "ding": ["e5_hang_ding"], "heal": ["e5_heal_note"], "learn": ["e5_learn"],
	"snuff": ["e5_snuff"], "rekindle": ["e5_rekindle"], "perfect": ["e5_perfect"],
	"thud": ["d4h_heavy_hit", "d4h_heavy_hit_2", "d4h_heavy_hit_3"],
}
## D4M (blind round 2, item 10): a heart lost read weakly in the dark. Every hit on Wick now lands a low body thud
## (the hurt voice stays at most every 2.4 s), a short coral pool of light on him and coral flecks thrown off.
## He is not a foe: the quiet-hits rule (DEMO_STANDARDS 6) is for foes.
const HURT_THUD_PITCH: float = 0.70
const HURT_THUD_DB: float = -8.0
const PAL_VOID: Color = Color("0d0b1e")
const PAL_CORAL: Color = Color("e2725b")
const PAL_APRICOT: Color = Color("f5a96a")
const PAL_GOLD: Color = Color("ffd98c")
const PAL_CREAM: Color = Color("fff4dc")
const PAL_ICE: Color = Color("c7e5ef")

var wick: LxWick = null
var bolt_n: int = 0                  # shots in the current burst (tests read it)
var kill_streak: int = -1            # step of the last kill on the scale (tests read it)
var plays: int = 0                   # voices started (tests read it)

var _voices: Array[AudioStreamPlayer] = []
var _cursor: int = 0
var _take_idx: Dictionary = {}
var _cache: Dictionary = {}
var _clock: float = 0.0
var _last_bolt_t: float = -10.0
var _last_kill_t: float = -10.0
var _last_perfect_t: float = -10.0
var _perfect_n: int = 0
var _last_learn_t: float = -10.0
var _reset_at: float = -10.0
var _last_hearts: float = -1.0
var _hum: AudioStreamPlayer = null
var _hum_d0: float = 64.0
var _bound: Object = null
var _drew: bool = false
var _fx: Array[Dictionary] = []      # {k, p, t, life, a, s, c}: pops, spokes, glints, snap lines, rising notes


func setup(p_wick: LxWick) -> void:
	wick = p_wick
	top_level = true
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _voices.is_empty():
		var bus: StringName = LxAudioService.BUS_SFX if AudioServer.get_bus_index(LxAudioService.BUS_SFX) >= 0 else &"Master"
		for i: int in VOICES + 1:
			var p := AudioStreamPlayer.new()
			p.bus = bus
			add_child(p)
			if i < VOICES: _voices.append(p)
			else: _hum = p
	_bind()


func _exit_tree() -> void:
	_unbind()


func _bind() -> void:
	if _bound == Lx.events and is_instance_valid(_bound): return
	_unbind()
	_bound = Lx.events
	if not is_instance_valid(_bound): return
	var ev: Object = _bound
	ev.connect(&"enemy_killed", _on_enemy_killed)
	ev.connect(&"lantern_caught", _on_caught)
	ev.connect(&"lantern_hung", _on_hung)
	ev.connect(&"lantern_recalled", _on_recalled)
	ev.connect(&"player_healed", _on_healed)
	ev.connect(&"player_damaged", _on_damaged)
	ev.connect(&"player_died", _on_died)
	ev.connect(&"move_unlocked", _on_move_unlocked)


func _unbind() -> void:
	if is_instance_valid(_bound):
		for pair: Array in [[&"enemy_killed", _on_enemy_killed], [&"lantern_caught", _on_caught], [&"lantern_hung", _on_hung],
				[&"lantern_recalled", _on_recalled], [&"player_healed", _on_healed], [&"player_damaged", _on_damaged],
				[&"player_died", _on_died], [&"move_unlocked", _on_move_unlocked]]:
			if _bound.is_connected(pair[0] as StringName, pair[1] as Callable): _bound.disconnect(pair[0] as StringName, pair[1] as Callable)
	_bound = null


static func ratio_for(step_i: int) -> float:
	var semi: int = 12 * (step_i / 7) + DHM[step_i % 7]
	return pow(2.0, float(semi) / 12.0)


static func _fred() -> bool:
	return LxHudFx.flash_reduced()


# --- Wick's actions --------------------------------------------------------------------------------------------

## The bolt's fire sound (replaces the router's random jitter): a burst opens on an accent with a low body, then a
## held stream keeps a four-shot groove. Scatter / lance tempers sit a step lower so they read heavier.
func bolt_fired(aim: Vector2, temper: String) -> void:
	if _now() - _last_bolt_t > BURST_GAP_S: bolt_n = 0
	else: bolt_n += 1
	_last_bolt_t = _now()
	var k: int = bolt_n % STREAM_PITCH.size()
	var tp: float = 0.89 if temper == "lance" else (0.94 if temper == "scatter" else 1.0)
	_play("bolt", STREAM_PITCH[k] * tp * randf_range(0.997, 1.003), BOLT_DB + STREAM_DB[k])
	var hand: Vector2 = _hand()
	var own_pop: bool = LxBoltFx.owns_muzzle(wick) # D4L round 2: the overlay's one-frame pop replaces ring and glint
	if bolt_n == 0:
		_play("lead", tp, BOLT_LEAD_DB)
		if not own_pop: _add("ring", hand, 0.09, aim, 6.0, PAL_CREAM) # the first shot pops out of the lantern
	elif k == 0 and not own_pop:
		_add("glint", hand + aim * 3.0, 0.05, aim, 2.0, PAL_CREAM) # the groove's downbeat glints


func perfect_dodge() -> void:
	_perfect_n = _perfect_n + 1 if _now() - _last_perfect_t < 4.0 else 0
	_last_perfect_t = _now()
	_play("perfect", ratio_for(mini(_perfect_n * 2, 6)), GAINS["perfect"] - 1.2 * float(mini(_perfect_n, 3))) # D, F, A, C#: a chain climbs


## Called by LxWick.reset_for_room: coming back after a death rekindles the light.
func on_reset(was_dead: bool) -> void:
	_reset_at = _now()
	LxWickHurtBeat.reset(wick)
	_stop_hum()
	bolt_n = 0
	_last_bolt_t = -10.0
	if was_dead and wick != null:
		_play("rekindle", 1.0, GAINS["rekindle"])
		var c: Vector2 = wick.global_position + Vector2(0.0, -6.0)
		for i: int in 8:
			var a: float = TAU * float(i) / 8.0
			_add("in", c, 0.42, Vector2.from_angle(a), 18.0, PAL_GOLD if i % 2 == 0 else PAL_CREAM)
		_add("ring", c, 0.30, Vector2.UP, 12.0, PAL_GOLD)
		_light(c, 30.0, 0.8, 0.3)


func _on_caught(_at: Vector2) -> void:
	_stop_hum()
	if wick == null or wick.dead: return
	_play("snap", randf_range(0.985, 1.015), GAINS["snap"])
	var hand: Vector2 = _hand()
	for i: int in 4: # four short lines snap into the hand, then one bright pixel
		_add("in", hand, 0.07, Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(i)), 9.0, PAL_CREAM)
	_add("dot", hand, 0.05, Vector2.ZERO, 1.5, PAL_CREAM)
	if Lx.input != null: Lx.input.rumble(0.12, 0.2, 0.05)


func _on_hung(at: Vector2) -> void:
	_stop_hum()
	_play("ding", randf_range(0.995, 1.005), GAINS["ding"])
	_add("ring", at + Vector2(0.0, -2.0), 0.16, Vector2.UP, 7.0, PAL_GOLD)


func _on_recalled(at: Vector2) -> void:
	if _hum == null or wick == null: return
	_hum_d0 = maxf(24.0, at.distance_to(wick.global_position))
	var st: AudioStream = _stream("e5_recall_hum")
	if st == null: return
	_hum.stream = st
	_hum.pitch_scale = 0.84
	_hum.volume_db = GAINS["hum"] - 6.0
	_hum.play()
	plays += 1


func _stop_hum() -> void:
	if _hum != null and _hum.playing: _hum.stop()


func _on_healed(_amount: float) -> void:
	var h: float = Lx.state.hearts if Lx.state != null else 0.0
	var rose: bool = h > _last_hearts + 0.24
	_last_hearts = h
	if not rose or wick == null or wick.dead or _now() - _reset_at < 0.6: return
	for i: int in 3: # D F A, rising
		_play_later("heal", ratio_for(i * 2), GAINS["heal"] - float(i) * 0.5, 0.075 * float(i))
	var c: Vector2 = wick.global_position
	for i: int in 5:
		_add("rise", c + Vector2(-8.0 + 4.0 * float(i), -2.0), 0.55 + 0.05 * float(i % 2), Vector2.UP, 14.0, PAL_CORAL if i % 2 == 0 else PAL_CREAM)
	_add("ring", c + Vector2(0.0, -6.0), 0.24, Vector2.UP, 10.0, PAL_CORAL)


func _on_move_unlocked(_move_id: String) -> void:
	if wick == null or _now() - _last_learn_t < 2.0 or _now() - _reset_at < 0.3: return # not on a load's grants
	_last_learn_t = _now()
	_play("learn", 1.0, GAINS["learn"])
	if LxBeaconCeremony.recent(): return # D5: a beacon's gift (the dash) is shown at the beacon, never as light out of Wick
	var c: Vector2 = wick.global_position + Vector2(0.0, -6.0)
	for i: int in 3:
		_add("ring", c, 0.34 + 0.12 * float(i), Vector2.UP, 12.0 + 7.0 * float(i), PAL_GOLD if i != 1 else PAL_CREAM)
	for i: int in 10:
		_add("rise", c + Vector2(randf_range(-9.0, 9.0), randf_range(-2.0, 4.0)), randf_range(0.6, 0.9), Vector2.UP, randf_range(14.0, 24.0), PAL_GOLD if i % 3 else PAL_CREAM)
	_light(c, 44.0, 0.9, 0.5)


func _on_died() -> void:
	_stop_hum()
	kill_streak = -1
	if wick == null: return
	_play("snuff", 1.0, GAINS["snuff"])
	LxWickHurtBeat.on_died(wick) # D11 HITLAND: he falls, the last heart breaks, the dark closes, then the card
	var c: Vector2 = wick.global_position + Vector2(0.0, -6.0)
	for i: int in 6: # the flame's last embers drift up and out
		_add("rise", c + Vector2(randf_range(-4.0, 4.0), 0.0), randf_range(0.5, 0.8), Vector2.UP.rotated(randf_range(-0.6, 0.6)), randf_range(8.0, 16.0), PAL_APRICOT if i % 2 else PAL_CORAL)


func _on_damaged(amount: float, _from: Vector2, knock: Vector2, _source: String) -> void:
	kill_streak = -1 # a clean run climbs; getting hit starts the scale over
	if amount <= 0.0 or wick == null or not is_instance_valid(wick): return
	_play("thud", HURT_THUD_PITCH * randf_range(0.98, 1.02), HURT_THUD_DB)
	var c: Vector2 = wick.global_position + Vector2(0.0, -6.0)
	_light(c, 34.0, 0.75, 0.24)
	_add("ring", c, 0.22, Vector2.ZERO, 13.0, PAL_CORAL)
	var away: Vector2 = knock.normalized() if knock.length_squared() > 0.0001 else Vector2.UP
	for i: int in 7:
		var d: Vector2 = away.rotated(-1.2 + 2.4 * float(i) / 6.0)
		_add("spoke", c, 0.26, d, 11.0 + float(i % 3) * 2.0, PAL_CORAL if i % 2 == 0 else PAL_CREAM)


# --- The kill ---------------------------------------------------------------------------------------------------

## A crisp pop that throws the shards out: a 0.05 s cream core, a thin gold ring, spokes flying out; quick kills
## climb D harmonic minor (the pop's bell), and the ring and spokes grow a little with the streak. Bosses keep their
## own defeat beat (LxDamageFx.spawn_boss_defeat_burst) and are left out.
func _on_enemy_killed(enemy: Object, _kind: String, pos: Vector2, opened: bool) -> void:
	if enemy != null and is_instance_valid(enemy) and bool(enemy.get("is_boss")): return
	kill_streak = kill_streak + 1 if (_now() - _last_kill_t <= KILL_GAP_S and kill_streak >= 0) else 0
	_last_kill_t = _now()
	var step: int = kill_streak if kill_streak < KILL_STEPS else KILL_STEPS - 2 + (kill_streak - KILL_STEPS) % 2
	_play("pop", ratio_for(step) * randf_range(0.998, 1.002), KILL_DB + minf(1.0, float(kill_streak) * 0.25) - maxf(0.0, float(step - 4)) * 0.6) # high steps tucked back
	var c: Vector2 = pos + Vector2(0.0, -6.0)
	var grow: float = minf(4.0, float(kill_streak))
	var own: bool = LxDeathFx.owns(_kind) # D10 DEATHS: a foe that breaks its own way keeps only the pop's core
	for d: Dictionary in LxDamageFx.kill_burst_parts(c, grow, opened, _fred()):
		if not own or str(d["k"]) == "core": _fx.append(d)
	_light(c, 26.0 + grow * 3.0, 0.75, 0.12)


# --- Plumbing ---------------------------------------------------------------------------------------------------

## Game time (Wick's sim clock): bursts and streaks pause with hit-stop and menus, and headless checks step it.
func _now() -> float:
	return wick._clock_t if wick != null and is_instance_valid(wick) else _clock


func _hand() -> Vector2:
	if wick == null: return global_position
	var f: Vector2 = wick.facing.normalized() if wick.facing.length_squared() > 0.0001 else Vector2.RIGHT
	return (wick.global_position + f * 6.0 + Vector2(0.0, -6.0)).round()


func _light(at: Vector2, r: float, i: float, dur: float) -> void:
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if dl != null and is_instance_valid(dl): dl.add_burst_light(at, r, i * (0.6 if _fred() else 1.0), dur)


func _add(kind: String, p: Vector2, life: float, dir: Vector2, size: float, col: Color) -> void:
	if _fx.size() >= 96: _fx.remove_at(0)
	_fx.append({"k": kind, "p": p, "t": 0.0, "life": maxf(0.01, life), "d": dir, "s": size, "c": col})


func _play_later(key: String, pitch: float, db: float, delay: float) -> void:
	if delay <= 0.0: _play(key, pitch, db); return
	get_tree().create_timer(delay, false).timeout.connect(func() -> void: if is_instance_valid(self): _play(key, pitch, db))


func _play(key: String, pitch: float, db: float) -> void:
	var takes: Array = TAKES.get(key, []) as Array
	if takes.is_empty() or _voices.is_empty(): return
	var idx: int = int(_take_idx.get(key, 0))
	_take_idx[key] = (idx + 1) % takes.size()
	var st: AudioStream = _stream(str(takes[idx]))
	if st == null: return
	var p: AudioStreamPlayer = _voices[_cursor]
	_cursor = (_cursor + 1) % _voices.size()
	if p.playing: p.stop()
	p.stream = st
	p.pitch_scale = clampf(pitch, 0.5, 2.5)
	p.volume_db = db + LxFinale.shot_db(key)
	p.play()
	plays += 1


func _stream(sfx_id: String) -> AudioStream:
	if _cache.has(sfx_id): return _cache[sfx_id] as AudioStream
	var path: String = "res://luxel/audio/sfx/%s.ogg" % sfx_id
	var st: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	_cache[sfx_id] = st
	return st


func _process(delta: float) -> void:
	_clock += delta # real time: only the marks age by it
	if Lx.state != null: _last_hearts = Lx.state.hearts
	if _hum != null and _hum.playing and wick != null:
		var lan: LxLantern = wick.lantern
		if lan == null or not is_instance_valid(lan) or lan.state != LxLantern.State.RECALLING:
			_stop_hum()
		else: # the hum rises as the lantern comes home (0.84 -> 1.33, about a sixth up)
			var near: float = clampf(1.0 - lan.pos.distance_to(wick.global_position) / _hum_d0, 0.0, 1.0)
			_hum.pitch_scale = lerpf(0.84, 1.33, near)
			_hum.volume_db = GAINS["hum"] - 6.0 * (1.0 - near)
	var i: int = _fx.size() - 1
	while i >= 0:
		var d: Dictionary = _fx[i]
		d["t"] = float(d["t"]) + delta
		if float(d["t"]) >= float(d["life"]): _fx.remove_at(i)
		i -= 1
	if not _fx.is_empty() or _drew:
		_drew = not _fx.is_empty()
		queue_redraw()


func _draw() -> void:
	for d: Dictionary in _fx:
		var u: float = clampf(float(d["t"]) / float(d["life"]), 0.0, 1.0)
		var p: Vector2 = d["p"] as Vector2
		var dir: Vector2 = d["d"] as Vector2
		var s: float = float(d["s"])
		var col: Color = d["c"] as Color
		var a: float = 1.0 - u * u
		match str(d["k"]):
			"core": # the pop's flash, <= 0.06 s
				draw_circle(p.round(), maxf(1.0, roundf(s * (1.0 - u))), Color(col, a))
			"ring":
				draw_arc(p.round(), maxf(1.0, roundf(lerpf(2.0, s, 1.0 - (1.0 - u) * (1.0 - u)))), 0.0, TAU, 20, Color(col, a), 1.0)
			"spoke": # flies out from the body: a 2-3 px dash with a dark drop
				var r0: float = lerpf(3.0, s, 1.0 - (1.0 - u) * (1.0 - u))
				var q0: Vector2 = (p + dir * r0).round()
				var q1: Vector2 = (p + dir * (r0 + lerpf(3.0, 1.0, u))).round()
				draw_line(q0 + Vector2(0.0, 1.0), q1 + Vector2(0.0, 1.0), Color(PAL_VOID, a * 0.5), 1.0)
				draw_line(q0, q1, Color(col, a), 1.0)
			"in": # lines converging on a point (catch snap, rekindle)
				var r1: float = lerpf(s, 1.5, u)
				var e0: Vector2 = (p + dir * r1).round()
				draw_line(e0, (p + dir * maxf(1.0, r1 - 3.0)).round(), Color(col, 1.0 - u * 0.4), 1.0)
			"dot":
				draw_rect(Rect2((p - Vector2.ONE * roundf(s * 0.5 + 0.5)).round(), Vector2.ONE * (roundf(s) + 1.0)), Color(col, a))
			"glint":
				var g: float = roundf(s * (1.0 - u) + 1.0)
				draw_line((p - Vector2(g, 0.0)).round(), (p + Vector2(g, 0.0)).round(), Color(col, a), 1.0)
				draw_line((p - Vector2(0.0, g)).round(), (p + Vector2(0.0, g)).round(), Color(col, a), 1.0)
			"rise": # a pixel drifting up and fading
				var q: Vector2 = (p + dir * s * (1.0 - (1.0 - u) * (1.0 - u))).round()
				draw_rect(Rect2(q, Vector2.ONE), Color(col, a))
