class_name LxIntroArt
extends RefCounted
## The intro's last two tableaux (LxEndingArt.draw_intro_backdrop hands over from t = 5.0 s).
## Beat 3: the one lantern still lit. Beat 4, the arrival bridge: the lantern falls onto the
## Bell Isle sundial and Wick flutters down after it, landing exactly where the first gameplay
## frame opens (Wick at the screen centre, the lantern 68 px west: overworld spawn [708, 366],
## lantern_pickup_1 [640, 366]). Only the 20 Last Light colours; pixel-snapped; flash_reduced-aware.

const WICK_SHEET: String = "res://luxel/art/wick/wick.json"
## Screen spots matching the camera on the first gameplay frame (camera centred on Wick's spawn).
const WICK_AT: Vector2 = Vector2(160.0, 90.0)
const LANTERN_AT: Vector2 = Vector2(92.0, 90.0)
const LANTERN_FALL_END: float = 0.55
const WICK_FALL_START: float = 0.70
const WICK_FALL_END: float = 1.75
## D4M (blind round 2, item 6): beat 4 drew flat purple rings and a sliding Wick ("a placeholder diagram"). It now
## shows the real plaza the first gameplay frame opens on: the island's own ground art under the camera's first view
## (spawn [708, 366] at the screen centre), night-dark, the sundial's pillar, the lantern's pool where it lands, and
## Wick fluttering down onto his spawn, so the cut into play is the same picture lighting up.
const GROUND_PATH: String = "res://luxel/art/islands/1/overworld_ground.png"
const SCENERY_SHEET: String = "res://luxel/art/props/island1_scenery.json"
const VIEW_ORIGIN: Vector2 = Vector2(548.0, 276.0) # world pixel at screen (0, 0) on the first gameplay frame
const PILLAR_AT: Vector2 = Vector2(92.0, 60.0)     # sundial_pillar (640, 336) on that frame
const NIGHT_TINT: Color = Color(0.30, 0.29, 0.50)
const POOL_TINT: Color = Color(0.98, 0.86, 0.66)


static func draw_lantern_beat(ci: CanvasItem, t: float) -> void:
	# Beat 3 (5.0-7.5 s): a single warm brass lantern ignites at (160, 128) with a pixel gold ring and sparks.
	var fr: bool = LxHudFx.flash_reduced()
	var lt3: float = t - 5.0
	ci.draw_rect(LxView.hstrip(ci, 138.0, 26.0), LxPalette.PAL["night"])
	LxEndingArt._dither(ci, LxView.left_x(ci), LxView.right_x(ci), 136.0, LxPalette.PAL["night"])
	LxEndingArt._dither(ci, LxView.left_x(ci), LxView.right_x(ci), 162.0, LxPalette.PAL["void"])
	LxEndingArt._draw_stars(ci, t, 30, 8.0, 124.0, 73, true, 0.0, 76.0, 100.0)
	var flk: bool = fr or fmod(t * 2.8, 1.0) < 0.58
	var dr: float = 0.0 if fr else roundf(sin(t * 2.2))
	var bt3: float = clampf(lt3 / 1.5, 0.0, 1.0)
	if bt3 < 0.94:
		var ring_r: float = roundf(lerpf(6.0, 44.0, 1.0 - pow(1.0 - bt3, 2.0)))
		LxEndingArt._draw_pixel_ring(ci, Vector2(160.0, 128.0), ring_r, 30, LxPalette.fade_step(1.0 - bt3 * 0.85, "cream" if bt3 < 0.25 else "gold"))
		if ring_r > 12.0:
			LxEndingArt._draw_pixel_ring(ci, Vector2(160.0, 128.0), ring_r - 6.0, 22, LxPalette.fade_step(1.0 - bt3, "apricot"))
	LxEndingArt._px(ci, [[-10, 0, 1, 1], [10, 0, 1, 1], [-7, -5, 1, 1], [7, -5, 1, 1], [-7, 5, 1, 1], [7, 5, 1, 1], [-4 + dr, 10, 9, 1], [-2 - dr, 13, 5, 1]], "plum", 160.0, 128.0)
	LxEndingArt._px(ci, [[-6, 0, 1, 1], [6, 0, 1, 1], [0, -6, 1, 1], [0, 6, 1, 1], [-4, -3, 1, 1], [4, -3, 1, 1], [-4, 3, 1, 1], [4, 3, 1, 1]], "coral" if flk else "wine", 160.0, 128.0)
	LxEndingArt._px(ci, [[-2, -5, 5, 1], [-3, -4, 7, 1], [-3, 4, 7, 1], [-2, 5, 5, 1]], "night", 160.0, 128.0)
	LxEndingArt._px(ci, [[-1, -6, 3, 1], [-2, -3, 1, 6], [2, -3, 1, 6], [-2, 3, 5, 1]], "apricot", 160.0, 128.0)
	ci.draw_rect(Rect2(159.0, 125.0, 3.0, 6.0), LxPalette.PAL["gold" if flk else "apricot"])
	ci.draw_rect(Rect2(160.0, 126.0, 1.0, 4.0), LxPalette.PAL["cream"])
	ci.draw_rect(Rect2(159.0 + dr, 138.0, 3.0, 1.0), LxPalette.PAL["apricot"])
	for mi: int in range(6):
		var mu: float = fmod(lt3 * (0.45 if fr else 0.70) + float(mi) * 0.19, 1.0)
		var mx: float = roundf(160.0 + sin(t * 2.1 + float(mi) * 1.4) * (10.0 + mu * 12.0))
		var my: float = roundf(124.0 - mu * 34.0)
		ci.draw_rect(Rect2(mx, my, 1.0, 1.0), LxPalette.PAL["cream" if mi % 2 == 0 else "gold"])


static func draw_arrival_beat(ci: CanvasItem, t: float, lt: float) -> void:
	# Beat 4 (7.5-10.0 s): the lantern falls onto the sundial; Wick follows it down and lands beside it.
	var fr: bool = LxHudFx.flash_reduced()
	var reveal: float = clampf(lt / 0.6, 0.0, 1.0)
	var landed: bool = lt >= LANTERN_FALL_END
	if LxView.look:
		# Only the arrival is a world shot. Map the first gameplay camera into
		# the UI layer, even when the player changed UI scale.
		var sr := LxView.screen_rect(ci)
		var scale := sr.size / LxView.size()
		ci.draw_set_transform(sr.get_center() - WICK_AT * scale, 0.0, scale)
	_draw_plaza(ci, t, lt, reveal, landed)
	_draw_falling_lantern(ci, t, lt, fr)
	_draw_wick_descent(ci, t, lt, fr)
	if LxView.look: ci.draw_set_transform(Vector2.ZERO)


## The plaza from the island's ground art, dark, lit up by the lantern's pool once it lands. False if the art is missing.
static func _draw_plaza(ci: CanvasItem, t: float, lt: float, reveal: float, lit: bool) -> bool:
	var tex: Texture2D
	if LxView.look:
		# Keep the source alive during the descent. Otherwise the resource cache
		# can drop it between draws, loading the full plaza again each frame.
		if not ci.has_meta(&"intro_ground") and ResourceLoader.exists(GROUND_PATH):
			ci.set_meta(&"intro_ground", load(GROUND_PATH))
		if ci.has_meta(&"intro_ground"):
			tex = LxHdArt.wrap(GROUND_PATH, ci.get_meta(&"intro_ground") as Texture2D)
	else:
		tex = load(GROUND_PATH) as Texture2D if ResourceLoader.exists(GROUND_PATH) else null
	if tex == null:
		return false
	var k: float = 1.0 - (1.0 - reveal) * (1.0 - reveal)
	var night: Color = Color(NIGHT_TINT.r * k, NIGHT_TINT.g * k, NIGHT_TINT.b * k, 1.0)
	var dst := Rect2(WICK_AT - LxView.half(), LxView.size()) if LxView.look else Rect2(LxView.left_x(ci), 0, LxView.right_x(ci) - LxView.left_x(ci), 180)
	ci.draw_texture_rect_region(tex, dst, Rect2(VIEW_ORIGIN + dst.position, dst.size), night)
	var sheet: LxSpriteSheet = LxSpriteSheet.load_sheet(SCENERY_SHEET)
	if lit:
		# The pool opens from the lantern over 0.45 s: two rings of the same ground, warm and brighter toward the flame.
		var pu: float = clampf((lt - LANTERN_FALL_END) / 0.45, 0.0, 1.0)
		var breath: float = 0.0 if LxHudFx.flash_reduced() else sin(t * 3.8)
		var outer: float = roundf(lerpf(6.0, 34.0, pu) + breath)
		_ground_disc(ci, tex, LANTERN_AT + Vector2(0.0, 2.0), outer, night.lerp(POOL_TINT, 0.55))
		_ground_disc(ci, tex, LANTERN_AT + Vector2(0.0, 2.0), roundf(outer * 0.55), POOL_TINT)
	if sheet != null:
		var pm: Color = night.lerp(POOL_TINT, 0.35) if lit else night
		sheet.draw_prop(ci, PILLAR_AT, "sundial_pillar", t, pm)
	return true


## One disc of the ground art at `c` with radius `r`, drawn in whole-pixel rows (a circle cut from the same picture).
static func _ground_disc(ci: CanvasItem, tex: Texture2D, c: Vector2, r: float, tint: Color) -> void:
	if r < 1.0:
		return
	var step := 0.5 if LxView.look else 1.0
	var ri := int(r / step)
	for dy: int in range(-ri, ri + 1):
		var y := dy * step
		var half := floorf(sqrt(maxf(0.0, r * r - y * y)) / step) * step
		if half < 1.0:
			continue
		var dst := Rect2(c.x - half, c.y + y, half * 2.0, step)
		ci.draw_texture_rect_region(tex, dst, Rect2(VIEW_ORIGIN + dst.position, dst.size), tint)


## Colour ladders (dark to light) so dim steps stay inside the 20 colours; below 0.08 draws nothing.
const WARM_LADDER: Array[String] = ["dusk", "plum", "wine", "coral", "apricot", "gold"]

static func _step(a: float, ladder: Array[String]) -> Color:
	if a <= 0.08: return LxPalette.fade_step(0.0)
	var idx: int = clampi(floori(clampf((a - 0.08) / 0.92, 0.0, 1.0) * float(ladder.size())), 0, ladder.size() - 1)
	return LxPalette.PAL[ladder[idx]]


static func _draw_falling_lantern(ci: CanvasItem, t: float, lt: float, fr: bool) -> void:
	var u: float = clampf(lt / LANTERN_FALL_END, 0.0, 1.0)
	var y: float = roundf(lerpf(-14.0 - LxView.pad_y(), LANTERN_AT.y - 5.0, u * u))
	var at: Vector2 = Vector2(LANTERN_AT.x, y)
	if u < 1.0:
		for k: int in range(1, 5):
			var trail: Color = _step(1.0 - float(k) * 0.22, WARM_LADDER)
			if trail.a > 0.0: ci.draw_rect(Rect2(at.x, at.y - 8.0 - float(k) * 4.0, 0.5 if LxView.look else 1.0, 3.0), trail)
	else:
		# Contact shadow under the resting lantern, and one ring of light where it touched down.
		ci.draw_rect(Rect2(LANTERN_AT.x - 4.0, LANTERN_AT.y + 2.0, 9.0, 1.0), LxPalette.PAL["void"])
		var pu: float = clampf((lt - LANTERN_FALL_END) / 0.45, 0.0, 1.0)
		if pu < 1.0:
			var pr: float = roundf(lerpf(4.0, 18.0 if fr else 26.0, pu))
			LxEndingArt._draw_pixel_ring(ci, LANTERN_AT, pr, 24, LxPalette.fade_step((1.0 - pu) * (0.6 if fr else 1.0), "gold"))
	LxEndingArt.draw_lantern_core(ci, at, 2, t)


static func _draw_wick_descent(ci: CanvasItem, t: float, lt: float, fr: bool) -> void:
	if lt < WICK_FALL_START:
		return
	var sheet: LxSpriteSheet = LxSpriteSheet.load_sheet(WICK_SHEET)
	var u: float = clampf((lt - WICK_FALL_START) / (WICK_FALL_END - WICK_FALL_START), 0.0, 1.0)
	var start: Vector2 = Vector2(176.0, -18.0 - LxView.pad_y())
	var eu: float = 1.0 - (1.0 - u) * (1.0 - u)
	var at: Vector2 = Vector2(lerpf(start.x, WICK_AT.x, eu), lerpf(start.y, WICK_AT.y, eu))
	if u < 1.0 and not fr:
		at.y += sin(lt * 16.0) * 1.5 * (1.0 - u)
	at = at.round()
	# Shadow on the flagstones grows as Wick comes down.
	var sw: float = roundf(lerpf(2.0, 9.0, u))
	ci.draw_rect(Rect2(WICK_AT.x - floorf(sw * 0.5), WICK_AT.y + 1.0, sw, 1.0), LxPalette.PAL["void" if u > 0.5 else "night"])
	# Fluttering down (the hop of his walk, facing down), then turned to the lantern once he lands.
	var anim: String = "walk" if u < 1.0 else "idle"
	var face: Vector2 = Vector2.DOWN if u < 1.0 else Vector2.LEFT
	var drew: bool = sheet != null and sheet.draw_actor(ci, at, anim, face, lt * (1.6 if u < 1.0 else 1.0))
	if not drew:
		LxEndingArt._px(ci, [[-3, -9, 6, 8], [-2, -12, 1, 3], [1, -12, 1, 3]], "night", at.x, at.y)
	if u >= 1.0:
		# Two puffs of dust on touchdown.
		var du: float = clampf((lt - WICK_FALL_END) / 0.3, 0.0, 1.0)
		if du < 1.0:
			var dx: float = roundf(lerpf(5.0, 10.0, du))
			var dcol: Color = LxPalette.fade_step(1.0 - du, "stone")
			ci.draw_rect(Rect2(WICK_AT.x - dx - 1.0, WICK_AT.y - 1.0, 2.0, 1.0), dcol)
			ci.draw_rect(Rect2(WICK_AT.x + dx, WICK_AT.y - 1.0, 2.0, 1.0), dcol)
