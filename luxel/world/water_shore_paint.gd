class_name LxPaintedShore
extends RefCounted
## Shore foam, glints and falling water that follow a painted ground's own banks (Bell Isle's river, pond and
## waterfall, the gardens fountain, Chime Town's pond). The ground painters draw organic, off-grid banks, so the
## tile-edge foam of LxWaterFx sat on painted grass; here the water is read from the ground PNG itself: inside and
## around the water tiles, a pixel is water when it is one of the four water colours (deep, blue, sky, ice: the only
## palette colours with b > g > r and b >= 100). Specks under MIN_BLOB pixels (lamp glass, rock highlights) are
## dropped. Built once per ground and cached.

const PAL: Dictionary = LxPalette.PAL
const MIN_BLOB: int = 150
const GLINT_EVERY: int = 64 # about one glint per this many open-water pixels
const ROW_BUCKET_PX: int = 64

static var _cache: Dictionary = {} # png path -> built Dictionary

var edges: PackedInt32Array = PackedInt32Array() # x | y << 12 | (nx + 1) << 24 | (ny + 1) << 26
var glints: Array[Dictionary] = [] # {x, y, w, phase, spd, run}
var falls: Array[Dictionary] = []  # {x, y0, y1, phase}
var _edge_rows: Dictionary = {}
var _glint_rows: Dictionary = {}


func is_empty() -> bool:
	return edges.is_empty() and glints.is_empty() and falls.is_empty()


## grid = tile types, ts = tile size. Returns false when the ground can't be read.
func build(png_path: String, grid: Array[PackedStringArray], ts: int) -> bool:
	var data: Dictionary = _cache.get(png_path, {}) as Dictionary
	if data.is_empty():
		var img: Image = _load_image(png_path)
		if img == null:
			return false
		data = _scan(img, grid, ts)
		_cache[png_path] = data
	edges = data["edges"] as PackedInt32Array
	glints.assign(data["glints"] as Array)
	falls.assign(data["falls"] as Array)
	_edge_rows.clear()
	_glint_rows.clear()
	for i: int in range(edges.size()):
		var rk: int = ((edges[i] >> 12) & 0xFFF) / ROW_BUCKET_PX
		if not _edge_rows.has(rk): _edge_rows[rk] = PackedInt32Array()
		(_edge_rows[rk] as PackedInt32Array).append(i)
	for gl: Dictionary in glints:
		var rk2: int = int(gl["y"]) / ROW_BUCKET_PX
		if not _glint_rows.has(rk2): _glint_rows[rk2] = []
		(_glint_rows[rk2] as Array).append(gl)
	return true


static func _load_image(png_path: String) -> Image:
	var img: Image = null
	if ResourceLoader.exists(png_path):
		var tex: Resource = ResourceLoader.load(png_path)
		if tex is Texture2D:
			img = (tex as Texture2D).get_image()
	if (img == null or img.is_empty()) and FileAccess.file_exists(png_path):
		img = Image.new()
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(png_path)) != OK:
			img = null
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


static func _scan(img: Image, grid: Array[PackedStringArray], ts: int) -> Dictionary:
	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var px: PackedByteArray = img.get_data()
	var th: int = grid.size()
	var tw: int = grid[0].size() if th > 0 else 0
	# 1. Candidate pixels: tiles within one tile of water (painted banks run past the tile edges) plus, below the
	#    water, the open sky a waterfall pours into.
	var near := PackedByteArray(); near.resize(tw * th)
	for ty: int in range(th):
		for tx: int in range(tw):
			var t: String = grid[ty][tx]
			if t != "water" and t != "tide": continue
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var nx: int = tx + dx
					var ny: int = ty + dy
					if nx >= 0 and ny >= 0 and nx < tw and ny < th and near[ny * tw + nx] == 0: near[ny * tw + nx] = 1
			var fy: int = ty + 1
			while fy < th and (grid[fy][tx] == "void" or grid[fy][tx] == "pit"):
				near[fy * tw + tx] = 2
				fy += 1
	var wat := PackedByteArray(); wat.resize(iw * ih)
	var cand := PackedInt32Array() # every pixel inside a candidate tile (steps 2 and 3 walk only these)
	for ty2: int in range(th):
		for tx2: int in range(tw):
			var nv: int = near[ty2 * tw + tx2]
			if nv == 0: continue
			for y: int in range(ty2 * ts, mini(ih, ty2 * ts + ts)):
				var row: int = y * iw
				for x: int in range(tx2 * ts, mini(iw, tx2 * ts + ts)):
					cand.append(row + x)
					var o: int = (row + x) * 4
					var r: int = px[o]
					var g: int = px[o + 1]
					var b: int = px[o + 2]
					if b >= 100 and b > g and g > r:
						wat[row + x] = nv # 1 = water, 2 = falling water
					elif nv == 2 and r >= 240 and g >= 230: # cream spray inside the fall
						wat[row + x] = 2
	# 2. Drop specks (lamp glass, rock highlights): flood-fill blobs, clear the small ones.
	var npx: int = iw * ih
	var seen := PackedByteArray(); seen.resize(npx)
	var stack := PackedInt32Array()
	var blob := PackedInt32Array()
	for i: int in cand:
		if wat[i] == 0 or seen[i] != 0: continue
		blob.clear()
		stack.append(i)
		seen[i] = 1
		while not stack.is_empty():
			var c: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			blob.append(c)
			var cx: int = c % iw
			if c >= iw and wat[c - iw] != 0 and seen[c - iw] == 0:
				seen[c - iw] = 1
				stack.append(c - iw)
			if c + iw < npx and wat[c + iw] != 0 and seen[c + iw] == 0:
				seen[c + iw] = 1
				stack.append(c + iw)
			if cx > 0 and wat[c - 1] != 0 and seen[c - 1] == 0:
				seen[c - 1] = 1
				stack.append(c - 1)
			if cx < iw - 1 and wat[c + 1] != 0 and seen[c + 1] == 0:
				seen[c + 1] = 1
				stack.append(c + 1)
		if blob.size() < MIN_BLOB:
			for c2: int in blob: wat[c2] = 0
	# 3. Edges (water with land beside it, never inside a fall), glints (open water), falls (columns).
	var out_edges := PackedInt32Array()
	var out_glints: Array[Dictionary] = []
	var fall_cols: Dictionary = {}
	for ci: int in cand:
		var w3: int = wat[ci]
		if w3 == 0: continue
		var y3: int = ci / iw
		var x3: int = ci - y3 * iw
		if y3 < 2 or y3 >= ih - 2 or x3 < 1 or x3 >= iw - 1: continue
		var row3: int = y3 * iw
		if w3 == 2:
			var fc: Vector2i = fall_cols.get(x3, Vector2i(y3, y3)) as Vector2i
			fall_cols[x3] = Vector2i(mini(fc.x, y3), maxi(fc.y, y3))
			continue
		var up: bool = wat[row3 - iw + x3] != 0
		var dn: bool = wat[row3 + iw + x3] != 0
		var lf: bool = wat[row3 + x3 - 1] != 0
		var rt: bool = wat[row3 + x3 + 1] != 0
		if not (up and dn and lf and rt):
			var nx3: int = (1 if rt else 0) - (1 if lf else 0)
			var ny3: int = (1 if dn else 0) - (1 if up else 0)
			out_edges.append(x3 | (y3 << 12) | ((nx3 + 1) << 24) | ((ny3 + 1) << 26))
			continue
		var hv: int = _hash2(x3, y3)
		if hv % GLINT_EVERY != 0: continue
		var gw: int = 2 + (hv >> 8) % 3
		var ok: bool = true
		for k: int in range(-2, gw + 2):
			if x3 + k <= 0 or x3 + k >= iw or wat[row3 + x3 + k] != 1 or wat[row3 - iw * 2 + x3 + k] != 1 \
					or (y3 + 2 < ih and wat[row3 + iw * 2 + x3 + k] != 1):
				ok = false
				break
		if not ok: continue
		out_glints.append({"x": float(x3), "y": float(y3), "w": float(gw),
			"phase": float(hv % 628) * 0.01, "spd": 1.0 + float((hv >> 12) % 4) * 0.3,
			"run": _run_down(wat, iw, ih, x3, y3, gw)})
	var out_falls: Array[Dictionary] = []
	for fx: Variant in fall_cols.keys():
		var span: Vector2i = fall_cols[fx] as Vector2i
		if span.y - span.x < 6: continue
		var hf: int = (int(fx) * 2654435761) & 0x7FFFFFFF
		out_falls.append({"x": float(fx), "y0": float(span.x), "y1": float(span.y), "phase": float(hf % 997) * 0.1,
			"spd": 52.0 + float(hf % 5) * 9.0})
	return {"edges": out_edges, "glints": out_glints, "falls": out_falls}


static func _hash2(x: int, y: int) -> int:
	var h: int = (x * 374761393 + y * 668265263) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	return (h ^ (h >> 16)) & 0x7FFFFFFF


## How far a glint can drift downstream and stay in open water: long only in a river (a tall, narrow body),
## 0 in a pond or basin, so still water shimmers in place and the river flows.
static func _run_down(wat: PackedByteArray, iw: int, ih: int, x: int, y: int, gw: int) -> float:
	var down: int = 0
	while down < 64 and y + down + 3 < ih:
		var row: int = (y + down + 3) * iw
		if wat[row + x] != 1 or wat[row + x + gw - 1] != 1: break
		down += 1
	var up: int = 0
	while up < 64 and y - up - 3 > 0:
		if wat[(y - up - 3) * iw + x] != 1: break
		up += 1
	var lw: int = 0
	while lw < 64 and x - lw - 1 > 0 and wat[y * iw + x - lw - 1] == 1: lw += 1
	var rw: int = 0
	while rw < 64 and x + gw + rw < iw and wat[y * iw + x + gw + rw] == 1: rw += 1
	if up + down < 80 or float(lw + rw) * 1.6 >= float(up + down): return 0.0 # not a narrow, long run: still water
	return float(mini(down, 14))


func draw_on(ci: CanvasItem, clock: float, min_x: float, max_x: float, min_y: float, max_y: float, calm: bool) -> void:
	var foam_hi: Color = PAL["cream"] as Color
	var foam_mid: Color = PAL["ice"] as Color
	var r0: int = int(floorf((min_y - 4.0) / float(ROW_BUCKET_PX)))
	var r1: int = int(floorf((max_y + 4.0) / float(ROW_BUCKET_PX)))
	var spd: float = 1.7 if calm else 2.3
	for rk: int in range(r0, r1 + 1):
		var idx_v: Variant = _edge_rows.get(rk, null)
		if not (idx_v is PackedInt32Array): continue
		for i: int in (idx_v as PackedInt32Array):
			var e: int = edges[i]
			var ex: float = float(e & 0xFFF)
			var ey: float = float((e >> 12) & 0xFFF)
			if ex < min_x or ex > max_x or ey < min_y or ey > max_y: continue
			# a slow swell rolls along the bank: about a third of the edge is foam at any moment
			var s: float = sin(clock * spd - ex * 0.083 - ey * 0.061 + float((e * 7) % 13) * 0.12)
			if s < 0.42: continue
			draw_px(ci, ex, ey, foam_hi if s > 0.86 else foam_mid)
			if s > 0.93:
				var nx: float = float(((e >> 24) & 3) - 1)
				var ny: float = float(((e >> 26) & 3) - 1)
				draw_px(ci, ex + nx, ey + ny, foam_mid)
	var gl_hi: Color = PAL["cream"] as Color
	var gl_mid: Color = PAL["ice"] as Color
	var gl_lo: Color = PAL["sky"] as Color
	for rk2: int in range(r0, r1 + 1):
		var g_arr: Variant = _glint_rows.get(rk2, null)
		if not (g_arr is Array): continue
		for gl_v: Variant in (g_arr as Array):
			var gl: Dictionary = gl_v as Dictionary
			var gx: float = float(gl["x"])
			var gy: float = float(gl["y"])
			if gx < min_x or gx > max_x or gy < min_y or gy > max_y: continue
			var run: float = float(gl["run"])
			var s2: float = sin(clock * float(gl["spd"]) + float(gl["phase"]))
			if run > 0.0:
				# the river: the glint rides the current down and fades out at the end of its run
				var t: float = fposmod(clock * (9.0 + float(gl["spd"]) * 4.0) + float(gl["phase"]) * 7.0, run + 6.0)
				if t > run: continue
				var fade: float = minf(t, run - t)
				var col: Color = gl_hi if (fade > 4.0 and s2 > 0.6) else (gl_mid if fade > 2.0 else gl_lo)
				ci.draw_rect(Rect2(gx, roundf(gy + t), float(gl["w"]), 1.0), col)
			else:
				if s2 < -0.1: continue
				var wpx: float = float(gl["w"]) if s2 > 0.4 else maxf(1.0, float(gl["w"]) - 1.0)
				ci.draw_rect(Rect2(roundf(gx + s2 * 1.4), gy, wpx, 1.0), gl_hi if s2 > 0.8 else (gl_mid if s2 > 0.35 else gl_lo))
	for fl: Dictionary in falls:
		var fx: float = float(fl["x"])
		if fx < min_x or fx > max_x: continue
		var y0: float = float(fl["y0"])
		var y1: float = float(fl["y1"])
		if y1 < min_y or y0 > max_y: continue
		var span: float = maxf(1.0, y1 - y0)
		# two streaks per column fall the height of the ribbon and start again at the lip
		for k: int in range(2):
			var t2: float = fposmod(clock * float(fl["spd"]) + float(fl["phase"]) + float(k) * span * 0.5, span + 10.0)
			if t2 > span: continue
			# a darker run of water rushing down the bright ribbon, a cream head on it
			var ln: float = minf(3.0 + floorf(t2 / span * 4.0), y1 - y0 - t2 + 1.0)
			var hy: float = roundf(y0 + t2)
			ci.draw_rect(Rect2(fx, hy - ln, 1.0, ln), gl_lo if t2 > span * 0.2 else gl_mid)
			ci.draw_rect(Rect2(fx, hy, 1.0, 1.0), gl_hi)


static func draw_px(ci: CanvasItem, x: float, y: float, col: Color) -> void:
	ci.draw_rect(Rect2(x, y, 1.0, 1.0), col)
