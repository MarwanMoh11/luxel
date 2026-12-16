class_name LxDropMask
extends RefCounted
## DARKFIX round 2 (docs/fullgame/bigscreen/WP_DARKFIX.md, 2026-12-16; Marwan: "why does it still look like its a drawn
## shade even eats up a part of the grass irregularly"). Refine's lighting knew the drop (pit, void, phantom: no light,
## no readable floor) only per 16 px tile, so its dark followed the tile grid, not the painted cliff edge: it ate grass
## and paving the art paints as ground, and missed cliff faces painted on ground tiles. This builds, once per outdoor
## room, a mask at one texel a world px from the ground art itself:
##  - every fall tile starts as drop, every other tile as ground;
##  - from the fall tiles the drop floods into the neighbouring walkable tiles over pixels the art paints as a drop
##    (navy sky, plum cliff face: no green, no pale paving), up to DROP_IN px (a 3/4 cliff face sits there);
##  - from the walkable tiles the ground floods back into the fall tiles over pixels painted as ground (grass, paving,
##    a lip), up to GROUND_IN px;
##  - one majority pass cleans single pixels (a vine on the cliff, a speck).
## Walls stop light by tile as before, but outdoors a wall tile's pixels painted as ground (green hedges, woods, grass
## ledges) take the light and the readable floor like ground; masonry and stone stay walls (mask G). Interiors keep the tile drop (their floors are plum, like a
## cliff). Also a small blurred copy of the ground (`sky`): in the deep night the shader lays a drop's painted dithers
## (the sky's gradients) over it, one smooth dark instead of a dot field. `-- dropmask=0` turns both off.

const DROP_IN: int = 20
const GROUND_IN: int = 10
const SKY_DIV: int = 8 ## the sky copy is the drop's own colours averaged over 8x8 px cells, read bilinear
const CACHE_MAX: int = 6
const FALL: Dictionary = {"pit": true, "void": true, "phantom": true}

static var on: bool = not OS.get_cmdline_user_args().has("dropmask=0")
static var last_build_ms: float = 0.0
static var _cache: Dictionary = {} # key -> {"drop": ImageTexture, "sky": ImageTexture, "px": Vector2}


## The room's mask and sky (built on first use, cached); {} when off, indoors or without ground art.
static func get_for(region: LxRegionLoader, indoor: bool) -> Dictionary:
	if not on or indoor or region == null or not is_instance_valid(region) or region.width <= 0 or region.height <= 0:
		return {}
	var key: String = "%s:%s|%d" % [str(region.get("current_island_id")), str(region.get("current_region_id")), region.grid.hash()]
	if _cache.has(key):
		return _cache[key] as Dictionary
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	var t0: int = Time.get_ticks_usec()
	var d: Dictionary = _build(region)
	last_build_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	_cache[key] = d
	return d


## Sends the mask to a refine material (drop_on 0 when there is none).
static func send(mat: ShaderMaterial, region: LxRegionLoader, indoor: bool) -> void:
	var d: Dictionary = get_for(region, indoor)
	if d.is_empty():
		mat.set_shader_parameter("drop_on", 0.0)
		return
	mat.set_shader_parameter("drop_tex", d["drop"])
	mat.set_shader_parameter("mason_tex", d["mason"])
	mat.set_shader_parameter("sky_tex", d["sky"])
	mat.set_shader_parameter("drop_px", d["px"])
	mat.set_shader_parameter("drop_on", 1.0)


## True where the art paints a drop: dark navy or plum (blue over green), never green ground or pale stone.
static func _groundish(r: int, g: int, b: int) -> bool:
	return g > r and g * 20 >= b * 19


static func _dropish(r: int, g: int, b: int) -> bool:
	return 0.299 * r + 0.587 * g + 0.114 * b < 107.0 and g * 11 < b * 10


static func _build(region: LxRegionLoader) -> Dictionary:
	var ts: int = region.tile_size
	var tw: int = region.width
	var th: int = region.height
	var png: String = "res://luxel/art/islands/%s/%s_ground.png" % [str(region.get("current_island_id")), str(region.get("current_region_id"))]
	var ground: Image = LxPaintedShore._load_image(png)
	if ground == null or ts <= 0:
		return {}
	var w: int = tw * ts
	var h: int = th * ts
	if ground.get_width() != w or ground.get_height() != h:
		return {}
	ground = ground.duplicate() as Image
	ground.convert(Image.FORMAT_RGB8)
	var px: PackedByteArray = ground.get_data()
	var fall := PackedByteArray() # per tile: 1 fall, 2 walkable, 0 wall
	fall.resize(tw * th)
	var any: bool = false
	for ty: int in th:
		var row: PackedStringArray = region.grid[ty]
		for tx: int in tw:
			var t: String = row[tx] if tx < row.size() else "void"
			if FALL.has(t):
				fall[ty * tw + tx] = 1
				any = true
			elif not LxMapFormat.is_solid_tile(t) or t in ["water", "tide", "rail", "grate"]:
				fall[ty * tw + tx] = 2
	if not any:
		return {}
	var mimg := Image.create(w, h, false, Image.FORMAT_L8) # per px: 255 drop, 0 ground
	for ty: int in th:
		for tx: int in tw:
			if fall[ty * tw + tx] == 1:
				mimg.fill_rect(Rect2i(tx * ts, ty * ts, ts, ts), Color(1.0, 1.0, 1.0))
	var m: PackedByteArray = mimg.get_data()
	# the drop floods into walkable tiles next to a fall tile, over drop-painted pixels; then the ground floods back
	m = _flood(m, px, fall, w, h, tw, ts, true)
	m = _flood(m, px, fall, w, h, tw, ts, false)
	m = _majority(m, fall, w, h, tw, ts)
	var mz := PackedByteArray() # masonry: a wall tile's pixels not painted as ground
	mz.resize(w * h)
	for ty: int in th:
		for tx: int in tw:
			if fall[ty * tw + tx] != 0:
				continue
			for y: int in range(ty * ts, ty * ts + ts):
				var k: int = y * w + tx * ts
				for x: int in ts:
					if not _groundish(px[(k + x) * 3], px[(k + x) * 3 + 1], px[(k + x) * 3 + 2]):
						mz[k + x] = 255
	var mi := Image.create_from_data(w, h, false, Image.FORMAT_L8, m)
	var zi := Image.create_from_data(w, h, false, Image.FORMAT_L8, mz)
	var sky: Image = _sky(ground, px, m, fall, w, h, tw, ts)
	return {"drop": ImageTexture.create_from_image(mi), "mason": ImageTexture.create_from_image(zi),
		"sky": ImageTexture.create_from_image(sky), "px": Vector2(w, h)}


## The drop's colours averaged per SKY_DIV cell: the plain downscale where a cell is all drop; where drop meets ground,
## the drop pixels only (ground cells there take the room's mean drop colour), so no grass or paving bleeds into it.
static func _sky(ground: Image, px: PackedByteArray, m: PackedByteArray, fall: PackedByteArray, w: int, h: int, tw: int,
		ts: int) -> Image:
	var cw: int = maxi(1, w / SKY_DIV)
	var ch: int = maxi(1, h / SKY_DIV)
	var sky: Image = ground.duplicate() as Image
	sky.resize(cw, ch, Image.INTERPOLATE_TRILINEAR)
	var th: int = h / ts
	var tot := Vector3.ZERO
	var tot_n: int = 0
	var fix: Array[Vector2i] = []
	for ty: int in th:
		for tx: int in tw:
			var ft: int = fall[ty * tw + tx]
			var edge: bool = false
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					var nx: int = tx + dx
					var ny: int = ty + dy
					if nx >= 0 and ny >= 0 and nx < tw and ny < th and (fall[ny * tw + nx] == 1) != (ft == 1):
						edge = true
			if not edge:
				continue
			for cy: int in range(ty * ts / SKY_DIV, (ty * ts + ts) / SKY_DIV):
				for cx: int in range(tx * ts / SKY_DIV, (tx * ts + ts) / SKY_DIV):
					var acc := Vector3.ZERO
					var n: int = 0
					for y: int in range(cy * SKY_DIV, cy * SKY_DIV + SKY_DIV):
						for x: int in range(cx * SKY_DIV, cx * SKY_DIV + SKY_DIV):
							var k: int = y * w + x
							if m[k] == 255:
								acc += Vector3(px[k * 3], px[k * 3 + 1], px[k * 3 + 2])
								n += 1
					if n > 0:
						sky.set_pixel(cx, cy, Color(acc.x / n / 255.0, acc.y / n / 255.0, acc.z / n / 255.0))
						tot += acc
						tot_n += n
					else:
						fix.append(Vector2i(cx, cy))
	if tot_n > 0:
		var mean := Color(tot.x / tot_n / 255.0, tot.y / tot_n / 255.0, tot.z / tot_n / 255.0)
		for c: Vector2i in fix:
			sky.set_pixel(c.x, c.y, mean)
	return sky


## One flood. into_ground: from drop px into walkable tiles bordering a fall tile, over drop-painted px, DROP_IN deep;
## else from ground px into fall tiles bordering a walkable tile, over ground-painted px, GROUND_IN deep.
static func _flood(m: PackedByteArray, px: PackedByteArray, fall: PackedByteArray, w: int, h: int, tw: int, ts: int,
		into_ground: bool) -> PackedByteArray:
	var th: int = h / ts
	var src_v: int = 255 if into_ground else 0
	var dst_tile: int = 2 if into_ground else 1
	var other_tile: int = 1 if into_ground else 2
	var depth_max: int = DROP_IN if into_ground else GROUND_IN
	var band := PackedByteArray() # per tile: 1 = the flood may enter it (a dst tile bordering an other tile)
	band.resize(fall.size())
	for ty: int in th:
		for tx: int in tw:
			if fall[ty * tw + tx] != dst_tile:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				var nx: int = tx + d.x
				var ny: int = ty + d.y
				if nx >= 0 and ny >= 0 and nx < tw and ny < th and fall[ny * tw + nx] == other_tile:
					band[ty * tw + tx] = 1
					break
	var q := PackedInt32Array()
	var dep := PackedByteArray()
	dep.resize(w * h)
	for ty: int in th:
		for tx: int in tw:
			if band[ty * tw + tx] != 1:
				continue
			# seeds: the source pixels just outside this tile's edge
			for i: int in ts:
				for p: Vector2i in [Vector2i(tx * ts - 1, ty * ts + i), Vector2i(tx * ts + ts, ty * ts + i), Vector2i(tx * ts + i, ty * ts - 1), Vector2i(tx * ts + i, ty * ts + ts)]:
					if p.x >= 0 and p.y >= 0 and p.x < w and p.y < h and m[p.y * w + p.x] == src_v:
						q.append(p.y * w + p.x)
	var head: int = 0
	while head < q.size():
		var k: int = q[head]
		head += 1
		var dk: int = dep[k]
		if dk >= depth_max:
			continue
		var x: int = k % w
		var y: int = k / w
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var n: int = ny * w + nx
			if m[n] == src_v or band[(ny / ts) * tw + nx / ts] != 1:
				continue
			var dropish: bool = _dropish(px[n * 3], px[n * 3 + 1], px[n * 3 + 2])
			if dropish != into_ground:
				continue
			m[n] = src_v
			dep[n] = dk + 1
			q.append(n)
	return m


## Single stray pixels (a vine on a cliff face, a speck) take their neighbourhood's side; only in tiles where the two
## classes meet.
static func _majority(m: PackedByteArray, fall: PackedByteArray, w: int, h: int, tw: int, ts: int) -> PackedByteArray:
	var th: int = h / ts
	var out: PackedByteArray = m.duplicate()
	for ty: int in th:
		for tx: int in tw:
			var ft: int = fall[ty * tw + tx]
			if ft == 0:
				continue
			var edge: bool = false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = tx + d.x
				var ny: int = ty + d.y
				if nx >= 0 and ny >= 0 and nx < tw and ny < th and fall[ny * tw + nx] != 0 and fall[ny * tw + nx] != ft:
					edge = true
			if not edge:
				continue
			for y: int in range(maxi(1, ty * ts), mini(h - 1, ty * ts + ts)):
				for x: int in range(maxi(1, tx * ts), mini(w - 1, tx * ts + ts)):
					var k: int = y * w + x
					var c: int = int(m[k - w - 1] == 255) + int(m[k - w] == 255) + int(m[k - w + 1] == 255) + int(m[k - 1] == 255) \
						+ int(m[k + 1] == 255) + int(m[k + w - 1] == 255) + int(m[k + w] == 255) + int(m[k + w + 1] == 255)
					if m[k] == 255 and c <= 2:
						out[k] = 0
					elif m[k] == 0 and c >= 6:
						out[k] = 255
	return out
