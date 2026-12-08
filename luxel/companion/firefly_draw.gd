class_name LxFireflyDraw
extends RefCounted
## Pure pixel-snapped drawing helpers for LxFireflyCompanion, including compact 3x5
## speech bubbles. Strictly uses the 20 Last Light colours (LxPalette.PAL).


static func draw_companion(ci: CanvasItem, pip: LxFireflyCompanion) -> void:
	if pip.state == LxFireflyCompanion.State.ABSENT or not pip.visible:
		return
	var pal: Dictionary = LxPalette.PAL
	var void_c: Color = pal["void"] as Color
	var tint: Dictionary = LxFireflyState.get_tint_colors()
	var c_core: Color = tint["core"] as Color
	var c_glow: Color = tint["glow"] as Color
	var c_wing: Color = tint["wing"] as Color
	var c_rim: Color = tint["rim"] as Color
	var fred: bool = LxHudFx.flash_reduced()
	var gpos: Vector2 = pip.global_position

	_draw_rings_and_sparks(ci, pip, gpos, void_c)
	if pip.pose == LxFireflyCompanion.Pose.BEAK:
		_draw_in_beak(ci, pip, fred, void_c, c_glow, c_core)
		return
	if pip.pose == LxFireflyCompanion.Pose.DAZED:
		_draw_dazed(ci, void_c, c_wing, c_rim, c_glow, c_core)
		return
	_draw_trail(ci, pip, gpos, void_c, c_core, c_glow, c_rim)
	_draw_body(ci, pip, fred, void_c, c_wing, c_rim, c_glow, c_core)
	if pip.bubble_t > 0.0 and not pip.bubble_icon.is_empty():
		_draw_icon_bubble(ci, void_c, c_rim, pal, pip.bubble_icon)
	elif pip.bubble_t > 0.0 and not pip.bubble_text.is_empty():
		_draw_speech_bubble(ci, pip, void_c, c_rim, pal)


## Squeezed in the gull's beak: a small wriggling glow that blinks for help.
static func _draw_in_beak(ci: CanvasItem, pip: LxFireflyCompanion, fred: bool, void_c: Color, c_glow: Color, c_core: Color) -> void:
	# D6 PIPKEEP: its fight in the talons (LxPipDemo._struggle): lx_struggle 1 wriggle, 2 half loose, 3 snatched back
	var phase: int = int(pip.get_meta(&"lx_struggle", 0))
	var sk: float = float(pip.get_meta(&"lx_struggle_k", 0.0))
	var reach: Vector2 = pip.get_meta(&"lx_reach", Vector2.ZERO) as Vector2
	ci.draw_set_transform(pip.get_meta(&"lx_struggle_off", Vector2.ZERO) as Vector2) # half loose: drawn toward Wick
	var amp: float = 0.6 + (1.6 * sk if phase == 1 else 0.0)
	var wr: float = 0.0 if fred else roundf(sin(pip._anim_t * (7.0 if phase != 1 else 16.0)) * amp) # a wriggle, not a strobe
	# D6 (blind round 4, item 6: "Pip doesn't register as the rescue target"): the captive reads as someone, not a
	# speck: a soft mint halo that swells and settles (~1 Hz), wings beating hard on both sides, a brighter body.
	var pal: Dictionary = LxPalette.PAL
	var swell: float = 0.5 + 0.5 * sin(pip._anim_t * TAU * 0.9)
	var hr: float = 7.0 + (0.0 if fred else roundf(swell * 2.0))
	for i: int in range(16): # a 1 px dotted halo ring, pixel-snapped
		var a: float = float(i) / 16.0 * TAU
		var hp: Vector2 = (Vector2(cos(a), sin(a) * 0.8) * hr).round()
		ci.draw_rect(Rect2(hp.x + wr, hp.y, 1.0, 1.0), pal["lime"] as Color if i % 2 == 0 else pal["jade"] as Color)
	var up: bool = fred or fmod(pip._anim_t, 0.16) < 0.08 # a frantic wingbeat (motion, not a flash)
	var wy: float = -4.0 if up else -1.0
	if phase == 2: # half free: wings flung wide
		for sx: float in [-1.0, 1.0]:
			var wx: float = (-9.0 if sx < 0.0 else 5.0) + wr
			ci.draw_rect(Rect2(wx, -5.0, 4.0, 3.0), void_c)
			ci.draw_rect(Rect2(wx + 1.0 if sx < 0.0 else wx, -4.0, 3.0, 1.0), pal["lime"] as Color)
	_draw_kick_and_reach(ci, pip, fred, phase, sk, reach, wr, void_c, c_glow)
	for sx: float in [-1.0, 1.0]:
		ci.draw_rect(Rect2(sx * 4.0 - (1.0 if sx < 0.0 else 0.0) + wr, wy, 2.0, 3.0), void_c)
		ci.draw_rect(Rect2(sx * 4.0 - (1.0 if sx < 0.0 else 0.0) + wr + (1.0 if sx < 0.0 else 0.0), wy + 1.0, 1.0, 2.0), pal["lime"] as Color)
	# D6 POLISH (Codex r2/r3: "looks like a pickup dangling from the bird, no cue that it's a friend in distress"): a
	# bigger body with a face (two dark eyes, wide), and every 1.8 s a picture bubble with a coral "!" over it: a
	# someone calling for help, not an item.
	# D6 PIPKEEP: a size up (10 px with its dark edge), so a person reads a face at 1x
	ci.draw_rect(Rect2(-5.0 + wr, -5.0, 10.0, 10.0), void_c)
	ci.draw_rect(Rect2(-4.0 + wr, -4.0, 8.0, 8.0), c_glow)
	ci.draw_rect(Rect2(-3.0 + wr, -3.0, 6.0, 4.0), pal["cream"] as Color if phase == 2 else c_core) # it blazes as it breaks loose
	ci.draw_rect(Rect2(-3.0 + wr, -2.0, 2.0, 2.0), void_c) # the eyes, wide open
	ci.draw_rect(Rect2(1.0 + wr, -2.0, 2.0, 2.0), void_c)
	ci.draw_rect(Rect2(-1.0 + wr, 2.0, 2.0, 2.0), void_c) # an open mouth: a cry
	if phase == 3: # snatched back: the thief's toes close over it again
		for tx: float in [-3.0, 0.0, 3.0]:
			ci.draw_rect(Rect2(tx - 1.0 + wr, -6.0, 2.0, 3.0), void_c)
			ci.draw_rect(Rect2(tx - 1.0 + wr, -6.0, 2.0, 1.0), pal["stone"] as Color)
	if phase >= 2 and reach != Vector2.ZERO: # its cry, aimed at Wick: a bubble with his lantern in it, tail to Pip
		_draw_call_bubble(ci, reach, wr, void_c, pal)
	elif fred or fmod(pip._anim_t, 1.8) < 0.95:
		var r := Rect2(-5.0 + wr, -22.0, 11.0, 11.0)
		ci.draw_rect(r.grow(1.0), void_c)
		ci.draw_rect(r, pal["night"] as Color)
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), pal["coral"] as Color)
		ci.draw_rect(Rect2(-1.0 + wr, -11.0, 3.0, 2.0), void_c) # the tail toward Pip
		ci.draw_rect(Rect2(-1.0 + wr, -20.0, 3.0, 5.0), pal["coral"] as Color) # "!"
		ci.draw_rect(Rect2(-1.0 + wr, -14.0, 3.0, 2.0), pal["coral"] as Color)
		ci.draw_rect(Rect2(-1.0 + wr, -20.0, 1.0, 1.0), pal["cream"] as Color)
	ci.draw_set_transform(Vector2.ZERO)


## D6 PIPKEEP: half loose and as it's snatched back, Pip cries out to Wick: a bubble out along the reach (toward him)
## holding his lantern and a coral "!", a dotted tail back to Pip.
static func _draw_call_bubble(ci: CanvasItem, reach: Vector2, wr: float, void_c: Color, pal: Dictionary) -> void:
	var d: Vector2 = reach.normalized()
	var c: Vector2 = (Vector2(wr, -3.0) + d * 19.0 + Vector2(0.0, -6.0)).round()
	for i: int in range(7, 14, 3): # the tail
		var q: Vector2 = (Vector2(wr, -3.0) + d * float(i) + Vector2(0.0, -6.0) * float(i) / 19.0).round()
		ci.draw_rect(Rect2(q - Vector2.ONE, Vector2(3.0, 3.0)), void_c)
		ci.draw_rect(Rect2(q, Vector2.ONE), pal["cream"] as Color)
	var r := Rect2(c + Vector2(-8.0, -6.0), Vector2(17.0, 12.0))
	ci.draw_rect(r.grow(1.0), void_c)
	ci.draw_rect(r, pal["night"] as Color)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), pal["lime"] as Color)
	ci.draw_rect(Rect2(r.position + Vector2(0.0, r.size.y - 1.0), Vector2(r.size.x, 1.0)), pal["lime"] as Color)
	LxBeaconBellArt.draw_lantern(ci, c + Vector2(-3.0, 1.0), 0.0, 1.0) # Wick's lantern: "Wick!"
	ci.draw_rect(Rect2(c + Vector2(3.0, -4.0), Vector2(2.0, 5.0)), pal["coral"] as Color) # "!"
	ci.draw_rect(Rect2(c + Vector2(3.0, 2.0), Vector2(2.0, 2.0)), pal["coral"] as Color)


## D6 PIPKEEP: carried, it is someone: two legs kicking under it and an arm thrown out toward Wick (longer as it breaks
## half loose), so it reads as a friend being taken, not cargo.
static func _draw_kick_and_reach(ci: CanvasItem, pip: LxFireflyCompanion, fred: bool, phase: int, _sk: float,
		reach: Vector2, wr: float, void_c: Color, c_glow: Color) -> void:
	var pal: Dictionary = LxPalette.PAL
	var kick: int = 0 if fred else int(pip._anim_t * (14.0 if phase == 1 else 8.0)) % 2
	for li: int in 2: # the legs kick in turn
		var lx: float = (-2.0 if li == 0 else 1.0) + wr
		var ll: float = 3.0 if (li == kick) else 1.0
		ci.draw_rect(Rect2(lx - 1.0, 4.0, 3.0, ll + 1.0), void_c)
		ci.draw_rect(Rect2(lx, 4.0, 1.0, ll), pal["jade"] as Color)
	if reach == Vector2.ZERO:
		return
	var n: int = 9 if phase == 2 else (7 if phase == 3 else 5)
	var d: Vector2 = reach.normalized()
	var base := Vector2(signf(d.x) * 4.0 + wr, 0.0)
	if absf(d.x) < 0.3:
		base = Vector2(wr, 3.0 * signf(d.y))
	for i: int in range(1, n + 1): # the arm, a dark-backed lit stroke
		var q: Vector2 = (base + d * float(i)).round()
		ci.draw_rect(Rect2(q - Vector2.ONE, Vector2(3.0, 3.0)), void_c)
	for i: int in range(1, n + 1):
		var q: Vector2 = (base + d * float(i)).round()
		ci.draw_rect(Rect2(q, Vector2.ONE), c_glow)
	var hand: Vector2 = (base + d * float(n + 1)).round() # the open hand, fingers spread
	ci.draw_rect(Rect2(hand - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), void_c)
	ci.draw_rect(Rect2(hand - Vector2.ONE, Vector2(3.0, 3.0)), pal["lime"] as Color)
	ci.draw_rect(Rect2(hand, Vector2.ONE), pal["cream"] as Color)
	if phase == 2 or (not fred and fmod(pip._anim_t, 0.5) < 0.25):
		ci.draw_rect(Rect2(hand + Vector2(-2.0, -2.0), Vector2.ONE), pal["lime"] as Color)
		ci.draw_rect(Rect2(hand + Vector2(2.0, -2.0), Vector2.ONE), pal["lime"] as Color)


## Knocked flat on the quay boards: on its back, wings spread, glow low.
static func _draw_dazed(ci: CanvasItem, void_c: Color, c_wing: Color, c_rim: Color, c_glow: Color, c_core: Color) -> void:
	ci.draw_rect(Rect2(-5.0, -3.0, 11.0, 4.0), void_c)
	ci.draw_rect(Rect2(-4.0, -2.0, 2.0, 1.0), c_wing)
	ci.draw_rect(Rect2(3.0, -2.0, 2.0, 1.0), c_wing)
	ci.draw_rect(Rect2(-2.0, -2.0, 2.0, 2.0), c_rim)
	ci.draw_rect(Rect2(0.0, -2.0, 3.0, 2.0), c_glow)
	ci.draw_rect(Rect2(1.0, -2.0, 1.0, 1.0), c_core)


## Picture speech bubble (no words): a tiny lantern.
static func _draw_icon_bubble(ci: CanvasItem, void_c: Color, c_rim: Color, pal: Dictionary, icon: String = "lantern") -> void:
	var r := Rect2(-6.0, -24.0, 13.0, 12.0)
	ci.draw_rect(r.grow(1.0), void_c)
	ci.draw_rect(r, pal["night"] as Color)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), c_rim)
	ci.draw_rect(Rect2(-2.0, -12.0, 5.0, 2.0), void_c)
	ci.draw_rect(Rect2(-1.0, -12.0, 3.0, 1.0), pal["night"] as Color)
	if icon == "heart":
		# Thank you (the demo's rescue): a coral heart with a cream glint.
		for row: Array in [[-20, -2, 2], [-20, 1, 2], [-19, -3, 7], [-18, -3, 7], [-17, -2, 5], [-16, -1, 3], [-15, 0, 1]]:
			ci.draw_rect(Rect2(float(row[1]), float(row[0]), float(row[2]), 1.0), pal["coral"] as Color)
		ci.draw_rect(Rect2(-2.0, -19.0, 1.0, 1.0), pal["cream"] as Color)
		return
	# Lantern: bail, cap, glass with flame, base.
	ci.draw_rect(Rect2(-1.0, -22.0, 3.0, 1.0), pal["apricot"] as Color)
	ci.draw_rect(Rect2(-2.0, -21.0, 5.0, 1.0), pal["apricot"] as Color)
	ci.draw_rect(Rect2(-2.0, -20.0, 5.0, 5.0), pal["dusk"] as Color)
	ci.draw_rect(Rect2(-1.0, -19.0, 3.0, 3.0), pal["gold"] as Color)
	ci.draw_rect(Rect2(0.0, -18.0, 1.0, 2.0), pal["cream"] as Color)
	ci.draw_rect(Rect2(-2.0, -15.0, 5.0, 1.0), pal["apricot"] as Color)


static func _draw_trail(
	ci: CanvasItem, pip: LxFireflyCompanion, gpos: Vector2,
	void_c: Color, c_core: Color, c_glow: Color, c_rim: Color
) -> void:
	for tm: Dictionary in pip._trail:
		var u: float = clampf(float(tm["age"]) / maxf(0.01, float(tm["life"])), 0.0, 1.0)
		var tp: Vector2 = ((tm["pos"] as Vector2) - gpos).round()
		var sz: float = 2.0 if u < 0.40 else 1.0
		ci.draw_rect(Rect2(tp - Vector2.ONE, Vector2(sz + 2.0, sz + 2.0)), void_c)
		ci.draw_rect(Rect2(tp, Vector2(sz, sz)), c_core if u < 0.28 else (c_glow if u < 0.65 else c_rim))


static func _draw_rings_and_sparks(ci: CanvasItem, pip: LxFireflyCompanion, gpos: Vector2, void_c: Color) -> void:
	for rg: Dictionary in pip._rings:
		var u: float = clampf(float(rg["age"]) / maxf(0.01, float(rg["life"])), 0.0, 1.0)
		var r: float = roundf(lerpf(float(rg["r0"]), float(rg["r1"]), u))
		var rp: Vector2 = ((rg["pos"] as Vector2) - gpos).round()
		LxTellFx.arc(ci, rp, r, 0.0, TAU, LxPalette.color(str(rg["col"]), "lime"), 1.0 - 0.5 * u, 1.0 if float(rg["w"]) >= 2.0 else 2.0) # 1 px, void under
	for sp: Dictionary in pip._sparks:
		var sp_p: Vector2 = ((sp["pos"] as Vector2) - gpos).round()
		LxTellFx.dot(ci, sp_p, LxPalette.color(str(sp["col"]), "lime"), 1.0) # 1 px with a dark drop (D3_UI.md)


static func _draw_body(
	ci: CanvasItem, pip: LxFireflyCompanion, fred: bool,
	void_c: Color, c_wing: Color, c_rim: Color, c_glow: Color, c_core: Color
) -> void:
	# Organic motion comes from Pip's physics position; zero fixed sine bob here.
	var c := Vector2(0.0, -4.0)
	ci.draw_rect(Rect2(-2.0, 2.0, 4.0, 1.0), void_c)
	var flap: float = 0.0 if fred else (1.0 if (int(floorf(pip._wing_phase)) % 2 == 0) else -1.0)
	ci.draw_rect(Rect2(c + Vector2(-4.0, -3.0 + flap), Vector2(3.0, 3.0)), void_c)
	ci.draw_rect(Rect2(c + Vector2(1.0, -3.0 - flap), Vector2(3.0, 3.0)), void_c)
	ci.draw_rect(Rect2(c + Vector2(-2.0, -2.0), Vector2(5.0, 6.0)), void_c)
	ci.draw_rect(Rect2(c + Vector2(-3.0, -2.0 + flap), Vector2(2.0, 1.0)), c_wing)
	ci.draw_rect(Rect2(c + Vector2(2.0, -2.0 - flap), Vector2(2.0, 1.0)), c_wing)
	ci.draw_rect(Rect2(c + Vector2(-1.0, -1.0), Vector2(3.0, 2.0)), c_rim)
	ci.draw_rect(Rect2(c + Vector2(-1.0, 1.0), Vector2(3.0, 2.0)), c_glow)
	ci.draw_rect(Rect2(c + Vector2(0.0, 1.0), Vector2(1.0, 2.0)), c_core)


static func _draw_speech_bubble(
	ci: CanvasItem, pip: LxFireflyCompanion, void_c: Color, c_rim: Color, pal: Dictionary
) -> void:
	var txt: String = pip.bubble_text
	var tw: float = float(LxPixelFont.width(txt, 1))
	var bw: float = roundf(maxf(14.0, tw + 6.0))
	var bh: float = 9.0
	var bx: float = roundf(-bw * 0.5)
	var by: float = -21.0
	# Crisp void-backed pixel speech bubble with top rim accent and tiny pointer tail.
	ci.draw_rect(Rect2(bx - 1.0, by - 1.0, bw + 2.0, bh + 2.0), void_c)
	ci.draw_rect(Rect2(bx, by, bw, bh), pal["night"] as Color)
	ci.draw_rect(Rect2(bx, by, bw, 1.0), c_rim)
	ci.draw_rect(Rect2(bx, by + bh - 1.0, bw, 1.0), pal["dusk"] as Color)
	# Downward 2px speech pointer tail centered over Pip.
	ci.draw_rect(Rect2(-2.0, by + bh, 5.0, 2.0), void_c)
	ci.draw_rect(Rect2(-1.0, by + bh, 3.0, 1.0), pal["night"] as Color)
	ci.draw_rect(Rect2(0.0, by + bh + 1.0, 1.0, 1.0), pal["dusk"] as Color)
	LxPixelFont.draw_centered(ci, txt, 0.0, by + 2.0, pal["cream"] as Color, 1, void_c)
