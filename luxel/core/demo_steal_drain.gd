extends Node2D
## D11 KEEPREAD, the finale's steal (blind round 7, K2 #1: "reads like a glitchy death fade": the room dimmed evenly
## while a dark sprite faded near the top). The scene's beats and timings are demo_steal.gd's; this only makes the
## theft visible, above its last-light dark (layer 9, world space):
##   - every light he takes flies INTO him: Wick's own glow is pulled off him in three streaks as the bell shuts, and
##     each lamp, as it dies, sends its light down the room into his bell mouth, gold turning apricot, rose, then wine
##     as it goes in, with a small flare at the mouth on each arrival: the room goes dark because he drank it;
##   - the ember: the stolen light beating in his bell is drawn as a hot core, rose on wine, fading out;
##   - his eye alone: one coral slit with a cream glint where his eye is, the room black (no faded body).
## Drawing only (no timer, stage or lamp is touched): hunt_check's stage order and lamp counts are the scene's.

const PAL: Dictionary = LxPalette.PAL
const FLY_S: float = 0.48 ## a lamp's light takes this long to reach his mouth
const TAIL: int = 7

var steal: Node = null
var _seen: Array = [] # [lamp, pos, sent]
var _streaks: Array = [] # {from, t, delay}
var _flares: Array = [] # mouth flare ages
var _wick_sent: bool = false
var _gulp_seen: bool = false


func setup(s: Node) -> Node:
	steal = s
	process_mode = Node.PROCESS_MODE_ALWAYS
	return self


static func col(key: String, a: float = 1.0) -> Color: return Color(PAL[key] as Color, a)


func _process(dt: float) -> void:
	if steal == null or not is_instance_valid(steal):
		queue_free()
		return
	var stage: String = str(steal.get("stage"))
	if stage == "lamps" and not _gulp_seen:
		_gulp_seen = true
		for it: Variant in (steal.get("_lamps") as Array):
			if it is Node2D and is_instance_valid(it):
				_seen.append([it, (it as Node2D).global_position + Vector2(0.0, -10.0), false])
	if _gulp_seen and not _wick_sent:
		_wick_sent = true
		var w: Node = Lx.player
		if w is Node2D and is_instance_valid(w):
			for i: int in range(3):
				_streaks.append({"from": (w as Node2D).global_position + Vector2(float(i - 1) * 4.0, -10.0), "t": 0.0, "delay": 0.07 * float(i)})
	for e: Array in _seen:
		if bool(e[2]):
			continue
		var it: Variant = e[0]
		if not (it is Object) or not is_instance_valid(it) or not bool((it as Object).get("lit")):
			e[2] = true
			for j: int in range(3): # a stream, not a dot: three lights leave the dying lamp one after another
				_streaks.append({"from": (e[1] as Vector2) + Vector2(float(j - 1) * 3.0, 0.0), "t": 0.0, "delay": 0.06 * float(j)})
	var keep: Array = []
	for s: Dictionary in _streaks:
		s["t"] = float(s["t"]) + dt
		if float(s["t"]) - float(s["delay"]) >= FLY_S:
			_flares.append(0.0)
		else:
			keep.append(s)
	_streaks = keep
	var fl: Array = []
	for a: Variant in _flares:
		if float(a) + dt < 0.3:
			fl.append(float(a) + dt)
	_flares = fl
	queue_redraw()


func _mouth() -> Vector2:
	return steal.call("orb_point") as Vector2


func _draw() -> void:
	if steal == null or not is_instance_valid(steal):
		return
	var stage: String = str(steal.get("stage"))
	var m: Vector2 = _mouth().round()
	for s: Dictionary in _streaks:
		var u: float = (float(s["t"]) - float(s["delay"])) / FLY_S
		if u > 0.0:
			_streak(s["from"] as Vector2, m, u)
	for a: Variant in _flares:
		var f: float = float(a) / 0.3
		var r: float = roundf(lerpf(3.0, 9.0, f))
		draw_arc(m + Vector2(0.5, 0.5), r, 0.0, TAU, 16, col("rose", 1.0 - f), 1.0)
		draw_rect(Rect2(m - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), col("cream", 1.0 - f))
	if stage == "ember":
		var pw: float = float(steal.get("_pow"))
		if pw > 0.02:
			var beat: float = maxf(0.0, sin(float(steal.get("t")) * 9.0))
			var rr: float = roundf(4.0 + 10.0 * fmod(float(steal.get("t")) * 9.0 / TAU, 1.0)) # a ring off each beat
			draw_arc(m + Vector2(0.5, 0.5), rr, 0.0, TAU, 20, col("wine", pw * (1.0 - rr / 15.0)), 1.0)
			var hr: float = 2.0 + roundf(2.0 * beat)
			draw_rect(Rect2(m - Vector2(hr + 1.0, hr + 1.0), Vector2(hr * 2.0 + 2.0, hr * 2.0 + 2.0)), col("wine", 0.8 * pw))
			draw_rect(Rect2(m - Vector2(hr, hr), Vector2(hr * 2.0, hr * 2.0)), col("rose", pw))
			draw_rect(Rect2(m - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), col("apricot", pw))
	if stage == "eye":
		var k: Variant = steal.get("keeper")
		var fx: float = 1.0
		if k is Node2D and is_instance_valid(k):
			fx = -1.0 if cos(float((k as Object).get("facing"))) < 0.0 else 1.0
		var e: Vector2 = (m + Vector2(fx * 6.0, -4.0)).round()
		draw_rect(Rect2(e + Vector2(-6.0, -2.0), Vector2(13.0, 5.0)), col("void"))
		draw_rect(Rect2(e + Vector2(-5.0, -1.0), Vector2(11.0, 3.0)), col("wine"))
		draw_rect(Rect2(e + Vector2(-4.0, 0.0), Vector2(9.0, 1.0)), col("coral"))
		draw_rect(Rect2(e + Vector2(-1.0, -1.0), Vector2(3.0, 3.0)), col("coral"))
		draw_rect(Rect2(e, Vector2(1.0, 1.0)), col("cream"))


## One stolen light in flight: a bright head and a short tail on a curve that dips toward him, its colour going from
## Wick's gold to the Keeper's wine as it nears the mouth.
func _streak(a: Vector2, b: Vector2, u: float) -> void:
	var mid: Vector2 = a.lerp(b, 0.5) + Vector2(0.0, -minf(40.0, a.distance_to(b) * 0.25))
	for i: int in range(TAIL, -1, -1):
		var uu: float = clampf(u - float(i) * 0.035, 0.0, 1.0)
		if uu <= 0.0:
			continue
		var e: float = uu * uu * (3.0 - 2.0 * uu)
		var p: Vector2 = a.lerp(mid, e).lerp(mid.lerp(b, e), e).round()
		var key: String = "gold" if e < 0.45 else ("apricot" if e < 0.7 else ("rose" if e < 0.9 else "wine"))
		var sz: float = 4.0 if i == 0 else (3.0 if i < 2 else 2.0)
		if i == 0:
			draw_rect(Rect2(p - Vector2(sz * 0.5 + 1.0, sz * 0.5 + 1.0).floor(), Vector2(sz + 2.0, sz + 2.0)), col("void", 0.7))
		draw_rect(Rect2(p - Vector2(sz * 0.5, sz * 0.5).floor(), Vector2(sz, sz)), col("cream" if (i == 0 and e < 0.6) else key, 1.0 - float(i) / float(TAIL + 2)))
