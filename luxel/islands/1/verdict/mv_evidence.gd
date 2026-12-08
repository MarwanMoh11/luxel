class_name LxMvEvidence
extends LxLoreStone
## An evidence case on the Whispering Balustrade (1:manor_r9): a glass cloche on a pedestal beside a servant's
## portrait, holding what Wick found about that servant. Reads like a lore stone (the clue's own words).
## - Found (`clue_flag` set): the object itself under the glass (look: gloves | fork | hem), lit like a museum piece.
## - Not found: the dust sheet is still over it, unlit and silent (no prompt): the room shows what is missing, and
##   where Wick still has to look, without a word.
## Props: string_id, clue_flag, look.

const SHEET: String = "res://luxel/art/props/manor_verdict.json"

var clue_flag: String = ""
var look: String = "gloves"
var _sheet: LxSpriteSheet = null
## Set by the matching mv_rope_stub while the rope and this case's coil glint together.
var coil_lit: bool = false
# D7 PUZZLE3 (blind round 5 C #3: "put each collected clue on a persistent card under its suspect's portrait"; his rule
# 2026-12-06: a hint fades for good once its step is solved). Once the clue is found, a two-line card is pinned to the
# lower edge of the portrait it belongs to (the one with the same clue_flag), rimmed in that servant's colour (the
# foyer bell board's tabs: Butler plum, Choir master sky, Steward coral), above the dark and cut out under bodies; it
# flares cream while Wick reads the case. After the right verdict the cards fade out (CARD_FADE_S) and stay gone.
const CARD_FADE_S: float = 1.0
const CARD_RIM: Dictionary = {"butler": "plum", "choir": "sky", "steward": "coral"}
var card_a: float = -1.0 # 1 shown, 0 gone for good, -1 undecided (first tick)
var _portrait: LxLyingPortrait = null
var _card_ov: LxMnPantryOverlay = null


func _toy_setup() -> void:
	super._toy_setup()
	clue_flag = str(props.get("clue_flag", "")).strip_edges()
	look = str(props.get("look", "gloves")).strip_edges().to_lower()
	_sheet = LxSpriteSheet.load_sheet(SHEET)
	radius = maxf(12.0, radius)
	card_a = -1.0
	_portrait = null


func tick(dt: float) -> void:
	super.tick(dt)
	if _portrait == null or not is_instance_valid(_portrait):
		_portrait = _find_portrait()
		if _portrait == null:
			return
	var closed: bool = LxRegionLoader.check_flag_static("manor_verdict_right")
	if card_a < 0.0:
		card_a = 0.0 if closed else 1.0
	elif closed:
		card_a = maxf(0.0, card_a - dt / CARD_FADE_S)
	var show: bool = is_visible_in_tree() and active and card_a > 0.0 and is_found()
	if show and _card_ov == null:
		_card_ov = LxMnPantryOverlay.make(self, card_rect().grow(2.0), _draw_card)
	if _card_ov != null:
		_card_ov.refresh(show)


## The portrait this case's clue belongs to (same clue_flag), if any.
func _find_portrait() -> LxLyingPortrait:
	if clue_flag.is_empty() or region == null or not is_instance_valid(region) or not region.has_method("get_interactables"):
		return null
	for it: Variant in (region.call("get_interactables") as Array):
		if it is LxLyingPortrait and is_instance_valid(it) and (it as LxLyingPortrait).clue_flag == clue_flag:
			return it as LxLyingPortrait
	return null


func _card_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if _portrait == null:
		return out
	for n: int in [1, 2]:
		var sid: String = "ISL1_MV_CARD_%s_%d" % [_portrait.suspect.to_upper(), n]
		if LxStrings.has_id(sid):
			out.append(LxStrings.text(sid))
	return out


## World rect of the card: pinned over the bottom of the frame, shifted off the bell-pull's cord (east of the frame).
func card_rect() -> Rect2:
	if _portrait == null:
		return Rect2()
	var w: float = 6.0
	for ln: String in _card_lines():
		w = maxf(w, float(LxPixelFont.width(ln, 1)) + 7.0)
	var fr_bottom: float = _portrait.pos.y + _portrait.size.y * 0.5
	return Rect2(Vector2(roundf(_portrait.pos.x - 5.0 - w * 0.5), fr_bottom - 6.0), Vector2(roundf(w), 18.0))


## D11 UXBUGS item 5 (blind round 7: the minimap and E: EXAMINE covered these cards): the card, while it shows, is a
## world text the HUD keeps clear of (LxHudPrompt.keep_clear).
func hud_keep_clear() -> Rect2:
	return card_rect().grow(1.0) if (card_a > 0.0 and is_found() and is_visible_in_tree()) else Rect2()


func _draw_card() -> void:
	if _card_ov == null or _portrait == null or card_a <= 0.0 or not is_found():
		return
	var lines: PackedStringArray = _card_lines()
	if lines.is_empty():
		return
	var r: Rect2 = card_rect()
	var a: float = card_a
	var rim: Color = LxPalette.color(str(CARD_RIM.get(_portrait.suspect, "mauve")))
	if _glow_t > 0.0 or _hover:
		rim = PAL["cream"] as Color
	_card_ov.draw_rect(r, Color(PAL["void"] as Color, a))
	_card_ov.draw_rect(r.grow(-1.0), Color(rim, a))
	_card_ov.draw_rect(r.grow(-2.0), Color(PAL["night"] as Color, a))
	_card_ov.draw_rect(Rect2(r.get_center().x - 1.0, r.position.y - 1.0, 2.0, 2.0), Color(PAL["gold"] as Color, a)) # the pin
	var cx: float = roundf(r.get_center().x)
	LxPixelFont.draw_centered(_card_ov, lines[0], cx, r.position.y + 3.0, Color(PAL["cream"] as Color, a), 1, Color(PAL["void"] as Color, a))
	if lines.size() > 1:
		LxPixelFont.draw_centered(_card_ov, lines[1], cx, r.position.y + 10.0, Color(PAL["gold"] as Color, a), 1, Color(PAL["void"] as Color, a))


func is_found() -> bool:
	return clue_flag.is_empty() or LxRegionLoader.check_flag_static(clue_flag)


func interact(actor: Node = null) -> bool:
	if not is_found():
		return false
	return super.interact(actor)


func get_interact_prompt() -> String:
	return super.get_interact_prompt() if is_found() else ""


func get_solid_rect() -> Rect2:
	return Rect2(pos + Vector2(-7.0, -5.0), Vector2(14.0, 6.0)) if is_solid() else Rect2()


func get_light_pool() -> Vector4:
	if not active or not is_found():
		return Vector4.ZERO
	return Vector4(pos.x, pos.y - 12.0, 46.0 if _glow_t > 0.0 else 34.0, 0.80 if _glow_t > 0.0 else 0.55)


func _draw() -> void:
	if _sheet == null:
		super._draw()
		return
	var c_void: Color = PAL["void"] as Color
	draw_rect(Rect2(Vector2(-8.0, -1.0), Vector2(17.0, 3.0)), Color(c_void, 0.35))
	var found: bool = is_found()
	_sheet.draw_prop(self, Vector2.ZERO, ("case_%s" % look) if found else "case_sheet", 0.0)
	if not found:
		return
	if coil_lit and (LxHudFx.flash_reduced() or int(floorf(_clock * 4.0)) % 2 == 0):
		for p: Vector2 in [Vector2(1.0, -19.0), Vector2(4.0, -17.0), Vector2(6.0, -22.0)]:
			draw_rect(Rect2(p, Vector2.ONE), PAL["cream"] as Color)
	# the glass catches the light: a sweep down the cloche now and then, steady while Wick stands at it
	var red: bool = LxHudFx.flash_reduced()
	var sweep: bool = _hover or _glow_t > 0.0 or (not red and fmod(_clock + pos.x * 0.01, 3.2) < 0.25)
	if sweep:
		var c_cream: Color = PAL["cream"] as Color
		draw_rect(Rect2(Vector2(-5.0, -25.0), Vector2(1.0, 4.0)), c_cream)
		draw_rect(Rect2(Vector2(-4.0, -26.0), Vector2(1.0, 1.0)), c_cream)
