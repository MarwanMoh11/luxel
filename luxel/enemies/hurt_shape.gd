class_name LxHurtShape
extends RefCounted
## Where a foe can be hit: the body it actually drew this frame (D3_HITBOX; DEMO_STANDARDS "a shot that visibly
## touches the body hits"). Player attacks used to test a circle round the feet (the sprite's anchor), so a bolt
## aimed at a tall body's chest flew through it.
##
## LxSpriteSheet.draw_actor records, on each foe, the frame it drew (sheet, frame, anchor, origin, flip, scale; the
## most opaque draw of the frame, so after-images don't count). tools/epic/hurt_shapes.py precomputes each frame's
## silhouette as a few boxes (bands of filled columns above the feet; the baked long shadow is never body). This
## turns that record into world boxes and tests attacks against them, as well as the old feet circle, so a shape
## only ever grows: anything that hit before still hits. A foe with no sheet, no record yet, or a stale one (not
## drawn for a while, e.g. a headless sim stepped in a loop) keeps exactly the old circle.
##
## Only geometry: what a hit does (shields, keys, hearts, wards) stays the foe's own take_hit.

const META: StringName = &"lx_body_draw"
## A deliberate extra hit area a foe may ask for (Array of Rect2, local to its feet), tested by every attack as well as
## the drawn body. The Clockwork Valet's back while he waits for the blow that starts his fight (valet_opening.gd).
const EXTRA: StringName = &"lx_hurt_extra"
const STALE_FRAMES: int = 6

static var _sheets: Dictionary = {} ## tex path -> frames dict (or null when the sheet has no hurt file)
static var enabled: bool = OS.get_environment("LX_HURT_OFF").is_empty() ## off = the old feet circle only (A/B runs, hitbox_capture's "before")


## Called by LxSpriteSheet.draw_actor for a foe's frame. Keeps the most opaque draw of each process frame.
static func record(canvas: CanvasItem, tex_path: String, src: Rect2, anchor: Vector2, origin: Vector2, sc: Vector2, alpha: float) -> void:
	var f: int = Engine.get_process_frames()
	var rec: Variant = canvas.get_meta(META) if canvas.has_meta(META) else null # get_meta(k, null) errors when absent
	if rec is Array and int((rec as Array)[6]) == f and float((rec as Array)[5]) >= alpha:
		return
	canvas.set_meta(META, [tex_path, src.position, anchor, origin, sc, alpha, f])


static func _frames_for(tex_path: String) -> Variant:
	if _sheets.has(tex_path):
		return _sheets[tex_path]
	var hp: String = "res://luxel/art/hurt/%s/%s.json" % [tex_path.get_base_dir().get_file(), tex_path.get_file().get_basename()]
	var out: Variant = null
	if FileAccess.file_exists(hp):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(hp))
		if j is Dictionary and (j as Dictionary).get("frames") is Dictionary:
			out = (j as Dictionary)["frames"]
	_sheets[tex_path] = out
	return out


## The drawn body as world-space boxes (empty: use the old circle only).
static func boxes(e: Object) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not enabled or e == null or not is_instance_valid(e) or not (e is Node2D):
		return out
	if not (e as Object).has_meta(META):
		return out
	var rec_v: Variant = (e as Object).get_meta(META)
	if not (rec_v is Array):
		return out
	var rec: Array = rec_v as Array
	if Engine.get_process_frames() - int(rec[6]) > STALE_FRAMES:
		return out
	var frames: Variant = _frames_for(str(rec[0]))
	if not (frames is Dictionary):
		return out
	var sp: Vector2 = rec[1] as Vector2
	var flat: Variant = _frame_boxes(frames as Dictionary, int(sp.x), int(sp.y))
	if not (flat is Array):
		return out
	var anchor: Vector2 = rec[2] as Vector2
	var origin: Vector2 = rec[3] as Vector2
	var sc: Vector2 = rec[4] as Vector2
	var base: Vector2 = _base(e as Node2D)
	var arr: Array = flat as Array
	var i: int = 0
	while i + 3 < arr.size():
		var a := Vector2((float(arr[i]) - anchor.x) * sc.x, (float(arr[i + 1]) - anchor.y) * sc.y)
		var b := Vector2((float(arr[i + 2]) - anchor.x) * sc.x, (float(arr[i + 3]) - anchor.y) * sc.y)
		out.append(Rect2(base + origin + a.min(b), (b - a).abs()))
		i += 4
	return out


## A frame's boxes by its source position. A sheet built at runtime may draw part of a frame (the Warden's bare
## sheet starts 27 px down its stagger frames): then the boxes of the frame it starts inside, shifted and clipped.
static func _frame_boxes(frames: Dictionary, x: int, y: int) -> Variant:
	var key: String = "%d,%d" % [x, y]
	var f: Variant = frames.get(key, null)
	if f is Array:
		return f
	var best_y: int = -1
	for k_v: Variant in frames.keys():
		var parts: PackedStringArray = str(k_v).split(",")
		if parts.size() == 2 and int(parts[0]) == x and int(parts[1]) <= y and int(parts[1]) > best_y and y - int(parts[1]) < 96:
			best_y = int(parts[1])
	var out: Array = []
	if best_y >= 0:
		var dy: int = y - best_y
		var src: Array = frames["%d,%d" % [x, best_y]] as Array
		var i: int = 0
		while i + 3 < src.size():
			if int(src[i + 3]) > dy:
				out.append_array([src[i], maxi(int(src[i + 1]), dy) - dy, src[i + 2], int(src[i + 3]) - dy])
			i += 4
	frames[key] = out # remembered, found or not
	return out


## The foe's resting place in the world: its node, minus the few px of hit recoil LxHitReact may have added.
static func _base(n: Node2D) -> Vector2:
	var g: Vector2 = n.global_position
	if n is LxEnemyBrain:
		g += (n as LxEnemyBrain).pos.round() - n.position
	return g


## The drawn body and any extra hit area (EXTRA) as world boxes: what attacks test. `boxes` stays the drawn body alone.
static func _hit_boxes(e: Object) -> Array[Rect2]:
	var out: Array[Rect2] = boxes(e)
	if e != null and is_instance_valid(e) and e is Node2D and (e as Object).has_meta(EXTRA) and (e as Object).get_meta(EXTRA) is Array:
		var base: Vector2 = _base(e as Node2D)
		for r_v: Variant in ((e as Object).get_meta(EXTRA) as Array):
			if r_v is Rect2:
				out.append(Rect2(base + (r_v as Rect2).position, (r_v as Rect2).size))
	return out


## First touch of the segment a->b on the body (pad = the attack's own thickness), as 0..1 along it; -1 = no touch.
## circle_r is the old feet circle (epos, body radius + the caller's pad), kept so nothing that hit before misses.
static func seg_t(e: Object, epos: Vector2, circle_r: float, a: Vector2, b: Vector2, pad: float) -> float:
	var best: float = -1.0
	var cp: Vector2 = Geometry2D.get_closest_point_to_segment(epos, a, b)
	if cp.distance_to(epos) <= circle_r:
		best = _circle_entry(epos, circle_r, a, b)
	for r: Rect2 in _hit_boxes(e):
		var t: float = _rect_entry(r.grow(pad), a, b)
		if t >= 0.0 and (best < 0.0 or t < best):
			best = t
	return best


## Distance from p to the body (<= 0 inside). circle_r = the old feet circle's radius.
static func dist(e: Object, epos: Vector2, circle_r: float, p: Vector2) -> float:
	var d: float = p.distance_to(epos) - circle_r
	for r: Rect2 in _hit_boxes(e):
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		d = minf(d, p.distance_to(q))
	return d


## Where a hit at point p (a blast, a slam) meets the body: the nearest body point to p.
static func nearest(e: Object, epos: Vector2, p: Vector2) -> Vector2:
	var best: Vector2 = epos
	var bd: float = p.distance_to(epos)
	for r: Rect2 in _hit_boxes(e):
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		if p.distance_to(q) < bd:
			bd = p.distance_to(q); best = q
	return best


static func _circle_entry(c: Vector2, r: float, a: Vector2, b: Vector2) -> float:
	var d: Vector2 = b - a
	var f: Vector2 = a - c
	var aa: float = d.dot(d)
	if aa < 0.000001:
		return 0.0
	var bb: float = 2.0 * f.dot(d)
	var cc: float = f.dot(f) - r * r
	if cc <= 0.0:
		return 0.0
	var disc: float = bb * bb - 4.0 * aa * cc
	if disc < 0.0:
		return clampf(-bb / (2.0 * aa), 0.0, 1.0)
	return clampf((-bb - sqrt(disc)) / (2.0 * aa), 0.0, 1.0)


## Liang-Barsky: entry parameter of segment a->b into rect r, -1 when it never enters.
static func _rect_entry(r: Rect2, a: Vector2, b: Vector2) -> float:
	var d: Vector2 = b - a
	var t0: float = 0.0
	var t1: float = 1.0
	for k: int in range(4):
		var p: float = (-d.x if k == 0 else (d.x if k == 1 else (-d.y if k == 2 else d.y)))
		var q: float = (a.x - r.position.x if k == 0 else (r.end.x - a.x if k == 1 else (a.y - r.position.y if k == 2 else r.end.y - a.y)))
		if absf(p) < 0.000001:
			if q < 0.0:
				return -1.0
			continue
		var t: float = q / p
		if p < 0.0:
			if t > t1: return -1.0
			t0 = maxf(t0, t)
		else:
			if t < t0: return -1.0
			t1 = minf(t1, t)
	return t0
