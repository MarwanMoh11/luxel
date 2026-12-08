class_name LxIsland1TutorialGlyphs
extends RefCounted
## Island 1's teaching marks, drawn in the one cue look (LxCueFx; docs/fullgame/compete/work/D3_UI.md): 1 px marks with
## a dark drop, small keycaps and a small mouse, slow drifts and single fades, no blinking, no boxes or brackets, one
## mark per thing. Strict Last Light palette. Every function keeps its old signature (callers pass a fade `w`).

const PAL: Dictionary = LxPalette.PAL
const C := preload("res://luxel/ui/cue_fx.gd")


## The mouse (or the pad's / touch's own glyph) for a lesson: the button to use lit; it presses now and then.
static func draw_pixel_mouse(ci: CanvasItem, center: Vector2, right_btn: bool, w: float, clock: float, fred: bool) -> void:
	if _under_prompt(ci, center): return
	if Lx.input != null and Lx.input.is_touch():
		if right_btn or _lantern_out(): draw_gamepad_glyph(ci, center, "lx_throw" if right_btn else "zip", w, clock, fred)
		else: draw_touch_stick(ci, center, w, clock, fred)
		return
	if Lx.input != null and Lx.input.last_device == "gamepad":
		draw_gamepad_glyph(ci, center, "lx_throw" if right_btn else "lx_fire", w, clock, fred)
		return
	var flash_on: bool = fred or fmod(clock, 1.0) < 0.55
	var c_hi: Color = LxPalette.fade_step(w, "cream" if flash_on else "gold")
	var c_rim: Color = LxPalette.fade_step(w, "gold" if flash_on else "apricot")
	if c_hi.a <= 0.0:
		return
	var tl: Vector2 = (center - Vector2(4.0, 5.0)).round()
	var cv: Color = PAL["void"] as Color
	var cs: Color = PAL["stone"] as Color
	var cm: Color = PAL["mauve"] as Color
	var cn: Color = PAL["night"] as Color
	for r: Rect2 in [Rect2(0.0, -2.0, 9.0, 15.0), Rect2(-1.0, -1.0, 11.0, 13.0), Rect2(-2.0, 0.0, 13.0, 11.0)]:
		ci.draw_rect(Rect2(tl + r.position, r.size), cv)
	for r2: Rect2 in [Rect2(1.0, 0.0, 7.0, 11.0), Rect2(0.0, 1.0, 9.0, 9.0)]:
		ci.draw_rect(Rect2(tl + r2.position, r2.size), cs)
	ci.draw_rect(Rect2(tl + Vector2(1.0, 1.0), Vector2(7.0, 9.0)), PAL["dusk"] as Color)
	ci.draw_rect(Rect2(tl + Vector2(2.0, 8.0), Vector2(5.0, 1.0)), cm)
	ci.draw_rect(Rect2(tl + Vector2(1.0, 5.0), Vector2(7.0, 1.0)), cn)
	ci.draw_rect(Rect2(tl + Vector2(4.0, 1.0), Vector2(1.0, 4.0)), cn)
	ci.draw_rect(Rect2(tl + Vector2(4.0, 2.0), Vector2(1.0, 2.0)), cs)
	ci.draw_rect(Rect2(tl + Vector2(1.0, 1.0), Vector2(3.0, 4.0)), cm if right_btn else c_hi)
	ci.draw_rect(Rect2(tl + Vector2(5.0, 1.0), Vector2(3.0, 4.0)), c_hi if right_btn else cm)
	ci.draw_rect(Rect2(tl + Vector2(5.0 if right_btn else 1.0, 4.0), Vector2(3.0, 1.0)), c_rim)
	if flash_on and not fred:
		ci.draw_rect(Rect2(tl + Vector2(10.0 if right_btn else -2.0, 0.0), Vector2.ONE), c_hi)
		ci.draw_rect(Rect2(tl + Vector2(9.0 if right_btn else -1.0, -2.0), Vector2.ONE), c_rim)


static func _lantern_out() -> bool:
	var l: Variant = Lx.player.get("lantern") if is_instance_valid(Lx.player) else null
	return is_instance_valid(l) and (l as Object).has_method("is_lure_active") and bool((l as Object).call("is_lure_active"))


## Touch: the right-hand aim stick, its knob swinging out and back (drag to aim and fire).
static func draw_touch_stick(ci: CanvasItem, center: Vector2, w: float, clock: float, fred: bool, pressed: int = -1) -> void:
	if w <= 0.01:
		return
	var c: Vector2 = center.round()
	var phase: float = 1.0 if pressed == 1 else (0.0 if pressed == 0 else (0.0 if fred else clampf(sin(clock * 3.0) * 1.6, 0.0, 1.0)))
	LxTellFx.arc(ci, c, 6.0, 0.0, TAU, (PAL["gold"] if phase > 0.5 else PAL["stone"]) as Color, w, 1.0)
	var knob: Vector2 = (c + Vector2(3.0, -3.0) * phase).round()
	ci.draw_rect(Rect2(knob + Vector2(-1.0, 2.0), Vector2(3.0, 1.0)), Color(PAL["void"] as Color, 0.7 * w))
	ci.draw_rect(Rect2(knob - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), Color(PAL["cream"] as Color, w))


## A pad (or touch) button glyph on a small keycap.
static func draw_gamepad_glyph(ci: CanvasItem, center: Vector2, action_id: String, w: float, clock: float, fred: bool) -> void:
	var pulse: bool = fred or fmod(clock, 1.0) < 0.55
	var glyph: String = LxStrings.sanitize(Lx.input.get_glyph(action_id), 6) if Lx.input != null else ""
	if action_id == "zip" and Lx.input != null: glyph = str(Lx.input.TOUCH_GLYPHS.get("zip", ""))
	var c_txt: Color = LxPalette.fade_step(w, "cream" if pulse else "gold")
	if c_txt.a <= 0.0:
		return
	var bw: float = roundf(maxf(15.0, (float(LxPixelFont.width(glyph, 1)) if not glyph.is_empty() else 7.0) + 8.0))
	var rect := Rect2(roundf(center.x - bw * 0.5), roundf(center.y - 5.5), bw, 11.0)
	ci.draw_rect(Rect2(rect.position + Vector2(2.0, -1.0), Vector2(bw - 4.0, 1.0)), PAL["void"] as Color)
	LxPixelFont.draw_panel(ci, rect, "dusk", "cream" if pulse else "gold", "void")
	ci.draw_rect(Rect2(rect.position + Vector2(2.0, 1.0), Vector2(bw - 4.0, 1.0)), LxPalette.fade_step(w, "gold" if pulse else "apricot"))
	if not glyph.is_empty():
		LxPixelFont.draw_centered(ci, glyph, roundf(rect.position.x + bw * 0.5), rect.position.y + 3.0, c_txt, 1)
	else:
		ci.draw_rect(Rect2((center - Vector2(1.0, 1.0)).round(), Vector2(2.0, 2.0)), c_txt)


## D11 UXBUGS item 7 (blind round 7: a SHIFT keycap over E: REST AND UPGRADE): a teaching keycap over Wick steps aside
## while the interact prompt is drawn where it would go (the prompt names what E does here; LxHudPrompt).
static func _under_prompt(ci: CanvasItem, center: Vector2) -> bool:
	return LxHudPrompt.covers_world(Rect2(ci.get_global_transform() * center - Vector2(12.0, 7.0), Vector2(24.0, 14.0)))


static func draw_dash_keycap(ci: CanvasItem, center: Vector2, w: float, clock: float, fred: bool) -> void:
	if _under_prompt(ci, center): return
	var pulse: bool = fred or fmod(clock, 1.0) < 0.55
	var col: Color = LxPalette.fade_step(w, "cream" if pulse else "gold")
	if col.a <= 0.0:
		return
	var glyph: String = LxStrings.sanitize(Lx.input.get_glyph("lx_dash"), 6) if Lx.input != null else ""
	var bw: float = roundf(maxf(15.0, (float(LxPixelFont.width(glyph, 1)) if not glyph.is_empty() else 7.0) + 8.0))
	var rect := Rect2(roundf(center.x - bw * 0.5), roundf(center.y - 5.5), bw, 11.0)
	ci.draw_rect(Rect2(rect.position + Vector2(1.0, rect.size.y), Vector2(bw - 2.0, 1.0)), PAL["void"] as Color)
	LxPixelFont.draw_panel(ci, rect, "night", "cream" if pulse else "gold", "void")
	if not glyph.is_empty():
		LxPixelFont.draw_centered(ci, glyph, roundf(rect.position.x + bw * 0.5), rect.position.y + 3.0, col, 1)
	else:
		var c := Vector2(roundf(rect.position.x + bw * 0.5), roundf(rect.position.y + 5.0))
		for r: Rect2 in [Rect2(0.0, -2.0, 1.0, 5.0), Rect2(-2.0, 0.0, 5.0, 1.0), Rect2(-1.0, -1.0, 3.0, 1.0)]:
			ci.draw_rect(Rect2(c + r.position, r.size), col)


## "This one": a 1 px chevron pointing down at `tip` (c_mid is unused: one colour, one weight).
static func draw_down_chevron(ci: CanvasItem, tip: Vector2, c_hi: Color, _c_mid: Color) -> void:
	C.down(ci, tip, Color(c_hi, 1.0), c_hi.a)


static func draw_right_chevron(ci: CanvasItem, tip: Vector2, c_hi: Color, _c_mid: Color) -> void:
	C.chevron(ci, tip, Vector2.RIGHT, Color(c_hi, 1.0), c_hi.a)


static func draw_dir_chevron(ci: CanvasItem, tip: Vector2, dir: Vector2, c_hi: Color, _c_mid: Color) -> void:
	C.chevron(ci, tip, dir, Color(c_hi, 1.0), c_hi.a)


## Was four corner brackets; now one dotted ring round the target (brackets read as a debug box).
static func draw_target_brackets(ci: CanvasItem, center: Vector2, r: float, col: Color) -> void:
	C.ring(ci, center, r, Color(col, 1.0), col.a, 3.0)


static func draw_pixel_ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, _segs: int, col: Color) -> void:
	C.ellipse(ci, center, rx, Color(col, 1.0), col.a, ry)


## A swallowed bolt: a small coral X over the beak that rises and fades (the bolt itself is seen going in: LxDeflectFx).
static func draw_gulp_reject_x(ci: CanvasItem, center: Vector2, u: float, w: float, _fred: bool) -> void:
	var a: float = w * (1.0 - u * 0.6)
	if a <= 0.01:
		return
	var xc: Vector2 = (center + Vector2(0.0, -roundf(u * 4.0))).round()
	for k: int in range(-2, 3):
		var c: Color = (PAL["cream"] if absi(k) == 0 else PAL["coral"]) as Color
		C.px(ci, xc + Vector2(k, k), c, a)
		C.px(ci, xc + Vector2(k, -k), c, a)


## The bait lesson: a dotted throw arc from Wick to open ground, a slow ring where it lands, a chevron over it.
static func draw_bait_guide(ci: CanvasItem, start_p: Vector2, bait_p: Vector2, w: float, clock: float, fred: bool) -> void:
	if w <= 0.01:
		return
	var bc: Vector2 = bait_p.round()
	var p: float = 0.5 if fred else fmod(clock * 0.55, 1.0)
	C.ellipse(ci, bc, roundf(lerpf(6.0, 13.0, p)), PAL["gold"] as Color, w * (1.0 - p * 0.7))
	var arc_h: float = clampf(start_p.distance_to(bait_p) * 0.42, 18.0, 36.0)
	var ctrl: Vector2 = start_p.lerp(bait_p, 0.5) + Vector2(0.0, -arc_h)
	_arc_dots(ci, start_p, ctrl, bait_p, w, clock, fred)
	C.down(ci, bc + Vector2(0.0, -9.0 + (0.0 if fred else roundf(sin(clock * 2.6)))), PAL["cream"] as Color, w)


## A dotted arc (a throw's flight), drifting slowly toward its end; cream near the end.
static func _arc_dots(ci: CanvasItem, a: Vector2, ctrl: Vector2, b: Vector2, w: float, clock: float, fred: bool) -> void:
	var n: int = maxi(8, int(a.distance_to(b) / 3.5)) # denser dots: reads over water speckle (review: ow_river)
	var shift: float = 0.0 if fred else fmod(clock * 0.35, 1.0 / float(n))
	for i: int in range(n):
		var u: float = clampf(float(i) / float(n) + shift, 0.04, 0.96)
		C.px(ci, quad_bezier(a, ctrl, b, u), (PAL["cream"] if u > 0.7 else PAL["gold"]) as Color, w)


## "Go at it": three small chevrons marching from Wick toward the target (ice for a dash, gold for a zip).
static func draw_strike_chevrons(ci: CanvasItem, origin: Vector2, target: Vector2, w: float, clock: float, fred: bool, is_dash: bool) -> void:
	var delta_v: Vector2 = target - origin
	if delta_v.length() < 12.0 or w <= 0.01:
		return
	var dir: Vector2 = delta_v.normalized()
	var spd: float = 0.4 if fred else 0.9
	for i: int in range(3):
		var u: float = fmod(clock * spd + float(i) / 3.0, 1.0)
		var fade: float = clampf(minf(u, 1.0 - u) * 5.0, 0.0, 1.0)
		C.chevron(ci, origin.lerp(target, lerpf(0.2, 0.82, u)), dir, (PAL["ice"] if is_dash else PAL["gold"]) as Color, w * fade)


## Where a zip lands to hit: a steady dotted ring round the lantern (cream while the thief is diving at it).
static func draw_zip_blast_zone(ci: CanvasItem, lan_center: Vector2, _sn_center: Vector2, hot: bool, w: float, clock: float, fred: bool) -> void:
	C.ring(ci, lan_center, 21.0, (PAL["cream"] if hot else PAL["gold"]) as Color, w, 3.0, 0.0 if fred else clock * 0.25)


## D7 ONBOARD3, the zip crossing at Pip's nest: the line Wick will fly, from him to the hung lantern over the thief,
## drawn as a 2-row dotted lane with a bright head running toward the lantern (the zip's direction).
static func draw_zip_lane(ci: CanvasItem, from_p: Vector2, to_p: Vector2, w: float, clock: float, fred: bool) -> void:
	var d: Vector2 = to_p - from_p
	var span: float = d.length()
	if span < 14.0 or w <= 0.01:
		return
	var dir: Vector2 = d / span
	var nrm: Vector2 = Vector2(-dir.y, dir.x)
	var run: float = 0.55 if fred else fmod(clock * 1.1, 1.0)
	var n: int = int(span / 3.0)
	for i: int in range(2, n - 1):
		var u: float = float(i) / float(n)
		var hot: bool = absf(u - run) < 0.07
		var c: Color = (PAL["cream"] if hot else PAL["gold"]) as Color
		var p: Vector2 = from_p + dir * (span * u)
		C.px(ci, (p + nrm).round(), c, w * (1.0 if hot else 0.8))
		C.px(ci, (p - nrm).round(), PAL["void"] as Color, w * 0.6) # the dark drop under the lane
	C.chevron(ci, (to_p - dir * 9.0).round(), dir, PAL["cream"] as Color, w)


## D7 ONBOARD3, the safe first target: a slow gold ring at the dark lamp's foot and a chevron over its head.
static func draw_first_lamp_mark(ci: CanvasItem, lamp_p: Vector2, w: float, clock: float, fred: bool) -> void:
	if w <= 0.01:
		return
	var p: float = 0.5 if fred else fmod(clock * 0.5, 1.0)
	C.ellipse(ci, lamp_p + Vector2(0.0, 2.0), roundf(lerpf(7.0, 15.0, p)), PAL["gold"] as Color, w * (1.0 - p * 0.75))
	C.down(ci, lamp_p + Vector2(0.0, -26.0 + (0.0 if fred else roundf(sin(clock * 2.6)))), PAL["cream"] as Color, w)


## The lantern was stolen: one coral dotted ring widening from the thief, slowly.
static func draw_stolen_alert_ring(ci: CanvasItem, sn_center: Vector2, w: float, clock: float, fred: bool) -> void:
	var p: float = 0.4 if fred else fmod(clock * 0.8, 1.0)
	C.ring(ci, sn_center, lerpf(9.0, 18.0, p), PAL["coral"] as Color, w * (1.0 - p * 0.75), 3.0)


## The lantern on the plaza: one slow ring on the ground under it and a chevron over it.
static func draw_stage0_lantern(ci: CanvasItem, _wpos: Vector2, lpos: Vector2, w: float, clock: float, fred: bool) -> void:
	if w <= 0.01:
		return
	var p: float = 0.5 if fred else fmod(clock * 0.5, 1.0)
	C.ellipse(ci, lpos + Vector2(0.0, 1.0), roundf(lerpf(8.0, 18.0, p)), PAL["gold"] as Color, w * (1.0 - p * 0.75))
	C.down(ci, lpos + Vector2(0.0, -19.0 + (0.0 if fred else roundf(sin(clock * 2.6)))), PAL["cream"] as Color, w)


## "Click to shoot", shown beside Wick only until the first shot: a mouse whose left button presses in time
## with a short bolt streak that leaves Wick's lantern toward the Warden. No target marks on the enemy.
static func draw_stage1_shoot(ci: CanvasItem, wpos: Vector2, w_target: Vector2, w: float, clock: float, fred: bool, show_input: bool = true) -> void:
	if w <= 0.01:
		return
	var origin: Vector2 = wpos + Vector2(0.0, -6.0)
	var tpos: Vector2 = w_target + Vector2(0.0, -7.0)
	var dir: Vector2 = (tpos - origin).normalized() if origin.distance_to(tpos) > 1.0 else Vector2.LEFT
	var period: float = 1.1 if fred else 0.9
	var u: float = fmod(clock, period) / period
	var pressed: bool = u < 0.22
	var fly: float = clampf((u - 0.05) / 0.5, 0.0, 1.0)
	if fly > 0.0 and fly < 1.0:
		var head: Vector2 = (origin + dir * (10.0 + 24.0 * fly)).round()
		C.px(ci, head, PAL["cream"] as Color, w)
		C.px(ci, head - dir * 3.0, PAL["gold"] as Color, w * 0.8)
		if not fred: C.px(ci, head - dir * 6.0, PAL["apricot"] as Color, w * 0.5)
	if show_input:
		var side: float = -16.0 if dir.x >= 0.0 else 16.0
		draw_pixel_mouse_press(ci, (wpos + Vector2(side, -22.0)).round(), pressed, w)


## A mouse with the left button held down or up: the press is the whole message.
static func draw_pixel_mouse_press(ci: CanvasItem, center: Vector2, pressed: bool, w: float) -> void:
	if Lx.input != null and Lx.input.is_touch():
		draw_touch_stick(ci, center, w, 0.0, true, 1 if pressed else 0)
		return
	if Lx.input != null and Lx.input.last_device == "gamepad":
		draw_gamepad_glyph(ci, center, "lx_fire", w, 0.0 if pressed else 0.5, true)
		return
	var c_hi: Color = LxPalette.fade_step(w, "gold" if pressed else "cream")
	if c_hi.a <= 0.0:
		return
	var tl: Vector2 = (center - Vector2(4.0, 5.0)).round()
	var cv: Color = PAL["void"] as Color
	for r: Rect2 in [Rect2(0.0, -2.0, 9.0, 15.0), Rect2(-1.0, -1.0, 11.0, 13.0), Rect2(-2.0, 0.0, 13.0, 11.0)]:
		ci.draw_rect(Rect2(tl + r.position, r.size), cv)
	# Dark body with a stone rim, so the lit left button is the brightest thing on it.
	for r2: Rect2 in [Rect2(1.0, 0.0, 7.0, 11.0), Rect2(0.0, 1.0, 9.0, 9.0)]:
		ci.draw_rect(Rect2(tl + r2.position, r2.size), PAL["stone"] as Color)
	ci.draw_rect(Rect2(tl + Vector2(1.0, 1.0), Vector2(7.0, 9.0)), PAL["night"] as Color)
	ci.draw_rect(Rect2(tl + Vector2(5.0, 1.0), Vector2(3.0, 4.0)), PAL["dusk"] as Color)
	ci.draw_rect(Rect2(tl + Vector2(4.0, 1.0), Vector2(1.0, 4.0)), cv)
	ci.draw_rect(Rect2(tl + Vector2(1.0, 5.0), Vector2(7.0, 1.0)), cv)
	# Left button: raised cream, or pressed gold with two click ticks.
	ci.draw_rect(Rect2(tl + Vector2(1.0, 1.0), Vector2(3.0, 4.0)), c_hi)
	if pressed:
		ci.draw_rect(Rect2(tl + Vector2(1.0, 1.0), Vector2(3.0, 1.0)), PAL["apricot"] as Color)
		ci.draw_rect(Rect2(tl + Vector2(-2.0, -2.0), Vector2(1.0, 1.0)), c_hi)
		ci.draw_rect(Rect2(tl + Vector2(-3.0, 1.0), Vector2(2.0, 1.0)), c_hi)
		ci.draw_rect(Rect2(tl + Vector2(1.0, -4.0), Vector2(1.0, 2.0)), c_hi)


## The way to the Orchard: motes drifting along the lamps, a slow ring over the next one.
static func draw_stage2_path(ci: CanvasItem, pts: Array[Vector2], next_pos: Vector2, show_head: bool, celebrate_t: float, w: float, clock: float, fred: bool) -> void:
	var eff_fred: bool = fred or LxHudFx.flash_reduced()
	if w <= 0.01:
		return
	var count: int = 12 if celebrate_t > 0.0 else 7
	var spd: float = (0.20 if eff_fred else 0.32) if celebrate_t > 0.0 else (0.10 if eff_fred else 0.16)
	for i: int in range(count):
		var u: float = fmod(clock * spd + float(i) / float(count), 1.0)
		var sway := Vector2.ZERO if eff_fred else Vector2(cos(clock * 1.6 + float(i) * 2.1) * 2.0, sin(clock * 2.0 + float(i) * 1.7) * 2.0)
		var fade: float = clampf(minf(u, 1.0 - u) * 8.0, 0.0, 1.0)
		C.px(ci, sample_polyline(pts, u) + sway, (PAL["cream"] if (i % 3 == 0 or celebrate_t > 0.5) else PAL["gold"]) as Color, w * fade)
	if not show_head:
		return
	var pu: float = 0.45 if eff_fred else fmod(clock * 0.6, 1.0)
	C.ring(ci, next_pos + Vector2(0.0, -14.0), lerpf(5.0, 13.0, pu), PAL["gold"] as Color, w * (1.0 - pu * 0.75), 3.0)


## The dash gap: three small chevrons crossing it, a thin landing mark on the far side, the dash key.
static func draw_stage3_chasm(ci: CanvasItem, top_p: Vector2, bot_p: Vector2, show_cap: bool, w: float, clock: float, fred: bool) -> void:
	if w <= 0.01:
		return
	var tp: Vector2 = top_p.round()
	var bp: Vector2 = bot_p.round()
	var spd: float = 0.4 if fred else 0.9
	for i: int in range(3):
		var u: float = fmod(clock * spd + float(i) / 3.0, 1.0)
		var fade: float = clampf(0.35 + minf(u, 1.0 - u) * 5.0, 0.0, 1.0)
		C.chevron(ci, Vector2(tp.x, roundf(lerpf(tp.y + 6.0, bp.y - 4.0, u))), Vector2.DOWN, (PAL["cream"] if u > 0.5 else PAL["ice"]) as Color, w * fade, 4)
	C.ellipse(ci, bp + Vector2(0.0, 2.0), 6.0, PAL["cream"] as Color, w, 2.0, 2.5) # the landing spot (review: ow_dash)
	if show_cap:
		# D6 (blind round 4, item 6): at the near lip of the gap it teaches, beside the chevrons (it sat at a stale
		# spot ~140 px west of the gap, so the lesson read only after the crossing).
		# D6 POLISH: the key now rides the ghost dash over the gap (ow_tutorial_path._draw_ghost_dash, same
		# conditions plus a wider radius); a second, static key beside it split the read.
		pass


## The river: throw the lantern over to the brazier (a dotted arc, smoke over the cold brazier, a chevron), then zip.
static func draw_stage4_river(ci: CanvasItem, wpos: Vector2, brazier_pos: Vector2, pier_lip: Vector2, lan_out: bool, lan_pos: Vector2, w: float, clock: float, fred: bool, show_input: bool = true) -> void:
	var mpos: Vector2 = (wpos + Vector2(14.0, -22.0)).round()
	if lan_out and lan_pos.x >= 1004.0:
		draw_strike_chevrons(ci, wpos + Vector2(0.0, -6.0), lan_pos + Vector2(0.0, -4.0), w, clock, fred, true)
		C.ring(ci, lan_pos + Vector2(0.0, -4.0), 10.0, PAL["ice"] as Color, w, 3.0)
		if show_input:
			draw_pixel_mouse(ci, mpos, false, w, clock, fred)
		return
	if w <= 0.01:
		return
	var start_p := Vector2(clampf(wpos.x + 8.0, 948.0, pier_lip.x), clampf(wpos.y - 6.0, 336.0, 380.0))
	var end_p: Vector2 = brazier_pos + Vector2(0.0, -6.0)
	_arc_dots(ci, start_p, start_p.lerp(end_p, 0.5) + Vector2(0.0, -44.0), end_p, w, clock, fred)
	var bc: Vector2 = brazier_pos.round()
	var wisp_spd: float = 0.25 if fred else 0.45
	for wi: int in range(3):
		var wu: float = fmod(clock * wisp_spd + float(wi) / 3.0, 1.0)
		var wx: float = roundf(sin(clock * (1.2 if fred else 1.8) + float(wi) * 2.1) * (1.2 + wu * 1.6))
		ci.draw_rect(Rect2(bc + Vector2(wx, roundf(-9.0 - wu * 10.0)), Vector2.ONE), Color((PAL["mauve"] if wu < 0.5 else PAL["stone"]) as Color, w * (1.0 - wu)))
	C.down(ci, bc + Vector2(0.0, -22.0 + (0.0 if fred else roundf(sin(clock * 2.6)))), PAL["cream"] as Color, w)
	if show_input:
		draw_pixel_mouse(ci, mpos, true, w, clock, fred)


static func quad_bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	var inv: float = 1.0 - t
	return a * (inv * inv) + b * (2.0 * inv * t) + c * (t * t)


static func sample_polyline(pts: Array[Vector2], t: float) -> Vector2:
	if pts.size() <= 1:
		return pts[0] if not pts.is_empty() else Vector2.ZERO
	var total: float = 0.0
	var lens: Array[float] = []
	for i: int in range(pts.size() - 1):
		var d: float = pts[i].distance_to(pts[i + 1])
		lens.append(d)
		total += d
	var target_d: float = clampf(t, 0.0, 1.0) * maxf(0.001, total)
	var acc: float = 0.0
	for i: int in range(lens.size()):
		if acc + lens[i] >= target_d or i == lens.size() - 1:
			return pts[i].lerp(pts[i + 1], clampf((target_d - acc) / maxf(0.001, lens[i]), 0.0, 1.0))
		acc += lens[i]
	return pts[pts.size() - 1]


## ONB-12: the move keys over a Wick who hasn't moved yet: four small keycaps (the bound up/left/down/right keys), steady;
## a stick for a gamepad or touch. Wordless.
static func draw_move_keys(ci: CanvasItem, center: Vector2, w: float, clock: float, fred: bool) -> void:
	if Lx.input != null and (Lx.input.is_touch() or Lx.input.last_device == "gamepad"):
		draw_touch_stick(ci, center, w, clock, fred)
		return
	var lit: int = 0 if fred else int(clock * 1.0) % 4
	var keys: Array[String] = ["lx_move_up", "lx_move_left", "lx_move_down", "lx_move_right"]
	var offs: Array[Vector2] = [Vector2(0.0, -10.0), Vector2(-10.0, 0.0), Vector2(0.0, 0.0), Vector2(10.0, 0.0)]
	for i: int in keys.size():
		var glyph: String = LxStrings.sanitize(Lx.input.get_glyph(keys[i]), 1) if Lx.input != null else ""
		var r := Rect2((center + offs[i] - Vector2(4.0, 4.0)).round(), Vector2(9.0, 9.0))
		var hot: bool = i == lit
		var col: Color = LxPalette.fade_step(w, "cream" if hot else "gold")
		if col.a <= 0.0:
			return
		ci.draw_rect(Rect2(r.position + Vector2(1.0, r.size.y), Vector2(r.size.x - 2.0, 1.0)), PAL["void"] as Color)
		LxPixelFont.draw_panel(ci, r, "night", "cream" if hot else "gold", "void")
		if not glyph.is_empty():
			LxPixelFont.draw_centered(ci, glyph, r.position.x + 5.0, r.position.y + 2.0, col, 1)
