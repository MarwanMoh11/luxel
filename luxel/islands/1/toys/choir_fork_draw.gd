class_name LxChoirForkDraw
extends RefCounted
## Pixel art for a bell toy with look "fork" (1:manor_r6): a brass tuning fork standing on a wooden sounding box.
## It answers song only. Waiting to answer (a relay's delay) its tines shiver and a cream countdown ring closes round
## it; when it sings the tines blur and it glows; a bolt that clinks off it only shakes it.


static func draw_fork(ci: CanvasItem, tone: String, swing_t: float, relay_left: float, relay_total: float, clock: float,
		tink_t: float, reduced: bool) -> void:
	var P: Dictionary = LxPalette.PAL
	var humming: bool = relay_left > 0.0 and relay_total >= 0.5
	var singing: bool = swing_t > 0.0
	var shake: float = 0.0
	if tink_t > 0.0 and not reduced:
		shake = 1.0 if int(floorf(clock * 40.0)) % 2 == 0 else -1.0
	LxToyDraw.draw_contact_shadow(ci, Vector2(1.0, 1.0), 10.0, 2.0)
	# Sounding box: a walnut case with a gilt lip, a lit top and a dark sound hole
	var bx: float = -9.0 + shake
	ci.draw_rect(Rect2(bx - 1.0, -9.0, 20.0, 10.0), P["void"] as Color)
	ci.draw_rect(Rect2(bx, -8.0, 18.0, 2.0), P["wine"] as Color)
	ci.draw_rect(Rect2(bx, -8.0, 18.0, 1.0), P["gold"] as Color)
	ci.draw_rect(Rect2(bx, -6.0, 18.0, 6.0), P["plum"] as Color)
	ci.draw_rect(Rect2(bx, -6.0, 1.0, 6.0), P["wine"] as Color)
	ci.draw_rect(Rect2(bx + 17.0, -6.0, 1.0, 6.0), P["night"] as Color)
	ci.draw_rect(Rect2(bx + 11.0, -5.0, 4.0, 3.0), P["void"] as Color)
	ci.draw_rect(Rect2(bx + 10.0, -4.0, 1.0, 1.0), P["night"] as Color)
	ci.draw_rect(Rect2(bx + 15.0, -4.0, 1.0, 1.0), P["night"] as Color)
	ci.draw_rect(Rect2(bx + 1.0, -1.0, 16.0, 1.0), P["night"] as Color)
	ci.draw_rect(Rect2(bx + 1.0, -6.0, 16.0, 1.0), P["apricot"] as Color)
	# brass foot clamp and stem
	ci.draw_rect(Rect2(-3.0 + shake, -11.0, 6.0, 3.0), P["void"] as Color)
	ci.draw_rect(Rect2(-2.0 + shake, -10.0, 4.0, 1.0), P["apricot"] as Color)
	ci.draw_rect(Rect2(-1.0 + shake, -14.0, 2.0, 4.0), P["void"] as Color)
	ci.draw_rect(Rect2(-1.0 + shake, -14.0, 1.0, 3.0), P["gold"] as Color)
	ci.draw_rect(Rect2(0.0 + shake, -14.0, 1.0, 3.0), P["apricot"] as Color)
	# the U and its two tines (2 px each, a 4 px gap); they shiver while it hums and blur while it sings
	var amp: float = 0.0
	if not reduced:
		if singing:
			amp = 1.0
		elif humming:
			amp = 1.0 if int(floorf(clock * 24.0)) % 3 == 0 else 0.0
	var wob: float = amp * (1.0 if int(floorf(clock * 50.0)) % 2 == 0 else -1.0)
	ci.draw_rect(Rect2(-5.0 + shake, -17.0, 10.0, 4.0), P["void"] as Color)
	ci.draw_rect(Rect2(-4.0 + shake, -16.0, 8.0, 2.0), P["apricot"] as Color)
	ci.draw_rect(Rect2(-4.0 + shake, -16.0, 8.0, 1.0), P["gold"] as Color)
	for side: int in [-1, 1]:
		var tx: float = (-4.0 if side < 0 else 2.0) + shake - wob * float(side)
		ci.draw_rect(Rect2(tx - 1.0, -34.0, 4.0, 19.0), P["void"] as Color)
	for side: int in [-1, 1]:
		var tx2: float = (-4.0 if side < 0 else 2.0) + shake - wob * float(side)
		ci.draw_rect(Rect2(tx2, -33.0, 1.0, 18.0), (P["cream"] as Color) if side < 0 else (P["gold"] as Color))
		ci.draw_rect(Rect2(tx2 + 1.0, -33.0, 1.0, 18.0), (P["gold"] as Color) if side < 0 else (P["apricot"] as Color))
		ci.draw_rect(Rect2(tx2, -33.0, 2.0, 1.0), P["cream"] as Color)
		ci.draw_rect(Rect2(tx2 + 1.0, -17.0, 1.0, 1.0), P["apricot"] as Color)
		if amp > 0.0:
			# afterimage of the tine at its other extreme
			ci.draw_rect(Rect2(tx2 + 2.0 * wob * float(side), -31.0, 1.0, 15.0), Color(P["gold"] as Color, 0.45))
	# sound: short arcs leaving the tips while it hums or sings
	if (humming or singing) and not reduced:
		var k: float = fposmod(clock * (3.0 if singing else 1.6), 1.0)
		var r: float = 4.0 + k * 6.0
		var a: Color = Color(P["cream"] as Color, (1.0 - k) * (0.9 if singing else 0.6))
		ci.draw_arc(Vector2(0.0, -29.0), r + 4.0, -PI * 0.85, -PI * 0.6, 4, a, 1.0)
		ci.draw_arc(Vector2(0.0, -29.0), r + 4.0, -PI * 0.4, -PI * 0.15, 4, a, 1.0)
	if tink_t > 0.0:
		ci.draw_rect(Rect2(-6.0 + shake, -27.0, 1.0, 1.0), P["cream"] as Color)
		ci.draw_rect(Rect2(-8.0 + shake, -28.0, 1.0, 1.0), Color(P["stone"] as Color, 0.8))
	# waiting to answer: the cream countdown ring that closes round the fork (same language as an Echo Clapper bell)
	if humming:
		var frac: float = clampf(relay_left / relay_total, 0.0, 1.0)
		var pr: float = roundf(lerpf(14.0, 19.0, frac))
		var trip: Array[Color] = LxToyDraw.color_triplet(tone)
		ci.draw_arc(Vector2(0.0, -17.0), pr, -PI * 0.5, -PI * 0.5 + TAU * frac, 24, P["cream"] as Color, 1.0)
		ci.draw_arc(Vector2(0.0, -17.0), pr - 2.0, 0.0, TAU, 20, Color(trip[1], 0.65), 1.0)
	LxToyDraw.draw_tone_crest(ci, Vector2(-5.0 + shake, -3.0), tone, singing or humming)
