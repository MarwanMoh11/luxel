extends RefCounted
## Pictures of the arcade's items (BUILDS, ARCADE_VS_SPEC.md 3.7) in Last Light pixels: every weapon, evolution,
## passive and fallback card as one 9x9 pattern, drawn x1 in the HUD's slots (draw_small, JUICE calls it) and x3 on
## the pick cards and the chest (draw_icon). The old picks' ids (heart, wings, nova) map onto the same pictures.
## Static, no state.

## Pattern letters -> palette colours ("." = empty).
const INK := {"g": "gold", "a": "apricot", "c": "cream", "o": "coral", "w": "wine", "p": "plum", "m": "mauve",
	"r": "rose", "l": "lime", "j": "jade", "s": "sky", "i": "ice", "b": "blue", "d": "dusk", "n": "night",
	"k": "stone", "t": "teal", "e": "deep"}
const ALIAS := {"heart": "max_hearts", "wings": "speed", "nova": "sunstorm"}
const EVOLVED: Array[String] = ["sunstorm", "great_bell", "starflies", "milky_way", "floodtide", "rainbow", "comet",
	"lighthouse", "wildfire"]
const SCALE := 3
const PATTERNS := {
	"bolt": [".........", "......cg.", ".....cgga", "..a.ggga.", ".a.gggg..", "a.agga...", ".a.aa....", "a........", "........."],
	"toll": ["....g....", "...ggg...", "..gccgg..", "..gcggg..", ".ggcgggg.", ".gggggga.", "aggggggaa", "....o....", "...ooo..."],
	"flies": [".l.....l.", "lcl...lcl", ".l.....l.", "....l....", "...lcl...", "....l....", ".l.....l.", "lcl...lcl", ".l.....l."],
	"moon": ["...sss...", "..ssi....", ".ssi.....", ".si......", ".si......", ".ssi.....", "..ssi....", "...sss.i.", ".......i."],
	"wake": [".........", "..iiiii..", ".i.....i.", "i..sss..i", "i.s...s.i", "i..sss..i", ".i.....i.", "..iiiii..", "........."],
	"prism": ["....c....", "...cic...", "..cisic..", ".cisssic.", "ciiiiiiic", "..r.l.s..", ".r..l..s.", "r...l...s", "........."],
	"needle": ["........c", ".......cs", "......cs.", ".....cs..", "....cs...", "...cs....", "..ks.....", ".kk......", "g........"],
	"beam": ["g........", ".gg......", ".cgg.....", ".ccgga...", "cccggggaa", ".ccgga...", ".cgg.....", ".gg......", "g........"],
	"embers": ["...a.....", "....o..a.", "..a..o...", ".....a...", "...ooo...", "..oaaao..", ".oaggaao.", ".woaaaow.", "..wwwww.."],
	"sunstorm": ["g...g...g", ".g..c..g.", "..gcccg..", "..ccgcc..", "gccgggccg", "..ccgcc..", "..gcccg..", ".g..c..g.", "g...g...g"],
	"great_bell": ["i...g...i", "...ggg...", "..gcccg..", "..gcggg..", ".gcggggg.", ".gggggga.", "aggggggga", "i...o...i", "...ooo..."],
	"starflies": ["c...i...c", ".l.....l.", "..lcl.lcl", "...l...l.", "i..lcl..i", ".l..l....", "lcl....l.", ".l....lcl", "c...i..l."],
	"milky_way": ["c.......i", "..i...c..", "....sss..", "..sscii..", ".sciics..", "..iicss..", "..sss....", "..c...i..", "i.......c"],
	"floodtide": [".........", "....iii..", "..iisssi.", ".issbb.s.", "iisbb....", "sbb...ii.", "bb..iiss.", "b.iisbbs.", ".ssbbbbbb"],
	"rainbow": ["..rrrrr..", ".raaaaar.", "ragggggar", "aglllllga", "glsssssgl", "lsbbbbbsl", "sb.....bs", "b.......b", "........."],
	"comet": [".......cc", "......ccg", ".....cgg.", "....sgg..", "...ss....", "..ss.....", ".s.......", "s........", "........."],
	"lighthouse": ["g...c...g", ".g.ccc.g.", "..gcgcg..", "...ooo...", "...wcw...", "...ooo...", "...wcw...", "..ooooo..", ".kkkkkkk."],
	"wildfire": [".a...a...", ".oa.aoa..", ".ooaooa.a", "aooaaooao", "oaaggaaoo", "oaggcggao", ".oaggcgao", ".woaaaow.", "..wwwww.."],
	"might": ["...kk....", "...gg....", "..gccg...", ".gggggg..", ".ggaaagg.", ".gaaaaag.", ".gaaaaag.", "..ggggg..", "........."],
	"area": ["..iiiii..", ".i.....i.", "i..sss..i", "i.s..cs.i", "i.s...s.i", "i..sss..i", ".i.....i.", "..iiiiikk", ".......kk"],
	"cooldown": [".kkkkkkk.", "..g...g..", "...g.g...", "....a....", "....a....", "...gag...", "..ggggg..", ".kkkkkkk.", "........."],
	"amount": ["..a...a..", ".aga.aga.", ".gcg.gcg.", ".gcg.gcg.", ".ggg.ggg.", "..k...k..", "..k...k..", ".kkk.kkk.", "........."],
	"duration": ["....a....", "...aga...", "...gcg...", "....k....", "...ccc...", "...ccc...", "...ccc...", "...ccc...", "..kkkkk.."],
	"speed": [".........", "s.......s", "ss.....ss", "sis...sis", ".siisiis.", "..sisis..", "...s.s...", ".........", "........."],
	"magnet": [".........", "m.m...m.m", ".m.....m.", "mrrm.mrrm", "mrrrcrrrm", ".mrrcrrm.", "..mm.mm..", ".........", "........."],
	"max_hearts": [".........", ".oo...oo.", "oooo.oooo", "ooooooooo", "ooooooooo", ".ooooooo.", "..ooooo..", "...ooo...", "....o...."],
	"regen": [".......a.", ".oo...ogo", "oooo.ooa.", "oooooooo.", "ooooooooo", ".ooooooo.", "..ooooo..", "...ooo...", "....o...."],
	"luck": ["....g....", "....g....", "...ggg...", "gggcggggg", ".ggcccgg.", "..ggggg..", "..gg.gg..", ".gg...gg.", ".g.....g."],
	"growth": ["...lll...", "..l.ccl..", ".l..cccl.", ".l..cccl.", ".l..cccl.", "..l.ccl..", "...lll...", ".........", "........."],
	"greed": ["..ggggg..", ".gaaaaag.", "gacccccag", "gacnnncag", "gacnncnag", "gacnnncag", "gacccccag", ".gaaaaag.", "..ggggg.."],
	"armor": [".kkkkkkk.", "kiiiiiiik", "kissssiik", "kisssssik", "kisssssik", ".kisssik.", "..kiiik..", "...kik...", "....k...."],
	"gold": [".........", "...ggg...", "..gaaag..", "..gacag..", "..gaaag..", ".gggg....", "gaaaag...", "gacccag..", ".gaaag..."],
	"stardust": ["c.......g", "...g.....", "..ggg..c.", "...g.....", "......g..", ".c...ggg.", "......g..", "..g......", ".ggg...c."],
	"mend": [".......l.", ".oo...lll", "oooo.o.l.", "ooooooo..", "ooooooooo", ".ooooooo.", "..ooooo..", "...ooo...", "....o...."],
}


static func _c(name: String) -> Color:
	return LxPalette.PAL[name]


static func has_icon(id: String) -> bool:
	return PATTERNS.has(str(ALIAS.get(id, id)))


## Item `id`'s picture centred on `c` (27 px across); `on` = the selected card (it bobs); `t` = seconds for motion.
## Evolutions twinkle at their corners.
static func draw_icon(ci: CanvasItem, id: String, c: Vector2, on: bool, t: float) -> void:
	var key: String = str(ALIAS.get(id, id))
	var lift := -1.0 if on and fmod(t, 1.0) < 0.5 else 0.0
	var top := (c + Vector2(-4.5 * SCALE, -4.5 * SCALE + lift)).round()
	if not PATTERNS.has(key):
		ci.draw_rect(Rect2(c.round() - Vector2(3, 3), Vector2(6, 6)), _c("gold"))
		return
	_draw_pattern(ci, PATTERNS[key], top, SCALE)
	if EVOLVED.has(key):
		var k := int(t * 6.0) % 4
		var corners: Array[Vector2] = [Vector2(-3, -3), Vector2(9 * SCALE + 1, -3), Vector2(9 * SCALE + 1, 9 * SCALE + 1),
			Vector2(-3, 9 * SCALE + 1)]
		ci.draw_rect(Rect2(top + corners[k], Vector2(2, 2)), _c("cream"))
		ci.draw_rect(Rect2(top + corners[(k + 2) % 4], Vector2(1, 1)), _c("gold"))


## Item `id`'s 9x9 slot picture with its top-left at `at` (the HUD's weapon and passive rows).
static func draw_small(ci: CanvasItem, id: String, at: Vector2) -> void:
	var key: String = str(ALIAS.get(id, id))
	if not PATTERNS.has(key):
		ci.draw_rect(Rect2(at.round() + Vector2(3, 3), Vector2(3, 3)), _c("gold"))
		return
	_draw_pattern(ci, PATTERNS[key], at.round(), 1)


static func _draw_pattern(ci: CanvasItem, rows: Array, top: Vector2, scale: int) -> void:
	for y in rows.size():
		var row: String = rows[y]
		var x := 0
		while x < row.length():
			var ch := row[x]
			if ch == ".":
				x += 1
				continue
			var run := 1 # same-colour runs draw as one rect
			while x + run < row.length() and row[x + run] == ch:
				run += 1
			ci.draw_rect(Rect2(top + Vector2(x * scale, y * scale), Vector2(run * scale, scale)), _c(INK[ch]))
			x += run
