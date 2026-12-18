class_name LxSkyHazards
extends RefCounted
## Every hazard of the finale Keeper (LxSkyKeeper) in one place, so every hit has a drawn tell first and the fairness
## log can prove it. A hazard is a Dictionary:
##   ring  {c, r, v, band, gaps: Array[Vector2(angle, half)], age, max_r, dmg, hit}   a toll ring with gaps
##   disc  {c, r, warn, t, dmg, follow, lock, hit, done, src}   a marked circle that strikes when t reaches warn
##   sheet {axis, at, v, warn, t, dmg, hit, rect}               the snuff wave: a dark front sweeping the arena
##   cone  {c, ang, half, r, warn, t, dmg, hit}                  the chomp: a wedge in front of the maw
## Danger only after its tell (ring: RING_ARM s old; disc/sheet/cone: once t >= warn). LxSkyKeeper.deal() logs it.

const RING_ARM: float = 0.30 # a ring is harmless while it forms (drawn faint): never an instant hit on spawn
const WICK_R: float = 4.0
const SAFE_POOL_R: float = 40.0 # inside the thrown or hung lantern's pool the snuff wave passes over Wick

var list: Array[Dictionary] = []


func clear() -> void:
	list.clear()


func ring(c: Vector2, v: float, gaps: Array[Vector2], dmg: float = 1.0, max_r: float = 260.0, r0: float = 16.0) -> Dictionary:
	var h: Dictionary = {"kind": "ring", "c": c, "r": r0, "v": v, "band": 6.0, "gaps": gaps, "age": 0.0, "max_r": max_r, "dmg": dmg, "hit": false}
	list.append(h)
	return h


func disc(c: Vector2, r: float, warn: float, dmg: float, src: String, follow: bool = false, lock: float = 0.0) -> Dictionary:
	var h: Dictionary = {"kind": "disc", "c": c, "r": r, "warn": warn, "t": 0.0, "dmg": dmg, "follow": follow, "lock": lock, "hit": false, "done": false, "src": src, "flash": 0.0}
	list.append(h)
	return h


func sheet(axis: Vector2, start: float, v: float, warn: float, rect: Rect2, dmg: float = 1.0) -> Dictionary:
	var h: Dictionary = {"kind": "sheet", "axis": axis, "at": start, "v": v, "warn": warn, "t": 0.0, "dmg": dmg, "hit": false, "rect": rect}
	list.append(h)
	return h


func cone(c: Vector2, ang: float, half: float, r: float, warn: float, dmg: float) -> Dictionary:
	var h: Dictionary = {"kind": "cone", "c": c, "ang": ang, "half": half, "r": r, "warn": warn, "t": 0.0, "dmg": dmg, "hit": false, "flash": 0.0}
	list.append(h)
	return h


## Advance every hazard; returns the strikes that touched Wick this tick ([{h, from}]). `wp` = Wick's feet, `safe`
## = the lantern pool centre (INF = none) for the snuff wave, `wick_pos_live` lets a following disc track him.
func step(dt: float, wp: Vector2, safe: Vector2, k: Node2D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(list.size() - 1, -1, -1):
		var h: Dictionary = list[i]
		match str(h["kind"]):
			"ring":
				h["age"] = float(h["age"]) + dt
				h["r"] = float(h["r"]) + float(h["v"]) * dt
				if float(h["r"]) > float(h["max_r"]):
					list.remove_at(i)
					continue
				if not bool(h["hit"]) and float(h["age"]) >= RING_ARM and _in_ring(h, wp):
					h["hit"] = true
					out.append({"h": h, "from": h["c"]})
			"disc":
				h["t"] = float(h["t"]) + dt
				if bool(h["follow"]) and float(h["t"]) < float(h["warn"]) - float(h["lock"]):
					h["c"] = (h["c"] as Vector2).move_toward(wp, 90.0 * dt)
				if not bool(h["done"]) and float(h["t"]) >= float(h["warn"]):
					h["done"] = true
					h["flash"] = 0.28
					if (h["c"] as Vector2).distance_to(wp) <= float(h["r"]) + WICK_R:
						h["hit"] = true
						out.append({"h": h, "from": h["c"]})
				if bool(h["done"]):
					h["flash"] = float(h["flash"]) - dt
					if float(h["flash"]) <= 0.0:
						list.remove_at(i)
			"sheet":
				h["t"] = float(h["t"]) + dt
				if float(h["t"]) < float(h["warn"]):
					continue
				var prev: float = float(h["at"])
				h["at"] = prev + float(h["v"]) * dt
				var ax: Vector2 = h["axis"] as Vector2
				var w_at: float = wp.dot(ax)
				var dist := float(h["at"]) - w_at
				var crossed := float(h.get("prev_dist", prev - w_at)) * dist <= 0.0
				h["prev_dist"] = dist
				var sheltered: bool = safe.is_finite() and safe.distance_to(wp) <= SAFE_POOL_R
				if crossed and not bool(h["hit"]) and not sheltered:
					h["hit"] = true
					out.append({"h": h, "from": wp - ax * 12.0})
				var r: Rect2 = h["rect"] as Rect2
				# The axis already includes the direction. A westbound sheet ends at -left.
				var far := maxf(r.position.dot(ax), r.end.dot(ax)) + 30.0
				if float(h["at"]) > far:
					list.remove_at(i)
			"cone":
				h["t"] = float(h["t"]) + dt
				if float(h["t"]) >= float(h["warn"]) and float(h["flash"]) <= 0.0 and not bool(h.get("fired", false)):
					h["fired"] = true
					h["flash"] = 0.22
					var to: Vector2 = wp - (h["c"] as Vector2)
					if to.length() <= float(h["r"]) + WICK_R and absf(angle_difference(float(h["ang"]), to.angle())) <= float(h["half"]):
						h["hit"] = true
						out.append({"h": h, "from": h["c"]})
				if bool(h.get("fired", false)):
					h["flash"] = float(h["flash"]) - dt
					if float(h["flash"]) <= 0.0:
						list.remove_at(i)
	return out


func _in_ring(h: Dictionary, wp: Vector2) -> bool:
	var c: Vector2 = h["c"] as Vector2
	var d: float = wp.distance_to(c)
	if absf(d - float(h["r"])) > float(h["band"]) * 0.5 + WICK_R:
		return false
	var a: float = (wp - c).angle()
	for g: Vector2 in (h["gaps"] as Array):
		if absf(angle_difference(g.x, a)) <= g.y:
			return false
	return true


## FINALE3: anything still being told or freshly struck? Rings older than `ring_age` that are rolling away don't count,
## so on the ground he can start his next tell while his last rings roll off the floor (each one still fully warned).
func busy_fresh(ring_age: float = 0.9) -> bool:
	for h: Dictionary in list:
		if str(h["kind"]) != "ring" or float(h["age"]) < ring_age:
			return true
	return false


## Is any hazard still live (a move waits for its last ring before it recovers)?
func busy(kind: String = "") -> bool:
	for h: Dictionary in list:
		if kind.is_empty() or str(h["kind"]) == kind:
			return true
	return false


# ---- drawing (world space, on the keeper's overlay node) --------------------------------------------------

static func col(key: String, a: float = 1.0) -> Color:
	var c: Color = LxPalette.color(key)
	c.a = a
	return c


func draw(ci: CanvasItem, o: Vector2, clk: float, fred: bool) -> void:
	for h: Dictionary in list:
		match str(h["kind"]):
			"ring": _draw_ring(ci, h, o)
			"disc": _draw_disc(ci, h, o, clk, fred)
			"sheet": _draw_sheet(ci, h, o, clk, fred)
			"cone": _draw_cone(ci, h, o, fred)


## A toll ring: a 2 px wine band (rose edge once armed), its gaps left open, gold ticks at each gap's ends.
func _draw_ring(ci: CanvasItem, h: Dictionary, o: Vector2) -> void:
	var c: Vector2 = (h["c"] as Vector2) + o
	var r: float = roundf(float(h["r"]))
	var armed: bool = float(h["age"]) >= RING_ARM
	var n := clampi(ceili(TAU * r / 2.7), 30, 620)
	var rim := col("rose" if armed else "wine", 1.0 if armed else 0.8)
	var shadow := col("wine", 0.85 if armed else 0.5)
	var tar: bool = h.get("look", "") == "tar" # FINALE3: his dark essence's droplets (rose-edged: still a danger)
	if tar:
		shadow = col("void", 0.95 if armed else 0.6)
	var step: float = TAU / float(n)
	for i: int in n:
		var a: float = float(i) * step
		var open: bool = false
		for g: Vector2 in (h["gaps"] as Array):
			if absf(angle_difference(g.x, a)) <= g.y:
				open = true
				break
		if open:
			continue
		var p := (c + Vector2.from_angle(a) * r).round()
		ci.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), shadow)
		ci.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), rim)
	for g: Vector2 in (h["gaps"] as Array):
		for s: float in [-1.0, 1.0]:
			var e: Vector2 = (c + Vector2.from_angle(g.x + s * g.y) * r).round()
			ci.draw_rect(Rect2(e - Vector2(1.0, 2.0), Vector2(2.0, 4.0)), col("gold", 0.9))


func _draw_disc(ci: CanvasItem, h: Dictionary, o: Vector2, clk: float, fred: bool) -> void:
	var c: Vector2 = ((h["c"] as Vector2) + o).round()
	var r: float = float(h["r"])
	if bool(h["done"]):
		var f: float = clampf(float(h["flash"]) / 0.28, 0.0, 1.0)
		LxSkyDraw.dither_disc(ci, c, r, col("cream" if not fred else "apricot", 0.55 * f))
		LxSkyDraw.ring_px(ci, c, r + (1.0 - f) * 10.0, col("gold", f))
		return
	var u: float = clampf(float(h["t"]) / maxf(0.01, float(h["warn"])), 0.0, 1.0)
	var locked := float(h["t"]) >= float(h["warn"]) - maxf(0.32, float(h["lock"]))
	LxSkyDraw.oval(ci, c, r, r, col("void", 0.52))
	if h.src == "dive":
		var eye := c + Vector2(0, roundf(sin(clk * 4.0) * 3.0))
		LxSkyDraw.oval(ci, eye, 8, 3, col("coral"))
		LxSkyDraw.oval(ci, eye, 2, 3, col("night"))
	LxSkyDraw.dither_disc(ci, c, r * (0.35 + 0.65 * u), col("wine", 0.35 + 0.3 * u))
	var edge: String = "cream" if locked else "rose"
	LxSkyDraw.ring_px(ci, c, r, col(edge, 0.95))
	LxSkyDraw.ring_px(ci, c, r * u, col("rose", 0.6))


func _draw_sheet(ci: CanvasItem, h: Dictionary, o: Vector2, clk: float, fred: bool) -> void:
	var ax: Vector2 = h["axis"] as Vector2
	var r: Rect2 = (h["rect"] as Rect2)
	var perp := Vector2(-ax.y, ax.x)
	var at: float = float(h["at"])
	var mid: Vector2 = r.get_center()
	var span: float = maxf(r.size.x, r.size.y) + 40.0
	var front: Vector2 = mid + ax * (at - mid.dot(ax))
	var warmup: bool = float(h["t"]) < float(h["warn"])
	var depth: float = 70.0
	for k: int in range(int(depth / 3.0)):
		var d: float = float(k) * 3.0
		var a: float = (0.7 - d / depth * 0.6) * (0.45 if warmup else 1.0)
		var p0: Vector2 = front - ax * d + perp * span * 0.5 + o
		var p1: Vector2 = front - ax * d - perp * span * 0.5 + o
		ci.draw_rect(Rect2(p0.round(), (p1 - p0).round()).abs().grow_individual(1, 1, 2, 2), col("void", a))
	var jag: float = 0.0 if fred else sin(clk * 9.0) * 2.0
	var midline := (front + ax * jag + o).round()
	var extent := perp.abs() * roundf(span * 0.5)
	ci.draw_rect(Rect2(midline - extent, 2.0 * extent).grow(1), col("rose", 0.9 if not warmup else 0.7))
	# Direction chevrons also cross the visible interior when the initial edge is off camera.
	if warmup:
		for i: int in range(-3, 4):
			var tip := mid + perp * i * 38.0 + ax * (fmod(clk * 46.0, 36.0) - 18.0)
			for side: int in [-1, 1]:
				LxSkyDraw.dots(ci, tip, tip + perp * side * 5.0 - ax * 7.0, col("rose", 0.85), 1.6)


func _draw_cone(ci: CanvasItem, h: Dictionary, o: Vector2, fred: bool) -> void:
	var c: Vector2 = ((h["c"] as Vector2) + o).round()
	var fired: bool = bool(h.get("fired", false))
	var u: float = clampf(float(h["t"]) / maxf(0.01, float(h["warn"])), 0.0, 1.0)
	var pts := PackedVector2Array([c])
	var a0: float = float(h["ang"]) - float(h["half"])
	for i: int in 9:
		pts.append((c + Vector2.from_angle(a0 + float(h["half"]) * 2.0 * float(i) / 8.0) * float(h["r"])).round())
	var fill: Color = col("cream", 0.6) if fired and not fred else col("wine", 0.25 + 0.35 * u)
	LxSkyDraw.polygon(ci, pts, fill)
	LxSkyDraw.outline(ci, pts, col("rose", 0.95))
