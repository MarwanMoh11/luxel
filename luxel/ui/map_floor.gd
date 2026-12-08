class_name LxMapFloor
extends RefCounted
## The dungeon floor map (docs/fullgame/level_qa/manor_compass.md). North is up. Each room is a box on its grid cells
## (big rooms span several), drawn in its dungeon's interior look (LxMapStyle). Doors sit on the wall they are in:
## rooms whose doors face each other are joined by a doorway (neighbours) or a corridor (cells between); passages that
## join rooms that aren't neighbours (lifts, back stairs, chutes) show a matching icon at both ends instead of a line.

const PAIR_COLS: Array[String] = ["sky", "lime", "rose", "ice", "gold"]


static func draw(ci: CanvasItem, rect: Rect2, graph: Dictionary, elapsed: float) -> void:
	var p: Dictionary = LxPalette.PAL
	if graph.is_empty():
		ci.draw_rect(rect, p["night"])
		LxPixelFont.draw_centered(ci, LxStrings.text("MAP_NO_DUNGEONS"), rect.get_center().x, rect.get_center().y - 3.0, p["mauve"], 1)
		return
	var dmeta: Dictionary = graph.get("dmeta", {}) as Dictionary
	var style: Dictionary = LxMapStyle.for_dungeon(dmeta, int(graph.get("island_id", 1)))
	ci.draw_rect(rect, LxMapStyle.col(style, "bg"))
	var nodes: Dictionary = graph.get("nodes", {}) as Dictionary
	var gw: int = maxi(1, int(graph.get("grid_w", 1)))
	var gh: int = maxi(1, int(graph.get("grid_h", 1)))
	var plot: Rect2 = rect.grow(-6.0)
	var cw: float = clampf(floorf(plot.size.x / float(gw)), 16.0, 44.0)
	var ch: float = clampf(floorf(plot.size.y / float(gh)), 14.0, 28.0)
	var ox: float = roundf(plot.position.x + (plot.size.x - cw * float(gw)) * 0.5)
	var oy: float = roundf(plot.position.y + (plot.size.y - ch * float(gh)) * 0.5)
	var occ: Dictionary = {}
	var boxes: Dictionary = {}
	for r_v: Variant in nodes.keys():
		var nd: Dictionary = nodes[r_v] as Dictionary
		var gp: Vector2i = nd["pos"] as Vector2i
		var cs: Vector2i = nd.get("cells", Vector2i.ONE) as Vector2i
		boxes[str(r_v)] = Rect2(ox + float(gp.x) * cw + 3.0, oy + float(gp.y) * ch + 3.0, float(cs.x) * cw - 6.0, float(cs.y) * ch - 6.0)
		for cy: int in range(cs.y):
			for cx: int in range(cs.x):
				occ[gp + Vector2i(cx, cy)] = str(r_v)
	var shown: Dictionary = {}
	for r_v: Variant in nodes.keys():
		var nd2: Dictionary = nodes[r_v] as Dictionary
		if bool(nd2.get("visited", false)) or bool(nd2.get("adjacent", false)) or bool(nd2.get("has_boss", false)):
			shown[str(r_v)] = true
	# Rooms first, then everything that crosses their walls.
	for r_v: Variant in shown.keys():
		_draw_room(ci, boxes[r_v] as Rect2, nodes[r_v] as Dictionary, style)
	var locks: Array[Vector2] = []
	var pair_i: int = 0
	for e_v: Variant in (graph.get("edges", []) as Array):
		var e: Dictionary = e_v as Dictionary
		var a: String = str(e["a"]); var b: String = str(e["b"])
		var na: Dictionary = nodes.get(a, {}) as Dictionary; var nb: Dictionary = nodes.get(b, {}) as Dictionary
		var va: bool = bool(na.get("visited", false)); var vb: bool = bool(nb.get("visited", false))
		if not (va or vb):
			continue
		var ea: Dictionary = e.get("ea", {}) as Dictionary; var eb: Dictionary = e.get("eb", {}) as Dictionary
		var how: String = _link_kind(na, ea, nb, eb, occ, a, b)
		var pa: Vector2 = door_point(boxes[a] as Rect2, na, ea)
		var pb: Vector2 = door_point(boxes[b] as Rect2, nb, eb) if not eb.is_empty() else _arrival_point(boxes[b] as Rect2, nb, ea)
		var lit: bool = va and vb
		if how == "adjacent":
			var aligned: Array[Vector2] = _align_doorway(pa, pb, boxes[a] as Rect2, boxes[b] as Rect2, ea.get("side", Vector2i.ZERO) as Vector2i)
			pa = aligned[0]; pb = aligned[1]
		if how == "special":
			var kind: String = str(ea.get("kind", "door")) if str(ea.get("kind", "door")) != "door" else str(eb.get("kind", "stair"))
			if kind == "door": kind = "stair"
			var pc: Color = p[PAIR_COLS[pair_i % PAIR_COLS.size()]] as Color
			pair_i += 1
			if va: _draw_passage_icon(ci, pa, ea.get("side", Vector2i.ZERO) as Vector2i, kind, pc, shown.has(a))
			if vb and shown.has(b): _draw_passage_icon(ci, pb, eb.get("side", Vector2i.ZERO) as Vector2i, kind, pc, true)
			if bool(e.get("locked", false)):
				locks.append(_inset(pa if va else pb, (ea if va else eb).get("side", Vector2i.ZERO) as Vector2i, -4.0))
			continue
		var floor_c: Color = LxMapStyle.col(style, "floor") if lit else p["dusk"] as Color
		_draw_link(ci, pa, pb, ea.get("side", Vector2i.ZERO) as Vector2i, floor_c, LxMapStyle.col(style, "grain"), how == "corridor")
		if bool(e.get("locked", false)):
			locks.append(((pa + pb) * 0.5).round())
	for r_v: Variant in shown.keys():
		var nd3: Dictionary = nodes[r_v] as Dictionary
		if bool(nd3.get("visited", false)):
			for od: Variant in (nd3.get("outs", []) as Array):
				_draw_out_arrow(ci, door_point(boxes[r_v] as Rect2, nd3, od as Dictionary), (od as Dictionary).get("side", Vector2i.DOWN) as Vector2i)
	_draw_marks(ci, nodes, boxes, shown, dmeta, locks, elapsed)


## Where a door sits on its room's box. On a wall that spans several cells it sits in the middle of the cell it faces,
## so it lines up with the room beyond (a back stair excepted); on a one-cell wall at its real place along the wall.
static func door_point(box: Rect2, nd: Dictionary, ex: Dictionary) -> Vector2:
	var side: Vector2i = ex.get("side", Vector2i.RIGHT) as Vector2i
	var cs: Vector2i = nd.get("cells", Vector2i.ONE) as Vector2i
	var k: int = cs.x if side.y != 0 else cs.y
	var f: float = clampf(float(ex.get("tc", 0.5)), 0.2, 0.8)
	# a back stair keeps its real place along a long wall, so it never sits on the doorway or corridor of the cell (D3_O2)
	if k > 1 and str(ex.get("kind", "door")) != "stair":
		f = (float(clampi(int(floorf(float(ex.get("t0", 0.5)) * float(k))), 0, k - 1)) + 0.5) / float(k)
	var along: float = (box.size.x if side.y != 0 else box.size.y) * f
	match side:
		Vector2i.UP: return Vector2(box.position.x + along, box.position.y).round()
		Vector2i.DOWN: return Vector2(box.position.x + along, box.end.y - 1.0).round()
		Vector2i.LEFT: return Vector2(box.position.x, box.position.y + along).round()
		_: return Vector2(box.end.x - 1.0, box.position.y + along).round()


## The grid cell just outside a door.
static func door_cell(nd: Dictionary, ex: Dictionary) -> Vector2i:
	var side: Vector2i = ex.get("side", Vector2i.RIGHT) as Vector2i
	var gp: Vector2i = nd["pos"] as Vector2i
	var cs: Vector2i = nd.get("cells", Vector2i.ONE) as Vector2i
	var k: int = cs.x if side.y != 0 else cs.y
	var idx: int = clampi(int(floorf(float(ex.get("t0", 0.5)) * float(k))), 0, k - 1)
	match side:
		Vector2i.UP: return Vector2i(gp.x + idx, gp.y - 1)
		Vector2i.DOWN: return Vector2i(gp.x + idx, gp.y + cs.y)
		Vector2i.LEFT: return Vector2i(gp.x - 1, gp.y + idx)
		_: return Vector2i(gp.x + cs.x, gp.y + idx)


## "adjacent" (doors face each other across one wall), "corridor" (they face each other with empty cells between),
## else "special" (a lift, a back stair, a chute: the rooms aren't on each other's door side).
static func _link_kind(na: Dictionary, ea: Dictionary, nb: Dictionary, eb: Dictionary, occ: Dictionary, a: String, b: String) -> String:
	if ea.is_empty() or eb.is_empty():
		return "special"
	# A lift or a chute is never drawn as a doorway, even between neighbours: its icons at both ends (D3_O2).
	if str(ea.get("kind", "door")) in ["lift", "chute"] or str(eb.get("kind", "door")) in ["lift", "chute"]:
		return "special"
	var sa: Vector2i = ea.get("side", Vector2i.ZERO) as Vector2i
	if (eb.get("side", Vector2i.ZERO) as Vector2i) != -sa:
		return "special"
	var c: Vector2i = door_cell(na, ea)
	var cb: Vector2i = door_cell(nb, eb)
	var steps: int = 0
	while not occ.has(c) and steps < 12:
		if c == cb:
			c += sa; steps += 1
			return "corridor" if str(occ.get(c, "")) == b else "special"
		c += sa; steps += 1
	return "adjacent" if steps == 0 and str(occ.get(c, "")) == b and str(occ.get(cb, "")) == a else "special"


## Neighbours' doorway as one straight passage: both door points move to their mean, kept inside both walls.
static func _align_doorway(pa: Vector2, pb: Vector2, ba: Rect2, bb: Rect2, side: Vector2i) -> Array[Vector2]:
	if side.y != 0:
		var x: float = clampf(roundf((pa.x + pb.x) * 0.5), maxf(ba.position.x, bb.position.x) + 3.0, minf(ba.end.x, bb.end.x) - 4.0)
		return [Vector2(x, pa.y), Vector2(x, pb.y)]
	var y: float = clampf(roundf((pa.y + pb.y) * 0.5), maxf(ba.position.y, bb.position.y) + 3.0, minf(ba.end.y, bb.end.y) - 4.0)
	return [Vector2(pa.x, y), Vector2(pb.x, y)]


## A one-way passage with no door back lands where its arrival point is inside the room.
static func _arrival_point(box: Rect2, nd: Dictionary, ea: Dictionary) -> Vector2:
	var sp: Vector2 = ea.get("to_spawn", Vector2(-1.0, -1.0)) as Vector2
	var bs: Vector2 = nd.get("bounds", Vector2.ZERO) as Vector2
	if sp.x < 0.0 or bs.x <= 1.0 or bs.y <= 1.0:
		return box.get_center().round()
	return Vector2(box.position.x + clampf(sp.x / bs.x, 0.1, 0.9) * box.size.x, box.position.y + clampf(sp.y / bs.y, 0.15, 0.85) * box.size.y).round()


static func _inset(pt: Vector2, side: Vector2i, d: float) -> Vector2:
	return (pt - Vector2(side) * d).round()


static func _draw_room(ci: CanvasItem, r: Rect2, nd: Dictionary, style: Dictionary) -> void:
	var p: Dictionary = LxPalette.PAL
	var vis: bool = bool(nd.get("visited", false))
	var cur: bool = bool(nd.get("current", false))
	ci.draw_rect(r.grow(1.0), p["void"])
	if not vis:
		ci.draw_rect(r, p["dusk"])
		ci.draw_rect(r.grow(-1.0), p["night"])
		return
	ci.draw_rect(r, (p["gold"] if cur else LxMapStyle.col(style, "rim")) as Color)
	LxMapStyle.draw_floor(ci, r.grow(-1.0), style)


## A doorway between neighbours, or a corridor (with steps) across empty cells: a 3 px passage in floor colour that
## cuts through both walls, outlined in void.
static func _draw_link(ci: CanvasItem, pa: Vector2, pb: Vector2, side: Vector2i, floor_c: Color, grain: Color, corridor: bool) -> void:
	var v: Color = LxPalette.PAL["void"] as Color
	var segs: Array[Rect2] = []
	var vertical: bool = side.y != 0
	var a2: Vector2 = pa - Vector2(side); var b2: Vector2 = pb + Vector2(side)
	if vertical:
		var mid: float = roundf((a2.y + b2.y) * 0.5)
		segs.append(_seg(Vector2(a2.x, a2.y), Vector2(a2.x, mid)))
		segs.append(_seg(Vector2(a2.x, mid), Vector2(b2.x, mid)))
		segs.append(_seg(Vector2(b2.x, mid), Vector2(b2.x, b2.y)))
	else:
		var midx: float = roundf((a2.x + b2.x) * 0.5)
		segs.append(_seg(Vector2(a2.x, a2.y), Vector2(midx, a2.y)))
		segs.append(_seg(Vector2(midx, a2.y), Vector2(midx, b2.y)))
		segs.append(_seg(Vector2(midx, b2.y), Vector2(b2.x, b2.y)))
	for sg: Rect2 in segs:
		if sg.has_area(): ci.draw_rect(sg.grow(1.0), v)
	for sg2: Rect2 in segs:
		if not sg2.has_area(): continue
		ci.draw_rect(sg2, floor_c)
		if corridor:
			var n: int = int(sg2.size.y if sg2.size.y > sg2.size.x else sg2.size.x)
			for i: int in range(1, n, 2):
				if sg2.size.y > sg2.size.x: ci.draw_rect(Rect2(sg2.position.x, sg2.position.y + float(i), sg2.size.x, 1.0), grain)
				else: ci.draw_rect(Rect2(sg2.position.x + float(i), sg2.position.y, 1.0, sg2.size.y), grain)


## A 3 px wide strip between two points on one axis (empty if they coincide on the long axis).
static func _seg(a: Vector2, b: Vector2) -> Rect2:
	if absf(a.x - b.x) < 0.5 and absf(a.y - b.y) < 0.5:
		return Rect2(a - Vector2.ONE, Vector2(3.0, 3.0))
	if absf(a.x - b.x) < 0.5:
		return Rect2(a.x - 1.0, minf(a.y, b.y), 3.0, absf(a.y - b.y) + 1.0)
	return Rect2(minf(a.x, b.x), a.y - 1.0, absf(a.x - b.x) + 1.0, 3.0)


## A gap in the wall plus the passage's icon just inside the room (same colour at both ends of one passage).
static func _draw_passage_icon(ci: CanvasItem, pt: Vector2, side: Vector2i, kind: String, pc: Color, in_room: bool) -> void:
	if in_room:
		ci.draw_rect(Rect2(pt - Vector2.ONE, Vector2(3.0, 3.0)), pc)
	LxMapGlyphs.draw_shape(ci, kind, _inset(pt, side, 5.0), pc, LxPalette.PAL["cream"] as Color)


## A small cream arrow out of a door that leaves the dungeon.
static func _draw_out_arrow(ci: CanvasItem, pt: Vector2, side: Vector2i) -> void:
	var rows: Array[Rect2] = []
	for i: int in range(3):
		var c: Vector2 = pt + Vector2(side) * float(4 - i)
		rows.append(Rect2(c.x - float(i), c.y, float(i * 2 + 1), 1.0) if side.y != 0 else Rect2(c.x, c.y - float(i), 1.0, float(i * 2 + 1)))
	for r: Rect2 in rows:
		ci.draw_rect(r.grow(1.0), LxPalette.PAL["void"])
	for r2: Rect2 in rows:
		ci.draw_rect(r2, LxPalette.PAL["cream"])


## Boss and key marks, locks and Wick (at his real place in the room, pointing where he faces).
static func _draw_marks(ci: CanvasItem, nodes: Dictionary, boxes: Dictionary, shown: Dictionary, dmeta: Dictionary, locks: Array[Vector2], elapsed: float) -> void:
	var boss_dead: bool = LxMapDungeon._is_boss_dead(str(dmeta.get("boss", "")))
	var mini_dead: bool = LxMapDungeon._is_boss_dead(str(dmeta.get("mini_boss", "")))
	var wick_at := Vector2(-1.0, -1.0)
	for r_v: Variant in shown.keys():
		var nd: Dictionary = nodes[r_v] as Dictionary
		var box: Rect2 = boxes[r_v] as Rect2
		var c: Vector2 = box.get_center().round()
		var vis: bool = bool(nd.get("visited", false))
		var has_b: bool = bool(nd.get("has_boss", false))
		if has_b or (bool(nd.get("has_mini", false)) and (vis or bool(nd.get("adjacent", false)))):
			LxMapGlyphs.draw_marker(ci, "boss", c, boss_dead if has_b else mini_dead)
		var cur: bool = bool(nd.get("current", false))
		if vis and (bool(nd.get("has_key", false)) or bool(nd.get("has_boss_key", false))):
			LxMapGlyphs.draw_marker(ci, "key", c + (Vector2(-7.0, 0.0) if cur else Vector2.ZERO), true)
		if cur:
			wick_at = _wick_point(box, nd)
			_draw_way_back(ci, box, nd)
	for lp: Vector2 in locks:
		LxMapGlyphs.draw_marker(ci, "lock", lp, true)
	if wick_at.x >= 0.0:
		var facing: Vector2 = Vector2.DOWN
		if Lx.player != null and is_instance_valid(Lx.player) and Lx.player.get("facing") is Vector2:
			facing = Lx.player.get("facing") as Vector2
		LxMapGlyphs.draw_wick(ci, wick_at, facing, elapsed)


## The door Wick came into the current room by, on the room's box: a pale chevron pointing out (LxMapWayBack).
static func _draw_way_back(ci: CanvasItem, box: Rect2, nd: Dictionary) -> void:
	var wb: Dictionary = LxMapWayBack.entry_exit()
	var bs: Vector2 = nd.get("bounds", Vector2.ZERO) as Vector2
	if wb.is_empty() or bs.x <= 1.0 or bs.y <= 1.0:
		return
	var side: Vector2i = wb["side"] as Vector2i
	var r: Rect2 = wb["rect"] as Rect2
	var tc: float = r.get_center().x / bs.x if side.y != 0 else r.get_center().y / bs.y
	var t0: float = r.position.x / bs.x if side.y != 0 else r.position.y / bs.y
	var pt: Vector2 = door_point(box, nd, {"side": side, "tc": tc, "t0": t0})
	LxMapWayBack.draw_chevron(ci, pt - Vector2(side) * 3.0, side)


static func _wick_point(box: Rect2, nd: Dictionary) -> Vector2:
	var bs: Vector2 = nd.get("bounds", Vector2.ZERO) as Vector2
	if Lx.player == null or not is_instance_valid(Lx.player) or bs.x <= 1.0 or bs.y <= 1.0 or not (Lx.player is Node2D):
		return box.get_center().round()
	var wp: Vector2 = (Lx.player as Node2D).global_position
	return Vector2(box.position.x + clampf(wp.x / bs.x, 0.0, 1.0) * box.size.x, box.position.y + clampf(wp.y / bs.y, 0.0, 1.0) * box.size.y).round().clamp(box.position + Vector2(3.0, 3.0), box.end - Vector2(4.0, 4.0))


## The passage kinds a floor has among the rooms Wick has seen (for the legend), in a fixed order.
static func passage_kinds(graph: Dictionary) -> Array[String]:
	var found: Dictionary = {}
	var nodes: Dictionary = graph.get("nodes", {}) as Dictionary
	for nd_v: Variant in nodes.values():
		var nd: Dictionary = nd_v as Dictionary
		if not bool(nd.get("visited", false)):
			continue
		for ex_v: Variant in (nd.get("exits", []) as Array):
			var k: String = str((ex_v as Dictionary).get("kind", "door"))
			if k != "door": found[k] = true
	var out: Array[String] = []
	for k2: String in ["lift", "stair", "chute"]:
		if found.has(k2): out.append(k2)
	return out
