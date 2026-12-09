extends "res://luxel/arcade/run/build/w_base.gd"
## FIREFLIES (ARCADE_VS_SPEC.md 3.2): flies orbit Wick's feet (the jam's orbit tables), dart at a foe within 72 px,
## sting it and loop back (the jam's sortie: weapons.json "sting"). Evolves with TWIN FLAME into STARFLIES: 8 flies
## that chain 3 stings from foe to foe before coming back, 24 damage (raised: 10 flies, 4 stings, 32 damage).

const COUNT: Array = [1, 2, 2, 3, 3, 4, 4, 5]
const DAMAGE: Array = [10, 10, 15, 15, 15, 15, 22, 22] # spec 8..16: raised, flies trailed every weapon in the swarm check
const RELOAD: Array = [0.5, 0.5, 0.5, 0.5, 0.4, 0.4, 0.4, 0.4]
const RANGE := 72.0
const OUT := 0.10 # s
const BACK := 0.16 # s
const ARC := 5.0 # px
const STAR_COUNT := 10 # spec 8 / 24 / 3: raised with the base flies
const STAR_DAMAGE := 32
const STAR_CHAIN := 4
const STAR_RELOAD := 0.35
const RING_R := 17.0 # px: the orbit for more flies than the jam's tables hold
const SOUND_GAP := 0.1
const TRAIL_GAP := 3.0

var flies: Array = [] # {s: 0 orbit / 1 out / 2 back, t, a, tgt, tpos, reload, chain, memo, last, trail}
var _sound_cd := 0.0


func clear() -> void:
	flies.clear()


func count() -> int:
	return (STAR_COUNT if evolved else int(lv(COUNT))) + amount() + int(build.extra.get("flies", 0))


func step(dt: float) -> void:
	_sound_cd -= dt
	var n := count()
	while flies.size() < n:
		flies.append({"s": 0, "t": 0.0, "a": Vector2.ZERO, "tgt": 0, "tpos": Vector2.ZERO,
			"reload": 0.15 * flies.size(), "chain": 0, "memo": {}, "last": Vector2.ZERO, "trail": 0.0})
	if flies.size() > n:
		flies.resize(n)
	var f0 := feet()
	var d := dmg(STAR_DAMAGE if evolved else float(lv(DAMAGE)))
	for k in flies.size():
		var f: Dictionary = flies[k]
		var home := f0 + orbit_offset(n, k)
		match int(f["s"]):
			0:
				f["reload"] = float(f["reload"]) - dt
				if float(f["reload"]) <= 0.0:
					var uid := _prey(f0, int(f["tgt"]))
					if uid != 0:
						_send(f, home, uid)
						f["memo"] = {}
						f["chain"] = 0
			1:
				f["t"] = float(f["t"]) + dt
				var c: Vector2 = run.targets.centre(int(f["tgt"]))
				if c != Vector2.INF:
					f["tpos"] = c
				var u := clampf(float(f["t"]) / OUT, 0.0, 1.0)
				var e := 1.0 - (1.0 - u) * (1.0 - u)
				_moved(f, _arc(f["a"], f["tpos"], e))
				if u >= 1.0:
					_sting(f, d)
			2:
				f["t"] = float(f["t"]) + dt
				var u := clampf(float(f["t"]) / BACK, 0.0, 1.0)
				var e := u * u * (3.0 - 2.0 * u)
				_moved(f, _arc(f["tpos"], home, e))
				if u >= 1.0:
					f["s"] = 0
					f["reload"] = cd(float(lv(RELOAD)) if not evolved else STAR_RELOAD)


## A fly goes back to its last foe while it lives in reach (focus: one foe dies instead of many being scratched),
## else to the nearest.
func _prey(from: Vector2, last: int) -> int:
	if last != 0 and run.targets.alive(last):
		var c: Vector2 = run.targets.centre(last)
		if c != Vector2.INF and from.distance_to(c) <= RANGE:
			return last
	return run.targets.nearest(from, RANGE)


func _send(f: Dictionary, from: Vector2, uid: int) -> void:
	f["s"] = 1
	f["t"] = 0.0
	f["a"] = from
	f["last"] = from
	f["tgt"] = uid
	f["tpos"] = run.targets.centre(uid)


func _sting(f: Dictionary, d: int) -> void:
	var uid := int(f["tgt"])
	var at: Vector2 = f["tpos"]
	(f["memo"] as Dictionary)[uid] = true
	if run.targets.alive(uid):
		hit(uid, d, Vector2.ZERO)
	run.light.sting_hit(at)
	if _sound_cd <= 0.0:
		_sound_cd = SOUND_GAP
		run.fx.play("sting", 0.1)
	f["chain"] = int(f["chain"]) + 1
	if evolved and int(f["chain"]) < STAR_CHAIN:
		var next := _next_prey(at, f["memo"])
		if next != 0:
			_send(f, at, next)
			return
	f["s"] = 2
	f["t"] = 0.0


func _next_prey(p: Vector2, memo: Dictionary) -> int:
	var n: int = run.targets.in_circle(p, RANGE, _found)
	var best := 0
	var best_d := INF
	for i in n:
		var uid := int(_found[i])
		if memo.has(uid):
			continue
		var dd: float = p.distance_squared_to(run.targets.centre(uid))
		if dd < best_d:
			best_d = dd
			best = uid
	return best


func _moved(f: Dictionary, p: Vector2) -> void:
	var last: Vector2 = f["last"]
	var step_len := last.distance_to(p)
	if step_len < RANGE * 2.0:
		f["trail"] = float(f["trail"]) + step_len
		while float(f["trail"]) >= TRAIL_GAP:
			f["trail"] = float(f["trail"]) - TRAIL_GAP
			run.light.fly_trail(p.round())
	f["vel"] = p - last
	f["last"] = p


## Fly k of n's place on its orbit right now, from Wick's feet.
func orbit_offset(n: int, k: int) -> Vector2:
	var orbits: Dictionary = run.light.orbits
	if orbits.has(str(n)):
		var o: Dictionary = orbits[str(n)][k][_tick()]
		return Vector2(o["dx"], o["dy"])
	var a: float = float(run.anim_time) * TAU / 2.0 + k * TAU / n
	return Vector2(cos(a) * RING_R, sin(a) * RING_R * 0.55 - 10.0).round()


func _behind(n: int, k: int) -> bool:
	var orbits: Dictionary = run.light.orbits
	if orbits.has(str(n)):
		return bool(orbits[str(n)][k][_tick()]["behind"])
	return sin(run.anim_time * TAU / 2.0 + k * TAU / n) < 0.0


func _tick() -> int:
	return int(run.anim_time * 12.0) % 24


## Called through run.light.draw_flies: orbiting flies behind / in front of Wick; darting ones in front.
func draw_orbit(ci: CanvasItem, at: Vector2, behind: bool) -> void:
	var n := flies.size()
	for k in n:
		var f: Dictionary = flies[k]
		if int(f["s"]) != 0:
			if not behind:
				var v: Vector2 = f.get("vel", Vector2.RIGHT)
				sprite(ci, "dart", posmod(roundi(atan2(v.y, v.x) / (TAU / 16.0)), 16),
					int(run.anim_time / 0.06) % 2, (f["last"] as Vector2).round())
			continue
		if _behind(n, k) == behind:
			sprite(ci, "firefly", 0, frame_at("firefly", run.anim_time * 1000.0 + k * 83.0), at + orbit_offset(n, k))


func _arc(a: Vector2, b: Vector2, e: float) -> Vector2:
	var span := b - a
	var right := Vector2(-span.y, span.x).normalized() if span.length_squared() > 0.01 else Vector2.ZERO
	return a + span * e + right * ARC * sin(PI * e)


func up_lines(to: int) -> Array[String]:
	match to:
		2, 4, 6, 8:
			return [line("ARCADE_B_U_FLY", [1])]
		3:
			return [line("ARCADE_B_U_DMG", [units(5)])]
		7:
			return [line("ARCADE_B_U_DMG", [units(7)])]
		5:
			return [line("ARCADE_B_U_STINGS")]
	return []
