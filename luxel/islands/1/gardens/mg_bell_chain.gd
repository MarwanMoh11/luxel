class_name LxMgBellChain
extends Node2D
## The gardens' finish (Marwan, 2026-12-18: "once the bell clears do like a bell chain effect that disintegrates the
## guards"). When the relay is won, a chain of light runs from the doorbell to every garden bell in turn (each rings as
## it is reached), then on from the nearest bell to each night butler, who comes apart in flakes and is gone. Drawn on
## the relay's world layer above the night (layer 6). Look and sound only: mg_relay has already set the flags.

const HOP_S: float = 0.32       ## the chain's run from one bell to the next
const REACH_S: float = 0.30     ## from a bell to a butler
const DISSOLVE_S: float = 1.1   ## a butler coming apart
const FADE_S: float = 0.6       ## the chain fading once everyone is gone
const LINK: float = 3.0         ## px between links
const FLAKES: int = 26

const PAL: Dictionary = LxPalette.PAL

var _bells: Array[Vector2] = []
var _rang: Array[bool] = []
var _foes: Array[Dictionary] = []   ## {b: LxMgButler, from: Vector2, at: float, gone: bool}
var _flakes: Array[Dictionary] = [] ## {p, v, t, life, c}
var _t: float = 0.0
var _end_t: float = 0.0
var _rng := RandomNumberGenerator.new()
var running: bool = false


## bells: each bell's point (the first is the one just rung); butlers: the staff on duty.
func start(bells: Array[Vector2], butlers: Array) -> void:
	_rng.seed = 18
	_bells = _order(bells)
	_rang.clear()
	for _i: int in _bells.size():
		_rang.append(false)
	_foes.clear()
	var t0: float = float(maxi(0, _bells.size() - 1)) * HOP_S + 0.15
	var k: int = 0
	for b: Variant in butlers:
		if not (b is LxMgButler) or not is_instance_valid(b) or not (b as LxMgButler).visible:
			continue
		var bp: Vector2 = (b as LxMgButler).pos
		_foes.append({"b": b, "from": _nearest(bp), "at": t0 + 0.12 * float(k), "gone": false})
		k += 1
	_end_t = t0 + 0.12 * float(maxi(0, k - 1)) + REACH_S + DISSOLVE_S
	_t = 0.0
	running = true
	set_process(true)


## Nearest-neighbour order from the first bell, so the chain runs bell to bell instead of criss-crossing.
static func _order(pts: Array[Vector2]) -> Array[Vector2]:
	var left: Array[Vector2] = pts.duplicate()
	var out: Array[Vector2] = []
	if left.is_empty():
		return out
	out.append(left.pop_front())
	while not left.is_empty():
		var best: int = 0
		for i: int in left.size():
			if left[i].distance_squared_to(out[-1]) < left[best].distance_squared_to(out[-1]):
				best = i
		out.append(left.pop_at(best))
	return out


func _nearest(p: Vector2) -> Vector2:
	var best: Vector2 = _bells[0] if not _bells.is_empty() else p
	for q: Vector2 in _bells:
		if q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
	return best


func _process(dt: float) -> void:
	if not running:
		return
	_t += dt
	for i: int in _bells.size():
		if not _rang[i] and _t >= float(i) * HOP_S:
			_rang[i] = true
			_sfx("bell_dawn_ring", _bells[i])
	for f: Dictionary in _foes:
		var b: LxMgButler = f["b"] as LxMgButler
		if b == null or not is_instance_valid(b):
			continue
		var u: float = (_t - float(f["at"]) - REACH_S) / DISSOLVE_S
		if u < 0.0:
			continue
		if not bool(f.get("begun", false)):
			f["begun"] = true
			_sfx("star_snuff", b.pos)
			var ov: Variant = b.get("_overlay")
			if ov is Node2D:
				(ov as Node2D).visible = false
		b.modulate.a = clampf(1.0 - u, 0.0, 1.0)
		var want: int = int(float(FLAKES) * minf(1.0, u * 1.4))
		while int(f.get("n", 0)) < want:
			f["n"] = int(f.get("n", 0)) + 1
			_flake(b.pos)
		if u >= 1.0 and not bool(f["gone"]):
			f["gone"] = true
			b.active = false
			b.visible = false
	for fl: Dictionary in _flakes:
		fl["t"] = float(fl["t"]) + dt
		fl["p"] = (fl["p"] as Vector2) + (fl["v"] as Vector2) * dt
		fl["v"] = (fl["v"] as Vector2) * (1.0 - 1.5 * dt) + Vector2(0.0, -14.0 * dt)
	_flakes = _flakes.filter(func(fl: Dictionary) -> bool: return float(fl["t"]) < float(fl["life"]))
	if _t >= _end_t + FADE_S and _flakes.is_empty():
		running = false
		set_process(false)
	queue_redraw()


func _flake(at: Vector2) -> void:
	var cols: Array[String] = ["night", "jade", "cream", "gold", "stone", "apricot"]
	_flakes.append({
		"p": at + Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-22.0, 0.0)),
		"v": Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-30.0, -8.0)),
		"t": 0.0, "life": _rng.randf_range(0.55, 1.15), "c": cols[_rng.randi() % cols.size()]})


func _sfx(id_s: String, at: Vector2) -> void:
	if Lx.events != null:
		Lx.events.sfx_requested.emit(id_s, at, false)


func _draw() -> void:
	if not running:
		return
	var fade: float = 1.0 - clampf((_t - _end_t) / FADE_S, 0.0, 1.0)
	var red: bool = LxHudFx.flash_reduced()
	for i: int in range(_bells.size() - 1):
		var u: float = clampf((_t - float(i) * HOP_S) / HOP_S, 0.0, 1.0)
		if u > 0.0:
			_chain(_bells[i] + Vector2(0.0, -6.0), _bells[i + 1] + Vector2(0.0, -6.0), u, fade)
	for i: int in _bells.size():
		var since: float = _t - float(i) * HOP_S
		if since >= 0.0 and since < 0.5:
			_ring(_bells[i] + Vector2(0.0, -6.0), since / 0.5, red)
	for f: Dictionary in _foes:
		var b: LxMgButler = f["b"] as LxMgButler
		var to: Vector2 = (b.pos if (b != null and is_instance_valid(b)) else (f["from"] as Vector2)) + Vector2(0.0, -12.0)
		var u2: float = clampf((_t - float(f["at"])) / REACH_S, 0.0, 1.0)
		if u2 > 0.0:
			_chain((f["from"] as Vector2) + Vector2(0.0, -6.0), to, u2, fade)
	for fl: Dictionary in _flakes:
		var a: float = 1.0 - float(fl["t"]) / float(fl["life"])
		draw_rect(Rect2((fl["p"] as Vector2).round(), Vector2.ONE), Color(PAL[str(fl["c"])] as Color, a))


## Links of light from a to b, grown to u of the way, a bright bead at the growing end.
func _chain(a: Vector2, b: Vector2, u: float, fade: float) -> void:
	var d: float = a.distance_to(b)
	if d < 1.0:
		return
	var dir: Vector2 = (b - a) / d
	var n: int = int(d * u / LINK)
	for k: int in range(n + 1):
		var p: Vector2 = (a + dir * float(k) * LINK).round()
		var horiz: bool = k % 2 == 0
		var col: Color = PAL["gold"] if k % 4 < 2 else PAL["apricot"]
		draw_rect(Rect2(p, Vector2(2.0, 1.0) if horiz else Vector2(1.0, 2.0)), Color(col, 0.9 * fade))
	if u < 1.0:
		var tip: Vector2 = (a + dir * d * u).round()
		draw_rect(Rect2(tip - Vector2.ONE, Vector2(3.0, 3.0)), Color(PAL["gold"] as Color, fade))
		draw_rect(Rect2(tip, Vector2.ONE), Color(PAL["cream"] as Color, fade))


## A bell rung by the chain: a ring of pixels opening out, cream to gold.
func _ring(c: Vector2, u: float, red: bool) -> void:
	var r: float = roundf(4.0 + 14.0 * u)
	var a: float = (0.5 if red else 1.0) * (1.0 - u)
	for i: int in 16:
		var ang: float = TAU * float(i) / 16.0
		draw_rect(Rect2((c + Vector2(cos(ang), sin(ang) * 0.75) * r).round(), Vector2.ONE),
			Color(PAL["cream" if u < 0.4 else "gold"] as Color, a))
