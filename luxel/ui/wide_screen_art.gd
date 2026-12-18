extends RefCounted
## Pixel tools shared by the wide title, story and cards. Coordinates are centred on
## (160, 90) as in the storyboard. One art pixel is half a layout unit.
const DOT := Vector2(0.5, 0.5)
const PAL := LxPalette.PAL


static func snap(v: float) -> float:
	return roundf(v * 2.0) * 0.5


static func frame(ci: CanvasItem) -> Rect2:
	var sr := LxView.screen_rect(ci)
	# Round outward on the art grid so fractional UI extents never leave a slit.
	var corner := (sr.position * 2.0).floor() * 0.5
	return Rect2(corner, (sr.end * 2.0).ceil() * 0.5 - corner)


static func extra(ci: CanvasItem) -> Vector2:
	return ((frame(ci).size - Vector2(320, 180)) * 0.5).floor().max(Vector2.ZERO)


static func panel(ci: CanvasItem, rect: Rect2, fill: String, border: String, outer: String) -> void:
	if not LxView.look:
		LxPixelFont.draw_panel(ci, rect, fill, border, outer)
		return
	ci.draw_rect(rect, PAL[outer])
	ci.draw_rect(rect.grow(-0.5), PAL[border])
	ci.draw_rect(rect.grow(-1.0), PAL[fill])


static func boxes(ci: CanvasItem, origin: Vector2, colour: String, rects: Array) -> void:
	var ink: Color = PAL[colour]
	for r: Array in rects:
		ci.draw_rect(Rect2(origin + Vector2(r[0], r[1]), Vector2(r[2], r[3])), ink)


static func line(ci: CanvasItem, a: Vector2, b: Vector2, colour: Color) -> void:
	var span := (b - a).abs()
	var steps := maxi(1, roundi(2.0 * maxf(span.x, span.y)))
	for i: int in steps + 1:
		ci.draw_rect(Rect2(a.lerp(b, float(i) / steps).snapped(DOT), DOT), colour)


## Fill or hollow a disc by cutting spans in half-pixel rows. Shared by the
## sunrise, toll rings and the three expanding edges of the final burst.
static func disc(ci: CanvasItem, p: Vector2, radius: float, colour: Color, stroke: float = 0.0) -> void:
	var r := snap(radius)
	var inner := maxf(0.0, r - stroke) if stroke > 0.0 else 0.0
	var bounds := frame(ci)
	for row: int in range(maxi(-roundi(r * 2), floori((bounds.position.y - p.y) * 2)),
			mini(roundi(r * 2), ceili((bounds.end.y - p.y) * 2))):
		var dy := row * 0.5 + 0.25
		var x := snap(sqrt(r * r - dy * dy))
		var hole := snap(sqrt(maxf(0.0, inner * inner - dy * dy)))
		var y := p.y + row * 0.5
		if hole == 0.0:
			ci.draw_rect(Rect2(p.x - x, y, x * 2.0, 0.5), colour)
		elif x > hole:
			ci.draw_rect(Rect2(p.x - x, y, x - hole, 0.5), colour)
			ci.draw_rect(Rect2(p.x + hole, y, x - hole, 0.5), colour)


static func band(ci: CanvasItem, y: float, end: float, colour: Color, seed_k: int = 0) -> void:
	var bounds := frame(ci)
	ci.draw_rect(Rect2(bounds.position.x, y, bounds.size.x, end - y), colour)
	if seed_k == 0: return
	var x := bounds.position.x
	var i := seed_k
	while x < bounds.end.x:
		var h := (i * 37 + seed_k * 17 + 11) % 13
		var length := 2.0 + h % 6
		ci.draw_rect(Rect2(x, y - 0.5, length, 0.5), colour)
		if h % 3 != 0:
			ci.draw_rect(Rect2(x + 1.0, y - 1.0, length - 1.5, 0.5), colour)
		if h % 4 == 0:
			ci.draw_rect(Rect2(x + 1.5, y - 2.0, length * 0.5, 0.5), colour)
		x += length + 1.5 + h % 4
		i += 1


static func spark(ci: CanvasItem, p: Vector2, colour: Color, rim: Color) -> void:
	ci.draw_rect(Rect2(p - Vector2(1, 0), Vector2(2.5, 0.5)), rim)
	ci.draw_rect(Rect2(p - Vector2(0, 1), Vector2(0.5, 2.5)), rim)
	ci.draw_rect(Rect2(p, DOT), colour)


static func stars(ci: CanvasItem, t: float, bottom: float, count: int, seed_k: int, fade: float = 0.0) -> void:
	var b := frame(ci)
	var top := b.position.y + 4.0
	var n := roundi(count * b.size.x * (bottom - top) / (320.0 * 115.0))
	var fr := LxHudFx.flash_reduced()
	for i: int in n:
		if float(i % 7) / 7.0 < fade: continue
		var p := Vector2(b.position.x + 4.0 + fposmod(i * 73.5 + seed_k, b.size.x - 8.0),
			top + fposmod(i * 41.5 + i * i * 0.5 + seed_k, bottom - top))
		var quiet := absf(p.x - 160.0) < 110.0 and absf(p.y - 89.0) < 9.0
		var phase := (0.25 if i % 2 == 0 else 0.7) if fr else fmod(t + i * 0.43, 2.8 + (i % 5) * 0.55)
		var hi: Color = PAL["ice" if i % 3 else "cream"]
		var lo: Color = PAL["dusk" if quiet or i % 2 else "mauve"]
		if not quiet and i % 6 == 0 and phase < 0.34:
			spark(ci, p, hi, PAL["sky"])
		else:
			ci.draw_rect(Rect2(p, Vector2.ONE if i % 4 == 0 else DOT), hi if phase < 0.46 and not quiet else lo)


static func bird(ci: CanvasItem, p: Vector2, flap: float) -> void:
	boxes(ci, p, "dusk", [[-1.5, flap, 1, 0.5], [1, flap, 1, 0.5], [-1, flap * 0.5, 2.5, 0.5]])
	boxes(ci, p, "night", [[-0.5, 0, 1.5, 0.5], [0, 0.5, 0.5, 0.5]])


## Small brass lantern on the title and in the third intro beat.
static func lamp(ci: CanvasItem, p: Vector2, bright: bool, shift: float = 0.0) -> void:
	boxes(ci, p, "night", [[-2.5, -3, 5.5, 6], [-3, -3.5, 6.5, 1], [-3, 2.5, 6.5, 1], [-1.5, 3.5, 3.5, 0.5]])
	boxes(ci, p, "apricot", [[-1, -4.5, 2.5, 0.5], [-1.5, -4, 0.5, 1], [1.5, -4, 0.5, 1],
		[-2, -2.5, 0.5, 5.5], [2, -2.5, 0.5, 5.5], [-2.5, 3, 5.5, 0.5]])
	boxes(ci, p, "gold", [[-2.5, -3, 5.5, 0.5], [-1, 3, 2.5, 0.5]])
	boxes(ci, p, "gold" if bright else "apricot", [[-1.5, -2, 3.5, 4.5], [-1, -2.5, 2.5, 0.5]])
	boxes(ci, p, "cream", [[-0.5, -0.5, 1.5, 2], [shift, -1.5, 0.5, 1], [-1, 0, 0.5, 1]])
	if bright: boxes(ci, p, "gold", [[-3.5, 0, 0.5, 0.5], [3.5, 0, 0.5, 0.5]])


static func lantern_core(ci: CanvasItem, p: Vector2, tier: int, t: float) -> void:
	var fr := LxHudFx.flash_reduced()
	var bright := fr or fmod(t * 3.4, 1.0) < 0.55
	if tier <= 0:
		panel(ci, Rect2(p - Vector2(2, 4), Vector2(5, 9)), "void", "void", "night")
		ci.draw_rect(Rect2(p, DOT), PAL["apricot"])
		return
	if tier == 2:
		boxes(ci, p, "coral" if bright else "wine", [[-8, 0, 0.5, 0.5], [8, 0, 0.5, 0.5],
			[0, -10, 0.5, 0.5], [0, 9, 0.5, 0.5], [-6, -5, 0.5, 0.5], [6, -5, 0.5, 0.5],
			[-6, 5, 0.5, 0.5], [6, 5, 0.5, 0.5]])
		boxes(ci, p, "apricot" if bright else "coral", [[-5, -1, 0.5, 3], [5.5, -1, 0.5, 3]])
	boxes(ci, p, "night", [[-4, -6, 9, 1.5], [-4, 4, 9, 2], [-3.5, -4.5, 8, 9], [-2.5, 6, 6, 0.5]])
	boxes(ci, p, "apricot" if tier == 2 else "dusk", [[-1, -8, 3, 0.5], [-1.5, -7.5, 0.5, 0.5],
		[2, -7.5, 0.5, 0.5], [-2, -7, 0.5, 1], [2.5, -7, 0.5, 1], [-3.5, -5.5, 8, 0.5], [-3.5, 4, 8, 0.5]])
	boxes(ci, p, "coral" if tier == 2 else "mauve", [[-3, -5, 0.5, 9], [3.5, -5, 0.5, 9], [-2, 5, 5, 0.5]])
	boxes(ci, p, "apricot" if tier == 2 else "wine", [[-2.5, -4, 6, 7.5], [-2, -4.5, 5, 0.5]])
	var shift := 0.0 if fr else snap(sin(t * 8.0) * 0.5)
	if tier == 2:
		boxes(ci, p, "gold", [[-1.5, -2.5, 4, 5.5], [-1, -3.5, 2.5, 1], [1.5, -3, 0.5, 0.5]])
		boxes(ci, p, "cream", [[-1, 0, 3, 1.5], [-0.5, -1, 2, 3], [shift, -2, 1, 1], [shift + 0.5, -2.5, 0.5, 0.5]])
	else:
		boxes(ci, p, "coral", [[-1.5, -1, 4, 3], [-1, -2, 3, 1]])
		boxes(ci, p, "gold" if bright else "apricot", [[-0.5 + shift, -0.5, 1.5, 2], [shift, -1, 0.5, 0.5]])
