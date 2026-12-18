class_name LxGrounding
extends RefCounted
## Every object stands IN its ground (DEMO_STANDARDS, 2026-12-05; notes docs/fullgame/compete/work/D5_GROUNDED.md).
## The footing (a soft palette contact shadow, a pad/soil collar/dust that matches the floor) is painted into the
## room's ground PNG by tools/epic/themes/footings.py, keyed off each object's position in the room JSON, so it
## survives repaints and costs nothing at run time. That pass also writes `<room>_footing.json`: per object, the
## "lip": a few floor-coloured pixels (grass tufts, pebbles, dust) drawn OVER the bottom 1-3 px of the object's
## art, so its base line is broken by the floor instead of sitting on it like a sticker.
## Here, once per room load: each grounded object gets one static child canvas item with its lip (no script, no
## per-frame work), and loses its old hard drawn shadow (the painted contact shadow replaces it).
## Opt out: a scenery entry or interactable props `"ground": false` (the painter skips it), or a kind in
## footings.py SKIP_KINDS. `enabled = false` (or `-- grounding=0`) hides the lips for a before/after.

static var enabled: bool = true
static var _arg_read: bool = false
const META: StringName = &"lx_grounded"


static func _read_arg() -> void:
	if _arg_read: return
	_arg_read = true
	for raw: String in OS.get_cmdline_user_args():
		if raw == "grounding=0": enabled = false


## Called by the region loader after scenery and interactables are spawned.
static func apply(region: LxRegionLoader, props: Array[LxSceneryProp]) -> void:
	_read_arg()
	if region == null or not enabled: return
	_attach_movers(region)
	var path: String = "res://luxel/art/islands/%d/%s_footing.json" % [region.current_island_id, region.current_region_id]
	if not FileAccess.file_exists(path): return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary): return
	var data: Dictionary = parsed as Dictionary
	var cols_raw: Array = data.get("colors", []) as Array if data.get("colors", []) is Array else []
	var cols: Array[Color] = []
	for c: Variant in cols_raw: cols.append(Color.html(str(c)))
	var objs: Dictionary = data.get("objects", {}) as Dictionary if data.get("objects", {}) is Dictionary else {}
	if objs.is_empty(): return
	for p: LxSceneryProp in props:
		if p == null or not is_instance_valid(p): continue
		var k: String = "s:%s@%d,%d" % [p.prop_key, int(p.position.x), int(p.position.y)]
		if objs.has(k):
			p.set_meta(META, true)
			if p._shadow_poly.size() > 0:
				p._shadow_poly = PackedVector2Array()
				p._flush_initial_draw()
				p.queue_redraw()
			_attach(p, objs[k], cols)
	for it: LxInteractable in region.get_interactables():
		if it == null or not is_instance_valid(it): continue
		var k2: String = "i:" + it.id
		if objs.has(k2):
			it.set_meta(META, true)
			it.queue_redraw()
			_attach(it, objs[k2], cols)


## Movers and characters can't have a painted footing (they leave it behind), so they carry a soft contact of their
## own: a short dithered palette AO drawn behind them as a static child canvas item that rides along with them (no
## per-frame work). kind -> (half width, y of the contact below the foot). A hop drawn as an offset in the owner's
## _draw keeps it on the floor, which is right.
const MOVERS: Dictionary = {"npc": Vector2(6.0, 3.0), "cf_bell_cart": Vector2(9.0, 6.0), "mn_fire_screen": Vector2(10.0, 7.0),
	"push_block": Vector2(9.0, 8.0)}
## Rooms still being filmed on round 1: no mover contacts there until the coordinator says (D5_GROUNDED "Round 2").
static var hold_prefixes: PackedStringArray = PackedStringArray()


static func _attach_movers(region: LxRegionLoader) -> void:
	for pre: String in hold_prefixes:
		if region.current_region_id.begins_with(pre): return
	for it: LxInteractable in region.get_interactables():
		if it == null or not is_instance_valid(it) or not MOVERS.has(it.kind) or it.has_node("GroundAO"): continue
		var m: Vector2 = MOVERS[it.kind] as Vector2
		var sz: Variant = it.get("size")
		if sz is Vector2: m = Vector2(roundf((sz as Vector2).x * 0.5) - 1.0, roundf((sz as Vector2).y * 0.5) + 1.0) # push blocks
		it.set_meta(META, true)
		it.queue_redraw()
		var node := Node2D.new()
		node.name = "GroundAO"
		node.show_behind_parent = true
		it.add_child(node)
		var c_core := Color(LxPalette.PAL["void"] as Color, 0.55)
		var c_edge := Color(LxPalette.PAL["void"] as Color, 0.32)
		var rects: Array[Rect2] = []
		var colors := PackedColorArray()
		var rx: float = m.x + 2.0
		for yy: int in range(-1, 2):
			var half: float = rx * sqrt(maxf(0.0, 1.0 - pow(float(yy) / 2.0, 2.0)))
			for xx: int in range(-int(half), int(half) + 1):
				var d: float = absf(float(xx)) / maxf(half, 1.0)
				var core: bool = yy <= 0 and d < (0.8 if yy == 0 else 0.5)
				if not core and (xx + yy) % 2 != 0: continue  # dithered edge
				rects.append(Rect2(float(xx), m.y + float(yy), 1.0, 1.0))
				colors.append(c_core if core else c_edge)
		_hook(node, rects, colors)


## Draws through the node's own draw signal (built once at load), so a redraw or a visibility change never wipes it.
static func _hook(node: Node2D, rects: Array[Rect2], colors: PackedColorArray) -> void:
	node.draw.connect(_draw_rects.bind(node, rects, colors))
	node.queue_redraw()


static func _draw_rects(node: Node2D, rects: Array[Rect2], colors: PackedColorArray) -> void:
	for i: int in range(rects.size()):
		node.draw_rect(rects[i], colors[i])


static func is_grounded(ci: CanvasItem) -> bool:
	return ci != null and ci.has_meta(META)


static func _attach(owner: Node2D, entry: Variant, cols: Array[Color]) -> void:
	if not enabled or not (entry is Dictionary): return
	var lip: Array = (entry as Dictionary).get("lip", []) as Array if (entry as Dictionary).get("lip", []) is Array else []
	if lip.is_empty(): return
	var node := Node2D.new()
	node.name = "GroundLip"
	owner.add_child(node)
	# The lip is in world pixels relative to the object's foot; a flipped or scaled owner must not mirror it.
	if owner.scale != Vector2.ONE:
		node.scale = Vector2(1.0 / owner.scale.x, 1.0 / owner.scale.y) if owner.scale.x != 0.0 and owner.scale.y != 0.0 else Vector2.ONE
	var rects: Array[Rect2] = []
	var colors := PackedColorArray()
	for px: Variant in lip:
		if not (px is Array) or (px as Array).size() < 3: continue
		var a: Array = px as Array
		var ci_idx: int = int(a[2])
		if ci_idx < 0 or ci_idx >= cols.size(): continue
		var w: float = float(a[3]) if a.size() > 3 else 1.0
		var h: float = float(a[4]) if a.size() > 4 else 1.0
		rects.append(Rect2(float(a[0]), float(a[1]), w, h))
		colors.append(cols[ci_idx])
	_hook(node, rects, colors)


# --- run-time footings ----------------------------------------------------------------------------------------
## An object placed at run time has no room JSON entry, so footings.py can't paint its footing (and a painted one would
## stay behind as a ghost whenever it isn't placed). This draws the same footing at load from the room's own ground
## pixels (D7 INTEGRATE; first user: the plaza's first lamp, LxFirstLamp): the floor one SHADE step down as a short
## contact shadow (solid core, dithered edge), side seams on paving or a soil collar on lawn, both behind the object;
## and the lip: its baked rim row redrawn as the shaded floor, over it. `base` = the art's bottom profile relative to
## the foot, one Vector2i(x, bottom row) per column (footings.py's `cols`).
const SHADE: Dictionary = {"void": "void", "night": "void", "dusk": "night", "plum": "dusk", "wine": "plum",
	"coral": "wine", "apricot": "coral", "gold": "apricot", "cream": "stone", "pine": "night", "teal": "pine",
	"jade": "teal", "lime": "jade", "deep": "night", "blue": "deep", "sky": "blue", "ice": "sky", "mauve": "dusk",
	"stone": "mauve", "rose": "wine"} # docs/art_concepts/lastlight/core.py SHADE
const GREEN_NAMES: Array[String] = ["pine", "teal", "jade", "lime"]


static func ground_runtime(region: LxRegionLoader, owner: Node2D, base: Array[Vector2i]) -> void:
	_read_arg()
	if not enabled or region == null or owner == null or base.is_empty() or owner.has_node("GroundRuntime"): return
	var spr: Variant = region.get("_ground_sprite")
	if not (spr is Sprite2D) or not is_instance_valid(spr) or (spr as Sprite2D).texture == null: return
	var img: Image = LxHdArt.image_1x((spr as Sprite2D).texture)
	if img == null: return
	var by_hex: Dictionary = {}
	for n: String in LxPalette.PAL: by_hex[(LxPalette.PAL[n] as Color).to_html(false)] = n
	var foot := Vector2i(roundi(owner.global_position.x), roundi(owner.global_position.y))
	var name_at := func(p: Vector2i) -> String:
		if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height(): return ""
		var n2: String = str(by_hex.get(img.get_pixelv(p).to_html(false), ""))
		return "" if n2 == "void" else n2 # never ground into the void (sky, chasms)
	var x0: int = base[0].x; var x1: int = base[0].x; var bot: int = base[0].y
	for c: Vector2i in base:
		x0 = mini(x0, c.x); x1 = maxi(x1, c.x); bot = maxi(bot, c.y)
	var cx: int = (x0 + x1) / 2
	var hw: int = maxi(2, (x1 - x0 + 1) / 2)
	var greens: int = 0; var n_s: int = 0
	for py: int in range(bot + 1, bot + 5):
		for px: int in range(cx - hw - 4, cx + hw + 5):
			var s: String = str(name_at.call(foot + Vector2i(px, py)))
			if s.is_empty(): continue
			n_s += 1
			if s in GREEN_NAMES: greens += 1
	if n_s == 0: return # stands over a wall or the void: nothing to ground into
	var lawn: bool = float(greens) / float(n_s) >= 0.45
	var seed: int = (foot.x * 31 + foot.y * 17) & 0xFFFF
	var under: Dictionary = {} # Vector2i (relative) -> palette name, drawn behind the owner
	if lawn: # a bare soil collar round the base
		for c: Vector2i in base:
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				var q: Vector2i = c + d
				if str(name_at.call(foot + q)) in GREEN_NAMES and _hash(foot + q, seed + 2) < 0.7:
					under[q] = "dusk" if _hash(foot + q, seed + 4) < 0.5 else "plum"
	elif x1 - x0 >= 4: # paving: the slab's side seams, one step shaded, chipped
		for py: int in range(bot, bot + 2):
			for sx: int in [x0 - 2, x1 + 2]:
				var q2 := Vector2i(sx, py)
				var s2: String = str(name_at.call(foot + q2))
				if not s2.is_empty() and not (s2 in GREEN_NAMES): under[q2] = str(SHADE.get(s2, s2))
	var rx: int = hw + (3 if x1 - x0 >= 6 else 2)
	var ry: int = clampi(roundi(float(hw) * 0.35), 2, 4)
	for py: int in range(bot - ry, bot + ry + 1): # the contact shadow
		for px: int in range(cx - rx, cx + rx + 1):
			var q3 := Vector2i(px, py)
			var d2: float = pow(float(px - cx) / float(rx), 2.0) + pow(float(py - bot) / float(ry), 2.0)
			if d2 > 1.0: continue
			var t: float = 1.0 - d2
			if not (t > 0.32 or _hash(foot + q3, seed + 11) < t * 1.8): continue
			var s3: String = str(under.get(q3, name_at.call(foot + q3)))
			if not s3.is_empty(): under[q3] = str(SHADE.get(s3, s3))
	var lip: Dictionary = {} # the baked rim row becomes the floor one step shaded: the body sits in its shadow
	for c2: Vector2i in base:
		var s4: String = str(name_at.call(foot + c2))
		if not s4.is_empty(): lip[c2] = str(SHADE.get(s4, s4))
	owner.set_meta(META, true)
	owner.queue_redraw()
	for pair: Array in [["GroundRuntime", under, true], ["GroundRuntimeLip", lip, false]]:
		var node := Node2D.new()
		node.name = str(pair[0])
		node.show_behind_parent = bool(pair[2])
		owner.add_child(node)
		var rects: Array[Rect2] = []
		var colors := PackedColorArray()
		var px_map: Dictionary = pair[1] as Dictionary
		for q4: Variant in px_map:
			rects.append(Rect2(Vector2(q4 as Vector2i), Vector2.ONE))
			colors.append(LxPalette.PAL[str(px_map[q4])] as Color)
		_hook(node, rects, colors)


static func _hash(p: Vector2i, s: int) -> float:
	return float(hash(Vector3i(p.x, p.y, s)) & 0xFFFF) / 65535.0
