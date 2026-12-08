class_name LxMnDoorCandle
extends LxInteractable
## The brass candle that stands by each of the Grand Foyer's ways (1:manor_r1) and burns only while that way is open,
## so the hub reads at a glance: a lit way is open, a dark one is not yet. As shortcuts open and keys turn, the foyer
## lights up way by way. It is not a lamp you can light: bolts, throws and the lantern pass it by.
## Props: door_id (lit while that door is open, i.e. not solid), or always: true (the front door and the two wings).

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


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	door_id = str(props.get("door_id", "")).strip_edges()
	always = bool(props.get("always", false))
	crest = str(props.get("crest", "")).strip_edges()
	crest_until = str(props.get("crest_until", "")).strip_edges()
	crest_a = -1.0
	_sheet = LxSpriteSheet.load_sheet(FOYER_SHEET)
	lit = _way_open()
	_catch_t = 0.0
	z_index = 0
	queue_redraw()


func _way_open() -> bool:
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
	if lit:
		queue_redraw()


func get_light_pool() -> Vector4:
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
