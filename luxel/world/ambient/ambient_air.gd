class_name LxAmbientAir
extends Node2D
## Slow, sparse night air for Bell Isle rooms (N3, 2026-12-04: "make the atmosphere way more ambient").
## Placed by what the room has, never spread evenly over the screen:
## - outdoors: mist banks drifting over water and the cliff edges (drawn on the ground, under every mark and actor),
##   moths round lit lamps, a rare wind gust (two or three faint streaks);
## - indoors: dust turning slowly in lamp and candle light;
## - by fires (kitchen range, study hearth, foundry furnace, cellar boiler): a few embers rising.
## Palette only, 1 px marks, low alpha, slow (nothing blinks faster than ~1 Hz). Reduced flashes halves the alpha.
## Knobs: MIST_MAX / MIST_A (mist), MOTE_A (dust), EMBER_PER_FIRE, GUST_EVERY (s).
## Created and ticked by LxBiomeWeather on island 1.
## Big screens D2 (luxel/world/fx_hi/, WP_D2.md): `-- fineparticles=1` draws these marks sub-pixel and finer on a
## linear child layer (_draw_marks(ci, true)); `-- air=1` adds LxAirMist (screen-res mist, the 1 px strips hide) and
## fine dust in indoor lamp pools. Both off (default): nothing below changes.

const PAL: Dictionary = LxPalette.PAL
const MIST_MAX: int = 14
const MIST_A: float = 0.13
const MOTE_A: float = 0.42
const EMBER_PER_FIRE: int = 5
const GUST_EVERY: Vector2 = Vector2(9.0, 16.0)
const CULL: Vector2 = Vector2(200.0, 120.0)
const FIRE_WORDS: Array[String] = ["hearth", "range", "furnace", "boiler", "fire", "brazier", "kiln"]
const LAMP_WORDS: Array[String] = ["lamp", "candle", "pillar", "sconce", "beacon", "shrine", "lantern"]
const RESCAN_S: float = 2.0

var _low: Node2D = null
var _region: Node = null
var _indoor: bool = false
var _clock: float = 0.0
var _scan_cd: float = 0.0
var _cam: Vector2 = Vector2.ZERO
var _mists: Array[Dictionary] = []
var _mists_placed: bool = false
var _lamps: Array[Vector4] = []
var _dust_pools: Array[Vector4] = [] # D2 air: every room light pool worth some dust (no lamp-kind filter)
var _fires: Array[Vector2] = []
var _gust_t: float = -10.0
var _gust_cd: float = 6.0
var _gust_y: float = 0.0
var _gust_dir: float = 1.0
var _rng := RandomNumberGenerator.new()
var _mist_hi: LxAirMist = null # big screens D2 `-- air=1`
static var dust_drawn: int = 0 # D2: pool dust motes drawn by the last frame (fx_hi_check)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 3
	if _low == null:
		_low = Node2D.new()
		_low.name = "AmbientMist"
		_low.z_as_relative = false
		_low.z_index = -7 # over the ground and water foam, under floor marks, teaching cues and actors
		_low.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_low.draw.connect(_draw_low)
		add_child(_low)


func configure(region: Node, indoor: bool, cam_center: Vector2) -> void:
	_region = region
	_indoor = indoor
	_cam = cam_center
	_clock = 0.0
	_scan_cd = 0.0
	_mists.clear()
	_lamps.clear()
	_fires.clear()
	var rid: String = str(region.get("current_region_id")) if region != null else ""
	_rng.seed = hash(rid) ^ 0x4E33
	_gust_cd = _rng.randf_range(GUST_EVERY.x * 0.5, GUST_EVERY.y)
	_gust_t = -10.0
	_mists_placed = indoor # the map may not be built yet when the weather is configured: placed on the first scan
	if _mist_hi != null:
		_mist_hi.configure(region, indoor)


## Big screens D2: the fx_hi children exist only while their flag is on (checked every rendered frame).
func _process(_d: float) -> void:
	var air: bool = LxFxHi.air_on()
	if air and _mist_hi == null and _region != null and is_instance_valid(_region):
		_mist_hi = LxAirMist.new()
		_mist_hi.name = "FxHiMist"
		add_child(_mist_hi)
		_mist_hi.configure(_region, _indoor)
		if _low != null: _low.queue_redraw()
	elif not air and _mist_hi != null:
		_mist_hi.queue_free()
		_mist_hi = null
		if _low != null: _low.queue_redraw()
	if _mist_hi != null:
		_mist_hi.tick(0.0, Lx.camera.global_position if (Lx.camera != null and is_instance_valid(Lx.camera)) else _cam)
	var hi: bool = LxFxHi.fine_on() or air
	if (get_node_or_null("FxHiFine") != null) != hi:
		queue_redraw()
	LxFxHiLayer.ensure(self, "FxHiFine", hi, _draw_marks.bind(true))


func tick(dt: float, cam_center: Vector2) -> void:
	_cam = cam_center
	if dt <= 0.0:
		return
	_clock += dt
	_scan_cd -= dt
	if _scan_cd <= 0.0:
		_scan_cd = RESCAN_S
		_scan_lights()
		if not _mists_placed:
			_mists_placed = true
			_place_mists()
	if not _indoor:
		_gust_cd -= dt
		if _gust_cd <= 0.0:
			_gust_cd = _rng.randf_range(GUST_EVERY.x, GUST_EVERY.y)
			_gust_t = 0.0
			_gust_y = _cam.y + _rng.randf_range(-70.0, 60.0)
			_gust_dir = 1.0 if _rng.randf() < 0.7 else -1.0 # the night wind leans east (ART_STYLE: moonlit east)
		elif _gust_t >= 0.0:
			_gust_t += dt
	queue_redraw()
	if _low != null:
		_low.queue_redraw()
	if _mist_hi != null:
		_mist_hi.tick(dt, cam_center)


## Mist banks sit where open ground meets water or the drop off the island.
func _place_mists() -> void:
	var grid_v: Variant = _region.get("grid") if _region != null else null
	if not (grid_v is Array):
		return
	var grid: Array = grid_v as Array
	var ts: float = float(_region.get("tile_size")) if _region.get("tile_size") != null else 16.0
	var cands: Array[Vector2] = []
	for ty: int in range(1, grid.size() - 1, 2):
		var row: PackedStringArray = grid[ty] as PackedStringArray
		for tx: int in range(1, row.size() - 1, 2):
			var ch: String = row[tx]
			if ch != "water" and ch != "void":
				continue
			var near_floor: bool = false
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nrow: PackedStringArray = grid[ty + o.y] as PackedStringArray
				var c2: String = nrow[tx + o.x] if tx + o.x < nrow.size() else "void"
				if c2 == "ground" or c2 == "path" or c2 == "bridge": # region grids hold legend names
					near_floor = true
					break
			if near_floor:
				cands.append(Vector2((float(tx) + 0.5) * ts, (float(ty) + 0.5) * ts))
	for i: int in range(cands.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector2 = cands[i]
		cands[i] = cands[j]
		cands[j] = tmp
	for c: Vector2 in cands:
		if _mists.size() >= MIST_MAX:
			break
		var clear: bool = true
		for m: Dictionary in _mists:
			if (m["p"] as Vector2).distance_to(c) < 72.0:
				clear = false
				break
		if clear:
			_mists.append({"p": c, "w": _rng.randf_range(16.0, 30.0), "ph": _rng.randf_range(0.0, 20.0),
				"per": _rng.randf_range(11.0, 17.0), "dx": _rng.randf_range(2.0, 4.5)})


func _scan_lights() -> void:
	_lamps.clear()
	_fires.clear()
	_dust_pools.clear()
	if _region == null or not is_instance_valid(_region):
		return
	# Interactables light the air only if they are lamps or fires; a walking butler's lamp, a chest's or a bell's
	# glow and a room's fill light get nothing. Scenery props that glow always count.
	var own: Dictionary = {}
	if _region.has_method("get_interactables"):
		for it: Variant in (_region.call("get_interactables") as Array):
			if not (it is Node2D) or not is_instance_valid(it) or not (it as Object).has_method("get_light_pool"):
				continue
			var lp: Vector4 = (it as Object).call("get_light_pool") as Vector4
			if lp.z <= 1.0:
				continue
			var k: String = str((it as Object).get("kind"))
			own[lp] = _has_word(k, LAMP_WORDS) or _has_word(k, FIRE_WORDS)
			if _has_word(k, FIRE_WORDS):
				_fires.append(Vector2(lp.x, lp.y + 6.0))
	if _region.has_method("get_light_pools"):
		for p: Vector4 in (_region.call("get_light_pools") as Array[Vector4]):
			if p.z >= 20.0 and p.w >= 0.2:
				_dust_pools.append(p)
			if p.z >= 30.0 and p.w >= 0.55 and bool(own.get(p, true)):
				_lamps.append(p)


static func _has_word(k: String, words: Array[String]) -> bool:
	for w: String in words:
		if k.contains(w):
			return true
	return false


func _on_screen(p: Vector2, pad: float = 0.0) -> bool:
	return absf(p.x - _cam.x) < CULL.x + pad and absf(p.y - _cam.y) < CULL.y + pad


func _alpha_scale() -> float:
	return 0.5 if LxHudFx.flash_reduced() else 1.0


func _draw_low() -> void:
	if _mists.is_empty() or _mist_hi != null:
		return
	var fr: float = _alpha_scale()
	var c_ice: Color = PAL["ice"] as Color
	var c_sky: Color = PAL["sky"] as Color
	for m: Dictionary in _mists:
		var base: Vector2 = m["p"] as Vector2
		if not _on_screen(base, 40.0):
			continue
		var per: float = float(m["per"])
		var u: float = fposmod(_clock + float(m["ph"]), per) / per
		var life: float = sin(u * PI)
		var a: float = MIST_A * life * life * fr
		if a < 0.01:
			continue
		var drift: float = (u - 0.5) * per * float(m["dx"])
		var w: float = float(m["w"])
		var p: Vector2 = (base + Vector2(drift, -2.0 - u * 4.0)).round()
		_low.draw_rect(Rect2(p + Vector2(-w * 0.5, 0.0), Vector2(roundf(w), 1.0)), Color(c_ice, a * 0.8))
		_low.draw_rect(Rect2(p + Vector2(-w * 0.35 + 3.0, -1.0), Vector2(roundf(w * 0.7), 1.0)), Color(c_sky, a))
		_low.draw_rect(Rect2(p + Vector2(-w * 0.22 - 4.0, 1.0), Vector2(roundf(w * 0.45), 1.0)), Color(c_sky, a * 0.7))


func _draw() -> void:
	if get_node_or_null("FxHiFine") == null:
		_draw_marks(self, false)


## A mark: today a 1 px (or w x 1) rect on the game grid; fine (D2) a soft sub-pixel dot or streak on the linear layer.
func _mark(ci: CanvasItem, p: Vector2, col: Color, fine: bool, w: float = 1.0) -> void:
	if not fine:
		ci.draw_rect(Rect2(p.round(), Vector2(w, 1.0)), col)
	elif w > 1.5:
		LxFxHi.blot(ci, LxFxHi.dot(), p + Vector2(w * 0.5, 0.5), Vector2(w * 0.55, 0.5), col)
	else:
		LxFxHi.blot(ci, LxFxHi.dot(), p + Vector2(0.5, 0.5), Vector2(0.75, 0.75), col)


func _draw_marks(ci: CanvasItem, fine: bool) -> void:
	var fr: float = _alpha_scale()
	var c_gold: Color = PAL["gold"] as Color
	var c_cream: Color = PAL["cream"] as Color
	var c_apr: Color = PAL["apricot"] as Color
	var marks: bool = not fine or LxFxHi.fine_on() # air alone: the marks stay on the grid (self), only the dust is added
	if fine and not marks:
		_draw_marks(ci, false)
	var li: int = 0
	for lp: Vector4 in _lamps:
		li += 1
		var c := Vector2(lp.x, lp.y)
		if not _on_screen(c, lp.z * 0.5):
			continue
		var fi: float = float(li)
		if _indoor:
			if not marks:
				continue
			# Dust turning in the lamp's light: a few motes inside its inner pool, brighter near the flame.
			var n: int = 6 if lp.z >= 120.0 else 3
			var rr: float = minf(lp.z * 0.42, 46.0)
			for k: int in range(n):
				var ph: float = fi * 1.7 + float(k) * 2.39
				var off := Vector2(sin(_clock * 0.11 + ph) * rr * 0.8, fposmod(ph * 31.0 - _clock * 1.8, rr * 1.6) - rr * 0.8)
				var a: float = MOTE_A * (1.0 - clampf(off.length() / rr, 0.0, 1.0)) * (0.6 + 0.4 * sin(_clock * 0.5 + ph)) * fr
				if a > 0.02:
					_mark(ci, c + off, Color(c_cream if k % 3 == 0 else c_gold, a), fine)
		elif marks:
			# A moth or two round the lamp head.
			for k: int in range(2 if lp.z >= 50.0 else 1):
				var ph2: float = fi * 2.1 + float(k) * 3.1
				var sp: float = 1.1 + 0.35 * float(k)
				var mp := c + Vector2(cos(_clock * sp + ph2) * (7.0 + 3.0 * float(k)), -2.0 + sin(_clock * sp * 1.3 + ph2) * 4.0)
				if not fine:
					mp = mp.round()
				_mark(ci, mp, Color(c_cream, 0.70 * fr), fine)
				var wing: float = 1.0 if fposmod(_clock * 3.0 + ph2, 1.0) < 0.5 else -1.0
				_mark(ci, mp + Vector2(wing * (0.6 if fine else 1.0), 0.0), Color(c_gold, 0.35 * fr), fine)
	if fine and _indoor and LxFxHi.air_on(): # D2 air: dust in every indoor pool, Wick's own lantern's too
		var di: int = 0
		for dp: Vector4 in _dust_pools:
			di += 1
			if _on_screen(Vector2(dp.x, dp.y), dp.z * 0.5):
				_draw_pool_dust(ci, Vector2(dp.x, dp.y), dp.z, float(di) * 1.3, fr)
		var w: LxWick = Lx.player as LxWick
		if w != null and is_instance_valid(w) and w.has_lantern() and (w.lantern == null or w.lantern.is_in_hand()):
			_draw_pool_dust(ci, LxInterp.vis(w) + Vector2(0.0, -10.0), 96.0, 0.7, fr)
	if not marks:
		return
	var fj: int = 0
	for f: Vector2 in _fires:
		fj += 1
		if not _on_screen(f, 30.0):
			continue
		for k: int in range(EMBER_PER_FIRE):
			var per: float = 2.4 + 0.37 * float(k)
			var ph3: float = float(fj) * 0.9 + float(k) * 1.31
			var u: float = fposmod(_clock + ph3, per) / per
			var x: float = sin(ph3 * 7.3) * 12.0 + sin(_clock * 1.4 + ph3) * 2.5 * u
			var ep: Vector2 = f + Vector2(x, -u * (18.0 + 6.0 * float(k % 3)))
			_mark(ci, ep, Color(c_apr if u < 0.55 else c_gold, (1.0 - u) * 0.75 * fr), fine)
	if not _indoor and _gust_t >= 0.0 and _gust_t < 1.8:
		var g: float = _gust_t / 1.8
		var ga: float = sin(g * PI) * 0.13 * fr
		for k: int in range(3):
			var gx: float = _cam.x - _gust_dir * 190.0 + _gust_dir * (g * 380.0 + float(k) * 26.0)
			var gy: float = _gust_y + float(k) * 9.0 - float(k * k) * 2.0
			var gl: float = 10.0 + float(k) * 5.0
			_mark(ci, Vector2(gx - gl * 0.5, gy), Color(PAL["ice"] as Color, ga), fine, gl)


## D2 `-- air=1`, indoors: fine dust hanging in a lamp's pool, smaller and slower than the motes, densest by the flame.
func _draw_pool_dust(ci: CanvasItem, c: Vector2, r: float, fi: float, fr: float) -> void:
	var rr: float = minf(r * 0.55, 60.0)
	var n: int = 14 if r >= 120.0 else 8
	var t: float = _clock * LxFxHi.motion_k()
	for k: int in range(n):
		var ph: float = fi * 3.3 + float(k) * 1.618
		var off := Vector2(sin(t * 0.07 + ph * 2.1) * rr * 0.85, fposmod(ph * 47.0 - t * 0.9, rr * 1.7) - rr * 0.85)
		var a: float = 0.62 * (1.0 - clampf(off.length() / rr, 0.0, 1.0)) * (0.55 + 0.45 * sin(t * 0.37 + ph * 1.7)) * fr
		if a > 0.015:
			dust_drawn += 1
			LxFxHi.blot(ci, LxFxHi.dot(), c + off, Vector2(0.55, 0.55), Color(PAL["cream"] as Color, a))
