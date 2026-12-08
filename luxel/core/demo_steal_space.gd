extends RefCounted
## STEALFIX (CUT_KEEPER.md "Steal overlap fix", Marwan 2026-12-08: "the curfew keeper overlaps with Wick"): where the
## Keeper may stand and run in the steal (demo_steal.gd) so his drawn body never covers Wick's. Built from the drawn
## silhouettes (luxel/art/hurt: the filled columns of every frame, the baked shadow left out), pooled over every frame
## the scene plays near Wick, as one row profile per view, so a test on them holds for any frame of those anims.

const K_SHEET: String = "res://luxel/art/enemies/curfew_keeper.json"
const K_HURT: String = "res://luxel/art/hurt/enemies/curfew_keeper.json"
const W_SHEET: String = "res://luxel/art/wick/wick.json"
const W_HURT: String = "res://luxel/art/hurt/wick/wick.json"
const K_ANIMS: Array[String] = ["run", "devour", "grip", "guard", "vault_tell", "eat"] # and their _p2: every pose of the scene
const W_ANIMS: Array[String] = ["idle", "walk", "shoot"] # Wick held under the letterbox
const GAP: int = 3 # px of air kept between the two silhouettes
const VIEWS: Array[String] = ["side_r", "side_l", "front", "back"]

## view -> [ymin, PackedInt32Array lo, PackedInt32Array hi] (lo > hi: nothing on that row); "wick" = Wick, any facing
static var _prof: Dictionary = {}


## The sheet's view for a facing (LxSpriteSheet.draw_actor's rule).
static func view_for(facing: float) -> String:
	var f: Vector2 = Vector2.from_angle(facing)
	if absf(f.y) > absf(f.x) * 1.15:
		return "front" if f.y >= 0.0 else "back"
	return "side_l" if f.x < 0.0 else "side_r"


## True when the Keeper at kpos drawn in `view` ("any" = every view) comes within GAP px of Wick at wpos.
static func hits(kpos: Vector2, view: String, wpos: Vector2) -> bool:
	_build()
	if view == "any":
		for v: String in VIEWS:
			if hits(kpos, v, wpos):
				return true
		return false
	var kp: Vector2i = Vector2i(kpos.round())
	var wp: Vector2i = Vector2i(wpos.round())
	var kr: Array = _prof[view] as Array
	var wr: Array = _prof["wick"] as Array
	var klo: PackedInt32Array = kr[1]
	var khi: PackedInt32Array = kr[2]
	var wlo: PackedInt32Array = wr[1]
	var whi: PackedInt32Array = wr[2]
	for i: int in range(wlo.size()):
		if wlo[i] > whi[i]:
			continue
		var j: int = wp.y + int(wr[0]) + i - kp.y - int(kr[0])
		if j < 0 or j >= klo.size() or klo[j] > khi[j]:
			continue
		if kp.x + klo[j] < wp.x + whi[i] and wp.x + wlo[i] < kp.x + khi[j]:
			return true
	return false


## Where he stands to take the light. In Wick's hand: beside Wick, facing him, clear of him by the drawn widths.
## On the floor: by the light as before (`off` = the old mouth offset), or INF when that covers Wick.
static func stand(light: Vector2, wpos: Vector2, side: float, in_hand: bool, off: Vector2) -> Vector2:
	var view: String = "side_l" if side > 0.0 else "side_r" # he faces the light
	if in_hand:
		var d: float = 0.0
		while d < 240.0 and hits(wpos + Vector2(side * d, 3.0), view, wpos):
			d += 1.0
		return wpos + Vector2(side * d, 3.0)
	var p: Vector2 = light + Vector2(side * off.x, off.y)
	return Vector2.INF if hits(p, view, wpos) else p


## A light on the floor that both sides of would cover Wick: out on the side away from him until clear.
static func push_out(light: Vector2, wpos: Vector2, off: Vector2) -> Array:
	var side: float = 1.0 if light.x >= wpos.x else -1.0
	var view: String = "side_l" if side > 0.0 else "side_r"
	var p: Vector2 = light + Vector2(side * off.x, off.y)
	var n: int = 0
	while n < 240 and hits(p, view, wpos):
		p.x += side
		n += 1
	return [side, p]


## He was on top of Wick when the blow landed: the nearest clear spot sideways (on his side), then up or down.
static func unstick(kpos: Vector2, wpos: Vector2) -> Vector2:
	if not hits(kpos, "any", wpos):
		return kpos
	var side: float = 1.0 if kpos.x >= wpos.x else -1.0
	for d: int in range(1, 240):
		for c: Vector2 in [kpos + Vector2(side * d, 0.0), kpos + Vector2(-side * d, 0.0)]:
			if not hits(c, "any", wpos):
				return c
	return kpos


## The run from `from` to `to`: straight if his body never covers Wick on the way, else round him, behind (north) or
## in front (south), by one or two turning points. Returns the points to run through, ending at `to`.
static func route(from: Vector2, to: Vector2, wpos: Vector2, ctx: Node) -> Array[Vector2]:
	var straight: Array[Vector2] = [to]
	if _clear(from, straight, wpos):
		return straight
	var ys: Array[float] = [wpos.y + _clear_y(wpos, -1.0), wpos.y + _clear_y(wpos, 1.0)]
	var cands: Array = []
	for y: float in ys:
		for x: float in [from.x, to.x, wpos.x, wpos.x - 40.0, wpos.x + 40.0, wpos.x - 80.0, wpos.x + 80.0, (from.x + to.x) * 0.5]:
			cands.append([Vector2(x, y), to] as Array[Vector2])
		cands.append([Vector2(from.x, y), Vector2(to.x, y), to] as Array[Vector2])
	var best: Array[Vector2] = []
	var best_len: float = INF
	for pass_i: int in range(2): # safe turning points first, any after
		for c_v: Variant in cands:
			var c: Array[Vector2] = c_v as Array[Vector2]
			if pass_i == 0 and not _safe(c, ctx):
				continue
			if not _clear(from, c, wpos):
				continue
			var ln: float = _length(from, c)
			if ln < best_len:
				best_len = ln
				best = c
		if not best.is_empty():
			return best
	return straight


static func _clear(from: Vector2, pts: Array[Vector2], wpos: Vector2) -> bool:
	var a: Vector2 = from
	for b: Vector2 in pts:
		var ln: float = a.distance_to(b)
		if ln > 0.5:
			var view: String = view_for((b - a).angle())
			var n: int = maxi(1, int(ceilf(ln / 2.0)))
			for i: int in range(n + 1):
				if hits(a.lerp(b, float(i) / float(n)), view, wpos):
					return false
		a = b
	return true


static func _safe(pts: Array[Vector2], ctx: Node) -> bool:
	if ctx == null or not ctx.has_method("is_point_safe"):
		return true
	for i: int in range(pts.size() - 1):
		if not bool(ctx.call("is_point_safe", pts[i])):
			return false
	return true


static func _length(from: Vector2, pts: Array[Vector2]) -> float:
	var s: float = 0.0
	var a: Vector2 = from
	for b: Vector2 in pts:
		s += a.distance_to(b)
		a = b
	return s


## How far behind (dir -1) or in front (dir 1) of Wick his feet must be to pass right over his column, any view.
static func _clear_y(wpos: Vector2, dir: float) -> float:
	var d: float = 8.0
	while d < 240.0 and hits(wpos + Vector2(0.0, dir * d), "any", wpos):
		d += 1.0
	return dir * d


static func _build() -> void:
	if not _prof.is_empty():
		return
	var kb: Dictionary = {"side_r": [], "side_l": [], "front": [], "back": []}
	var names: Array[String] = []
	for n: String in K_ANIMS:
		names.append(n)
		names.append(n + "_p2")
	for d: String in ["side", "front", "back"]:
		var bx: Array = _boxes(K_SHEET, K_HURT, names, d)
		if d == "side":
			kb["side_r"] = bx
			kb["side_l"] = _mirror(bx)
		else:
			kb[d] = bx
	for v: String in VIEWS:
		_prof[v] = _profile(kb[v] as Array, GAP)
	var wb: Array = []
	for d: String in ["side", "front", "back"]:
		var bx2: Array = _boxes(W_SHEET, W_HURT, W_ANIMS, d)
		wb.append_array(bx2)
		wb.append_array(_mirror(bx2))
	_prof["wick"] = _profile(wb, 0)


## Every frame's silhouette boxes [x0, y0, x1, y1] about the feet (the sheet's anchor), side view facing right.
static func _boxes(sheet_path: String, hurt_path: String, names: Array[String], dir: String) -> Array:
	var out: Array = []
	var sheet: Variant = JSON.parse_string(FileAccess.get_file_as_string(sheet_path))
	var hurt: Variant = JSON.parse_string(FileAccess.get_file_as_string(hurt_path))
	if not (sheet is Dictionary and hurt is Dictionary):
		return out
	var frames: Dictionary = (hurt as Dictionary).get("frames", {}) as Dictionary
	var anims: Dictionary = (sheet as Dictionary).get("animations", {}) as Dictionary
	for n: String in names:
		var a: Dictionary = anims.get(n, {}) as Dictionary
		var di: Dictionary = (a.get("dirs", {}) as Dictionary).get(dir, {}) as Dictionary
		var anc: Array = a.get("anchor", (sheet as Dictionary).get("anchor", [0, 0])) as Array
		for r_v: Variant in di.get("rects", []) as Array:
			var r: Array = r_v as Array
			var b: Array = frames.get("%d,%d" % [int(r[0]), int(r[1])], []) as Array
			var i: int = 0
			while i + 3 < b.size():
				out.append([int(b[i]) - int(anc[0]), int(b[i + 1]) - int(anc[1]), int(b[i + 2]) - int(anc[0]), int(b[i + 3]) - int(anc[1])])
				i += 4
	return out


static func _mirror(bx: Array) -> Array:
	var out: Array = []
	for b_v: Variant in bx:
		var b: Array = b_v as Array
		out.append([-int(b[2]), int(b[1]), -int(b[0]), int(b[3])])
	return out


## Rows y0..y1-1 of the union, each widened to [lo, hi) and grown by `grow` px every way.
static func _profile(bx: Array, grow: int) -> Array:
	var ymin: int = 0
	var ymax: int = 0
	for b_v: Variant in bx:
		var b: Array = b_v as Array
		ymin = mini(ymin, int(b[1]) - grow)
		ymax = maxi(ymax, int(b[3]) + grow)
	var lo := PackedInt32Array()
	var hi := PackedInt32Array()
	lo.resize(ymax - ymin)
	hi.resize(ymax - ymin)
	lo.fill(1 << 20)
	hi.fill(-(1 << 20))
	for b_v: Variant in bx:
		var b: Array = b_v as Array
		for y: int in range(int(b[1]) - grow, int(b[3]) + grow):
			var i: int = y - ymin
			lo[i] = mini(lo[i], int(b[0]) - grow)
			hi[i] = maxi(hi[i], int(b[2]) + grow)
	return [ymin, lo, hi]
