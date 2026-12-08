class_name LxPropFootprint
extends RefCounted
## Scenery art boxes and colliders. A scenery spec may carry "solid":
##   true          -> a footprint under the art: 80% of its width, a third of its height (6-16 px), resting on pos.y
##   [w, h]        -> that size, centred under the art, resting on pos.y
##   [dx, dy, w, h]-> that rect relative to pos
##   [[dx, dy, w, h], ...] -> several rects (an arch's two piers, a house with a door gap)
##   false         -> walk-through on purpose (hanging lamps, canopies); the overlap audit accepts it
## The region loader turns each footprint into an invisible `solid` toy (LxPhysSolid), so Wick, bolts, the
## lantern, enemies and the bots all respect it like any other solid.


static func sheet_path(sheet_name: String) -> String:
	if sheet_name.is_empty():
		return ""
	if sheet_name.begins_with("res://"):
		return sheet_name
	return "res://luxel/art/props/%s" % sheet_name if sheet_name.ends_with(".json") else "res://luxel/art/props/%s.json" % sheet_name


## The art's world rect for a scenery spec (first frame, flip honoured). Rect2() when the sheet/prop is missing.
## trimmed: only the opaque pixels (reads the source PNG: audits only, never at runtime in an export).
static func art_rect(spec: Dictionary, trimmed: bool = false) -> Rect2:
	var sheet: LxSpriteSheet = LxSpriteSheet.load_sheet(sheet_path(str(spec.get("sheet", "")).strip_edges()))
	var key: String = str(spec.get("prop", "")).strip_edges()
	if sheet == null or not sheet.props.has(key):
		return Rect2()
	var pinfo: Dictionary = sheet.props[key] as Dictionary if sheet.props[key] is Dictionary else {}
	var rects: Array = pinfo.get("rects", []) as Array if pinfo.get("rects", []) is Array else []
	if rects.is_empty():
		return Rect2()
	var fr: Rect2 = LxSpriteSheet._to_rect2(rects[0])
	var anchor: Vector2 = LxSpriteSheet._to_vec2(pinfo.get("anchor", null), sheet.default_anchor)
	var pos: Vector2 = LxMapFormat.to_vec2(spec.get("pos", Vector2.ZERO)).round()
	var u: Rect2 = LxSpriteSheet.used_src(sheet.tex, fr) if trimmed else Rect2(Vector2.ZERO, fr.size)
	var left: float = pos.x - anchor.x + u.position.x
	if bool(spec.get("flip_x", false)):
		left = pos.x - (u.end.x - anchor.x)
	return Rect2(left, pos.y - anchor.y + u.position.y, u.size.x, u.size.y)


## The colliders a spec asks for, in world coords (empty for none).
static func solid_rects(spec: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var sv: Variant = spec.get("solid", null)
	if sv == null or (sv is bool and not bool(sv)):
		return out
	var pos: Vector2 = LxMapFormat.to_vec2(spec.get("pos", Vector2.ZERO)).round()
	if sv is Array and not (sv as Array).is_empty() and (sv as Array)[0] is Array:
		for r_v: Variant in sv as Array:
			var a: Array = r_v as Array if r_v is Array else []
			if a.size() >= 4:
				out.append(Rect2(pos.x + float(a[0]), pos.y + float(a[1]), float(a[2]), float(a[3])))
		return out
	if sv is Array and (sv as Array).size() >= 4:
		var a4: Array = sv as Array
		out.append(Rect2(pos.x + float(a4[0]), pos.y + float(a4[1]), float(a4[2]), float(a4[3])))
		return out
	var art: Rect2 = art_rect(spec)
	if art.size == Vector2.ZERO:
		return out
	var w: float = roundf(art.size.x * 0.8)
	var h: float = clampf(roundf(art.size.y / 3.0), 6.0, 16.0)
	if sv is Array and (sv as Array).size() >= 2:
		w = float((sv as Array)[0]); h = float((sv as Array)[1])
	out.append(Rect2(roundf(art.get_center().x - w * 0.5), pos.y - h, w, h))
	return out


## All of a spec's colliders merged into one box (Rect2() for none).
static func solid_rect(spec: Dictionary) -> Rect2:
	var rs: Array[Rect2] = solid_rects(spec)
	if rs.is_empty():
		return Rect2()
	var m: Rect2 = rs[0]
	for r: Rect2 in rs: m = m.merge(r)
	return m


## One invisible `solid` toy spec per scenery footprint, for LxRegionLoader to spawn with the room.
static func solid_specs(specs: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(specs.size()):
		if not (specs[i] is Dictionary):
			continue
		var spec: Dictionary = specs[i] as Dictionary
		var rs: Array[Rect2] = solid_rects(spec)
		for k: int in range(rs.size()):
			var r: Rect2 = rs[k]
			if r.size.x <= 0.0 or r.size.y <= 0.0:
				continue
			out.append({"id": "prop_solid_%d_%d_%s" % [i, k, str(spec.get("prop", ""))], "kind": "solid",
				"pos": [r.get_center().x, r.get_center().y], "props": {"size": [r.size.x, r.size.y]}})
	return out
