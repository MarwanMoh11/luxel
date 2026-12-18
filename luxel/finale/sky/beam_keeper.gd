extends RefCounted
## BEAM2: the Curfew Keeper in the clash, drawn from his own maw rows (maw_open / maw_hold / maw_strain / maw_burst,
## tools/epic/creatures/curfew_keeper.py) at 2x with his mouth pinned where the beams are.
## Finale-only recolour, built at runtime from his sheet (no frame of the sheet changes): his warm cracks and glow read
## cold (coral -> blue, apricot -> sky, gold -> ice, cream -> cold white) and the inside of his open mouth is
## emptied to void except the teeth, so the cold hood glow (beam_paint.mouth_glow) sits in it.
## He is animated, not an image: his cloak whips in the blast (rows under his shoulders shear side to side), and as
## he loses, branching veins of Wick's green light creep across him from the mouth, with a bright creeping tip.

const Px := preload("res://luxel/finale/sky/beam_px.gd")
const ANIMS: Array[String] = ["maw_open", "maw_hold", "maw_strain", "maw_burst"]
const FW: int = 112
const AX: float = 56.0
const AY: float = 92.0
const MOUTH_Y: Dictionary = {
	"maw_open": [-48, -49, -51, -52, -53, -53],
	"maw_hold": [-53, -53, -52, -53],
	"maw_strain": [-52, -50, -49, -49],
	"maw_burst": [-54, -55, -55, -54],
}
const ROWS: int = 82          # source rows drawn: his coat fades out above Wick's raised lantern
const CUT: int = 62           # solid above this row, fading in 2 px bands below
const SC: float = 2.0

static var _tex: ImageTexture = null
static var _img: Image = null
static var _tex_wide: bool = false      # _tex was built for the wide look (his 2x twin)
static var _col: Dictionary = {}       # anim -> first atlas column
static var _veins: Array = []          # [{pts: PackedVector2Array (frame px, relative to the mouth), depth}]


static func _build(k: LxSkyKeeper) -> bool:
	if _tex != null and _tex_wide == LxWideLook.on():
		return true
	if k == null or not is_instance_valid(k) or k._sprite_sheet == null:
		return false
	var src: Image = LxSpriteSheet._source_image(k._sprite_sheet.tex)
	if src == null:
		return false
	_img = _recolour(k, src, 1)
	_tex = ImageTexture.create_from_image(_img)
	_tex_wide = LxWideLook.on()
	if _tex_wide: # WIDE LOOK: the same recolour on his 2x twin (CAST_FOES), drawn through a 1x size override
		var tw: Image = k._sprite_sheet.tex.get_image() if k._sprite_sheet.tex != null else null
		if tw != null and tw.get_width() == src.get_width() * 2 and tw.get_height() == src.get_height() * 2:
			_tex = ImageTexture.create_from_image(_recolour(k, tw, 2))
			_tex.set_size_override(_img.get_size())
	_build_veins()
	return true


## His maw frames recoloured cold (the mouth's inside to void), `d_in` art px per frame px (1, or 2 for his 2x twin).
static func _recolour(k: LxSkyKeeper, src: Image, d_in: int) -> Image:
	if src.is_compressed():
		src = src.duplicate() as Image
		src.decompress()
	if src.get_format() != Image.FORMAT_RGBA8:
		src = src.duplicate() as Image
		src.convert(Image.FORMAT_RGBA8)
	var warm2cold: Dictionary = {}
	for pair: Array in [["coral", "blue"], ["apricot", "sky"], ["gold", "ice"], ["cream", ""]]:
		var to: Color = Color8(236, 250, 255) if str(pair[1]) == "" else LxPalette.color(str(pair[1]))
		warm2cold[_key(LxPalette.color(str(pair[0])))] = PackedByteArray([to.r8, to.g8, to.b8])
	var teeth_key: int = _key(LxPalette.color("cream"))
	var vd: Color = LxPalette.color("void")
	var n: int = 0
	for a: String in ANIMS:
		n += (MOUTH_Y[a] as Array).size()
	var dd: int = d_in
	var img := Image.create(FW * n * dd, ROWS * dd, false, Image.FORMAT_RGBA8)
	var col: int = 0
	var sheet: LxSpriteSheet = k._sprite_sheet
	for a: String in ANIMS:
		_col[a] = col
		var rects: Array = (((sheet.animations[a] as Dictionary)["dirs"] as Dictionary)["front"] as Dictionary)["rects"] as Array
		for i: int in rects.size():
			var r: Rect2 = LxSpriteSheet._to_rect2(rects[i])
			var my: float = AY + float((MOUTH_Y[a] as Array)[i])
			var open: bool = a != "maw_open" or i >= 3
			var d: PackedByteArray = src.get_region(Rect2i(int(r.position.x) * dd, int(r.position.y) * dd, FW * dd, ROWS * dd)).get_data()
			for j: int in range(0, d.size(), 4):
				if d[j + 3] < 128:
					continue
				var key: int = (d[j] << 16) | (d[j + 1] << 8) | d[j + 2]
				var px: float = (float((j / 4) % (FW * dd)) + 0.5) / float(dd) - 0.5 # frame px (art px / d)
				var py: float = (float((j / 4) / (FW * dd)) + 0.5) / float(dd) - 0.5
				var e: float = pow((float(px) - AX) / 8.0, 2.0) + pow((float(py) - my) / 6.6, 2.0)
				if open and e <= 1.0 and (key != teeth_key or e < 0.5): # teeth line the rim; the light inside goes
					d[j] = vd.r8 # the inside of his mouth: the cold glow goes here
					d[j + 1] = vd.g8
					d[j + 2] = vd.b8
				elif warm2cold.has(key):
					var to: PackedByteArray = warm2cold[key]
					d[j] = to[0]
					d[j + 1] = to[1]
					d[j + 2] = to[2]
				d[j + 3] = 255
			img.blit_rect(Image.create_from_data(FW * dd, ROWS * dd, false, Image.FORMAT_RGBA8, d), Rect2i(0, 0, FW * dd, ROWS * dd), Vector2i(col * FW * dd, 0))
			col += 1
	return img


static func _key(col: Color) -> int:
	return (col.r8 << 16) | (col.g8 << 8) | col.b8


static func _walk(r: RandomNumberGenerator, x: float, y: float, ang: float, n: int, depth: int) -> void:
	var pts := PackedVector2Array([Vector2(roundf(x), roundf(y))])
	for _j: int in n:
		ang += deg_to_rad(float(r.randi_range(-28, 28)))
		var st: float = r.randf_range(1.6, 2.8)
		x += cos(ang) * st
		y += absf(sin(ang)) * st * 0.9 + 0.5
		pts.append(Vector2(roundf(x), roundf(y)))
		if depth < 2 and r.randf() < 0.16:
			_walk(r, x, y, ang + (-0.9 if r.randi() % 2 == 0 else 0.9), n / 2, depth + 1)
	_veins.append({"pts": pts, "depth": depth})


static func _build_veins() -> void:
	_veins.clear()
	var r := Px.rng(11)
	for i: int in 9:
		_walk(r, float(r.randi_range(-3, 3)), 4.0, deg_to_rad(-170.0 + float(i) * 40.0 + float(r.randi_range(-12, 12))), 14, 0)


static func count(anim: String) -> int:
	return (MOUTH_Y[anim] as Array).size()


static func _shear(y: int, flutter: float, t: float) -> int:
	var k: float = maxf(0.0, float(y - 44) / 50.0)
	return roundi(flutter * k * 3.0 * sin(float(y) * 0.35 - t * 1.7)) if k > 0.0 else 0


## One frame of him with his mouth at `mouth` (world). flutter: how hard the blast whips his cloak; crack 0..1: how
## far Wick's light has crept through him. a: his alpha (the maw stage fades him in like its old drawing did).
static func draw(ci: CanvasItem, k: LxSkyKeeper, mouth: Vector2, anim: String, fi: int, t: float, ti: int,
		flutter: float, _crack: float, a: float = 1.0, sc: float = SC) -> void:
	if not _build(k):
		return
	fi = clampi(fi, 0, count(anim) - 1)
	var my: int = int(AY) + int((MOUTH_Y[anim] as Array)[fi])
	var cx: int = (int(_col[anim]) + fi) * FW
	var o: Vector2 = (mouth - Vector2(AX, float(my)) * sc).round()
	for y: int in ROWS:
		var al: float = a
		if y >= CUT:
			al *= 1.0 - float(y - CUT + 1) / float(ROWS - CUT + 1)
		var sx: int = _shear(y, flutter, t)
		ci.draw_texture_rect_region(_tex, Rect2(o.x + float(sx) * sc, o.y + float(y) * sc, FW * sc, sc),
			Rect2(cx, y, FW, 1), Color(1, 1, 1, al))


## Wick's light creeping through him (drawn after the beams' light pass, so the veins stay their own colours).
static func draw_veins(ci: CanvasItem, k: LxSkyKeeper, mouth: Vector2, anim: String, fi: int, t: float, ti: int,
		flutter: float, crack: float, a: float = 1.0) -> void:
	if crack <= 0.0 or not _build(k):
		return
	fi = clampi(fi, 0, count(anim) - 1)
	var my: int = int(AY) + int((MOUTH_Y[anim] as Array)[fi])
	var cx: int = (int(_col[anim]) + fi) * FW
	var o: Vector2 = (mouth - Vector2(AX, float(my)) * SC).round()
	# branching veins of Wick's light, only on his body, from the mouth outward; the tip creeps
	var mint: Color = Px.c("mint", a)
	var lime: Color = Px.c("lime", a)
	var jade: Color = Px.c("jade", a)
	for v: Dictionary in _veins:
		var pts: PackedVector2Array = v["pts"]
		var depth: int = int(v["depth"])
		var m: int = clampi(roundi(float(pts.size()) * crack + 0.5), 0, pts.size())
		for i2: int in maxi(0, m - 1):
			var hot: bool = float(i2) < float(m) * 0.25 and depth == 0
			var col: Color = mint if hot else (lime if (i2 + ti / 2) % 3 else jade)
			_vein_seg(ci, pts[i2], pts[i2 + 1], cx, my, o, flutter, t, col)
		if m > 0:
			var q: Vector2 = pts[m - 1]
			_vein_px(ci, int(q.x) + int(AX), int(q.y) + my, cx, o, flutter, t, Px.c("cream", a))


static func _vein_seg(ci: CanvasItem, a: Vector2, b: Vector2, cx: int, my: int, o: Vector2, flutter: float, t: float, col: Color) -> void:
	var x0: int = int(a.x) + int(AX)
	var y0: int = int(a.y) + my
	var x1: int = int(b.x) + int(AX)
	var y1: int = int(b.y) + my
	var dx: int = absi(x1 - x0)
	var dy: int = -absi(y1 - y0)
	var sx: int = 1 if x0 < x1 else -1
	var sy: int = 1 if y0 < y1 else -1
	var err: int = dx + dy
	for _i: int in 64:
		_vein_px(ci, x0, y0, cx, o, flutter, t, col)
		if x0 == x1 and y0 == y1:
			return
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy


static func _vein_px(ci: CanvasItem, x: int, y: int, cx: int, o: Vector2, flutter: float, t: float, col: Color) -> void:
	if x < 0 or x >= FW or y < 0 or y >= ROWS:
		return
	if y >= CUT and float((x * 7 + y * 13) % (ROWS - CUT)) < float(y - CUT): # thins out with his coat
		return
	if _img.get_pixel(cx + x, y).a < 0.5:
		return
	var c: Color = _img.get_pixel(cx + x, y)
	if c.r < 0.08 and c.g < 0.08 and c.b < 0.16: # not across the void of his open mouth
		return
	ci.draw_rect(Rect2(o.x + float(x + _shear(y, flutter, t)) * SC, o.y + float(y) * SC, SC, SC), col)
