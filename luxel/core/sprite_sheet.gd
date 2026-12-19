class_name LxSpriteSheet
extends RefCounted
## Cached JSON + PNG sprite-sheet loader and CanvasItem renderer for Luxel 1.0 art sheets.

const MAX_CACHED_SHEETS: int = 56
## PERF (2026-12-18): the wide look's 2x twins make a sheet 4x the memory (the Keeper's alone is 223 MB), so the cache
## also keeps its sheets' textures under this many bytes: past it, the least recently used sheets nothing else holds are
## let go (one still in use is never dropped: it would load twice). The classic look's sheets never reach it.
const SHEET_BUDGET: int = 512 * 1024 * 1024
## The audit images (used_src: 1x frames read on the CPU for rims, lights, cues) are kept under this, oldest first.
const IMG_BUDGET: int = 256 * 1024 * 1024
const PINNED_SHEETS: Dictionary = {
	"res://luxel/art/props/puzzle_interactables.json": true,
	"res://luxel/art/props/island1_props.json": true,
	"res://luxel/art/wick/wick.json": true,
}

static var _cache: Dictionary = {}
static var _lru: Array[String] = []
## Audit hook (tests/luxel/demo_overlap_check): while `record_draws` is on, every sprite drawn through a sheet
## grows `drawn_rects[canvas instance id]` (canvas-local Rect2), so a headless run knows where art lands.
static var record_draws: bool = false
static var drawn_rects: Dictionary = {}
static var _used_cache: Dictionary = {}
static var _img_cache: Dictionary = {}
static var _img_bytes: int = 0
static var _retrim_queued: bool = false
## Audit images never let go while pinned (LxDemoHunt pins the Keeper's: 56 MiB, rebuilt on every room entrance
## otherwise, since the web cap is 64 MiB; PERF 2026-12-19).
static var img_pins: Dictionary = {}

var tex: Texture2D = null
var animations: Dictionary = {}
var props: Dictionary = {}
var default_anchor: Vector2 = Vector2.ZERO


static func _touch_lru(json_path: String) -> void:
	if PINNED_SHEETS.has(json_path):
		return
	var idx: int = _lru.find(json_path)
	if idx >= 0:
		if idx < _lru.size() - 1:
			_lru.remove_at(idx)
			_lru.append(json_path)
	else:
		_lru.append(json_path)
	while _lru.size() > MAX_CACHED_SHEETS:
		var evict: String = _lru[0]
		_lru.remove_at(0)
		_cache.erase(evict)


static func load_sheet(json_path: String) -> LxSpriteSheet:
	if _cache.has(json_path):
		var cached: Variant = _cache[json_path]
		if cached != null:
			_touch_lru(json_path)
			return cached as LxSpriteSheet
		return null
	var data: Dictionary = _read_json(json_path)
	var sheet_name: String = str(data.get("sheet", ""))
	if data.is_empty() or sheet_name.is_empty():
		_cache[json_path] = null
		return null
	var loaded_tex: Texture2D = _load_texture(json_path.get_base_dir().path_join(sheet_name))
	if loaded_tex == null:
		_cache[json_path] = null
		return null
	var sheet := LxSpriteSheet.new()
	sheet.tex = loaded_tex
	var anims_var: Variant = data.get("animations", {})
	if anims_var is Dictionary:
		sheet.animations = anims_var as Dictionary
	var props_var: Variant = data.get("props", {})
	if props_var is Dictionary:
		sheet.props = props_var as Dictionary
	sheet.default_anchor = _to_vec2(data.get("anchor", null), Vector2.ZERO)
	_cache[json_path] = sheet
	_touch_lru(json_path)
	_trim_bytes(json_path)
	return sheet


static func _trim_bytes(keep: String, retry: bool = true) -> void:
	var total: int = cached_bytes()
	if total <= sheet_budget():
		return
	var i: int = 0
	while total > sheet_budget() and i < _lru.size():
		var key: String = _lru[i]
		if key == keep or not (_cache.get(key, null) is LxSpriteSheet) or LxHdArt.held_elsewhere(_cache, key): # in use
			i += 1
			continue
		total -= LxHdArt.bytes_of((_cache[key] as LxSpriteSheet).tex)
		_lru.remove_at(i)
		_cache.erase(key)
	if retry and total > sheet_budget() and not _retrim_queued: # the room that used them is freed at the end of this frame: look again
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		if tree != null:
			_retrim_queued = true
			tree.process_frame.connect(func() -> void:
				_retrim_queued = false
				_trim_bytes("", false)
				LxHdArt.trim(), CONNECT_ONE_SHOT)


## The textures of every cached sheet, in bytes (a helper, so no loop local holds a sheet while _trim_bytes counts refs).
static func cached_bytes() -> int:
	var total: int = 0
	for key: Variant in _cache.keys():
		var sh: Variant = _cache[key]
		if sh is LxSpriteSheet:
			total += LxHdArt.bytes_of((sh as LxSpriteSheet).tex)
	return total


static func clear_cache() -> void:
	_cache.clear()
	_lru.clear()


func draw_actor(canvas: CanvasItem, origin: Vector2, anim_name: String, facing: Vector2, time_s: float, modulate: Color = Color.WHITE, scale: Vector2 = Vector2.ONE) -> bool:
	if canvas == null or tex == null or animations.is_empty():
		return false
	var anim_var: Variant = animations.get(_resolve_anim_key(anim_name), null)
	if not (anim_var is Dictionary):
		return false
	var anim: Dictionary = anim_var as Dictionary
	var dirs_var: Variant = anim.get("dirs", null)
	if not (dirs_var is Dictionary) or (dirs_var as Dictionary).is_empty():
		return false
	var dirs: Dictionary = dirs_var as Dictionary

	var dir_key: String = "side"
	var flip_x: bool = false
	if absf(facing.y) > absf(facing.x) * 1.15:
		dir_key = "front" if facing.y >= 0.0 else "back"
	else:
		flip_x = facing.x < 0.0
	if not dirs.has(dir_key):
		if dirs.has("front"):
			dir_key = "front"
			flip_x = false
		elif dirs.has("side"):
			dir_key = "side"
			flip_x = facing.x < 0.0
		else:
			dir_key = str(dirs.keys()[0])
			flip_x = false

	var dinfo_var: Variant = dirs.get(dir_key, null)
	if not (dinfo_var is Dictionary):
		return false
	var dinfo: Dictionary = dinfo_var as Dictionary
	var rects_var: Variant = dinfo.get("rects", null)
	if not (rects_var is Array) or (rects_var as Array).is_empty():
		return false
	var rects: Array = rects_var as Array
	var ms_var: Variant = dinfo.get("ms", [])
	var ms_arr: Array = ms_var as Array if ms_var is Array else []
	var idx: int = _pick_frame(rects.size(), ms_arr, time_s, bool(anim.get("loop", true)))
	var src_rect: Rect2 = _to_rect2(rects[idx])
	if src_rect.size.x <= 0.0 or src_rect.size.y <= 0.0:
		return false

	var anchor: Vector2 = _to_vec2(anim.get("anchor", null), default_anchor)
	var d_src: Rect2 = src_rect # D6 HITFEEL: a heavy blow's contact pose is drawn; the hurt shape keeps the AI's frame
	var d_anchor: Vector2 = anchor
	if canvas.has_meta(&"lx_pose_f"):
		var ps: Array = LxHitVisible.pose_src(self, canvas, anim_name, dir_key)
		if ps.size() == 2: d_src = ps[0] as Rect2; d_anchor = ps[1] as Vector2
	canvas.draw_set_transform(origin.round(), 0.0, Vector2(-scale.x if flip_x else scale.x, scale.y))
	canvas.draw_texture_rect_region(tex, Rect2(-d_anchor, d_src.size), d_src, modulate)
	if canvas is LxEnemyBrain: # what a foe drew is where it can be hit (LxHurtShape, D3_HITBOX)
		LxHurtShape.record(canvas, LxHdArt.src_path(tex), src_rect, anchor, origin.round(), Vector2(-scale.x if flip_x else scale.x, scale.y), modulate.a)
	if canvas.has_meta(&"lx_rec_draws"):
		_rec_draw(canvas, [tex, Rect2(-d_anchor, d_src.size), d_src, origin.round(), Vector2(-scale.x if flip_x else scale.x, scale.y)])
	if record_draws:
		var sx: float = -scale.x if flip_x else scale.x
		var u: Rect2 = used_src(tex, src_rect)
		var c0: Vector2 = origin.round() + Vector2((u.position.x - anchor.x) * sx, (u.position.y - anchor.y) * scale.y)
		var c1: Vector2 = origin.round() + Vector2((u.end.x - anchor.x) * sx, (u.end.y - anchor.y) * scale.y)
		note_drawn(canvas, Rect2(c0.min(c1), (c1 - c0).abs()))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


func draw_prop(canvas: CanvasItem, origin: Vector2, prop_key: String, time_s: float, modulate: Color = Color.WHITE, frame_override: int = -1) -> bool:
	if canvas == null or tex == null or not props.has(prop_key):
		return false
	var pinfo_var: Variant = props.get(prop_key, null)
	if not (pinfo_var is Dictionary):
		return false
	var pinfo: Dictionary = pinfo_var as Dictionary
	var rects_var: Variant = pinfo.get("rects", null)
	if not (rects_var is Array) or (rects_var as Array).is_empty():
		return false
	var rects: Array = rects_var as Array

	var idx: int = 0
	if frame_override >= 0:
		idx = clampi(frame_override, 0, rects.size() - 1)
	else:
		var ms_var: Variant = pinfo.get("ms", [])
		var ms_arr: Array = ms_var as Array if ms_var is Array else []
		idx = _pick_frame(rects.size(), ms_arr, time_s, bool(pinfo.get("loop", true)))
	var src_rect: Rect2 = _to_rect2(rects[idx])
	if src_rect.size.x <= 0.0 or src_rect.size.y <= 0.0:
		return false

	var anchor: Vector2 = _to_vec2(pinfo.get("anchor", null), default_anchor)
	canvas.draw_texture_rect_region(tex, Rect2((origin - anchor).round(), src_rect.size), src_rect, modulate)
	if canvas.has_meta(&"lx_rec_draws"): # what a prop-drawn toy shows, for LxActorMask (in front of an actor it hides it)
		_rec_draw(canvas, [tex, Rect2((origin - anchor).round(), src_rect.size), src_rect, Vector2.ZERO, Vector2.ONE])
	if record_draws:
		var u2: Rect2 = used_src(tex, src_rect)
		note_drawn(canvas, Rect2((origin - anchor).round() + u2.position, u2.size))
	return true


## The texture budget for cached sheets: half on web and phones (a browser tab or a phone shares its GPU memory with
## everything else; PERF 2026-12-18, "work on any device").
static func sheet_budget() -> int:
	return SHEET_BUDGET / 2 if (OS.has_feature("web") or OS.has_feature("mobile")) else SHEET_BUDGET


## Keeps the audit images under IMG_BUDGET (a quarter of it on web and phones: wasm memory): the oldest go first.
## Their used rects stay cached, so a dropped image is only read again for a frame never measured yet.
static func _img_room(keep: String) -> void:
	var im: Variant = _img_cache.get(keep)
	if im is Image:
		_img_bytes += (im as Image).get_width() * (im as Image).get_height() * 4
	var cap: int = IMG_BUDGET / 4 if (OS.has_feature("web") or OS.has_feature("mobile")) else IMG_BUDGET
	for key: Variant in _img_cache.keys():
		if _img_bytes <= cap:
			return
		if str(key) == keep or img_pins.has(key):
			continue
		var old: Variant = _img_cache[key]
		if old is Image:
			_img_bytes -= (old as Image).get_width() * (old as Image).get_height() * 4
		_img_cache.erase(key)


## Audit only (reads the source PNG): the opaque part of a frame, relative to the frame. Frames carry padding.
static func used_src(t: Texture2D, src: Rect2) -> Rect2:
	var full := Rect2(Vector2.ZERO, src.size)
	var sp: String = LxHdArt.src_path(t)
	if sp.is_empty():
		return full
	var key: String = "%s|%s" % [sp, str(src)]
	if _used_cache.has(key):
		return _used_cache[key] as Rect2
	if not _img_cache.has(sp):
		_img_cache[sp] = _source_image(t)
		_img_room(sp)
	var im: Image = _img_cache[sp] as Image
	var out: Rect2 = full
	if im != null:
		var sub: Rect2i = Rect2i(src).intersection(Rect2i(Vector2i.ZERO, im.get_size()))
		if sub.size.x > 0 and sub.size.y > 0:
			var used: Rect2i = im.get_region(sub).get_used_rect()
			out = Rect2(used) if used.size.x > 0 else Rect2()
	_used_cache[key] = out
	return out


## The texture's pixels: the source PNG when it is on disk (the editor), else the imported texture's own image.
## Exported builds ship only the imported .ctex, so reading the PNG there fails and every frame would count as
## fully used (enemy lights and outlines would wrap the frame's padding).
static func _source_image(t: Texture2D) -> Image:
	var path: String = LxHdArt.src_path(t)
	if t.has_meta(LxHdArt.META_SRC):
		var one: Texture2D = _load_texture_1x(path) # an HD twin's own image is 4x: audits read the 1x art
		if one != null:
			t = one
	if FileAccess.file_exists(path):
		var raw := Image.new()
		if raw.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK and not raw.is_empty():
			return raw
	var img: Image = t.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img = img.duplicate() as Image
		if img.decompress() != OK:
			return null
	return img


static func note_drawn(canvas: Object, r: Rect2) -> void:
	if canvas == null or r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var key: int = canvas.get_instance_id()
	drawn_rects[key] = (drawn_rects[key] as Rect2).merge(r) if drawn_rects.has(key) else r


func _resolve_anim_key(anim_name: String) -> String:
	if animations.has(anim_name):
		return anim_name
	if animations.has("idle"):
		return "idle"
	if animations.has("routine"):
		return "routine"
	return str(animations.keys()[0])


static func _read_json(json_path: String) -> Dictionary:
	if not FileAccess.file_exists(json_path):
		return {}
	var txt: String = FileAccess.get_file_as_string(json_path)
	var parser := JSON.new()
	if parser.parse(txt) == OK and parser.data is Dictionary:
		return parser.data as Dictionary
	return {}


static func _load_texture(png_path: String) -> Texture2D:
	return LxHdArt.wrap(png_path, _load_texture_1x(png_path)) # `-- hd=1`: the baked HD twin (hd_art.gd)


static func _load_texture_1x(png_path: String) -> Texture2D:
	if ResourceLoader.exists(png_path):
		var res: Resource = ResourceLoader.load(png_path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(png_path):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(png_path)
		if not bytes.is_empty():
			var img := Image.new()
			if img.load_png_from_buffer(bytes) == OK and not img.is_empty():
				return ImageTexture.create_from_image(img)
	return null


static func _pick_frame(frame_count: int, ms_arr: Array, time_s: float, loop: bool) -> int:
	if frame_count <= 1:
		return 0
	var total_s: float = 0.0
	for i: int in range(frame_count):
		total_s += _frame_sec(ms_arr, i)
	if total_s <= 0.0:
		return 0
	var t: float = maxf(0.0, time_s)
	if loop:
		t = fmod(t, total_s)
	elif t >= total_s:
		return frame_count - 1
	var acc: float = 0.0
	for i: int in range(frame_count):
		acc += _frame_sec(ms_arr, i)
		if t < acc:
			return i
	return frame_count - 1


static func _frame_sec(ms_arr: Array, idx: int) -> float:
	if idx < ms_arr.size():
		var v: float = float(ms_arr[idx]) * 0.001
		if v > 0.0:
			return v
	return 0.12


static func _to_vec2(val: Variant, fallback: Vector2) -> Vector2:
	if val is Array and (val as Array).size() >= 2:
		var arr: Array = val as Array
		return Vector2(float(arr[0]), float(arr[1]))
	return fallback


static func _to_rect2(val: Variant) -> Rect2:
	if val is Array and (val as Array).size() >= 4:
		var arr: Array = val as Array
		return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
	return Rect2()


## A canvas that carries the `lx_rec_draws` meta (an Array) gets each frame's draw_actor calls noted in it as
## [tex, dst, src, origin, scale] (in its own local space), so an overlay can redraw the same frame (LxDuskStun's
## moonlit outline above the darkness). The list restarts on each new process frame.
static func _rec_draw(canvas: CanvasItem, entry: Array) -> void:
	var f: int = Engine.get_process_frames()
	var rec: Array = canvas.get_meta(&"lx_rec_draws") as Array
	if int(canvas.get_meta(&"lx_rec_frame", -1)) != f:
		rec.clear()
		canvas.set_meta(&"lx_rec_frame", f)
	rec.append(entry)
