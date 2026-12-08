class_name LxMgRoute
extends RefCounted
## The garden butlers' footpaths (1:manor_gardens, mg_butler): A* over the walkable tiles that don't block sight (yew,
## walls and rose beds are never walked through), then pulled tight where a 12 px wide body walks straight.

## A* over walkable tiles (8-way, no corner cutting), then pulled tight where a 12 px wide body walks straight.
static func plan(region: Node, a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if region == null or not (region is LxRegionLoader):
		out.append(b)
		return out
	var rl: LxRegionLoader = region as LxRegionLoader
	var ts: float = float(rl.tile_size)
	var sa := Vector2i(int(a.x / ts), int(a.y / ts))
	var sb := Vector2i(int(b.x / ts), int(b.y / ts))
	var came: Dictionary = {sa: sa}
	var cost: Dictionary = {sa: 0.0}
	var open: Array = [[0.0, sa]]
	while not open.is_empty():
		var best: int = 0
		for i: int in range(open.size()):
			if float(open[i][0]) < float(open[best][0]):
				best = i
		var cur: Vector2i = open[best][1]
		open.remove_at(best)
		if cur == sb:
			break
		for dx: int in [-1, 0, 1]:
			for dy: int in [-1, 0, 1]:
				if dx == 0 and dy == 0:
					continue
				var n := Vector2i(cur.x + dx, cur.y + dy)
				if not _tile_free(rl, n):
					continue
				if dx != 0 and dy != 0 and (not _tile_free(rl, Vector2i(cur.x + dx, cur.y)) or not _tile_free(rl, Vector2i(cur.x, cur.y + dy))):
					continue
				var nc: float = float(cost[cur]) + (1.414 if dx != 0 and dy != 0 else 1.0)
				if not cost.has(n) or nc < float(cost[n]):
					cost[n] = nc
					came[n] = cur
					open.append([nc + Vector2(n).distance_to(Vector2(sb)), n])
	var pts: Array[Vector2] = [a]
	if came.has(sb):
		var chain: Array[Vector2i] = []
		var c: Vector2i = sb
		while c != sa:
			chain.append(c)
			c = came[c]
		chain.reverse()
		for k: int in range(chain.size() - 1):
			pts.append((Vector2(chain[k]) + Vector2(0.5, 0.5)) * ts)
	pts.append(b)
	var i2: int = 0
	while i2 < pts.size() - 1:
		var j: int = pts.size() - 1
		while j > i2 + 1 and not _walk_line(rl, pts[i2], pts[j]):
			j -= 1
		out.append(pts[j])
		i2 = j
	return out


static func _tile_free(rl: LxRegionLoader, t: Vector2i) -> bool:
	if t.x < 0 or t.y < 0 or t.x >= rl.width or t.y >= rl.height:
		return false
	var ts: float = float(rl.tile_size)
	var tt: Variant = rl.tile_at((Vector2(t) + Vector2(0.5, 0.5)) * ts)
	return not LxMapFormat.is_solid_tile(tt) and not LxMapFormat.blocks_sight_tile(tt)


static func _walk_line(rl: LxRegionLoader, a: Vector2, b: Vector2) -> bool:
	var n: int = maxi(1, int(a.distance_to(b) / 2.0))
	for k: int in range(n + 1):
		var p: Vector2 = a.lerp(b, float(k) / float(n))
		for o: Vector2 in [Vector2.ZERO, Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]:
			var tt: Variant = rl.tile_at(p + o)
			if LxMapFormat.is_solid_tile(tt) or LxMapFormat.blocks_sight_tile(tt):
				return false
	return true
