extends RefCounted
## The swarm's drawing (ARCADE_VS_SPEC.md 2.5): every visible swarm foe as one draw_texture_rect_region call, y-sorted
## by a counting sort over the visible rows with the props, Wick and the walking brains: the rows are cut into bands,
## each a node in the island's y-sorted Sort layer (sync_bands), plus the death pops; one GROUND layer of shadow marks under the walkers (shadow_step.gdshader,
## like the view's shadows). The code-drawn kinds are baked at setup into one palette-only atlas: per kind 2 frames
## x 5 twins (plain, flash = all cream, elite = a 1 px gold rim, ice = frozen, gloam = THE GLOAM TIDE's cold
## cinders). The Snuffer and the husk draw the Snuffer clips from snuffer_kit.gd (rimmed body, flash; frozen = the flash sheet
## tinted to ice). The death pops live here too (a ring of POP_CAP).
## Owned by HORDE.

const KINDS := preload("res://luxel/arcade/run/horde/horde_kinds.gd")
const SHADOW := preload("res://luxel/arcade/world/shadow_step.gd")
const CELL := 10 ## atlas cell (px): every code kind fits with its 1 px rim
const TWINS := 5 ## plain, flash, elite, ice, gloam
const PLAIN := 0
const FLASH := 1
const ELITE := 2
const ICE := 3
const GLOAM := 4
## THE GLOAM TIDE's tint: each palette key of a code kind -> the cold one it wears in the tide (cinders go blue-black
## with ice cores, so a tide reads apart from the gold-rimmed elites).
const GLOAM_KEYS := {"a": "mauve", "g": "ice", "c": "plum", "e": "sky", "w": "night", "r": "mauve", "t": "dusk",
	"m": "plum", "i": "sky", "s": "blue", "p": "night", "v": "void", "n": "void", "d": "night", "b": "dusk"}
const MARGIN := 24.0
const HOP_FPS := 12.0 ## the Snuffer hop: 12 frames a second
const DIRS: Array[String] = ["side", "front", "back"]
const SNUFF_LOOKS: Array[String] = ["tin", "soot", "dent"]

const POP_CAP := 40 ## death pops at once (a ring: the oldest is reused)

var horde ## arcade_horde.gd
var run
## the death pops (remnants), a ring of POP_CAP: feet, kind, age (s; >= 9 = done), look
var r_pos := PackedVector2Array()
var r_kind := PackedInt32Array()
var r_t := PackedFloat32Array()
var r_seed := PackedByteArray()
var r_next := 0
var atlas: ImageTexture
var ground_layer: Node2D
var last_us := 0 ## microseconds the last frame's sort and band paints took (the stress harness reads it)
var last_ground_us := 0
var drawn := 0 ## foes drawn in the last paint
var _code_size := {} # kind index -> Vector2 (the frame size without the rim)
var _frames := {} # kind index -> frames
var _clips: Array = [] # look * 3 + dir -> {"body": Texture2D, "flash": Texture2D, "size", "anchor"}
var _pop_clips: Array = [] # look -> death_pop front clip
var _ice_mod := Color.WHITE
var _is_code := PackedByteArray() # per kind
var _fps := PackedFloat32Array() # per kind
var _cy := PackedFloat32Array() # per kind
var _row_count := 240 ## visible height + the two margins and rounding slack
var _count := PackedInt32Array()
var _vis := PackedInt32Array()
var _rows := PackedInt32Array()
var _order := PackedInt32Array() # foe slots (or -1 - pop) by row
var _order_row := PackedInt32Array()
var _prop_y := PackedInt32Array() # every prop in Sort: its foot's y, and its picture's box
var _prop_box: Array[Rect2] = []
var _cut := PackedByteArray() # per visible row: something else stands there
var _bands: Array[Node2D] = [] # a pool; the first _band_from.size() - 1 are in use
var _band_from := PackedInt32Array() # per band in use: its first index in _order (and the end)


func setup(h) -> void:
	horde = h
	run = h.run
	r_pos.resize(POP_CAP)
	r_kind.resize(POP_CAP)
	r_t.resize(POP_CAP)
	r_seed.resize(POP_CAP)
	clear_pops()
	_bake()
	_load_clips()
	for k in KINDS.IDS.size():
		var code: bool = KINDS.KINDS[k]["look"] == "code"
		_is_code.append(1 if code else 0)
		_fps.append(float(KINDS.FPS.get(KINDS.IDS[k], HOP_FPS)))
		_cy.append(float(KINDS.KINDS[k]["cy"]))
	var cream: Color = LxPalette.PAL["cream"]
	var ice: Color = LxPalette.PAL["ice"]
	_ice_mod = Color(ice.r / cream.r, ice.g / cream.g, ice.b / cream.b) # cream flash x this = ice
	if LxView.look:
		_row_count = LxWideLook.MAX_VIEW.y + int(MARGIN * 2) + 1
	_count.resize(_row_count + 1)
	ground_layer = run.view.add_layer(run.view.Slot.GROUND, _paint_ground)
	ground_layer.material = SHADOW.material()
	for prop: Node in run.island.get_node("Sort").get_children():
		if prop is Sprite2D: # props never move
			var sp := prop as Sprite2D
			_prop_y.append(ceili(sp.position.y))
			_prop_box.append(Rect2(sp.position + sp.get_rect().position, sp.get_rect().size))
	_cut.resize(_row_count)
	run.view.syncs.append(sync_bands)


## The code kinds' atlas: rows kind * TWINS + twin, columns the frames; every pixel a palette colour.
func _bake() -> void:
	var codes: Array[int] = []
	for k in KINDS.IDS.size():
		if KINDS.KINDS[k]["look"] == "code":
			codes.append(k)
	var img := Image.create(CELL * 2, CELL * TWINS * KINDS.IDS.size(), false, Image.FORMAT_RGBA8)
	var pal: Dictionary = LxPalette.PAL
	for k in codes:
		var frames: Array = KINDS.PIXELS[KINDS.IDS[k]]
		_frames[k] = frames.size()
		_code_size[k] = Vector2((frames[0][0] as String).length(), (frames[0] as Array).size())
		for f in frames.size():
			var rows: Array = frames[f]
			var w: int = (rows[0] as String).length()
			var hgt := rows.size()
			var ox := f * CELL + (CELL - w) / 2
			for twin in TWINS:
				var oy := (k * TWINS + twin) * CELL + (CELL - hgt) / 2
				for y in hgt:
					var line: String = rows[y]
					for x in w:
						var ch := line[x]
						if ch == ".":
							continue
						var c: Color = pal[KINDS.KEYS[ch]]
						if twin == FLASH:
							c = pal["cream"]
						elif twin == GLOAM:
							c = pal[GLOAM_KEYS.get(ch, KINDS.KEYS[ch])]
						elif twin == ICE:
							c = pal["ice"] if ch != "v" and ch != "w" else pal["sky"]
						img.set_pixel(ox + x, oy + y, c)
				if twin == ELITE: # the gold rim: every clear pixel next to the body
					for y in range(-1, hgt + 1):
						for x in range(-1, w + 1):
							if _solid(rows, x, y):
								continue
							if _solid(rows, x - 1, y) or _solid(rows, x + 1, y) or _solid(rows, x, y - 1) or _solid(rows, x, y + 1):
								img.set_pixel(ox + x, oy + y, pal["gold"])
	atlas = ImageTexture.create_from_image(img)


static func _solid(rows: Array, x: int, y: int) -> bool:
	if y < 0 or y >= rows.size() or x < 0 or x >= (rows[0] as String).length():
		return false
	return (rows[y] as String)[x] != "."


## The swarm Snuffer's hop clips per look and view, and its death pop.
func _load_clips() -> void:
	var kit = run.enemies_host.kit("snuffer")
	for look in SNUFF_LOOKS:
		for dir in DIRS:
			var c: Dictionary = kit.clip("hop", dir, look)
			var rimmed: Dictionary = c["rimmed"]
			var tex: Dictionary = c["tex"]
			_clips.append({"body": rimmed.get("body", tex.get("body")), "flash": rimmed.get("flash", tex.get("flash")),
				"size": c["size"], "anchor": c["anchor"], "frames": int(c["frames"])})
		var p: Dictionary = kit.clip("death_pop", "front", look)
		var pr: Dictionary = p["rimmed"]
		var pt: Dictionary = p["tex"]
		_pop_clips.append({"body": pr.get("body", pt.get("body")), "size": p["size"], "anchor": p["anchor"],
			"ms": p["ms"], "frames": int(p["frames"]), "total": float(p["total"])})


# ---- Death pops ----------------------------------------------------------------------------------------------------

func clear_pops() -> void:
	r_t.fill(99.0)


## A swarm foe of kind `k` died with its feet at `p` (`s` = its look seed).
func add_pop(p: Vector2, k: int, s: int) -> void:
	r_pos[r_next] = p
	r_kind[r_next] = k
	r_t[r_next] = 0.0
	r_seed[r_next] = s
	r_next = (r_next + 1) % POP_CAP


func step_pops(dt: float) -> void:
	for j in POP_CAP:
		if r_t[j] < 9.0:
			r_t[j] += dt


## Which Snuffer look slot a foe wears.
func _look(k: int, s: int) -> int:
	if k == KINDS.HUSK:
		return 2
	return s & 1


# ---- Painters -----------------------------------------------------------------------------------------------------

## Sorts every visible foe and death pop by its feet's row and cuts the rows into bands wherever something else in the
## island's Sort layer stands (a prop's foot, Wick, a walking brain). A band's node stands at its cut in Sort, so its
## foes draw over what is behind them and under what is in front. Runs after every view sync (view.syncs).
func sync_bands() -> void:
	var t0 := Time.get_ticks_usec()
	var h = horde
	var rect: Rect2 = run.view_rect().grow(MARGIN)
	var top := int(rect.position.y)
	_count.fill(0)
	_vis.clear()
	_rows.clear()
	var pos: PackedVector2Array = h.pos
	var flags: PackedInt32Array = h.flags
	for i in int(h.n):
		if flags[i] & h.DEAD:
			continue
		var p := pos[i]
		if not rect.has_point(p):
			continue
		var row := clampi(roundi(p.y) - top, 0, _row_count - 1)
		_count[row + 1] += 1
		_vis.append(i)
		_rows.append(row)
	drawn = _vis.size()
	for j in POP_CAP: # a pop is in the list as -1 - j
		if r_t[j] < 9.0 and rect.has_point(r_pos[j]):
			var row := clampi(roundi(r_pos[j].y) - top, 0, _row_count - 1)
			_count[row + 1] += 1
			_vis.append(-1 - j)
			_rows.append(row)
	var total := _vis.size()
	for r in _row_count:
		_count[r + 1] += _count[r]
	_order.resize(total)
	_order_row.resize(total)
	for j in total:
		var r := _rows[j]
		_order[_count[r]] = _vis[j]
		_order_row[_count[r]] = r
		_count[r] += 1
	_mark_cuts(rect, top)
	var used := 0
	var cut := 0 # the row of the last cut at or above the foe
	var r := 0
	_band_from.clear()
	for j in total:
		var fresh := j == 0
		while r <= _order_row[j]:
			if _cut[r]:
				cut = r
				fresh = true
			r += 1
		if fresh:
			if used >= _bands.size():
				_add_band()
			var node := _bands[used]
			node.position = Vector2(0.0, top + cut)
			node.visible = true
			node.queue_redraw()
			_band_from.append(j)
			used += 1
	_band_from.append(total)
	for k in range(used, _bands.size()):
		_bands[k].visible = false
	last_us = Time.get_ticks_usec() - t0


## _cut[row] = 1 where a prop, Wick or a walking brain stands in view.
func _mark_cuts(rect: Rect2, top: int) -> void:
	_cut.fill(0)
	for k in _prop_y.size():
		var row := _prop_y[k] - top
		if row >= 0 and row < _row_count and _prop_box[k].intersects(rect):
			_cut[row] = 1
	var row := ceili(run.view.body.position.y) - top
	if row >= 0 and row < _row_count:
		_cut[row] = 1
	for e in run.enemies:
		if e.node != null and not e.flyer():
			row = ceili(e.node.position.y) - top
			if row >= 0 and row < _row_count:
				_cut[row] = 1


func _add_band() -> void:
	var node := Node2D.new()
	node.draw.connect(_paint_band.bind(_bands.size()))
	run.island.add_actor(node) # after the props: on equal feet a foe is in front
	_bands.append(node)


func _paint_band(k: int) -> void:
	if k + 1 >= _band_from.size():
		return
	var t0 := Time.get_ticks_usec()
	var ci := _bands[k]
	ci.draw_set_transform(-ci.position)
	for j in range(_band_from[k], _band_from[k + 1]):
		var i := _order[j]
		if i < 0:
			_paint_pop(ci, -1 - i)
		else:
			_paint_foe(ci, i)
	last_us += Time.get_ticks_usec() - t0


func _paint_foe(ci: Node2D, i: int) -> void:
	var h = horde
	var now: float = h.clock
	var k: int = h.kind[i]
	var f: int = h.flags[i]
	var feet: Vector2 = h.pos[i].round()
	var sd: int = h.seed[i]
	var age: float = now - h.born[i]
	var flash: bool = h.flash_to[i] > now
	if _is_code[k]:
		var twin := PLAIN
		if f & h.FROZEN:
			twin = ICE
		elif flash:
			twin = FLASH
		elif f & h.TIDE:
			twin = GLOAM
		elif f & h.ELITE_TINT:
			twin = ELITE
		var fr := int(age * _fps[k] + float(sd) * 0.05) & 1
		var at := (feet - Vector2(CELL * 0.5, CELL * 0.5 + _cy[k])).round()
		ci.draw_texture_rect_region(atlas, Rect2(at, Vector2(CELL, CELL)),
			Rect2(fr * CELL, (k * TWINS + twin) * CELL, CELL, CELL))
		return
	var v: Vector2 = h.vel[i]
	var d := 0 if absf(v.x) > absf(v.y) * 0.7 else (1 if v.y >= 0.0 else 2)
	var clip: Dictionary = _clips[_look(k, sd) * 3 + d]
	var size: Vector2 = clip["size"]
	var anchor: Vector2 = clip["anchor"]
	var fr := int(age * HOP_FPS + float(sd) * 0.05) % int(clip["frames"])
	var mirror := d == 0 and v.x < 0.0
	var left := feet.x - ((size.x - anchor.x) if mirror else anchor.x)
	var dest := Rect2(Vector2(left, feet.y - anchor.y), size)
	if mirror:
		dest.size.x = -size.x
	var src := Rect2(fr * size.x, 0.0, size.x, size.y)
	if f & h.FROZEN:
		ci.draw_texture_rect_region(clip["flash"], dest, src, _ice_mod)
	elif flash:
		ci.draw_texture_rect_region(clip["flash"], dest, src)
	else:
		ci.draw_texture_rect_region(clip["body"], dest, src)


## Death pop `j`: the Snuffer's pop clip, or a code kind's 2-frame burst of 4 palette 2x2 chips.
func _paint_pop(ci: Node2D, j: int) -> void:
	var pal: Dictionary = LxPalette.PAL
	var t: float = r_t[j]
	var k: int = r_kind[j]
	var p: Vector2 = r_pos[j]
	if KINDS.KINDS[k]["look"] == "code":
		if t >= KINDS.POP_TIME:
			return
		var cols: Array = KINDS.POP_COLOURS[KINDS.IDS[k]]
		var c := (p - Vector2(0.0, float(KINDS.KINDS[k]["cy"]))).round()
		var spread := 1.0 if t < KINDS.POP_TIME * 0.5 else 3.0
		for q in 4: # 2x2 chips (the sprites' weight, never lone pixels), mirrored round the centre pixel
			var dir: Vector2 = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)][q]
			var tl := c + dir * spread + Vector2(minf(dir.x, 0.0), minf(dir.y, 0.0))
			ci.draw_rect(Rect2(tl.round(), Vector2(2.0, 2.0)), pal[cols[q]])
		return
	var clip: Dictionary = _pop_clips[_look(k, r_seed[j])]
	var ms := t * 1000.0
	if ms >= float(clip["total"]):
		return
	var fr := 0
	var acc := 0.0
	var lens: PackedFloat32Array = clip["ms"]
	for q in lens.size():
		acc += lens[q]
		if ms < acc:
			fr = q
			break
	var size: Vector2 = clip["size"]
	ci.draw_texture_rect_region(clip["body"], Rect2(p.round() - (clip["anchor"] as Vector2), size),
		Rect2(fr * size.x, 0.0, size.x, size.y))


## A shade rect under every visible walker (the layer's shade shader darkens the ground under it).
func _paint_ground(ci: Node2D) -> void:
	var t0 := Time.get_ticks_usec()
	var h = horde
	var rect: Rect2 = run.view_rect().grow(MARGIN)
	var pos: PackedVector2Array = h.pos
	var flags: PackedInt32Array = h.flags
	var kind: PackedInt32Array = h.kind
	for i in int(h.n):
		var f := flags[i]
		if f & (h.DEAD | h.FLYER):
			continue
		var p := pos[i]
		if not rect.has_point(p):
			continue
		var w := 5.0
		ci.draw_rect(Rect2((p + Vector2(-floorf(w * 0.5), 0.0)).round(), Vector2(w, 1.0)), Color.WHITE)
	last_ground_us = Time.get_ticks_usec() - t0
