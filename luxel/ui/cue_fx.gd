class_name LxCueFx
extends RefCounted
## The one look for every non-combat indicator (docs/fullgame/compete/work/D3_UI.md; DEMO_STANDARDS section 6), the
## sibling of LxTellFx (fights): thin, pixel-exact accents with a dark drop under and right of each pixel, never a thick
## outline, a box or brackets; steady (no blinking: motion is a slow drift or a single fade); one mark per thing.
##   - "go here / this one": a gold dotted ring or ellipse, or a small 1 px chevron pointing at it;
##   - "press this": a small keycap (1 px rim, dark face, the key) or a 9x11 mouse with the button lit;
##   - "over there, off screen": a 1 px chevron at the screen edge;
##   - coral stays for danger only (LxTellFx), cream for "now".
## Drawing only: nothing here changes a timer, a rule or a hitbox.

const PAL: Dictionary = LxPalette.PAL


static func col(name: String, a: float) -> Color:
	return Color(LxPalette.color(name, "gold"), clampf(a, 0.0, 1.0))


## One pixel with its drop (the LxTellFx dot).
static func px(ci: CanvasItem, p: Vector2, c: Color, a: float) -> void:
	if a <= 0.01: return
	LxTellFx.dot(ci, p, c, a)


## A dotted ring (`step` px apart), drifting slowly with `spin`.
static func ring(ci: CanvasItem, c: Vector2, r: float, color: Color, a: float, step: float = 3.0, spin: float = 0.0) -> void:
	LxTellFx.arc(ci, c.round(), roundf(r), 0.0, TAU, color, a, step, spin)


## A dotted ellipse on the ground (rx wide, ry = rx * 0.45 unless given).
static func ellipse(ci: CanvasItem, c: Vector2, rx: float, color: Color, a: float, ry: float = -1.0, step: float = 3.5) -> void:
	if a <= 0.01 or rx < 1.0: return
	var yy: float = ry if ry > 0.0 else maxf(2.0, roundf(rx * 0.45))
	var n: int = maxi(8, int(TAU * rx / step))
	var last: Vector2 = Vector2.INF
	for i: int in range(n):
		var t: float = TAU * float(i) / float(n)
		var p: Vector2 = (c + Vector2(cos(t) * rx, sin(t) * yy)).round()
		if p != last:
			px(ci, p, color, a)
			last = p


## Dots from `a` to `b`, `step` apart, offset by `shift` (0..step) for a slow drift.
static func dots(ci: CanvasItem, a: Vector2, b: Vector2, color: Color, alpha: float, step: float = 4.0, shift: float = 0.0) -> void:
	LxTellFx.dots(ci, a, b, color, alpha, step, fposmod(shift, step))


## A 1 px chevron (two 3 px arms) whose tip is at `tip`, pointing along `dir` (snapped to 8 directions).
static func chevron(ci: CanvasItem, tip: Vector2, dir: Vector2, color: Color, a: float, arm: int = 3) -> void:
	if a <= 0.01: return
	var p: Vector2 = tip.round()
	var oct: int = posmod(int(roundf((dir.angle() if dir.length_squared() > 0.0001 else 0.0) / (PI * 0.25))), 8)
	var pts: Array[Vector2] = [p]
	if oct % 2 == 0:
		var d: Vector2 = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][oct / 2]
		var n: Vector2 = Vector2(-d.y, d.x)
		for k: int in range(1, arm + 1):
			pts.append(p - d * float(k) + n * float(k))
			pts.append(p - d * float(k) - n * float(k))
	else:
		var sx: float = 1.0 if (oct == 1 or oct == 7) else -1.0
		var sy: float = 1.0 if (oct == 1 or oct == 3) else -1.0
		for k: int in range(1, arm + 1):
			pts.append(p + Vector2(-sx * float(k), 0.0))
			pts.append(p + Vector2(0.0, -sy * float(k)))
	for q: Vector2 in pts:
		px(ci, q, color, a)


## A down chevron (the "this one" over an object).
static func down(ci: CanvasItem, tip: Vector2, color: Color, a: float) -> void:
	chevron(ci, tip, Vector2.DOWN, color, a)


## A small keycap: dark face, 1 px rim, a 1 px drop under it; the key in cream (gold rim when `lit`). Returns its rect.
static func keycap(ci: CanvasItem, center: Vector2, glyph: String, lit: bool, a: float) -> Rect2:
	if a <= 0.01: return Rect2()
	var gw: float = float(LxPixelFont.width(glyph, 1)) if not glyph.is_empty() else 3.0
	var w: float = maxf(9.0, gw + 6.0)
	var r := Rect2((center - Vector2(w * 0.5, 4.5)).round(), Vector2(w, 9.0))
	ci.draw_rect(Rect2(r.position + Vector2(1.0, r.size.y), Vector2(r.size.x, 1.0)), Color(PAL["void"] as Color, 0.7 * a))
	ci.draw_rect(r, Color(PAL["night"] as Color, 0.92 * a))
	var rim: Color = Color((PAL["gold"] if lit else PAL["stone"]) as Color, a)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), rim)
	ci.draw_rect(Rect2(r.position + Vector2(0.0, r.size.y - 1.0), Vector2(r.size.x, 1.0)), Color(rim, a * 0.6))
	ci.draw_rect(Rect2(r.position, Vector2(1.0, r.size.y)), Color(rim, a * 0.8))
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x - 1.0, 0.0), Vector2(1.0, r.size.y)), Color(rim, a * 0.8))
	if glyph.is_empty():
		ci.draw_rect(Rect2((r.get_center() - Vector2.ONE).round(), Vector2(2.0, 2.0)), Color(PAL["cream"] as Color, a))
	else:
		LxPixelFont.draw_centered(ci, glyph, roundf(r.position.x + w * 0.5), r.position.y + 2.0, Color(PAL["cream"] as Color, a), 1, Color(0.0, 0.0, 0.0, 0.0))
	return r


## A 9x11 mouse: dark body, 1 px stone rim, a drop under; the left (or right) button lit cream (gold when `pressed`).
static func mouse(ci: CanvasItem, center: Vector2, right_btn: bool, pressed: bool, a: float) -> void:
	if a <= 0.01: return
	var tl: Vector2 = (center - Vector2(4.0, 5.0)).round()
	var cv: Color = Color(PAL["void"] as Color, 0.7 * a)
	var ol: Color = Color(PAL["void"] as Color, 0.55 * a) # a 1 px outline: reads on pale stone (review: ow_objective)
	ci.draw_rect(Rect2(tl + Vector2(1.0, -1.0), Vector2(7.0, 13.0)), ol)
	ci.draw_rect(Rect2(tl + Vector2(-1.0, 1.0), Vector2(11.0, 9.0)), ol)
	ci.draw_rect(Rect2(tl + Vector2(0.0, 0.0), Vector2(9.0, 11.0)), ol)
	ci.draw_rect(Rect2(tl + Vector2(2.0, 11.0), Vector2(7.0, 1.0)), cv)
	ci.draw_rect(Rect2(tl + Vector2(9.0, 2.0), Vector2(1.0, 8.0)), cv)
	var rim: Color = Color(PAL["stone"] as Color, a)
	ci.draw_rect(Rect2(tl + Vector2(1.0, 0.0), Vector2(7.0, 11.0)), rim)
	ci.draw_rect(Rect2(tl + Vector2(0.0, 1.0), Vector2(9.0, 9.0)), rim)
	ci.draw_rect(Rect2(tl + Vector2(1.0, 1.0), Vector2(7.0, 9.0)), Color(PAL["night"] as Color, a))
	ci.draw_rect(Rect2(tl + Vector2(4.0, 1.0), Vector2(1.0, 4.0)), Color(PAL["void"] as Color, a))
	ci.draw_rect(Rect2(tl + Vector2(1.0, 5.0), Vector2(7.0, 1.0)), Color(PAL["void"] as Color, a))
	var bx: float = 5.0 if right_btn else 1.0
	ci.draw_rect(Rect2(tl + Vector2(bx, 1.0), Vector2(3.0, 4.0)), Color((PAL["gold"] if pressed else PAL["cream"]) as Color, a))
	if pressed:
		var sx: float = 10.0 if right_btn else -2.0
		px(ci, tl + Vector2(sx, 0.0), PAL["cream"] as Color, a)
		px(ci, tl + Vector2(sx + (1.0 if right_btn else -1.0), -2.0), PAL["cream"] as Color, a * 0.7)


## A 1 px chevron at the screen edge pointing toward an off-screen `target_sp` (screen px), with an optional 1 px dot of
## `inner` colour behind the tip (what it points at). `margin` px in from the edge.
static func edge_pointer(ci: CanvasItem, target_sp: Vector2, color: Color, a: float, inner: Color = Color(0.0, 0.0, 0.0, 0.0), margin: float = 6.0) -> void:
	var c := Vector2(LxView.ui_width() * 0.5 - LxView.ui_pad(), 90.0) # the view's centre in the centred UI layer (wide look too)
	if LxUiScale.on(): c.y = LxView.ui_height() * 0.5 - LxView.ui_pad_y() # the UI scale's view (UI.md)
	var d: Vector2 = target_sp - c
	if d.length_squared() < 1.0: return
	var lo := Vector2(margin - LxView.ui_pad(), margin + 2.0 - LxView.ui_pad_y())
	var hi := Vector2(LxView.ui_width() - LxView.ui_pad() - margin, LxView.BASE_H - margin - 2.0 + LxView.ui_pad_y())
	var t: float = INF
	if absf(d.x) > 0.001: t = minf(t, ((hi.x if d.x > 0.0 else lo.x) - c.x) / d.x)
	if absf(d.y) > 0.001: t = minf(t, ((hi.y if d.y > 0.0 else lo.y) - c.y) / d.y)
	var tip: Vector2 = (c + d * clampf(t, 0.0, 1.0)).round()
	chevron(ci, tip, d, color, a, 3)
	if inner.a > 0.0:
		px(ci, (tip - d.normalized() * 4.0).round(), inner, a)


## The interact prompt (Marwan, 2026-12-04: "change it to the old one"; D4B_E1.md): the pre-D3_UI look, a dusk panel
## with the island's border and "E: LABEL" in cream; with no glyph (the grab prompt) a deep panel with a sky border and the
## label in `label_col`. `prompt_width` is the panel's width for the same text. 11 px tall.
static func _prompt_text(glyph: String, label: String) -> String:
	return label if glyph.is_empty() else LxStrings.fmt("HUD_KEY_PROMPT_FMT", [glyph, label])


static func prompt_width(glyph: String, label: String) -> float:
	return float(LxPixelFont.width(_prompt_text(glyph, label), 1)) + 8.0


## `alpha` < 1: the whole plate fades (D10 HUDFLOW: prompts step back while a threat is live near Wick or at an impact).
static func prompt(ci: CanvasItem, rect: Rect2, glyph: String, label: String, label_col: Color = Color(0.0, 0.0, 0.0, 0.0), alpha: float = 1.0) -> void:
	if alpha <= 0.02: return
	var r: Rect2 = Rect2(rect.position.round(), rect.size.round())
	var txt: String = _prompt_text(glyph, label)
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	var rim: Color = col("sky", alpha) if glyph.is_empty() else Color(LxBiomePalette.col(isl, "border"), alpha)
	ci.draw_rect(r, col("night", alpha))
	ci.draw_rect(r.grow(-1.0), rim)
	ci.draw_rect(r.grow(-2.0), col("deep" if glyph.is_empty() else "dusk", alpha))
	var lc: Color = label_col if label_col.a > 0.0 else PAL["cream"] as Color
	LxPixelFont.draw_centered(ci, txt, r.position.x + r.size.x * 0.5, r.position.y + 3.0, Color(lc, alpha), 1)
