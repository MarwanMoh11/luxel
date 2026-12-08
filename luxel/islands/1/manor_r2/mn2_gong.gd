class_name LxMn2Gong
extends LxBell
## The dinner bell of the Banquet Screen Hall's screens passage (1:manor_r2): since D4C a Dawn bell (Marwan,
## 2026-12-04: the light bell stuns the night staff, the Darkness bell doesn't; its song dazzles them) hung high in a
## carved frame (kind stays "bell"). Struck like every Bell Isle bell by a bolt, a thrown or recalled
## lantern or a zip; Wick is too small to reach it by hand (no prompt, no interact), so ringing it with the lantern out
## means throwing the lantern at it. Its carved frame is sheet `manor_banquet` (`gong_frame`); the bell in it is the
## Bell Isle dawn bell (gold bronze, sun crest: _draw_dawn_bell, the same 14 x 13 shape as LxMnNightBellDraw), not a
## gong. It swings while its song runs.
## A thrown lantern that rings it stops there and hangs at the bell (MNR-11): from any angle across the passage it never
## sails on toward the pantry door and holds it shut with its light.

const SHEET_PATH: String = "res://luxel/art/props/manor_banquet.json"
const CATCH_SECS: float = 0.3

var _sheet: LxSpriteSheet = null
var _catch_t: float = 0.0   # just rung by the thrown lantern: the lantern's next step lands it here


func on_hit(hit: LxHit) -> bool:
	var rang: bool = super.on_hit(hit)
	if rang and hit != null and hit.source == "throw":
		_catch_t = CATCH_SECS
	return rang


func blocks_lantern() -> bool:
	return _catch_t > 0.0


func get_lantern_block_rect() -> Rect2:
	return Rect2(pos + Vector2(-16.0, -24.0), Vector2(32.0, 32.0)) if _catch_t > 0.0 else Rect2()


func tick(dt: float) -> void:
	super.tick(dt)
	if _catch_t > 0.0:
		_catch_t = maxf(0.0, _catch_t - dt)


func _toy_setup() -> void:
	super._toy_setup()
	_sheet = LxSpriteSheet.load_sheet(SHEET_PATH) if FileAccess.file_exists(SHEET_PATH) else null


func interact(_actor: Node = null) -> bool:
	return false


func get_interact_prompt() -> String:
	return ""


func is_solid() -> bool:
	return active


func blocks_sight() -> bool:
	return false


func get_solid_rect() -> Rect2:
	return Rect2(pos + Vector2(-9.0, -2.0), Vector2(18.0, 6.0)) if active else Rect2()


func _draw() -> void:
	var red: bool = LxHudFx.flash_reduced()
	var c_void: Color = PAL["void"] as Color
	draw_rect(Rect2(Vector2(-10.0, 3.0), Vector2(21.0, 3.0)), Color(c_void, 0.3))
	var drew: bool = _sheet != null and _sheet.draw_prop(self, Vector2(0.0, 5.0), "gong_frame", 0.0)
	# the dawn bell hangs from the crossbar (the frame sprite leaves it out): it swings and shivers while it sings
	var k: float = clampf(_swing_t / 0.85, 0.0, 1.0)
	var sway: float = 0.0 if red else roundf(sin(_clock * 26.0) * 1.4 * k)
	var top := Vector2(0.0, -22.0)
	if drew:
		draw_rect(Rect2(Vector2(0.0, -28.0), Vector2(1.0, 5.0)), PAL["night"] as Color)   # its strap from the crossbar
	_draw_dawn_bell(top, sway, k > 0.0)
	# a gold rim along its lip and a cream catch-light on its shoulder, so the dawn bell reads from across the hall
	draw_rect(Rect2(top + Vector2(sway - 6.0, 11.0), Vector2(12.0, 1.0)), Color(PAL["gold"] as Color, 0.85))
	draw_rect(Rect2(top + Vector2(sway - 3.0, 2.0), Vector2(1.0, 1.0)), PAL["cream"] as Color)
	var disc_c := Vector2(sway, -15.0)
	if k > 0.0 and not red:
		var c_gold: Color = PAL["gold"] as Color
		draw_arc(disc_c, 8.0 + 6.0 * (1.0 - k), 0.0, TAU, 24, Color(c_gold, 0.6 * k), 1.0)
	elif _tink_t > 0.0:
		draw_rect(Rect2(disc_c + Vector2(3.0, -4.0), Vector2(1.0, 1.0)), PAL["cream"] as Color)
	_draw_signal_pulses()


## The dawn bell: the night bell's shape (LxMnNightBellDraw) in gold bronze with the sun crest. `top` is its crown.
func _draw_dawn_bell(top: Vector2, sway: float, ringing: bool) -> void:
	var o: Vector2 = (top + Vector2(roundf(sway), 0.0)).round()
	var c_void: Color = PAL["void"] as Color
	var c_body: Color = PAL["apricot"] as Color
	var c_lit: Color = PAL["gold"] as Color
	var c_spec: Color = PAL["cream"] as Color
	draw_rect(Rect2(o + Vector2(-2.0, -1.0), Vector2(4.0, 3.0)), c_void)
	draw_rect(Rect2(o + Vector2(-4.0, 1.0), Vector2(8.0, 3.0)), c_void)
	draw_rect(Rect2(o + Vector2(-5.0, 3.0), Vector2(10.0, 6.0)), c_void)
	draw_rect(Rect2(o + Vector2(-7.0, 8.0), Vector2(14.0, 4.0)), c_void)
	draw_rect(Rect2(o + Vector2(-1.0, 0.0), Vector2(2.0, 1.0)), c_lit)
	draw_rect(Rect2(o + Vector2(-3.0, 2.0), Vector2(6.0, 2.0)), c_body)
	draw_rect(Rect2(o + Vector2(-4.0, 4.0), Vector2(8.0, 5.0)), c_body)
	draw_rect(Rect2(o + Vector2(-6.0, 9.0), Vector2(12.0, 2.0)), c_body)
	draw_rect(Rect2(o + Vector2(-6.0, 10.0), Vector2(12.0, 1.0)), c_spec if ringing else c_lit)
	draw_rect(Rect2(o + Vector2(-3.0, 2.0), Vector2(1.0, 7.0)), c_lit)
	draw_rect(Rect2(o + Vector2(-3.0, 3.0), Vector2(1.0, 3.0)), c_spec)
	LxToyDraw.draw_tone_crest(self, o + Vector2(1.0, 5.0), "dawn", ringing)
	draw_rect(Rect2(o + Vector2(-1.0 + roundf(sway * 0.5), 11.0), Vector2(2.0, 2.0)), (PAL["cream"] if ringing else PAL["plum"]) as Color)
