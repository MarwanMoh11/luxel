class_name LxMnDoorCandle
extends LxInteractable
## The brass candle that stands by each of the Grand Foyer's ways (1:manor_r1) and burns only while that way is open,
## so the hub reads at a glance: a lit way is open, a dark one is not yet. As shortcuts open and keys turn, the foyer
## lights up way by way. It is not a lamp you can light: bolts, throws and the lantern pass it by.
## Props: door_id (lit while that door is open, i.e. not solid), or always: true (the front door and the two wings), or
## needs_flag (lit once that flag is set; with point_to and path it sends a spark to the way that is open: see below).

const FOYER_SHEET: String = "res://luxel/art/props/manor_foyer.json"
const WICKS: Array[Vector2] = [Vector2(-5.0, -19.0), Vector2(-1.0, -22.0), Vector2(3.0, -19.0)]

var door_id: String = ""
var always: bool = false
var lit: bool = false
var _sheet: LxSpriteSheet = null
var _catch_t: float = 0.0
# D7 PUZZLE3 (blind round 5 B #7: "repeat a banquet crest on the west doorway"; his rule 2026-12-06: a hint fades for good
# once its step is solved). Props crest (a palette colour: the suspect's tab on the foyer bell board) and crest_until (a
# clue flag): the candle wears that servant's bell-tab, so the board's colours name the ways to each servant's clue;
# once the clue is found the tab fades out (CREST_FADE_S) and stays gone. Look only.
const CREST_FADE_S: float = 1.0
var crest: String = ""
var crest_until: String = ""
var crest_a: float = -1.0
# Session HOOD (Marwan, 2026-12-17: "when you go to the left room first there should be a clear hint to go right first").
# Props needs_flag (the way counts as open only once this story flag is set: the banquet hall waits for the Shutter Hood),
# point_to (another candle's id) and path ([[x, y], ...] floor points between them). While the way is shut the candle wears
# the Hood's cowl on a hook, and whenever Wick comes within NEAR of it a cold spark runs out of its dark wicks along the
# floor to point_to's candle, which flares: the way that's open now. At most SPARKS_PER_VISIT runs each time he comes near.
const NEAR: float = 140.0
const SPARK_SPEED: float = 150.0   # slow enough to follow it with the eye down the runner
const SPARK_EVERY: float = 4.0
const SPARKS_PER_VISIT: int = 3
var needs_flag: String = ""
var point_to: String = ""
var spark_path: PackedVector2Array = PackedVector2Array()
var sparks_run: int = 0          # read-only for checks: how many sparks have run to point_to
var _spark_d: float = -1.0       # distance along spark_path, -1 = none running
var _spark_wait: float = 0.0
var _spark_left: int = SPARKS_PER_VISIT


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	door_id = str(props.get("door_id", "")).strip_edges()
	always = bool(props.get("always", false))
	crest = str(props.get("crest", "")).strip_edges()
	crest_until = str(props.get("crest_until", "")).strip_edges()
	crest_a = -1.0
	needs_flag = str(props.get("needs_flag", "")).strip_edges()
	point_to = str(props.get("point_to", "")).strip_edges()
	spark_path = PackedVector2Array([pos + Vector2(0.0, -14.0)])
	for pv: Variant in (props.get("path", []) as Array if props.get("path") is Array else []):
		spark_path.append(LxMapFormat.to_vec2(pv, pos))
	_sheet = LxSpriteSheet.load_sheet(FOYER_SHEET)
	lit = _way_open()
	_catch_t = 0.0
	z_index = 0
	queue_redraw()


func _way_open() -> bool:
	if not needs_flag.is_empty():
		return LxRegionLoader.check_flag_static(needs_flag)
	if always:
		return true
	if door_id.is_empty() or region == null or not region.has_method("find_interactable"):
		return false
	var d: Variant = region.call("find_interactable", door_id)
	return d is LxInteractable and not (d as LxInteractable).is_solid()


func tick(dt: float) -> void:
	super.tick(dt)
	var now: bool = _way_open()
	if now != lit:
		lit = now
		if lit:
			_catch_t = 0.5
			_emit_sfx("lamp_lit")
	if _catch_t > 0.0:
		_catch_t = maxf(0.0, _catch_t - dt)
	if not crest.is_empty():
		var found: bool = not crest_until.is_empty() and LxRegionLoader.check_flag_static(crest_until)
		if crest_a < 0.0:
			crest_a = 0.0 if found else 1.0
		elif found and crest_a > 0.0:
			crest_a = maxf(0.0, crest_a - dt / CREST_FADE_S)
			queue_redraw()
	_tick_spark(dt)
	if lit or _spark_d >= 0.0:
		queue_redraw()


func _target() -> LxMnDoorCandle:
	if point_to.is_empty() or region == null or not region.has_method("find_interactable"):
		return null
	var t: Variant = region.call("find_interactable", point_to)
	return t as LxMnDoorCandle if t is LxMnDoorCandle else null


func _spark_len() -> float:
	var n: float = 0.0
	for i: int in range(1, spark_path.size()):
		n += spark_path[i - 1].distance_to(spark_path[i])
	return n


func _spark_at(d: float) -> Vector2:
	for i: int in range(1, spark_path.size()):
		var seg: float = spark_path[i - 1].distance_to(spark_path[i])
		if d <= seg:
			return spark_path[i - 1].lerp(spark_path[i], d / maxf(0.001, seg))
		d -= seg
	return spark_path[spark_path.size() - 1]


func _tick_spark(dt: float) -> void:
	var tgt: LxMnDoorCandle = _target()
	if lit or tgt == null:
		_spark_d = -1.0
		return
	if spark_path.size() < 2 or spark_path[spark_path.size() - 1].distance_to(tgt.pos) > 1.0:
		spark_path.append(tgt.pos + Vector2(0.0, -14.0))
	if _spark_d >= 0.0:
		_spark_d += dt * SPARK_SPEED
		if _spark_d >= _spark_len():
			_spark_d = -1.0
			sparks_run += 1
			tgt._catch_t = 0.5      # the open way's candle flares as the spark reaches it
			tgt.queue_redraw()
			_emit_sfx("prop_chime")
		return
	var near: bool = Lx.player is Node2D and is_instance_valid(Lx.player) and (Lx.player as Node2D).global_position.distance_to(pos) <= NEAR
	if not near:
		_spark_left = SPARKS_PER_VISIT
		_spark_wait = 0.4
		return
	_spark_wait -= dt
	if _spark_wait <= 0.0 and _spark_left > 0:
		_spark_left -= 1
		_spark_wait = SPARK_EVERY
		_spark_d = 0.0
		_catch_t = 0.0
		_emit_sfx("shadow_whisper")


## The Hood's cowl hung from the cold candle: the way waits for it (the same cowl as the choir door's iron plate).
func _draw_cowl() -> void:
	var o := Vector2(-13.0, -22.0)
	var c_night: Color = PAL["night"] as Color
	draw_rect(Rect2(o + Vector2(3.0, -3.0), Vector2(1.0, 3.0)), PAL["gold"] as Color)                    # the hook
	for r: Rect2 in [Rect2(2, 0, 3, 1), Rect2(1, 1, 5, 1), Rect2(0, 2, 7, 6), Rect2(-1, 8, 9, 2)]:
		draw_rect(Rect2(o + r.position - Vector2(1.0, 1.0), r.size + Vector2(2.0, 2.0)), PAL["void"] as Color)
	for r2: Rect2 in [Rect2(2, 0, 3, 1), Rect2(1, 1, 5, 1), Rect2(0, 2, 7, 6), Rect2(-1, 8, 9, 2)]:
		draw_rect(Rect2(o + r2.position, r2.size), c_night)
	draw_rect(Rect2(o + Vector2(0.0, 2.0), Vector2(1.0, 6.0)), PAL["sky"] as Color)                     # moonlit edge
	draw_rect(Rect2(o + Vector2(2.0, 3.0), Vector2(3.0, 3.0)), PAL["void"] as Color)                    # the empty face
	draw_rect(Rect2(o + Vector2(2.0, 2.0), Vector2(3.0, 1.0)), PAL["blue"] as Color)


## The cold spark on its way along the floor to the open way, a dotted trail behind it (drawn in this candle's space).
func _draw_spark() -> void:
	if _spark_d < 0.0:
		return
	var c_ice: Color = PAL["ice"] as Color
	for k: int in range(1, 13):
		var dd: float = _spark_d - float(k) * 6.0
		if dd < 0.0:
			break
		var tp: Vector2 = (_spark_at(dd) - pos).round()
		var sz: float = 2.0 if k < 7 else 1.0
		draw_rect(Rect2(tp - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(c_ice, 0.85 * (1.0 - float(k) / 13.0)))
	var hp: Vector2 = (_spark_at(_spark_d) - pos).round()
	draw_rect(Rect2(hp - Vector2(3.0, 2.0), Vector2(6.0, 4.0)), Color(PAL["void"] as Color, 0.55))
	draw_rect(Rect2(hp - Vector2(2.0, 1.0), Vector2(4.0, 2.0)), PAL["sky"] as Color)
	draw_rect(Rect2(hp - Vector2(1.0, 2.0), Vector2(2.0, 4.0)), PAL["sky"] as Color)
	draw_rect(Rect2(hp - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), PAL["cream"] as Color)


func get_light_pool() -> Vector4:
	if _spark_d >= 0.0: # the spark carries its own small pool of light down the dark runner
		var sp: Vector2 = _spark_at(_spark_d)
		return Vector4(sp.x, sp.y, 34.0, 0.85)
	if not lit:
		return Vector4.ZERO
	var surge: float = sin(clampf(_catch_t / 0.5, 0.0, 1.0) * PI) * (0.5 if LxHudFx.flash_reduced() else 1.0)
	return Vector4(pos.x, pos.y - 14.0, 58.0 + surge * 18.0, 1.0 + surge * 0.25)


func save_state() -> Dictionary:
	return {"active": active}


## The servant's bell-tab hung from the candle's arm: a dark-rimmed tab in the suspect's colour with a cream bell on it.
func _draw_crest() -> void:
	if crest.is_empty() or crest_a <= 0.0:
		return
	var a: float = crest_a
	var o := Vector2(7.0, -22.0)
	draw_rect(Rect2(o + Vector2(-1.0, -3.0), Vector2(1.0, 3.0)), Color(PAL["gold"] as Color, a))       # the hook
	draw_rect(Rect2(o + Vector2(-2.0, 0.0), Vector2(8.0, 10.0)), Color(PAL["void"] as Color, a))
	draw_rect(Rect2(o + Vector2(-1.0, 1.0), Vector2(6.0, 8.0)), Color(LxPalette.color(crest), a))
	draw_rect(Rect2(o + Vector2(-1.0, 1.0), Vector2(6.0, 1.0)), Color(PAL["cream"] as Color, 0.5 * a))
	for r: Rect2 in [Rect2(1, 3, 2, 1), Rect2(0, 4, 4, 2), Rect2(-0.0, 6, 4, 1), Rect2(1, 7, 2, 1)]: # a small bell
		draw_rect(Rect2(o + r.position, r.size), Color(PAL["cream"] as Color, a))


func _draw() -> void:
	var c_void: Color = PAL["void"] as Color
	draw_rect(Rect2(-5.0, 0.0, 10.0, 2.0), Color(c_void, 0.45))
	_draw_crest()
	_draw_spark()
	if not lit and not needs_flag.is_empty():
		_draw_cowl()
	if lit:
		# warm spill at its foot: an open way's candle lights the floor round it
		draw_rect(Rect2(-9.0, -1.0, 18.0, 4.0), Color(PAL["apricot"] as Color, 0.16))
		draw_rect(Rect2(-6.0, -2.0, 12.0, 6.0), Color(PAL["gold"] as Color, 0.12))
	if _sheet == null or not _sheet.draw_prop(self, Vector2.ZERO, "door_candle", 0.0, Color.WHITE, -1):
		draw_rect(Rect2(-1.0, -20.0, 2.0, 20.0), PAL["apricot"] as Color)
	if not lit:
		# cold: the candles grey and burnt down to dark wicks, so a shut way reads dark at a glance
		for w: Vector2 in WICKS:
			var h: float = 4.0 if w.y < -20.0 else 3.0
			draw_rect(Rect2(w + Vector2(0.0, 1.0), Vector2(2.0, h)), PAL["dusk"] as Color)
			draw_rect(Rect2(w + Vector2(0.0, 1.0), Vector2(1.0, h)), PAL["mauve"] as Color)
			draw_rect(Rect2(w, Vector2(1.0, 1.0)), c_void)
		return
	var red: bool = LxHudFx.flash_reduced()
	for i: int in range(WICKS.size()):
		var w: Vector2 = WICKS[i]
		var flick: float = 0.0 if red else float(int(floorf(_clock * 7.0 + float(i) * 1.7)) % 2)
		var top: float = w.y - 4.0 - flick
		draw_rect(Rect2(w.x, top, 1.0, 1.0), PAL["coral"] as Color)
		draw_rect(Rect2(w.x, top + 1.0, 2.0, 2.0 + flick), PAL["apricot"] as Color)
		draw_rect(Rect2(w.x, w.y - 2.0, 2.0, 1.0), PAL["gold"] as Color)
		draw_rect(Rect2(w.x, w.y - 1.0, 1.0, 1.0), PAL["cream"] as Color)
		if not red and fmod(_clock * 1.3 + float(i) * 0.37, 1.0) < 0.5:
			draw_rect(Rect2(w.x - 1.0, w.y - 3.0, 1.0, 1.0), Color(PAL["gold"] as Color, 0.7))
			draw_rect(Rect2(w.x + 2.0, w.y - 3.0, 1.0, 1.0), Color(PAL["gold"] as Color, 0.7))
