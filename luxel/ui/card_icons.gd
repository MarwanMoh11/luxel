extends RefCounted
## Results icons, in row order from the hourglass and crown to the shard and note.
const ICON_PAL: Dictionary = {
	"k": "void", "n": "night", "d": "dusk", "m": "mauve", "s": "stone",
	"w": "wine", "r": "coral", "a": "apricot", "g": "gold", "c": "cream",
	"b": "blue", "y": "sky", "i": "ice", "l": "lime", "p": "pine", "o": "rose",
}
const STAT_ICONS: Array[Array] = [
	["ggggg", ".ici.", "..c..", ".i.i.", "ggggg"], # Time: hourglass
	[".aaa.", "annna", "angna", "annna", "aaaaa"], # Dungeons: doorway
	["c.g.c", "cgggc", ".ggg.", "c.g.c", "..a.."], # Moths: moth
	[".sss.", "snsns", "ssrss", ".s.s.", "..m.."], # Deaths: fallen wick
]
const RIGHT_STAT_ICONS: Array[Array] = [
	["..c..", "g.g.g", "ggcgg", "ggggg", ".aaa."], # Clear %: crown
	[".rrr.", "rnrnr", "rrrrr", ".rgr.", ".r.r."], # Bosses: boss skull
	[".aga.", "aggga", "agcga", "aggga", ".ddd."], # Lamps relit: lantern
	["..g..", "ggggg", ".a.a.", "rr.rr", "..w.."], # Sold settings / tolls: scale
]
## The results grid uses the same 5x5 footprint as the original font-height icons.
const STATS := [
	["gggggggggg", ".iiiiiiii.", "..icccci..", "...icci...", "....ii....", "....ci....", "...i..i...", "..i.cc.i..", ".iiccccii.", "gggggggggg"],
	["....cc....", "....gg....", "g...gg...g", "gg.gggg.gg", "ggggccgggg", "agggggggga", ".agggggga.", ".gggggggg.", ".aaaaaaaa.", "..aaaaaa.."],
	["..aaaaaa..", ".aaggggaa.", "aa......aa", "aa......aa", "aa..gg..aa", "aa..gg..aa", "aa......aa", "aa......aa", "aaaaaaaaaa", "aaaaaaaaaa"],
	["..rrrrrr..", ".rrrrrrrr.", "rrr.rr.rrr", "rr..rr..rr", "rrr.rr.rrr", ".rrrrrrrr.", "..rrggrr..", "..rrrrrr..", "..rr..rr..", "...r..r..."],
	["c........c", "cc..gg..cc", "cggcggcggc", ".gggggggg.", "..gggggg..", "...gggg...", ".cc.gg.cc.", ".c..gg..c.", "....aa....", "....aa...."],
	["...agga...", "..aaaaaa..", ".agggggga.", ".agggggga.", ".aggccgga.", ".aggccgga.", ".agggggga.", ".agggggga.", "..aaaaaa..", "...dddd..."],
	["..ssssss..", ".ssssssss.", "ss..ss..ss", "ss..ss..ss", ".ssssssss.", "..ssrrss..", "..ssssss..", "..s....s..", "....mm....", "....mm...."],
	["....gg....", "....gg....", "gggggggggg", "..a.gg.a..", ".a..gg..a.", "a...gg...a", "rrrrggrrrr", ".rr.gg.rr.", "....ww....", "...wwww..."],
	["....ii....", "...iciy...", "..icciyy..", ".iccciiyb.", "icccciyybb", ".iyyyyybb.", "..iyyybb..", "...iybb...", "....bb....", "....b....."],
	["....oooocc", "....oooooc", "....oo..oo", "....oo...o", "....oo....", "....oo....", ".coooo....", "cooooo....", ".ooow.....", "..ww......"],
]


static func draw(ci: CanvasItem) -> void:
	var dot := 0.5 if LxView.look else 1.0
	for i: int in STATS.size():
		var rows: Array = STATS[i] if LxView.look else _classic(i)
		var origin := Vector2(40 if i % 2 == 0 else 167, 64 + floorf(i * 0.5) * 12)
		for y: int in rows.size():
			var row: String = rows[y]
			for x: int in row.length():
				if row[x] == ".": continue
				ci.draw_rect(Rect2(origin + Vector2(x, y) * dot, Vector2.ONE * dot), LxPalette.PAL[ICON_PAL[row[x]]])


static func _classic(i: int) -> Array:
	if i == 8: return ["..i..", ".icy.", "iccyb", ".yyb.", "..b.."]
	if i == 9: return ["..ooc", "..o.o", "..o..", "coo..", ".ow.."]
	return STAT_ICONS[i / 2] if i % 2 == 0 else RIGHT_STAT_ICONS[i / 2]
