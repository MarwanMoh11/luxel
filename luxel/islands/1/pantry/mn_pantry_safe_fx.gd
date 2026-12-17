class_name LxMnPantrySafeFx
extends RefCounted
## The pantry safe's drawing above the dark (1:manor_r3, split from mn_pantry_safe.gd: PANTRY_WHEEL round 2, notes
## docs/fullgame/compete/work/PANTRY_WHEEL.md). Static: reads the safe's state, draws on its overlay and flight nodes.

const PAL: Dictionary = LxInteractable.PAL


## Above the dark, cut out under bodies (world coordinates): the wheel (left of the frame, on its mount), the linkage
## mark on the bonnet's lock barrel, the six studs, the light in the door's gap and the dust off its frame.
static func draw_glow(s: LxMnPantrySafe) -> void:
	var _ov: LxMnPantryOverlay = s._ov
	if _ov == null or s._sheet == null:
		return
	var a: Vector2 = s.anchor()
	var red: bool = LxHudFx.flash_reduced()
	var wc: Vector2 = a + LxMnPantrySafe.WHEEL_OFS
	var covered: bool = s.opened and s._swing >= 2.0 / 3.0 # the door folds back flat over the wheel's mount
	if s.highlight > 0.0 and not covered: # the use outline: a pixel ring one step outside the wheel's rim
		var br: float = 0.8 if red else 0.65 + 0.3 * sin(s._clock * TAU / LxMnPantrySafe.HL_PERIOD)
		var hc := Color(PAL["cream"] as Color, s.highlight * br)
		for i: int in range(28):
			var ang: float = TAU * float(i) / 28.0
			var q: Vector2 = (wc + Vector2(cos(ang), sin(ang)) * LxMnPantrySafe.HL_RING_R).round()
			_ov.draw_rect(Rect2(q, Vector2.ONE), hc)
	if not covered:
		s._sheet.draw_prop(_ov, wc, "pantry_wheel", 0.0, Color.WHITE, s._wheel_f)
	if s._click_t > 0.0 and not red and not covered: # the ratchet's click: a glint on the bezel's top
		_ov.draw_rect(Rect2(wc + Vector2(-1.0, -6.0), Vector2(3.0, 1.0)), PAL["cream"] as Color)
	# the linkage (round 2): the rod from the wheel turns the lock barrel in the bonnet; its cream mark walks round with
	# the wheel's frame, so the two read as one mechanism
	var ang2: float = TAU * float(s._wheel_f) / float(LxMnPantrySafe.WHEEL_FRAMES) - PI * 0.5
	var bc: Vector2 = a + LxMnPantrySafe.LOCK_OFS
	_ov.draw_rect(Rect2((bc + Vector2(cos(ang2), sin(ang2)) * 2.0).round(), Vector2.ONE), PAL["cream"] as Color)
	var lit: int = s._lit()
	# D6 / D6 POLISH: six 3 x 4 cells in one 25 px slot strip: an empty cell a dark socket with a stone floor, a seated
	# tumbler fills its cell gold (dropping in as it seats), a spin-back runs coral through the lit ones.
	var sa: float = s.strip_a
	if sa > 0.0:
		_ov.draw_rect(Rect2(a + Vector2(-12.0, LxMnPantrySafe.STUD_DY - 3.0), Vector2(25.0, 6.0)), Color(PAL["void"] as Color, sa))
	for i: int in range(LxMnPantrySafe.PIPS if sa > 0.0 else 0):
		var cx: float = -11.0 + float(i) * 4.0
		var cell := Rect2(a + Vector2(cx, LxMnPantrySafe.STUD_DY - 2.0), Vector2(3.0, 4.0))
		if i < lit:
			var seat: float = 0.0
			if i == lit - 1 and s._pip_flash > 0.0 and not s.opened:
				seat = roundf(2.0 * clampf((s._pip_flash - 0.3) / 0.15, 0.0, 1.0)) # drops into its seat
			var fill := Rect2(cell.position + Vector2(0.0, seat), Vector2(3.0, 4.0 - seat))
			_ov.draw_rect(fill, Color((PAL["coral"] if s._spin_t > 0.0 else PAL["gold"]) as Color, sa))
			_ov.draw_rect(Rect2(fill.position, Vector2(3.0, 1.0)), Color(PAL["cream"] as Color, sa))
		else:
			_ov.draw_rect(cell, Color(PAL["night"] as Color, sa))
			_ov.draw_rect(Rect2(cell.position + Vector2(0.0, 3.0), Vector2(3.0, 1.0)), Color(PAL["stone"] as Color, sa))
	if s._pip_flash > 0.0 and lit > 0 and not s.opened and not red:
		var k: float = s._pip_flash / 0.45
		var sp: Vector2 = a + Vector2(-11.0 + float(lit - 1) * 4.0 + 1.5, LxMnPantrySafe.STUD_DY)
		LxCueFx.ring(_ov, sp, 3.0 + 4.0 * (1.0 - k), PAL["cream"] as Color, k, 1.0)
	# the door ajar (PANTRY_WHEEL): the safe's light through the gap between the door's gilt side and the iron lip, taller
	# and brighter a step at a time, a cream flare as each step creaks; the lifted corner glints from the first step
	if not s.opened and s.creak > 0:
		var side_x: float = a.x - 10.0 + float(LxMnPantrySafe.CREAK_FRONT[s.creak])
		var fl: float = 0.0 if red else s._creak_flash / 0.3
		_ov.draw_rect(Rect2(Vector2(side_x, a.y - 15.0), Vector2.ONE), Color(PAL["cream"] as Color, 0.55 + 0.45 * fl))
		# light leaking round the latch edge onto the wall beside the frame (it shows beside Wick while he turns)
		var lh: float = float(LxMnPantrySafe.LEAK_H[s.creak])
		var ly: float = a.y - 8.0 - floorf(lh * 0.5)
		_ov.draw_rect(Rect2(Vector2(a.x + 11.0, ly), Vector2(1.0, lh)), Color(PAL["gold"] as Color, minf(1.0, 0.6 + 0.07 * float(s.creak) + 0.3 * fl)))
		_ov.draw_rect(Rect2(Vector2(a.x + 11.0, ly), Vector2.ONE), PAL["cream"] as Color)
		var gap: int = LxMnPantrySafe.CREAK_GAP[s.creak]
		if gap > 0:
			var gx: float = side_x + float(LxMnPantrySafe.CREAK_SIDE[s.creak])
			var h: float = float(LxMnPantrySafe.GAP_LIGHT_H[s.creak])
			var y0: float = a.y - 8.0 - floorf(h * 0.5)
			_ov.draw_rect(Rect2(Vector2(gx, y0), Vector2(1.0, h)), Color(PAL["gold"] as Color, minf(1.0, 0.55 + 0.08 * float(s.creak) + 0.4 * fl)))
			_ov.draw_rect(Rect2(Vector2(gx, y0), Vector2.ONE), PAL["cream"] as Color)
			_ov.draw_rect(Rect2(Vector2(gx, y0 + h - 1.0), Vector2.ONE), PAL["cream"] as Color)
			if gap >= 3:
				_ov.draw_rect(Rect2(Vector2(gx + 1.0, y0 + 2.0), Vector2(1.0, h - 4.0)), Color(PAL["apricot"] as Color, 0.5 + 0.4 * fl))
			if fl > 0.0:
				_ov.draw_rect(Rect2(Vector2(gx, y0 + 2.0), Vector2(1.0, maxf(1.0, h - 4.0))), Color(PAL["cream"] as Color, 0.7 * fl))
	# dust shaken off the frame
	for di: int in range(s._dust_p.size()):
		var dc: Color = (PAL["stone"] if s._dust_l[di] > 0.35 else PAL["mauve"]) as Color
		_ov.draw_rect(Rect2(s._dust_p[di].round(), Vector2.ONE), Color(dc, clampf(s._dust_l[di] / 0.3, 0.0, 1.0)))


## The gloves on their way to Wick (above the dark, never cut out: they land on him).
static func draw_flight(s: LxMnPantrySafe) -> void:
	var _fly: Node2D = s._fly
	if s._glove_t < 0.0 or s._sheet == null:
		return
	var p: Vector2 = s._glove_pos.round()
	if not LxHudFx.flash_reduced():
		for i: int in range(4):
			var q: Vector2 = p + Vector2(-3.0 + float(i) * 2.0, 2.0 + float((i * 3) % 4))
			_fly.draw_rect(Rect2(q, Vector2.ONE), Color(PAL["cream"] as Color, 0.4 + 0.15 * float(i)))
	_fly.draw_rect(Rect2(p + Vector2(-7.0, -8.0), Vector2(13.0, 9.0)), Color(PAL["void"] as Color, 0.45))
	s._sheet.draw_prop(_fly, p, "butler_gloves", 0.0)
