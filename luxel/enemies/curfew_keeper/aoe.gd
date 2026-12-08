extends RefCounted
## The Curfew Keeper's violence (FRONTIER_GUARDIAN.md "Round 3", R3.3): shockwave rings that run out from a slam
## and hurt once, cobble debris thrown up by every heavy impact, ground scars that fade, and the impact itself
## (a violent screen shake, a camera kick, hit-stop, a dust gust, a crater decal and a light burst). Shake goes
## through Lx.events.shake_requested, so the Options screen-shake slider (camera shake_scale) and flash reduction
## (x0.45 in the camera, x0.7 here, no light burst) both tame it. Positions are world space; draw_violence.gd
## draws all of it.

const GRAVITY: float = 520.0
const DEBRIS_LIFE: float = 0.80
const SCAR_LIFE: float = 1.9
const RING_BAND: float = 7.0 # half thickness of a shockwave ring's hurting band
const DEBRIS_COLS: Array[String] = ["stone", "mauve", "night", "stone", "dusk"]

var rings: Array[Dictionary] = [] # {c, r, r0, r1, spd, serial, id, t}
var debris: Array[Dictionary] = [] # {p, v, z, vz, t, col, s}
var scars: Array[Dictionary] = [] # {p, r, t, a}
var _n: int = 0


func clear() -> void:
	rings.clear(); debris.clear(); scars.clear()


## A shockwave from c: grows from r0 to r1 at spd px/s; whoever stands in its band when it passes takes the hit.
func add_ring(c: Vector2, r0: float, r1: float, spd: float, serial: int, id: String) -> void:
	rings.append({"c": c, "r": r0, "r0": r0, "r1": r1, "spd": spd, "serial": serial, "id": id, "t": 0.0})
	if rings.size() > 6: rings.pop_front()


func tick(dt: float) -> void:
	for r: Dictionary in rings:
		r["t"] = float(r["t"]) + dt
		r["r"] = minf(float(r["r1"]) + 0.01, float(r["r"]) + float(r["spd"]) * dt)
	var i: int = rings.size() - 1
	while i >= 0:
		var rr: Dictionary = rings[i]
		if float(rr["r"]) > float(rr["r1"]): rings.remove_at(i)
		i -= 1
	for d: Dictionary in debris:
		d["t"] = float(d["t"]) + dt
		d["p"] = (d["p"] as Vector2) + (d["v"] as Vector2) * dt
		d["vz"] = float(d["vz"]) - GRAVITY * dt
		d["z"] = float(d["z"]) + float(d["vz"]) * dt
		if float(d["z"]) <= 0.0: # bounce once, then skid
			d["z"] = 0.0; d["vz"] = absf(float(d["vz"])) * 0.32 if absf(float(d["vz"])) > 40.0 else 0.0
			d["v"] = (d["v"] as Vector2) * 0.55
	while not debris.is_empty() and float(debris[0]["t"]) > DEBRIS_LIFE:
		debris.pop_front()
	for s: Dictionary in scars:
		s["t"] = float(s["t"]) + dt
	while not scars.is_empty() and float(scars[0]["t"]) > SCAR_LIFE:
		scars.pop_front()


## Rings whose hurting band covers wp this tick (the caller deals each serial once).
func ring_hits(wp: Vector2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in rings:
		if absf(wp.distance_to(r["c"] as Vector2) - float(r["r"])) <= RING_BAND:
			out.append(r)
	return out


## Cobbles thrown up in a crown around at; n chunks, faster and further for a bigger hit.
func burst(at: Vector2, n: int, spread: float, hot: bool) -> void:
	for i: int in range(n):
		_n += 1
		var a: float = TAU * float(i) / float(maxi(1, n)) + float(_n % 7) * 0.37
		var sp: float = spread * (0.55 + 0.45 * float((_n * 5) % 9) / 8.0)
		var col: String = "gold" if (hot and i % 4 == 0) else DEBRIS_COLS[(_n + i) % DEBRIS_COLS.size()]
		debris.append({"p": at + Vector2.from_angle(a) * 6.0, "v": Vector2.from_angle(a) * sp * Vector2(1.0, 0.6),
			"z": 2.0, "vz": 110.0 + 70.0 * float((_n * 3) % 5) / 4.0, "t": 0.0, "col": col, "s": 2.0 if i % 3 == 0 else 1.0})
	while debris.size() > 48: debris.pop_front()


func scar(at: Vector2, r: float) -> void:
	_n += 1
	scars.append({"p": at.round(), "r": r, "t": 0.0, "a": float(_n % 11) * 0.57})
	if scars.size() > 5: scars.pop_front()


## The impact: shake (violent), a kick down the screen, hit-stop, a gust of dust, a crater, a light burst.
## Off screen it only rumbles a little; the hit-stop and kick are for impacts the player can see.
static func impact(at: Vector2, power: float, on_screen: bool) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	var p: float = clampf(power, 0.0, 1.0) * (0.7 if fred else 1.0)
	if not on_screen:
		if Lx.events != null: Lx.events.shake_requested.emit(p * 0.3)
		return
	LxDamageFx.boss_impact(at, p, 70.0 * power, 90.0, 0.0 if fred else 54.0 * power, 1.0, 0.20)
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("add_kick"):
		Lx.camera.add_kick(Vector2(0.0, 1.0), 2.0 + 3.0 * p)
	if Lx.hitstop != null and is_instance_valid(Lx.hitstop):
		Lx.hitstop.trigger(0.025 + 0.045 * p)


## Footfall dust kicked back along a run (moves.gd's rush; moved here unchanged from moves.gd, D10).
static func kick_dust(dust: Array, run_dir: Vector2, at: Vector2, n: int) -> void:
	for i: int in range(n):
		var side: float = float(i % 2) * 2.0 - 1.0
		var v: Vector2 = -run_dir * (24.0 + 9.0 * float(i)) + Vector2(-run_dir.y, run_dir.x) * side * (10.0 + 4.0 * float(i))
		dust.append({"p": at + Vector2(side * 4.0, 0.0), "v": v, "t": 0.0})
	while dust.size() > 32: dust.pop_front()


## A ring of dust from a landing or a slam.
static func kick_dust_ring(dust: Array, at: Vector2, n: int) -> void:
	for i: int in range(n):
		var d: Vector2 = Vector2.from_angle(TAU * float(i) / float(n) + 0.3)
		dust.append({"p": at + d * 10.0, "v": d * Vector2(70.0, 42.0), "t": 0.0})
	while dust.size() > 32: dust.pop_front()
