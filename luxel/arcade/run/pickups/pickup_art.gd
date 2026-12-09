extends RefCounted
## The floor pickups' pictures (JUICE, ARCADE_VS_SPEC.md 5.1-5.2), baked once into one palette-only atlas so the
## floor draws one texture call per pickup, however many lie there. Each kind has two frames (a twinkle, a coin's
## spin). Pictures are ASCII rows: a letter per palette colour, "." clear. Cells are CELL px square; each picture
## sits top-left in its cell and is drawn centred on its point (size() gives its own width and height).

const CELL := 12
const INK := {"v": "void", "n": "night", "d": "dusk", "p": "plum", "w": "wine", "c": "coral", "a": "apricot",
		"g": "gold", "C": "cream", "s": "sky", "i": "ice", "l": "lime", "j": "jade", "r": "rose", "m": "mauve",
		"S": "stone", "b": "blue"}

enum Kind { SPARK, GLOW, FLAME, STAR, HOARD, COIN, BAG, HEART, VACUUM, BOMB, FREEZE, CHEST }

## Two frames per kind, in Kind order.
const ART := [
	[["...v...", "..viv..", ".viCsv.", "viCissv", ".visbv.", "..vsv..", "...v..."],
		["...v...", "..vCv..", ".vCCiv.", "vCCiisv", ".viisv.", "..vsv..", "...v..."]],
	[["...v...", "..vlv..", ".vlClv.", "vlCCljv", "vlClljv", ".vlljv.", "..vjv..", "...v..."],
		["...v...", "..vCv..", ".vCClv.", "vCCCllv", "vCClljv", ".vlljv.", "..vjv..", "...v..."]],
	[["....v....", "...vgv...", "..vgCgv..", ".vgCCgav.", "vgCCgggav", ".vgCggav.", "..vggav..", "...vav...", "....v...."],
		["....v....", "...vCv...", "..vCCgv..", ".vCCCCgv.", "vCCCCggav", ".vCCggav.", "..vggav..", "...vav...", "....v...."]],
	[[".....v.....", "....vrv....", "...vrCrv...", "vvvvrCrvvvv", "vrrrCCCrrwv", ".vrrCCCrwv.", "..vrrCrwv..",
		".vrrrrrrwv.", ".vrrwvvrwv.", "vrwvv..vvwv", ".vv......v."],
		[".....v.....", "....vCv....", "...vCCCv...", "vvvvCCCvvvv", "vCCCCCCCCrv", ".vCCCCCCrv.", "..vCCCCrv..",
		".vCCrrrrwv.", ".vCrwvvrwv.", "vCwvv..vvwv", ".vv......v."]],
	[["....v....", "...vrv...", "..vrCrv..", ".vrCCCrv.", "vrCCCCrwv", "vrrCCrrwv", ".vrrrrwv.", "..vrrwv..", "...vwv...",
		"....v...."],
		["....v....", "...vCv...", "..vCCCv..", ".vCCCCCv.", "vCCCCCrwv", "vrCCCrrwv", ".vrrrrwv.", "..vrrwv..", "...vwv...",
		"....v...."]],
	[["aga", "gCg", "aga"], [".a.", ".g.", ".a."]],
	[[".a.a.", "..g..", ".ggg.", "gCgga", ".aaa."], [".a.a.", "..g..", ".gCg.", "gggga", ".aaa."]],
	[[".cc.cc.", "crcccc.", "cccccca", ".ccccc.", "..ccc..", "...c..."],
		[".cc.cc.", "cCcccc.", "ccccccc", ".ccccc.", "..ccc..", "...c..."]],
	[["..sss..", ".s...s.", "s..ii.s", "s...iis", "s..ii.s", ".s...s.", "..sss.."],
		["..sis..", ".s...s.", "i..iC.i", "s...iis", "i..iC.i", ".s...s.", "..sis.."]],
	[["...a...", "..ggg..", ".gCggg.", ".gCgga.", ".gggga.", "aaaaaaa", "...c..."],
		["...a...", "..ggg..", ".gggCg.", ".gggCa.", ".gggga.", "aaaaaaa", "..c...."]],
	[["i..i..i", ".i.i.i.", "..iCi..", "iiCCCii", "..iCi..", ".i.i.i.", "i..i..i"],
		["...i...", ".i.i.i.", "..iCi..", "iiCsCii", "..iCi..", ".i.i.i.", "...i..."]],
	[[".pwwwwwwp.", "pwwwwwwwwp", "gggggggggg", "ppppCgpppp", "pppgggpppp", "pppppppppp", "gggggggggg",
		".nnnnnnnn."],
		[".pwwCwwwp.", "pwwwwwwwwp", "ggggggCggg", "ppppCgpppp", "pppgggpppp", "pppppppppp", "gggggggggg",
		".nnnnnnnn."]],
]

var texture: ImageTexture
var _sizes: Array[Vector2] = []


func _init() -> void:
	var n := ART.size()
	var img := Image.create(CELL * 2, CELL * n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for k in n:
		var frames: Array = ART[k]
		_sizes.append(Vector2((frames[0][0] as String).length(), (frames[0] as Array).size()))
		for f in 2:
			var rows: Array = frames[f]
			for y in rows.size():
				var row: String = rows[y]
				for x in row.length():
					var ch := row[x]
					if INK.has(ch):
						img.set_pixel(f * CELL + x, k * CELL + y, LxPalette.PAL[INK[ch]])
	texture = ImageTexture.create_from_image(img)


## The picture's own width and height (px).
func size(kind: int) -> Vector2:
	return _sizes[kind]


## Draws `kind`'s `frame` (0/1) centred on world point `at` (pixel-snapped).
func draw(ci: CanvasItem, kind: int, frame: int, at: Vector2) -> void:
	var sz: Vector2 = _sizes[kind]
	var top := (at - sz * 0.5).round()
	ci.draw_texture_rect_region(texture, Rect2(top, sz), Rect2(Vector2(frame * CELL, kind * CELL), sz))


## Like draw(), in one palette colour (a flash or a blink): `modulate` multiplies the picture.
func draw_tinted(ci: CanvasItem, kind: int, frame: int, at: Vector2, modulate: Color) -> void:
	var sz: Vector2 = _sizes[kind]
	var top := (at - sz * 0.5).round()
	ci.draw_texture_rect_region(texture, Rect2(top, sz), Rect2(Vector2(frame * CELL, kind * CELL), sz), modulate)
