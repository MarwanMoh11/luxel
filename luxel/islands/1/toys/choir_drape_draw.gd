class_name LxChoirDrapeDraw
extends RefCounted
## Pixel art for LxChoirDrape: a wine velvet stage curtain on a gilt rod, face-on in its arch. Light from the upper
## left: each fold has a rose crest on its left and a plum trough on its right. Drawn, the cloth hangs flat across the
## arch with a gold hem and fringe; opening, it slides to its jamb and its folds crowd together; open, only a tied
## bunch remains on the jamb. A billow (a ring wave hit it) sways the folds and lifts the hem.

const TOP: float = 12.0
const BUNCH_W: int = 7


static func draw_drape(ci: CanvasItem, size: Vector2, gather_w: bool, openness: float, billow: float, clock: float, reduced: bool) -> void:
	var P: Dictionary = LxPalette.PAL
	var hw: float = roundf(size.x * 0.5)
	var hh: float = roundf(size.y * 0.5)
	var top: float = -hh - TOP
	var foot: float = hh - 2.0
	var amp: float = 0.0 if reduced else clampf(billow / 0.7, 0.0, 1.0)
	var sgn: float = 1.0 if gather_w else -1.0           # +1: the panel grows east from the west jamb
	var jamb_x: float = -hw if gather_w else hw
	var cw: float = roundf(size.x * (1.0 - openness))
	# Contact shadow on the floor under the drawn cloth
	if cw >= 1.0:
		var sx0: float = jamb_x if gather_w else jamb_x - cw
		ci.draw_rect(Rect2(sx0, foot + 1.0, cw, 2.0), Color(P["void"] as Color, 0.38))
	# Panel: folds every `period` px, crowding as the curtain gathers
	var period: float = lerpf(6.0, 3.0, openness)
	for i: int in range(int(cw)):
		var u: float = float(i)
		var x: float = jamb_x + sgn * u if gather_w else jamb_x - 1.0 - u
		# a slow draught walks the sheen along the folds at rest (motion pass M5); the song's billow is far bigger
		var drift: float = 0.0 if reduced else sin(clock * 1.1 - u * 0.21) * 0.9
		var sway: float = sin(clock * 17.0 + u * 0.55) * 1.6 * amp + drift
		var ph: float = fposmod(u + sway, period) / period
		var col: Color = P["wine"] as Color
		if ph < 0.18:
			col = P["rose"] as Color
		elif ph > 0.80:
			col = P["plum"] as Color
		var hem_lift: float = roundf(absf(sin(clock * 13.0 + u * 0.8)) * 2.0 * amp)
		var y_foot: float = foot - hem_lift
		ci.draw_rect(Rect2(x, top + 2.0, 1.0, y_foot - top - 4.0), col)
		# heading under the rod: gathered pleats, darker
		ci.draw_rect(Rect2(x, top + 1.0, 1.0, 2.0), (P["plum"] as Color) if ph < 0.5 else (P["night"] as Color))
		# hem: gold braid then apricot fringe, a tassel every 4 px
		ci.draw_rect(Rect2(x, y_foot - 3.0, 1.0, 1.0), P["gold"] as Color)
		ci.draw_rect(Rect2(x, y_foot - 2.0, 1.0, 1.0), P["apricot"] as Color)
		if int(u) % 4 == 1:
			ci.draw_rect(Rect2(x, y_foot - 1.0, 1.0, 1.0), P["apricot"] as Color)
	# The free (leading) edge: a dark fold line with a lit lip beside it
	if cw >= 2.0 and cw < size.x - 0.5:
		var ex: float = jamb_x + sgn * (cw - 1.0) if gather_w else jamb_x - cw
		ci.draw_rect(Rect2(ex, top + 2.0, 1.0, foot - top - 3.0), P["night"] as Color)
		ci.draw_rect(Rect2(ex - sgn, top + 3.0, 1.0, foot - top - 7.0), P["rose"] as Color)
	# Billow: a pale pressure band crossing the cloth where the note struck it
	if amp > 0.05 and cw >= 3.0:
		var band_y: float = roundf(lerpf(foot - 6.0, top + 4.0, 1.0 - amp))
		for i: int in range(0, int(cw), 2):
			var bx: float = jamb_x + sgn * float(i) if gather_w else jamb_x - 1.0 - float(i)
			ci.draw_rect(Rect2(bx, band_y, 1.0, 1.0), Color(P["rose"] as Color, 0.85))
	# The tied bunch on the jamb (always there: a curtain's stack never quite disappears)
	var bw: int = int(roundf(lerpf(3.0, float(BUNCH_W), openness)))
	var bx0: float = (jamb_x - float(bw) + 2.0) if gather_w else (jamb_x - 2.0)
	ci.draw_rect(Rect2(bx0 - 1.0, top + 1.0, float(bw) + 2.0, foot - top), P["void"] as Color)
	for j: int in range(bw):
		var c2: Color = (P["rose"] as Color) if j % 2 == 0 else (P["plum"] as Color)
		if j == bw - 1:
			c2 = P["wine"] as Color
		var flare: float = 1.0 if (j == 0 or j == bw - 1) else 0.0
		ci.draw_rect(Rect2(bx0 + float(j), top + 2.0, 1.0, foot - top - 2.0 + flare), c2)
	# gold tieback with a tassel
	var ty: float = roundf(foot - 10.0)
	ci.draw_rect(Rect2(bx0 - 1.0, ty, float(bw) + 2.0, 2.0), P["night"] as Color)
	ci.draw_rect(Rect2(bx0, ty, float(bw), 1.0), P["gold"] as Color)
	var tx: float = bx0 + (float(bw) if gather_w else -1.0)
	ci.draw_rect(Rect2(tx, ty, 1.0, 4.0), P["apricot"] as Color)
	ci.draw_rect(Rect2(tx, ty + 4.0, 1.0, 1.0), P["gold"] as Color)
	# Gilt rod across the arch, with finials beyond both jambs
	ci.draw_rect(Rect2(-hw - 3.0, top - 2.0, size.x + 6.0, 3.0), P["void"] as Color)
	ci.draw_rect(Rect2(-hw - 2.0, top - 1.0, size.x + 4.0, 1.0), P["gold"] as Color)
	ci.draw_rect(Rect2(-hw - 2.0, top, size.x + 4.0, 1.0), P["apricot"] as Color)
	for fx: float in [-hw - 4.0, hw + 1.0]:
		ci.draw_rect(Rect2(fx, top - 3.0, 3.0, 4.0), P["void"] as Color)
		ci.draw_rect(Rect2(fx + 1.0, top - 2.0, 1.0, 2.0), P["gold"] as Color)
	# curtain rings riding the rod over the drawn cloth
	var rings: int = int(cw / 4.0)
	for k: int in range(rings):
		var rx: float = jamb_x + sgn * (float(k) * 4.0 + 1.0) if gather_w else jamb_x - 2.0 - float(k) * 4.0
		ci.draw_rect(Rect2(rx, top + 1.0, 1.0, 1.0), P["apricot"] as Color)


## A twisted gilt cord through the given local points, with a brass pulley at each bend and a knot at the end.
static func draw_cord(ci: CanvasItem, pts: PackedVector2Array) -> void:
	var P: Dictionary = LxPalette.PAL
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n: int = int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
		for k: int in range(n + 1):
			var p: Vector2 = a.lerp(b, float(k) / maxf(1.0, float(n))).round()
			ci.draw_rect(Rect2(p + Vector2(1.0, 1.0), Vector2.ONE), Color(P["void"] as Color, 0.7))
			ci.draw_rect(Rect2(p, Vector2.ONE), (P["gold"] as Color) if (int(p.x + p.y) % 3) != 0 else (P["apricot"] as Color))
	for i: int in range(1, pts.size() - 1):
		var c: Vector2 = pts[i]
		ci.draw_rect(Rect2(c - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), P["void"] as Color)
		ci.draw_rect(Rect2(c - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), P["apricot"] as Color)
		ci.draw_rect(Rect2(c - Vector2(1.0, 1.0), Vector2(1.0, 1.0)), P["cream"] as Color)
		ci.draw_rect(Rect2(c, Vector2.ONE), P["night"] as Color)
	var e: Vector2 = pts[pts.size() - 1]
	ci.draw_rect(Rect2(e - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), P["void"] as Color)
	ci.draw_rect(Rect2(e - Vector2(0.0, 0.0), Vector2(1.0, 2.0)), P["gold"] as Color)
