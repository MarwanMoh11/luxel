class_name LxMvPortraitDraw
extends RefCounted
## The Whispering Balustrade's servants' portraits (1:manor_r9), drawn for the shared lying_portrait toy when its prop
## `look` is "verdict" (the toy keeps all the logic: tracking, the glance at the servant it blames, the accusation).
## - Idle: the painting (manor_verdict sheet `portrait_<suspect>`, identical gilt frames) with eyes that follow Wick
##   and slide to the servant it blames every few seconds. Nothing marks the culprit.
## - Accused wrongly: the frame flares coral and the painted eyes glare coral; it stays so when you come back.
## - Accused rightly: the portrait swings open on its west hinge (0.55 s) and hangs edge-on, the passage behind it.

const SHEET: String = "res://luxel/art/props/manor_verdict.json"
const PAL: Dictionary = LxPalette.PAL
const EYE_L: Vector2 = Vector2(-4.0, -10.0)
const EYE_R: Vector2 = Vector2(2.0, -10.0)
## The frame: 32 x 33 from 20 px above the portrait's point, so its foot sits on the wainscot's base (HANGFIX 2026-12-17:
## the old 40-tall frame ran 7 px onto the landing's floor).
const FRAME := Rect2(-16.0, -20.0, 32.0, 33.0)
const SWING_SECS: float = 0.55

static var _sheet: LxSpriteSheet = null


static func sheet() -> LxSpriteSheet:
	if _sheet == null:
		_sheet = LxSpriteSheet.load_sheet(SHEET)
	return _sheet


static func draw(p: LxLyingPortrait) -> void:
	var sh: LxSpriteSheet = sheet()
	var key: String = "portrait_%s" % p.suspect
	var c_void: Color = PAL["void"] as Color
	if sh == null:
		p.draw_rect(Rect2(-p.size * 0.5, p.size), PAL["plum"] as Color)
		return
	var half_w: float = 16.0
	if p.state == LxLyingPortrait.State.ACCUSED_RIGHT:
		var k: float = clampf(p._flare_t / SWING_SECS, 0.0, 1.0)
		if k > 0.0 and not LxHudFx.flash_reduced():
			# swinging: the painted face folds towards the hinge, its back taking over at the end
			var sx: float = maxf(0.25, k)
			p.draw_set_transform(Vector2(-half_w, 0.0), 0.0, Vector2(sx, 1.0))
			sh.draw_prop(p, Vector2(half_w, 0.0), key, 0.0)
			p.draw_set_transform(Vector2.ZERO)
		else:
			p.draw_rect(Rect2(Vector2(-half_w + 2.0, -19.0), Vector2(8.0, 32.0)), Color(c_void, 0.45))
			sh.draw_prop(p, Vector2(-half_w, 0.0), "portrait_back", 0.0)
		_draw_spill(p)
		return
	# hanging flat on the wall: a soft shadow on the wainscot (kept on the wall face), the painting, then the live eyes
	p.draw_rect(Rect2(FRAME.position + Vector2(1.0, 1.0), FRAME.size - Vector2(0.0, 1.0)), Color(c_void, 0.40))
	sh.draw_prop(p, Vector2.ZERO, key, 0.0)
	var wrong: bool = p.state == LxLyingPortrait.State.ACCUSED_WRONG
	var red: bool = LxHudFx.flash_reduced()
	if wrong:
		var c_coral: Color = PAL["coral"] as Color
		var r := FRAME
		p.draw_rect(r.grow(-1.0), c_coral, false, 1.0)
		if p._flare_t > 0.0 and not red:
			p.draw_rect(r.grow(1.0), PAL["cream"] as Color, false, 1.0)
	var off: Vector2 = p._eye_offset
	var px: float = 1.0 if off.x > 0.5 else 0.0
	var py: float = 1.0 if off.y > 0.5 else 0.0
	# after the right verdict the innocents look at the open frame, for good (D4I: the reveal beat)
	var culprit: LxLyingPortrait = null if wrong else _opened_portrait(p)
	if culprit != null:
		px = 1.0 if culprit.pos.x > p.pos.x else 0.0
		py = 0.0
		off = Vector2.ZERO
	var white: Color = PAL["coral"] as Color if wrong else PAL["cream"] as Color
	for e: Vector2 in [EYE_L, EYE_R]:
		p.draw_rect(Rect2(e, Vector2(2.0, 2.0)), white)
		p.draw_rect(Rect2(e + Vector2(px, py), Vector2.ONE), c_void)
	# a sly glint off the varnish while it glances at the servant it blames
	if absf(off.x) >= 2.0 and fmod(p._glance_t, 3.4) > 2.4 and not wrong:
		p.draw_rect(Rect2(Vector2(-12.0 if off.x > 0.0 else 9.0, -16.0), Vector2(3.0, 1.0)), PAL["gold"] as Color)


## The portrait swung open by the right verdict in the same room, if any.
static func _opened_portrait(p: LxLyingPortrait) -> LxLyingPortrait:
	if Lx.state == null or not bool(Lx.state.story_flags.get("manor_verdict_right", false)):
		return null
	if p.region == null or not is_instance_valid(p.region) or not p.region.has_method("get_interactables"):
		return null
	for it: Variant in (p.region.call("get_interactables") as Array):
		if it is LxLyingPortrait and is_instance_valid(it) and it != p and (it as LxLyingPortrait).look == "verdict" \
				and (it as LxLyingPortrait).state == LxLyingPortrait.State.ACCUSED_RIGHT:
			return it as LxLyingPortrait
	return null


## Light pouring out of the passage behind the swung portrait onto the landing (the right verdict's reveal, ~2.6 s).
static func _draw_spill(p: LxLyingPortrait) -> void:
	if not p.has_meta(&"mv_reveal_t"):
		return
	var t: float = float(p.get_meta(&"mv_reveal_t"))
	if t >= 2.6:
		return
	var k: float = clampf(t / 0.35, 0.0, 1.0) * clampf((2.6 - t) / 1.4, 0.0, 1.0)
	var red: bool = LxHudFx.flash_reduced()
	var c_gold: Color = PAL["gold"] as Color
	var c_cream: Color = PAL["cream"] as Color
	var wedge := PackedVector2Array([Vector2(-11.0, 12.0), Vector2(11.0, 12.0), Vector2(20.0, 40.0), Vector2(-20.0, 40.0)])
	p.draw_colored_polygon(wedge, Color(c_gold, 0.20 * k))
	var core := PackedVector2Array([Vector2(-6.0, 12.0), Vector2(6.0, 12.0), Vector2(10.0, 40.0), Vector2(-10.0, 40.0)])
	p.draw_colored_polygon(core, Color(c_cream, 0.14 * k))
	p.draw_rect(Rect2(Vector2(-12.0, -18.0), Vector2(24.0, 29.0)), Color(c_gold, 0.16 * k))
	if not red:
		for m: int in 7:
			var mx: float = -14.0 + fposmod(float(m) * 9.7, 28.0)
			var my: float = 40.0 - fposmod(t * 16.0 + float(m) * 6.0, 30.0)
			p.draw_rect(Rect2(Vector2(mx, my).round(), Vector2.ONE), Color(c_cream, 0.8 * k))
