class_name LxFoeSteadyRim
extends Node2D
## D7 RIMREAD (2026-12-06, docs/fullgame/compete/work/D7_RIMREAD.md): the steady rim every non-boss foe and boss add
## keeps in the Bell Isle night (blind round 5: DARKEDGE's faint edge "isn't enough at 1x"; "a steady minimum rim, held
## through wind-ups"). Drawn by LxFoeLights' overlay (layer 7, above the night and every world overlay), under the moon
## rims: the foe's own recorded frame through foe_rim.gdshader's min mode, its whole silhouette's outer pixel (lit side
## `sky`, shadow side `blue`) with a 1 px `void` halo outside where a light is on it. Whatever pose the frame shows keeps
## its edge (no taper, no depth rule). While its danger shape shows (LxTellOverlay.tell_state, or the brain in TELL /
## COMMIT) the whole edge snaps to `rose`, `cream` once the shape locks or strikes, and fades over THREAT_OUT after: the
## warning and its owner light up together. Visual only: no state, timer, hitbox or hit is touched.

const PAL: Dictionary = LxPalette.PAL
const DARK_A: float = 0.95 ## its strength in full dark
const LIT_A: float = 0.70 ## and its least where a light already shows the body
const HALO_A: float = 0.70 ## the dark halo outside it, by how lit the body is
const THREAT_HALO: float = 0.85 ## and at least this while it tells (the body apart from its own rose-rimmed danger shape)
const OCCL_MIN: float = 0.55 ## the see-through while Wick stands behind it never takes it under this share
const THREAT_OUT: float = 0.18 ## s for the threat edge to fade after the shape ends (it snaps on)

static var on: bool = true ## off = D6's faint edge for every foe (comparison captures: `-- rimread=0`)
## D9 INTEGRATE (docs/fullgame/compete/work/D9_INTEGRATE.md): foes whose sheet carries its own read (luxel/data/foe_rims.json
## `sheet_read`) keep their rim in muted tones and fainter while FOEREAD shows their bodies (blind: the blue code rim alone
## round a redrawn sheet read as "a selection outline"). Off = D8's rim on every foe (comparison captures: `-- sheetrim=0`).
static var sheet_on: bool = true
static var sheet_gain: float = 1.0 ## captures compare strengths (x the data's strength)
const DATA_PATH: String = "res://luxel/data/foe_rims.json"
static var _cfg: Dictionary = {}
static var _loaded: bool = false

var _mins: Array[Array] = [] ## [foe, alpha, threat, locked, halo, sheet_read], this frame
var threat_of: Dictionary = {} ## foe instance id -> [threat 0..1, locked 0..1] (tests read it)
var sheet_drawn: Dictionary = {} ## foe instance id -> alpha drawn in the sheet tone this frame (tests read it)
var _sheet: Node2D = null ## draws the sheet-read foes' rims through its own material (its tones)
var _sheet_place: int = -1 ## 0 outdoor, 1 indoor: the tone the sheet material holds


func setup(shader: Shader) -> void:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("min_mode", true)
	m.set_shader_parameter("c_min_lit", PAL["sky"] as Color)
	m.set_shader_parameter("c_min_shadow", PAL["blue"] as Color)
	m.set_shader_parameter("c_threat", PAL["rose"] as Color)
	m.set_shader_parameter("c_lock", PAL["cream"] as Color)
	m.set_shader_parameter("c_halo", PAL["void"] as Color)
	material = m
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if OS.get_cmdline_user_args().has("sheetrim=0"):
		sheet_on = false
	_sheet = Node2D.new()
	_sheet.name = "SheetRims"
	_sheet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sheet.material = m.duplicate() as ShaderMaterial
	_sheet.draw.connect(func() -> void: _draw_rims(_sheet, true))
	add_child(_sheet)


static func config() -> Dictionary:
	if not _loaded:
		_loaded = true
		var txt: String = FileAccess.get_file_as_string(DATA_PATH)
		var parsed: Variant = JSON.parse_string(txt) if not txt.is_empty() else null
		_cfg = ((parsed as Dictionary).get("sheet_read", {}) as Dictionary) if parsed is Dictionary else {}
	return _cfg


## The place's sheet-read settings: {lit, shadow, strength} (outdoor or indoor).
static func _place_cfg() -> Dictionary:
	var v: Variant = config().get("indoor" if LxFoeRead.indoor else "outdoor", {})
	return v as Dictionary if v is Dictionary else {}


## True when `e`'s sheet carries its own read and its rim is drawn in the muted sheet tone (only while FOEREAD shows it).
static func sheet_read(e: LxEnemyBrain) -> bool:
	if not sheet_on or not LxFoeRead.on or LxFoeRead.k_for(e) <= 0.0:
		return false
	return bool(e.get_meta(&"lx_sheet_read", false)) or (config().get("kinds", []) as Array).has(e.kind)


## The share of its D8 rim `e` keeps for its sheet's own read (1 = not a sheet-read foe).
static func sheet_k(e: LxEnemyBrain) -> float:
	if not sheet_read(e):
		return 1.0
	var bv: Variant = config().get("boost", {})
	var boost: float = float((bv as Dictionary).get(e.kind, 1.0)) if bv is Dictionary else 1.0
	return clampf(float(_place_cfg().get("strength", 1.0)) * boost * sheet_gain, 0.0, 1.0)


## A new frame: nothing queued yet (and a redraw, so last frame's rims never hang on).
func begin() -> void:
	_mins.clear()
	sheet_drawn.clear()
	queue_redraw()
	_sheet.queue_redraw()
	if Engine.get_process_frames() % 120 == 0:
		for id: Variant in threat_of.keys():
			if not is_instance_id_valid(int(id)):
				threat_of.erase(id)


## Queues `e`'s steady rim (`lit` = 0..1, how much light is already on its body) and returns its threat (0..1).
func add(e: LxEnemyBrain, lit: float, dt: float) -> float:
	var ts: int = LxTellOverlay.tell_state(e)
	if ts == 0 and (e.state == LxEnemyBrain.State.TELL or e.state == LxEnemyBrain.State.COMMIT):
		ts = 1 # its first tell frame, before the overlay has painted the shape
	var id: int = e.get_instance_id()
	var tv: Array = threat_of.get(id, [0.0, 0.0]) as Array
	var th: float = 1.0 if ts > 0 else move_toward(float(tv[0]), 0.0, dt / THREAT_OUT)
	var lk: float = 1.0 if ts == 2 else (0.0 if ts == 1 else float(tv[1]))
	threat_of[id] = [th, lk]
	var a: float = lerpf(DARK_A, LIT_A, lit) * LxFoeRead.rim_k(e) # D8: dimmer while FOEREAD shows its body
	var own: bool = sheet_read(e)
	a *= sheet_k(e) # D9: its sheet reads by itself: a faint muted rim (the threat edge below is unchanged)
	a *= maxf(clampf(float(e.get_meta(&"occl_a", 1.0)), 0.0, 1.0), OCCL_MIN)
	a *= maxf(LxLitIslandFoes.look_k(e, "rim"), 0.7)
	a = lerpf(a, 1.0, th)
	_mins.append([e, a, th, lk, maxf(HALO_A * lit, THREAT_HALO * th), own])
	if own:
		sheet_drawn[id] = a
	return th


## D8 FOEREAD: while the foes' bodies read, their steady edge sits one palette step darker (lit side `blue`, shadow
## side `deep`): blind round 1, "the blue rims grab my eye before the faces do".
func _tone_rim() -> void:
	var m: ShaderMaterial = material as ShaderMaterial
	var want: bool = LxFoeRead.on
	if m == null or bool(get_meta(&"lx_rim_toned", false)) == want:
		return
	set_meta(&"lx_rim_toned", want)
	m.set_shader_parameter("c_min_lit", PAL["blue" if want else "sky"] as Color)
	m.set_shader_parameter("c_min_shadow", PAL["deep" if want else "blue"] as Color)


## D9: the sheet-read material's tones for the place (outdoor / indoor, from the data).
func _tone_sheet() -> void:
	var place: int = 1 if LxFoeRead.indoor else 0
	if place == _sheet_place:
		return
	_sheet_place = place
	var c: Dictionary = _place_cfg()
	var sm: ShaderMaterial = _sheet.material as ShaderMaterial
	sm.set_shader_parameter("c_min_lit", PAL.get(str(c.get("lit", "blue")), PAL["blue"]) as Color)
	sm.set_shader_parameter("c_min_shadow", PAL.get(str(c.get("shadow", "deep")), PAL["deep"]) as Color)


## Each queued foe's recorded frames, one pixel more round its used rect (the halo), clipped to the frame; the rows
## under the feet only when nothing is baked there.
func _draw() -> void:
	_tone_rim()
	_tone_sheet()
	_draw_rims(self, false)


## Draws the queued rims of one tone onto `ci` (`own`: the sheet-read foes, on the SheetRims child).
func _draw_rims(ci: CanvasItem, own: bool) -> void:
	for r: Array in _mins:
		var e: LxEnemyBrain = r[0] as LxEnemyBrain
		if bool(r[5]) != own or not is_instance_valid(e):
			continue
		var rec: Variant = (e.get_meta(&"lx_rec_draws") if e.has_meta(&"lx_rec_draws") else null)
		if not (rec is Array):
			continue
		var mod := Color(float(r[2]), float(r[4]), float(r[3]), float(r[1]))
		var hx: Transform2D = e.get_global_transform()
		for ev: Variant in rec as Array:
			var en: Array = ev as Array
			if en.size() < 5 or not (en[0] is Texture2D):
				continue
			var tex: Texture2D = en[0] as Texture2D
			var dst: Rect2 = en[1] as Rect2
			var src: Rect2 = en[2] as Rect2
			var used: Rect2 = LxSpriteSheet.used_src(tex, src)
			if used.size.y <= 0.0:
				continue
			var feet: float = clampf(-dst.position.y, 0.0, src.size.y)
			var top: float = maxf(0.0, used.position.y - 1.0)
			var bot: float = minf(used.end.y, feet)
			if bot >= used.end.y:
				bot = minf(src.size.y, used.end.y + 1.0)
			var x0: float = maxf(0.0, used.position.x - 1.0)
			var x1: float = minf(src.size.x, used.end.x + 1.0)
			if bot <= top or x1 <= x0:
				continue
			ci.draw_set_transform_matrix(hx * Transform2D(0.0, en[4] as Vector2, 0.0, en[3] as Vector2))
			ci.draw_texture_rect_region(tex, Rect2(dst.position + Vector2(x0, top), Vector2(x1 - x0, bot - top)),
				Rect2(src.position + Vector2(x0, top), Vector2(x1 - x0, bot - top)), mod)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
