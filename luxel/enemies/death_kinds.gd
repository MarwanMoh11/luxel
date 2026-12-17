class_name LxDeathKinds
extends RefCounted
## D10 DEATHS: what each demo foe leaves when it breaks (LxDeathFx plays them, LxDeathDraw draws them). A piece sits
## on the floor plane at `p` (world x, floor y) at height `h` above it; `v` slides it on the floor, `vh` throws it up,
## `g` pulls it down. Layer 0 = in the world under the night (the body's chunks), 1 = above the night (what the foe
## carried: the stolen light breaking out reads in the dark). Colours are palette names; fades step down the palette.
## Every kind: a creature's signature first, its body in chunks of its own frame, its shards after `break_s`.

## kind -> [seconds until the shards burst, its body breaks into chunks, a sound id]
const KINDS: Dictionary = {
	"warden": [0.34, true, "shield_shatter"],
	"owl": [0.30, true, ""],
	"snatcher": [0.28, true, "meteor_orb_shatter"],
	"thornhog": [0.34, true, ""],
	"lectern_eagle": [0.36, true, ""],
	"firedog": [0.40, true, "star_snuff"],
	"lamp_butler": [0.30, true, "meteor_orb_shatter"],
	"lamp_butler_hall": [0.30, true, "meteor_orb_shatter"],
	"tick_clock": [0.32, true, ""],
	"chandelet": [0.32, true, "star_snuff"],
	"footman": [0.55, false, ""],         # its own `break` frames (footman brain) are the body
	"wax_waltzer": [0.42, false, "star_snuff"], # melts: its own `melt` frames, then a pool
}


static func owns(kind: String) -> bool: return KINDS.has(kind)
static func break_s(kind: String) -> float: return float((KINDS.get(kind, [0.3]) as Array)[0])
static func breaks_body(kind: String) -> bool: return bool((KINDS.get(kind, [0.3, true]) as Array)[1])
static func sound(kind: String) -> String: return str((KINDS.get(kind, [0.3, true, ""]) as Array)[2])


static func pc(k: String, p: Vector2, h: float, v: Vector2, vh: float, life: float, col: String, s: float, lay: int = 1) -> Dictionary:
	return {"k": k, "p": p, "h": h, "v": v, "vh": vh, "g": 330.0, "b": 0.35, "life": life, "t": 0.0, "t0": 0.0,
		"c": col, "s": s, "lay": lay, "r": 0.0, "w": 0.0, "stick": false, "flut": 0.0, "ph": randf() * TAU,
		"rest": false, "fade": 0.72}


## One step of a piece; false = it is gone. New pieces (motes, smoke) go to `adds`.
static func step(p: Dictionary, dt: float, adds: Array[Dictionary]) -> bool:
	p["t"] = float(p["t"]) + dt
	var t: float = float(p["t"]) - float(p["t0"])
	if t < 0.0: return true
	if t >= float(p["life"]):
		if bool(p.get("crumble", false)): _crumble(p, adds)
		return false
	var flut: float = float(p["flut"])
	if not bool(p["rest"]):
		var h: float = float(p["h"])
		var vh: float = float(p["vh"]) - float(p["g"]) * dt
		if flut > 0.0: vh = maxf(vh, -flut) # pages and feathers fall at a drifting pace
		h += vh * dt
		var v: Vector2 = p["v"] as Vector2
		if flut > 0.0: v = v.lerp(Vector2.ZERO, minf(1.0, dt * 1.6))
		if bool(p.get("roll", false)) and float(p["g"]) == 0.0: # rolling on: slows to a stop
			v = v.lerp(Vector2.ZERO, minf(1.0, dt * 1.5))
			p["w"] = float(p["w"]) * (1.0 - minf(1.0, dt * 1.5))
			if v.length_squared() < 1.0: p["rest"] = true; p["w"] = 0.0
		p["p"] = (p["p"] as Vector2) + v * dt
		p["r"] = float(p["r"]) + float(p["w"]) * dt
		if h <= 0.0 and float(p["g"]) > 0.0:
			h = 0.0
			_land(p, vh, adds)
			vh = float(p["vh"])
		else:
			p["v"] = v
		p["h"] = h
		if not bool(p["rest"]): p["vh"] = vh
	# Emitters: smoke from a snuffed wick or a cooling pipe, sparks off hot coals.
	var ek: String = str(p.get("emit", ""))
	if not ek.is_empty() and t < float(p.get("emit_until", 0.0)):
		var et: float = float(p.get("emit_t", 0.0)) - dt
		if et <= 0.0:
			et = float(p.get("emit_dt", 0.2)) * randf_range(0.8, 1.25)
			var at: Vector2 = p["p"] as Vector2
			var m: Dictionary = pc(ek, at + Vector2(randf_range(-1.5, 1.5), 0.0), float(p["h"]) + float(p.get("emit_h", 2.0)),
				Vector2(randf_range(-4.0, 4.0), 0.0), randf_range(10.0, 18.0), randf_range(0.5, 0.8), str(p.get("emit_c", "stone")), 1.0, int(p["lay"]))
			m["g"] = -6.0; m["fade"] = 0.35
			adds.append(m)
		p["emit_t"] = et
	return true


static func _land(p: Dictionary, vh: float, adds: Array[Dictionary]) -> void:
	var ev: String = str(p.get("on_land", ""))
	if ev == "snuff" and bool(p.get("lit", false)):
		p["lit"] = false
		p["emit"] = "smoke"; p["emit_until"] = float(p["t"]) - float(p["t0"]) + 0.9; p["emit_dt"] = 0.16
	if ev == "dust" or ev == "snuff" or bool(p["stick"]):
		for k: int in 2:
			var m: Dictionary = pc("mote", (p["p"] as Vector2) + Vector2(randf_range(-2.0, 2.0), 0.0), 0.5, Vector2(randf_range(-10.0, 10.0), 0.0),
				randf_range(8.0, 16.0), 0.32, "stone" if int(p["lay"]) == 1 else "mauve", 1.0, int(p["lay"]))
			m["g"] = 30.0; m["fade"] = 0.3
			adds.append(m)
		p["on_land"] = "" if ev == "dust" else ev
	if bool(p["stick"]): # a hatpin stays where it pierced the floor
		p["rest"] = true; p["v"] = Vector2.ZERO; p["vh"] = 0.0; p["w"] = 0.0
		return
	var nb: float = -vh * float(p["b"])
	if nb < 14.0:
		p["rest"] = true; p["vh"] = 0.0; p["v"] = Vector2.ZERO
		if bool(p.get("roll", false)): p["rest"] = false; p["g"] = 0.0; p["v"] = (p["v0"] as Vector2) if p.has("v0") else Vector2.ZERO
		if float(p.get("lie", 999.0)) < 900.0: p["r"] = float(p["lie"])
		p["w"] = 0.0 if not bool(p.get("roll", false)) else float(p["w"])
	else:
		p["vh"] = nb
		p["v"] = (p["v"] as Vector2) * 0.55
		p["w"] = float(p["w"]) * -0.6


## A chunk of body crumbles into the dark: two motes of its night colours drifting up.
static func _crumble(p: Dictionary, adds: Array[Dictionary]) -> void:
	for k: int in 2:
		var m: Dictionary = pc("mote", (p["p"] as Vector2) + Vector2(randf_range(-2.0, 2.0), randf_range(-1.0, 1.0)), float(p["h"]) + 1.0,
			Vector2(randf_range(-6.0, 6.0), 0.0), randf_range(10.0, 20.0), randf_range(0.3, 0.45), "plum" if k == 0 else "mauve", 1.0, 1)
		m["g"] = -8.0; m["fade"] = 0.25
		adds.append(m)


# --- Recipes ---------------------------------------------------------------------------------------------------

static func build(kind: String, ctx: Dictionary, out: Array[Dictionary]) -> void:
	match kind:
		"warden": _frog(ctx, out)
		"owl": _owl(ctx, out)
		"snatcher": _thief(ctx, out)
		"thornhog": _hog(ctx, out)
		"lectern_eagle": _eagle(ctx, out)
		"firedog": _firedog(ctx, out)
		"lamp_butler", "lamp_butler_hall": _lamp_staff(ctx, out)
		"tick_clock": _clock(ctx, out)
		"chandelet": _chandelet(ctx, out)
		"footman": _footman(ctx, out)
		"wax_waltzer": _waltzer(ctx, out)


static func _h(ctx: Dictionary, y: float) -> float: return maxf(0.0, (ctx["g"] as Vector2).y - y)
static func _side(ctx: Dictionary) -> float:
	var d: Vector2 = ctx["dir"] as Vector2
	return 1.0 if d.x >= 0.0 else -1.0


## The stolen light escapes: a ring opening out of the body and a few motes rising (above the night).
static func _escape(ctx: Dictionary, out: Array[Dictionary], col: String, r: float, n: int) -> void:
	var c: Vector2 = ctx["c"] as Vector2
	var g: Vector2 = ctx["g"] as Vector2
	var ring: Dictionary = pc("ring", Vector2(c.x, g.y), _h(ctx, c.y), Vector2.ZERO, 0.0, 0.24, col, r)
	ring["g"] = 0.0; ring["s0"] = 3.0; ring["fade"] = 0.5
	out.append(ring)
	for i: int in n:
		var m: Dictionary = pc("mote", Vector2(c.x + randf_range(-5.0, 5.0), g.y), _h(ctx, c.y) + randf_range(-3.0, 3.0),
			Vector2(randf_range(-12.0, 12.0), 0.0), randf_range(26.0, 44.0), randf_range(0.45, 0.7), col if i % 2 == 0 else "cream", 1.0)
		m["g"] = -10.0; m["t0"] = 0.03 * float(i)
		out.append(m)


## The frog (the Doorman): his black umbrella folds shut and falls; the pillbox cap pops off; his throat ember escapes.
static func _frog(ctx: Dictionary, out: Array[Dictionary]) -> void:
	var c: Vector2 = ctx["c"] as Vector2
	var g: Vector2 = ctx["g"] as Vector2
	var s: float = _side(ctx)
	var u: Dictionary = pc("umbrella", Vector2(c.x - s * 6.0, g.y + 1.0), _h(ctx, c.y) + 8.0, Vector2(-s * 12.0, 2.0), 58.0, 1.8, "plum", 24.0)
	u["g"] = 200.0; u["r"] = -s * 0.15; u["w"] = -s * 2.2; u["lie"] = -s * 1.45; u["b"] = 0.25; u["on_land"] = "dust"; u["fold_s"] = 0.5; u["fade"] = 0.8
	out.append(u)
	var cap: Dictionary = pc("cap", Vector2(c.x + s * 3.0, g.y - 1.0), _h(ctx, c.y) + 9.0, Vector2(s * 20.0, -3.0), 92.0, 1.6, "wine", 7.0)
	cap["w"] = s * 9.0; cap["lie"] = s * 0.3; cap["on_land"] = "dust"
	out.append(cap)
	_escape(ctx, out, "apricot", 14.0, 4)


## The owl (the Watcher): its clay pipe drops, bounces and lies smoking, the ember dying; feathers drift down.
static func _owl(ctx: Dictionary, out: Array[Dictionary]) -> void:
	var c: Vector2 = ctx["c"] as Vector2
	var g: Vector2 = ctx["g"] as Vector2
	var s: float = _side(ctx)
	var pipe: Dictionary = pc("pipe", Vector2(c.x + s * 5.0, g.y + 2.0), _h(ctx, c.y) + 2.0, Vector2(s * 14.0, 4.0), 40.0, 1.8, "stone", 13.0)
	pipe["w"] = s * 7.0; pipe["lie"] = s * 0.15; pipe["b"] = 0.45; pipe["on_land"] = "dust"
	pipe["emit"] = "smoke"; pipe["emit_until"] = 1.4; pipe["emit_dt"] = 0.14; pipe["emit_c"] = "stone"
	out.append(pipe)
	_feathers(ctx, out, 12, ["cream", "rose", "stone"])


static func _feathers(ctx: Dictionary, out: Array[Dictionary], n: int, cols: Array) -> void:
	var c: Vector2 = ctx["c"] as Vector2
	var g: Vector2 = ctx["g"] as Vector2
	for i: int in n:
		var a: float = TAU * float(i) / float(n) + randf_range(-0.3, 0.3)
		var f: Dictionary = pc("feather", Vector2(c.x, g.y + randf_range(-2.0, 4.0)), _h(ctx, c.y) + randf_range(-4.0, 4.0),
			Vector2.from_angle(a) * randf_range(20.0, 36.0), randf_range(36.0, 62.0), randf_range(1.4, 1.75), str(cols[i % cols.size()]), 7.0)
		f["flut"] = 8.0; f["g"] = 120.0; f["w"] = randf_range(-3.0, 3.0)
		out.append(f)


## The thief (the Collector): the lamp glass it wears shatters, the stolen gold light escapes; a few feathers.
static func _thief(ctx: Dictionary, out: Array[Dictionary]) -> void:
	_glass(ctx, out, (ctx["c"] as Vector2) + Vector2(0.0, -3.0), 10, 0.55)
	_panes(ctx, out, (ctx["c"] as Vector2) + Vector2(0.0, -3.0))
	_escape(ctx, out, "gold", 20.0, 6)
	_feathers(ctx, out, 4, ["sky", "blue", "mauve"])


static func _glass(ctx: Dictionary, out: Array[Dictionary], at: Vector2, n: int, power: float) -> void:
	var g: Vector2 = ctx["g"] as Vector2
	var rot: float = randf() * TAU
	for i: int in n:
		var a: float = rot + TAU * float(i) / float(n) + randf_range(-0.2, 0.2)
		var sh: Dictionary = pc("glass", Vector2(at.x, g.y + randf_range(-1.0, 2.0)), _h(ctx, at.y), Vector2.from_angle(a) * randf_range(46.0, 92.0) * power,
			randf_range(40.0, 80.0), randf_range(1.15, 1.5), ["ice", "cream", "sky"][i % 3], randf_range(3.0, 5.0))
		sh["w"] = randf_range(-14.0, 14.0); sh["b"] = 0.3; sh["glint"] = i % 2 == 0
		out.append(sh)


## Two big curved panes of the stolen lamp glass: they crack apart, drop short and lie glinting.
static func _panes(ctx: Dictionary, out: Array[Dictionary], at: Vector2) -> void:
	var g: Vector2 = ctx["g"] as Vector2
	for i: int in 2:
		var sd: float = -1.0 if i == 0 else 1.0
		var pn: Dictionary = pc("glass", Vector2(at.x + sd * 2.0, g.y + 1.0), _h(ctx, at.y), Vector2(sd * randf_range(14.0, 22.0), randf_range(-2.0, 4.0)),
			randf_range(50.0, 70.0), 1.55, "ice", 7.0)
		pn["w"] = sd * 6.0; pn["b"] = 0.3; pn["glint"] = true; pn["r"] = -PI * 0.5 + sd * 0.4
		out.append(pn)


## The hog (the Pincushion): its hatpins scatter and stick in the floor all round; the thimble snout rolls off.
static func _hog(ctx: Dictionary, out: Array[Dictionary]) -> void:
	var c: Vector2 = ctx["c"] as Vector2
	var g: Vector2 = ctx["g"] as Vector2
	var heads: Array = ["rose", "gold", "cream", "coral"]
	var n: int = 9
	var rot: float = randf() * TAU
	for i: int in n:
		var a: float = rot + TAU * float(i) / float(n) + randf_range(-0.18, 0.18)
		var pin: Dictionary = pc("pin", Vector2(c.x, g.y + randf_range(-1.0, 2.0)), _h(ctx, c.y) + randf_range(0.0, 5.0),
			Vector2.from_angle(a) * randf_range(34.0, 64.0), randf_range(70.0, 120.0), randf_range(1.5, 1.8), str(heads[i % 4]), 9.0)
		pin["r"] = a; pin["w"] = randf_range(9.0, 15.0) * (1.0 if i % 2 == 0 else -1.0); pin["stick"] = true; pin["g"] = 380.0
		out.append(pin)
	var th: Dictionary = pc("thimble", Vector2(c.x + _side(ctx) * 8.0, g.y), _h(ctx, c.y) - 2.0, Vector2(_side(ctx) * 30.0, 3.0), 44.0, 1.3, "stone", 3.0)
	th["roll"] = true; th["v0"] = Vector2(_side(ctx) * 14.0, 1.0); th["w"] = _side(ctx) * 8.0
	out.append(th)


## The eagle (the Sermon Bird): the book on its back flies open, pages flutter down and lie, the cover falls shut.
static func _eagle(ctx: Dictionary, out: Array[Dictionary]) -> void:
	var c: Vector2 = ctx["c"] as Vector2
	var g: Vector2 = ctx["g"] as Vector2
	var s: float = _side(ctx)
	var book: Dictionary = pc("book", Vector2(c.x - s * 3.0, g.y + 2.0), _h(ctx, c.y) + 6.0, Vector2(-s * 12.0, 3.0), 62.0, 1.7, "wine", 7.0)
	book["w"] = -s * 6.0; book["lie"] = 0.0; book["on_land"] = "dust"
	out.append(book)
	for i: int in 8:
		var a: float = -PI * 0.5 + randf_range(-1.3, 1.3)
		var pg: Dictionary = pc("page", Vector2(c.x + randf_range(-3.0, 3.0), g.y + randf_range(-3.0, 6.0)), _h(ctx, c.y) + 6.0,
			Vector2(cos(a) * randf_range(24.0, 44.0), randf_range(-6.0, 10.0)), randf_range(50.0, 82.0), randf_range(1.3, 1.7), "cream", 4.0)
		pg["flut"] = 10.0 + randf() * 4.0; pg["g"] = 140.0; pg["w"] = randf_range(-2.5, 2.5); pg["t0"] = 0.03 * float(i)
		out.append(pg)
	_feathers(ctx, out, 3, ["plum", "mauve"])


## The firedog (the Grate Hound): the grate of its ribs falls in, its fire drops into a heap of coals that cool,
## gold -> apricot -> coral -> wine -> dark, throwing sparks; the poker tail clanks down.
static func _firedog(ctx: Dictionary, out: Array[Dictionary]) -> void:
	var c: Vector2 = ctx["c"] as Vector2
	var g: Vector2 = ctx["g"] as Vector2
	var hot: bool = bool(ctx["hot"])
	for i: int in 5:
		var bar: Dictionary = pc("bar", Vector2(c.x + randf_range(-6.0, 6.0), g.y + randf_range(-2.0, 2.0)), _h(ctx, c.y) + randf_range(-2.0, 3.0),
			Vector2(randf_range(-22.0, 22.0), randf_range(-4.0, 6.0)), randf_range(20.0, 50.0), 1.6, "dusk", 7.0)
		bar["r"] = randf_range(-0.6, 0.6) + PI * 0.5; bar["w"] = randf_range(-6.0, 6.0); bar["lie"] = randf_range(-0.5, 0.5); bar["b"] = 0.4
		out.append(bar)
	for i: int in 13:
		var co: Dictionary = pc("coal", Vector2(c.x + randf_range(-4.0, 4.0), g.y + randf_range(-1.0, 3.0)), _h(ctx, c.y) + randf_range(-2.0, 2.0),
			Vector2(randf_range(-26.0, 26.0), randf_range(-5.0, 7.0)), randf_range(10.0, 46.0), randf_range(1.4, 1.7), "gold", 2.0 + float(i % 3 == 0))
		co["heat"] = 0.0 if hot else 0.4; co["b"] = 0.25; co["fade"] = 0.85; co["t0"] = 0.02 * float(i)
		if i % 4 == 0: co["emit"] = "mote"; co["emit_until"] = 1.4; co["emit_dt"] = 0.26; co["emit_c"] = "apricot"; co["emit_h"] = 1.0
		out.append(co)
	var s: float = _side(ctx)
	var pk: Dictionary = pc("bar", Vector2(c.x - s * 10.0, g.y + 1.0), _h(ctx, c.y) + 4.0, Vector2(-s * 18.0, 2.0), 40.0, 1.6, "stone", 9.0)
	pk["r"] = -s * 0.9; pk["w"] = -s * 5.0; pk["lie"] = -s * 0.1; pk["on_land"] = "dust"
	out.append(pk)
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if dl != null and is_instance_valid(dl) and hot:
		dl.add_burst_light(g, 26.0, 0.7 * (0.6 if LxHudFx.flash_reduced() else 1.0), 1.9) # the heap's glow


## The Lamp Staff: the glass of its lamp-head shatters, the flame flares and goes out (smoke), the dark lamp drops.
static func _lamp_staff(ctx: Dictionary, out: Array[Dictionary]) -> void:
	var rec: Dictionary = ctx["rec"] as Dictionary
	var g: Vector2 = ctx["g"] as Vector2
	var c: Vector2 = ctx["c"] as Vector2
	var head: Vector2 = Vector2(c.x, float(rec.get("top", c.y - 10.0)) + 5.0)
	_glass(ctx, out, head, 10, 0.85)
	var fl: Dictionary = pc("flame", Vector2(head.x, g.y), _h(ctx, head.y), Vector2.ZERO, 0.0, 0.42, "gold", 7.0)
	fl["g"] = 0.0
	out.append(fl)
	var smoke: Dictionary = pc("wisp", Vector2(head.x, g.y), _h(ctx, head.y) + 2.0, Vector2.ZERO, 0.0, 1.4, "stone", 1.0)
	smoke["g"] = 0.0; smoke["t0"] = 0.18; smoke["emit"] = "smoke"; smoke["emit_until"] = 1.1; smoke["emit_dt"] = 0.12
	out.append(smoke)
	var s: float = _side(ctx)
	var lamp: Dictionary = pc("lampcap", Vector2(head.x, g.y + 2.0), _h(ctx, head.y), Vector2(s * 12.0, 3.0), 40.0, 1.8, "plum", 9.0)
	lamp["w"] = s * 5.0; lamp["lie"] = s * 1.4; lamp["on_land"] = "dust"; lamp["t0"] = 0.08
	out.append(lamp)


## The Mantel Valet (tick clock): its gears roll away, the spring pops up, the key spins off, the face lands face up
## with its hands still turning.
static func _clock(ctx: Dictionary, out: Array[Dictionary]) -> void:
	var c: Vector2 = ctx["c"] as Vector2
	var g: Vector2 = ctx["g"] as Vector2
	for i: int in 3:
		var a: float = randf_range(-0.5, 0.5) + (PI if i == 1 else 0.0) + (PI * 0.5 if i == 2 else 0.0)
		var ge: Dictionary = pc("gear", Vector2(c.x, g.y + 1.0), _h(ctx, c.y), Vector2.from_angle(a) * randf_range(20.0, 34.0), randf_range(40.0, 70.0),
			randf_range(1.5, 1.8), ["gold", "apricot", "stone"][i], 3.0 if i < 2 else 2.0)
		ge["w"] = randf_range(8.0, 14.0); ge["roll"] = true; ge["v0"] = Vector2.from_angle(a) * 16.0; ge["b"] = 0.3
		out.append(ge)
	var sp: Dictionary = pc("spring", Vector2(c.x, g.y), _h(ctx, c.y), Vector2(randf_range(-10.0, 10.0), 2.0), 120.0, 1.4, "stone", 7.0)
	sp["w"] = randf_range(-6.0, 6.0); sp["lie"] = 1.3; sp["on_land"] = "dust"
	out.append(sp)
	var s: float = _side(ctx)
	var key: Dictionary = pc("key", Vector2(c.x - s * 6.0, g.y), _h(ctx, c.y), Vector2(-s * 34.0, -2.0), 70.0, 1.5, "gold", 5.0)
	key["w"] = -s * 16.0; key["lie"] = 0.0; key["on_land"] = "dust"
	out.append(key)
	var face: Dictionary = pc("face", Vector2(c.x + s * 3.0, g.y + 3.0), _h(ctx, c.y), Vector2(s * 10.0, 5.0), 56.0, 1.7, "cream", 4.0)
	face["on_land"] = "dust"
	out.append(face)


## The chandelet: its candles fly off its knees and snuff out where they land; its iron legs splay and clatter.
static func _chandelet(ctx: Dictionary, out: Array[Dictionary]) -> void:
	var c: Vector2 = ctx["c"] as Vector2
	var g: Vector2 = ctx["g"] as Vector2
	for i: int in 3:
		var a: float = -PI * 0.5 + (float(i) - 1.0) * 0.9 + randf_range(-0.2, 0.2)
		var ca: Dictionary = pc("candle", Vector2(c.x + (float(i) - 1.0) * 5.0, g.y + randf_range(-1.0, 2.0)), _h(ctx, c.y) + 2.0,
			Vector2(cos(a) * 30.0, randf_range(-3.0, 5.0)), randf_range(70.0, 100.0), 1.8, "cream", 6.0)
		ca["lit"] = true; ca["on_land"] = "snuff"; ca["w"] = randf_range(-7.0, 7.0); ca["lie"] = PI * 0.5 * (1.0 if i % 2 == 0 else -1.0)
		out.append(ca)
	for i: int in 6:
		var a2: float = TAU * float(i) / 6.0 + randf_range(-0.2, 0.2)
		var lg: Dictionary = pc("bar", Vector2(c.x, g.y + randf_range(-1.0, 1.0)), _h(ctx, c.y) - 2.0, Vector2.from_angle(a2) * randf_range(18.0, 30.0),
			randf_range(24.0, 44.0), 1.6, "dusk", 9.0)
		lg["r"] = a2; lg["w"] = randf_range(-4.0, 4.0); lg["lie"] = a2; lg["b"] = 0.4; lg["edge"] = "gold" if i % 2 == 0 else "stone"; lg["lit"] = "mauve"
		out.append(lg)
	_glass(ctx, out, c + Vector2(0.0, -2.0), 4, 0.5) # its drops of crystal
	for i: int in 4: # wax drops thrown off the candles
		var wx: Dictionary = pc("mote", Vector2(c.x + randf_range(-6.0, 6.0), g.y), _h(ctx, c.y) + 3.0, Vector2(randf_range(-24.0, 24.0), randf_range(-3.0, 5.0)),
			randf_range(50.0, 80.0), 1.4, "cream", 2.0)
		wx["b"] = 0.0
		out.append(wx)


## The tin footman: its own `break` frames come apart (footman brain); the wind-up key springs out of its back and
## spins away, tin plates clatter.
static func _footman(ctx: Dictionary, out: Array[Dictionary]) -> void:
	var c: Vector2 = ctx["c"] as Vector2
	var g: Vector2 = ctx["g"] as Vector2
	var s: float = _side(ctx)
	var e: LxEnemyBrain = ctx["e"] as LxEnemyBrain
	var sh: Variant = e.get("_sprite_sheet")
	if sh is LxSpriteSheet and (sh as LxSpriteSheet).animations.has("break"): # its own break frames, above the night
		var an: Dictionary = pc("anim", g, 0.0, Vector2.ZERO, 0.0, 0.82, "stone", 1.0)
		an["g"] = 0.0; an["sheet"] = sh; an["anim"] = "break"; an["face"] = Vector2.from_angle(e.facing)
		out.append(an)
	var key: Dictionary = pc("key", Vector2(c.x - s * 4.0, g.y), _h(ctx, c.y) + 3.0, Vector2(-s * 26.0, -3.0), 96.0, 1.8, "gold", 8.0)
	key["w"] = -s * 18.0; key["lie"] = 0.0; key["on_land"] = "dust"
	out.append(key)
	var hat: Dictionary = pc("hat", Vector2(c.x + s * 3.0, g.y), _h(ctx, c.y) + 10.0, Vector2(s * 20.0, -2.0), 100.0, 1.8, "dusk", 6.0)
	hat["lie"] = s * 1.2; hat["on_land"] = "dust"; hat["t0"] = 0.08
	out.append(hat)
	for i: int in 2: # its tin arms
		var sd: float = -1.0 if i == 0 else 1.0
		var arm: Dictionary = pc("bar", Vector2(c.x + sd * 3.0, g.y + 1.0), _h(ctx, c.y), Vector2(sd * randf_range(24.0, 34.0), randf_range(-2.0, 5.0)),
			randf_range(50.0, 80.0), 1.7, "stone", 7.0)
		arm["r"] = PI * 0.5; arm["w"] = sd * 8.0; arm["lie"] = sd * 0.3; arm["edge"] = "cream"; arm["lit"] = "ice"; arm["t0"] = 0.1
		out.append(arm)
	var pl: Dictionary = pc("plate", Vector2(c.x, g.y + 1.0), _h(ctx, c.y) - 2.0, Vector2(randf_range(-10.0, 10.0), 6.0), 60.0, 1.7, "stone", 5.0)
	pl["w"] = 6.0; pl["lie"] = 0.0; pl["t0"] = 0.12 # its breastplate
	out.append(pl)
	var sp: Dictionary = pc("spring", Vector2(c.x, g.y), _h(ctx, c.y) + 2.0, Vector2(s * 8.0, 1.0), 110.0, 1.6, "stone", 9.0)
	sp["t0"] = 0.12; sp["w"] = s * 6.0; sp["lie"] = 1.3
	out.append(sp)


## The wax waltzer: its own `melt` frames sink into a pool of wax that spreads and sets; its two flames snuff.
static func _waltzer(ctx: Dictionary, out: Array[Dictionary]) -> void:
	var e: LxEnemyBrain = ctx["e"] as LxEnemyBrain
	var g: Vector2 = ctx["g"] as Vector2
	var c: Vector2 = ctx["c"] as Vector2
	var sh: Variant = e.get("_sprite_sheet")
	if sh is LxSpriteSheet and (sh as LxSpriteSheet).animations.has("melt"):
		var an: Dictionary = pc("anim", g, 0.0, Vector2.ZERO, 0.0, 0.62, "cream", 1.0)
		an["g"] = 0.0; an["sheet"] = sh; an["anim"] = "melt"; an["face"] = Vector2.from_angle(e.facing)
		out.append(an)
	var pool: Dictionary = pc("puddle", g + Vector2(0.0, 1.0), 0.0, Vector2.ZERO, 0.0, 1.6, "rose", 11.0)
	pool["g"] = 0.0; pool["t0"] = 0.18; pool["fade"] = 0.6
	out.append(pool)
	for i: int in 2:
		var fl: Dictionary = pc("candle", Vector2(c.x + (-4.0 if i == 0 else 4.0), g.y + 1.0), _h(ctx, c.y) + 6.0,
			Vector2((-12.0 if i == 0 else 12.0), 2.0), 50.0, 1.5, "cream", 3.0)
		fl["lit"] = true; fl["on_land"] = "snuff"; fl["w"] = (-6.0 if i == 0 else 6.0); fl["lie"] = PI * 0.5 * (-1.0 if i == 0 else 1.0)
		out.append(fl)
