class_name LxHollowQuake
extends Node2D
## FINALE3 PULL (Marwan, Dec 17: "the floor should shake violently and lead up to a hole in the floor, the whole island
## should fall apart, not a sudden hole appears in the ground"). Round 2 opened one jagged pit under Wick at GIVE.
## Now the swallow sets the forecourt off: cracks run out across the whole floor from the Keeper's feet and Wick's
## heels, the slabs between them heave and drop a pixel as the quake builds, then the floor breaks up for real: plate
## after plate (a cell of the real ground art, cut on the pixel grid) tips, shows its broken thickness and falls away
## into the dark, from the far edges in toward the two of them, props riding down with their plates. Wick's own plate
## goes last of his side (GIVE: he hangs by the chain); the Keeper's stays under him until the snap.
## A child of the region (z just over the painted ground, under props and actors), so props stand in front of the
## holes and the night falls on it like on the room. `draw_glow` (called from the eat's layer above the dark) adds the
## cold light breathing up through the cracks: the Hollow under the Bell, in the Keeper's own blue.
## Everything here is pixel spans and 1 px rects on whole world pixels (no polygons at screen resolution).

const CELL: float = 34.0          # seed spacing of the plates (px)
const WALL_H: int = 7             # the hole's far wall: rows of broken stone under a standing plate's edge
const G: float = 420.0            # px/s^2 a falling plate drops with
const TIP_S: float = 0.45         # a plate sags this long (1, then 2 px, its seam opening) before it goes

var pull: Node = null             # LxHollowPull (reads t and its beat times)
var area: Rect2
var plates: Array[Dictionary] = []   # {seed, poly, spans [[y, x0, x1]...], top, start, props [...], fell, keep}
var _tex: Texture2D = null
var _runs: Dictionary = {}        # row y -> Array[Vector2i] hole runs [x0, x1) merged
var _origin: Vector2              # where the cracks run out from (between his feet and Wick's heels)
var _edges: Array[Array] = []     # [a, b, dist from origin] plate edges (the seams that open before a plate goes)
var _fissures: Array[Array] = []  # main cracks: [[point, distance along from the origin], ...] (pixel steps)
var _chips: Array[Dictionary] = []
var _last_t: float = 0.0


static func spawn(p: Node, wick_at: Vector2, keeper_at: Vector2) -> LxHollowQuake:
	var q := LxHollowQuake.new()
	q.pull = p
	q.z_as_relative = false
	q.z_index = -2 # over the painted ground (-10) and its ground-layer props (lawn beds -5), under props and actors (0)
	q.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var w := Lx.world as LxRegionLoader
	if w != null and w._ground_sprite != null and is_instance_valid(w._ground_sprite):
		q._tex = w._ground_sprite.texture
	var mid := wick_at.lerp(keeper_at, 0.5)
	q.area = Rect2((mid - Vector2(250, 150)).round(), Vector2(500, 300))
	q._origin = wick_at.lerp(keeper_at, 0.62) + Vector2(0, 4)
	q._build(wick_at, keeper_at)
	if w != null:
		w.add_child(q)
	return q


func _t(name: String) -> float:
	return float(pull.get(name)) if pull != null and is_instance_valid(pull) else 0.0


static func _h(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


# ---- the plates ---------------------------------------------------------------------------------------------

func _floor_at(p: Vector2) -> bool:
	var w := Lx.world as LxRegionLoader
	if w == null:
		return true
	var tt := w.tile_at(p)
	return not (tt.contains("wall") or tt in ["void", "pit", "water", "tide", "solid"])


func _build(wick_at: Vector2, keeper_at: Vector2) -> void:
	var seeds: Array[Vector2] = []
	var nx := int(area.size.x / CELL) + 1
	var ny := int(area.size.y / CELL) + 1
	for j: int in ny:
		for i: int in nx:
			var n := j * nx + i
			seeds.append(area.position + Vector2((float(i) + 0.15 + 0.7 * _h(n, 1)) * CELL, (float(j) + 0.15 + 0.7 * _h(n, 2)) * CELL * 0.82))
	var collapse := LxHollowPull.COLLAPSE_AT
	var give := LxHollowPull.GIVE_AT
	var dmax := 1.0
	for s: Vector2 in seeds:
		dmax = maxf(dmax, s.distance_to(_origin))
	for n: int in seeds.size():
		var poly := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
		for m: int in seeds.size():
			if m == n or seeds[m].distance_to(seeds[n]) > CELL * 2.6:
				continue
			poly = _clip(poly, seeds[n], seeds[m])
			if poly.size() < 3:
				break
		if poly.size() < 3:
			continue
		var c := Vector2.ZERO
		for p: Vector2 in poly:
			c += p
		c /= float(poly.size())
		var keep := c.distance_to(keeper_at + Vector2(0, -2)) < CELL * 0.85 or not _floor_at(c)
		var mine := Geometry2D.is_point_in_polygon(wick_at + Vector2(0, 1), poly)
		var d := c.distance_to(_origin) / dmax
		var start := collapse + (1.0 - d) * 1.5 + 0.35 * _h(n, 3)
		if mine:
			start = give
		elif start > give - 0.15 and c.distance_to(wick_at) < CELL * 1.2:
			start = give - 0.15 - 0.25 * _h(n, 4) # his neighbours go just before him
		plates.append({"seed": seeds[n], "c": c, "poly": poly, "spans": _spans(poly), "start": start, "keep": keep,
			"props": [], "fell": false, "mine": mine})
		for k: int in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			if a.x < b.x or (a.x == b.x and a.y < b.y): # each shared edge once
				_edges.append([a, b, a.lerp(b, 0.5).distance_to(_origin)])
	_grow_fissures()
	_claim_props()


## The main cracks: ten from where the swallow struck the ground, wandering outward in 3 px steps and branching, cut
## where the floor ends (never over a wall); they open as the quake's front reaches each point.
func _grow_fissures() -> void:
	for f: int in 10:
		var ang := float(f) / 10.0 * TAU + 0.5 * _h(f, 11)
		_walk(_origin, ang, 0.0, 120.0 + 170.0 * _h(f, 12), f, 2)


func _walk(from: Vector2, ang: float, d0: float, length: float, sd: int, depth: int) -> void:
	var pts: Array = []
	var p := from
	var d := d0
	var a := ang
	var n := int(length / 3.0)
	for i: int in n:
		a += (_h(sd * 31 + i, 13) - 0.5) * 0.7
		p += Vector2.from_angle(a) * Vector2(3.0, 2.2)
		d += 3.0
		if not area.has_point(p) or not _floor_at(p):
			break
		pts.append([p, d])
		if depth > 0 and (i == int(n * 0.4) or i == int(n * 0.72)):
			_walk(p, a + (0.9 if _h(sd + i, 14) < 0.5 else -0.9), d, length * 0.4, sd * 7 + i, depth - 1)
	if pts.size() > 1:
		_fissures.append(pts)


## Keeps the side of `poly` nearer `s` than `o` (a Voronoi half-plane).
static func _clip(poly: PackedVector2Array, s: Vector2, o: Vector2) -> PackedVector2Array:
	var mid := (s + o) * 0.5
	var nrm := o - s
	var out := PackedVector2Array()
	for i: int in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var da := (a - mid).dot(nrm)
		var db := (b - mid).dot(nrm)
		if da <= 0.0:
			out.append(a)
		if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


## The polygon as whole-pixel rows [y, x0, x1) (pixel centres inside).
static func _spans(poly: PackedVector2Array) -> Array:
	var y0 := floorf(poly[0].y)
	var y1 := ceilf(poly[0].y)
	for p: Vector2 in poly:
		y0 = minf(y0, floorf(p.y))
		y1 = maxf(y1, ceilf(p.y))
	var out: Array = []
	for yi: int in range(int(y0), int(y1)):
		var yc := float(yi) + 0.5
		var lo := INF
		var hi := -INF
		for i: int in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			if (a.y <= yc and b.y > yc) or (b.y <= yc and a.y > yc):
				var x := a.x + (yc - a.y) / (b.y - a.y) * (b.x - a.x)
				lo = minf(lo, x)
				hi = maxf(hi, x)
		if lo < hi:
			var x0 := int(roundf(lo))
			var x1 := int(roundf(hi))
			if x1 > x0:
				out.append(Vector3i(yi, x0, x1))
	return out


## Props standing on a plate ride down with it (they fade as it drops).
func _claim_props() -> void:
	var w := Lx.world
	if w == null:
		return
	var nodes: Array = []
	var sp: Variant = w.get("_scenery_props")
	if sp is Array:
		nodes.append_array(sp as Array)
	for n: Node in w.find_children("*", "Node2D", true, false):
		if n is LxInteractable:
			nodes.append(n)
	for ch: Variant in nodes:
		if not (ch is Node2D) or not is_instance_valid(ch) or not (ch as Node2D).visible:
			continue
		var p := (ch as Node2D).global_position
		for pl: Dictionary in plates:
			if not bool(pl["keep"]) and Geometry2D.is_point_in_polygon(p, pl["poly"] as PackedVector2Array):
				(pl["props"] as Array).append([ch, (ch as Node2D).position, (ch as Node2D).modulate])
				break


func _add_hole(pl: Dictionary) -> void:
	for sp: Vector3i in pl["spans"]:
		var row: Array = _runs.get(sp.x, [])
		row.append(Vector2i(sp.y, sp.z))
		row.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
		var merged: Array = []
		for r: Vector2i in row:
			if not merged.is_empty() and r.x <= (merged[-1] as Vector2i).y:
				merged[-1] = Vector2i((merged[-1] as Vector2i).x, maxi((merged[-1] as Vector2i).y, r.y))
			else:
				merged.append(r)
		_runs[sp.x] = merged


func hole_at(p: Vector2) -> bool:
	var row: Array = _runs.get(int(floorf(p.y)), [])
	var x := int(floorf(p.x))
	for r: Vector2i in row:
		if x >= r.x and x < r.y:
			return true
	return false


# ---- time ---------------------------------------------------------------------------------------------------

## How far the cracks have run from the origin (px).
func front(t: float) -> float:
	return 20.0 + 300.0 * pow(smoothstep(LxHollowPull.IN_AT, LxHollowPull.COLLAPSE_AT + 0.4, t), 0.8)


## The (not kept) plates whose seed is near `p`: the two either side of a seam.
func _near_plates(p: Vector2) -> Array:
	var out: Array = []
	for pl: Dictionary in plates:
		if not bool(pl["keep"]) and (pl["c"] as Vector2).distance_to(p) < CELL * 0.95:
			out.append(pl)
	return out


## How violent the ground is now, 0..1 (the pull's shake and rumble read it too).
func violence(t: float) -> float:
	var q0 := LxHollowPull.IN_AT
	var col := LxHollowPull.COLLAPSE_AT
	if t < q0:
		return 0.0
	if t < col:
		return 0.12 + 0.6 * pow((t - q0) / (col - q0), 1.4)
	if t < LxHollowPull.SNAP_AT:
		return 0.85 + 0.15 * sin(t * 3.0)
	return 1.0


func _process(dt: float) -> void:
	if pull == null or not is_instance_valid(pull):
		_restore()
		queue_free()
		return
	var t := _t("t")
	if t == _last_t:
		return
	_last_t = t
	for pl: Dictionary in plates:
		if bool(pl["keep"]) or bool(pl["fell"]) or t < float(pl["start"]):
			continue
		pl["fell"] = true
		_add_hole(pl)
		for i: int in 5:
			_chips.append({"p": (pl["c"] as Vector2) + Vector2(_h(i, 7) * 20.0 - 10.0, _h(i, 8) * 10.0 - 5.0), "v": Vector2(_h(i, 9) * 40.0 - 20.0, -30.0 - 40.0 * _h(i, 3)), "a": 0.0})
		if Lx.audio != null and _h(int(float(pl["start"]) * 10.0), 5) < 0.45:
			Lx.audio.play_sfx("hollow_floor_give" if _h(int(t * 13.0), 2) < 0.5 else "hollow_root_snap", pl["c"] as Vector2, true)
	for pl: Dictionary in plates: # props ride their plates down and fade
		if not bool(pl["fell"]):
			continue
		var age := t - float(pl["start"])
		for pr: Array in pl["props"]:
			if not is_instance_valid(pr[0]):
				continue
			var node := pr[0] as Node2D
			node.position = (pr[1] as Vector2) + Vector2(0, roundf(0.5 * G * age * age))
			var k := clampf(1.0 - age / 0.6, 0.0, 1.0)
			node.modulate = Color((pr[2] as Color) * Color(k, k, k), (pr[2] as Color).a * k)
			if k <= 0.0:
				node.visible = false
	for i: int in range(_chips.size() - 1, -1, -1):
		var c := _chips[i]
		c["a"] = float(c["a"]) + dt
		c["v"] = (c["v"] as Vector2) + Vector2(0, G) * dt
		c["p"] = (c["p"] as Vector2) + (c["v"] as Vector2) * dt
		if float(c["a"]) > 1.4:
			_chips.remove_at(i)
	queue_redraw()


func _restore() -> void:
	for pl: Dictionary in plates:
		for pr: Array in pl["props"]:
			if is_instance_valid(pr[0]):
				var node := pr[0] as Node2D
				node.position = pr[1] as Vector2
				node.modulate = pr[2] as Color
				node.visible = true


# ---- drawing (world pixels) ---------------------------------------------------------------------------------

func _col(key: String, a: float = 1.0) -> Color:
	return Color(LxPalette.color(key), a)


func _px_line(cv: CanvasItem, a: Vector2, b: Vector2, col: Color, u: float = 1.0, wobble: int = 0) -> void:
	var n := maxi(1, int(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	var upto := int(float(n) * clampf(u, 0.0, 1.0))
	var nrm := (b - a).normalized().orthogonal()
	for i: int in upto + 1:
		var p := a.lerp(b, float(i) / float(n))
		if wobble > 0:
			p += nrm * roundf(sin(float(i) * 0.7 + float(wobble)) * 0.8)
		cv.draw_rect(Rect2(p.floor(), Vector2.ONE), col)


func _draw() -> void:
	var t := _t("t")
	var q0 := LxHollowPull.IN_AT
	if t < q0:
		return
	var crack_r := front(t)
	# the main cracks: a void groove with a lit lower lip, widening to 2 px once the floor starts to go
	var wide := t >= LxHollowPull.COLLAPSE_AT - 0.8
	for fs: Array in _fissures:
		var prev: Vector2 = Vector2.INF
		for e: Array in fs:
			if float(e[1]) > crack_r:
				break
			var p: Vector2 = (e[0] as Vector2).floor()
			if prev.is_finite():
				_px_line(self, prev + Vector2(0, 1), p + Vector2(0, 1), _col("mauve", 0.6))
				_px_line(self, prev, p, _col("void"))
				if wide:
					_px_line(self, prev + Vector2(1, 0), p + Vector2(1, 0), _col("void"))
			prev = p
	# the seams round a plate open in the last moments before it goes
	for e: Array in _edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var due := INF
		for pl: Dictionary in _near_plates(a.lerp(b, 0.5)):
			due = minf(due, float(pl["start"]) - t)
		if due > 0.9 or due < -0.05:
			continue
		_px_line(self, a, b, _col("void"), clampf((0.9 - due) / 0.5, 0.0, 1.0), int(e[2]))
	# the holes: void, and under a standing plate's south edge its broken thickness (the far wall of the hole)
	for y: int in _runs:
		for r: Vector2i in _runs[y]:
			draw_rect(Rect2(Vector2(r.x, y), Vector2(r.y - r.x, 1)), _col("void"))
	for pl: Dictionary in plates:
		if not bool(pl["fell"]):
			continue
		var sp: Array = pl["spans"]
		for k: int in mini(WALL_H, sp.size()):
			var s: Vector3i = sp[k]
			if hole_at(Vector2(float(s.y + s.z) * 0.5, float(s.x) - 1.0 - float(k))):
				continue # the plate north of it fell too: no wall there
			draw_rect(Rect2(Vector2(s.y, s.x), Vector2(s.z - s.y, 1)), _col("dusk" if k == 0 else ("night" if k < 4 else "void"), 1.0 if k < 4 else 0.6))
			if k > 0 and k % 3 == 1: # strata in the broken stone
				for x: int in range(s.y + (k * 5) % 7, s.z, 7):
					draw_rect(Rect2(Vector2(x, s.x), Vector2(2, 1)), _col("void"))
	# plates about to go (a sag and an opened seam) and plates falling (their top art and thickness, clipped to the holes)
	for pl: Dictionary in plates:
		if bool(pl["keep"]):
			continue
		var st := float(pl["start"])
		var sag := 0.0
		if t >= st - TIP_S and t < st:
			sag = 1.0 if t < st - TIP_S * 0.45 else 2.0
			_draw_plate(pl, sag, 0.0, false)
		elif bool(pl["fell"]):
			var age := t - st
			var dy := roundf(2.0 + 0.5 * G * age * age)
			if dy < 220.0:
				_draw_plate(pl, dy, clampf(age / 0.9, 0.0, 1.0), true)
	for c: Dictionary in _chips:
		var k := clampf(float(c["a"]) / 1.4, 0.0, 1.0)
		draw_rect(Rect2((c["p"] as Vector2).floor(), Vector2(2, 2) if k < 0.5 else Vector2.ONE), _col("stone" if k < 0.3 else ("mauve" if k < 0.6 else "dusk")))


## One plate drawn `dy` px down: its broken edge (thickness) then its top (the ground art), darker with `dark`;
## `clip` keeps it inside the holes (the floor in front hides a plate falling behind it).
func _draw_plate(pl: Dictionary, dy: float, dark: float, clip: bool) -> void:
	var tint := Color(1.0 - 0.4 * dark, 1.0 - 0.4 * dark, 1.0 - 0.3 * dark, 1.0)
	var sp: Array = pl["spans"]
	var n := sp.size()
	var face := 4
	for k: int in n: # the thickness: the plate's last rows again, below it, in stone shadow
		if k < n - face:
			continue
		var s: Vector3i = sp[k]
		for f: int in face:
			_row(s.x + int(dy) + f + 1, s.y, s.z, _col("night" if f < 2 else "void"), null, 0, clip)
	for s: Vector3i in sp:
		var yd := s.x + int(dy)
		if _tex != null:
			_row(yd, s.y, s.z, tint, _tex, s.x, clip)
		else:
			_row(yd, s.y, s.z, _col("dusk") * tint, null, 0, clip)
	if dy <= 3.0: # the seam it leaves at its top edge
		var s0: Vector3i = sp[0]
		draw_rect(Rect2(Vector2(s0.y, s0.x), Vector2(s0.z - s0.y, int(dy))), _col("void"))


## A 1 px row [x0, x1) at y (clipped to the hole runs when `clip`): flat colour, or the ground art's row `src_y`.
func _row(y: int, x0: int, x1: int, col: Color, tex: Texture2D, src_y: int, clip: bool) -> void:
	var segs: Array = [Vector2i(x0, x1)]
	if clip:
		segs = []
		for r: Vector2i in _runs.get(y, []):
			var a := maxi(r.x, x0)
			var b := mini(r.y, x1)
			if b > a:
				segs.append(Vector2i(a, b))
	for sgv: Variant in segs:
		var sg := sgv as Vector2i
		if tex != null:
			draw_texture_rect_region(tex, Rect2(Vector2(sg.x, y), Vector2(sg.y - sg.x, 1)), Rect2(Vector2(sg.x, src_y), Vector2(sg.y - sg.x, 1)), col)
		else:
			draw_rect(Rect2(Vector2(sg.x, y), Vector2(sg.y - sg.x, 1)), col)


## Above the dark (the eat's front layer): the cold light breathing up through the main cracks (a pulse running out
## along each), and the far walls of the holes lit faintly from far below.
func draw_glow(cv: CanvasItem) -> void:
	var t := _t("t")
	if t < LxHollowPull.IN_AT or t >= LxHollowPull.SHAFT_AT:
		return
	var v := violence(t)
	var fred := LxHudFx.flash_reduced()
	var crack_r := front(t)
	for fs: Array in _fissures:
		var prev: Vector2 = Vector2.INF
		for e: Array in fs:
			var d: float = e[1]
			if d > crack_r:
				break
			var p: Vector2 = (e[0] as Vector2).floor()
			if hole_at(p):
				prev = Vector2.INF
				continue
			var beat := 0.5 + 0.5 * sin(t * (2.5 + 4.0 * v) - d * 0.06)
			var al := (0.18 + 0.4 * beat) * (0.7 if fred else 1.0)
			if prev.is_finite():
				_px_line(cv, prev, p, _col("deep", al))
			if beat > 0.85 and not fred and int(d) % 6 == 0:
				cv.draw_rect(Rect2(p, Vector2.ONE), _col("sky", 0.7 * al))
			prev = p
	for pl: Dictionary in plates:
		if not bool(pl["fell"]):
			continue
		var sp: Array = pl["spans"]
		var s0: Vector3i = sp[mini(WALL_H, sp.size() - 1)]
		cv.draw_rect(Rect2(Vector2(s0.y, s0.x), Vector2(s0.z - s0.y, 1)), _col("deep", 0.3))
		# the plate going down: only its upper broken edge catches a little light as it drops away (clipped to the holes)
		var age := t - float(pl["start"])
		if age < 0.7:
			var dy := roundf(2.0 + 0.5 * G * age * age)
			var poly: PackedVector2Array = pl["poly"]
			var al := 0.5 * (1.0 - age / 0.7)
			for k: int in poly.size():
				var a := poly[k] + Vector2(0, dy)
				var b := poly[(k + 1) % poly.size()] + Vector2(0, dy)
				if (a.y + b.y) * 0.5 < (pl["c"] as Vector2).y + dy and absf(b.x - a.x) > absf(b.y - a.y):
					_px_line_clip(cv, a, b, _col("mauve", al))


func _px_line_clip(cv: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	var n := maxi(1, int(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	for i: int in n + 1:
		var p := a.lerp(b, float(i) / float(n)).floor()
		if hole_at(p):
			cv.draw_rect(Rect2(p, Vector2.ONE), col)
