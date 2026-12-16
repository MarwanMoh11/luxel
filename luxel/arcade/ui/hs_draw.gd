extends RefCounted
## The high-score table as the start card and the results draw it (meta/high_scores.gd), plus word wrap for the
## character picker's long lines. Palette only, whole pixels, the 3x5 font.

const SCORES := preload("res://luxel/arcade/meta/high_scores.gd")
const PAL: Dictionary = LxPalette.PAL
## A character's colour mark in the table (its look's main colour).
const MARKS := {"wick": "gold", "bellringer": "apricot", "mothkeeper": "lime", "nightwatch": "sky", "pip": "jade",
	"doorman": "teal", "valet": "coral", "hollow": "deep", "keeper": "dusk"}


## The table: header at `y`, rows every `step` px, from `x` to `right`. `hot_id` = the row to light up (this
## night's), `t` = seconds for its blink; `compact` drops the time and dawn columns (the start card).
static func table(ci: CanvasItem, x: float, right: float, y: float, step: float, hot_id: int, t: float,
		compact := false) -> void:
	LxPixelFont.draw(ci, LxStrings.text("ARCADE_HS_TITLE"), Vector2(x, y), PAL["gold"])
	var rows := SCORES.table()
	if rows.is_empty():
		LxPixelFont.draw(ci, LxStrings.text("ARCADE_HS_EMPTY"), Vector2(x, y + step + 2.0), PAL["stone"])
		return
	for i in rows.size():
		var r: Dictionary = rows[i]
		var ry := y + step + 2.0 + float(i) * step
		var hot := int(r.get("id", -1)) == hot_id and hot_id >= 0
		var col := "cream"
		if hot:
			col = "gold" if LxHudFx.flash_reduced() or fmod(t, 0.5) < 0.3 else "apricot"
		elif i == 0:
			col = "gold"
		LxPixelFont.draw_right(ci, str(i + 1), x + 7.0, ry, PAL["stone" if not hot else col])
		LxPixelFont.draw(ci, str(r.get("i", "AAA")), Vector2(x + 11.0, ry), PAL[col])
		var mark: String = MARKS.get(str(r.get("char", "wick")), "gold")
		ci.draw_rect(Rect2(Vector2(x + 25.0, ry + 1.0).round(), Vector2(3, 3)), PAL["void"])
		ci.draw_rect(Rect2(Vector2(x + 26.0, ry + 2.0).round(), Vector2(1, 1)), PAL[mark])
		ci.draw_rect(Rect2(Vector2(x + 25.0, ry + 2.0).round(), Vector2(3, 1)), PAL[mark])
		ci.draw_rect(Rect2(Vector2(x + 26.0, ry + 1.0).round(), Vector2(1, 3)), PAL[mark])
		if compact:
			LxPixelFont.draw_right(ci, str(int(r.get("score", 0))), right, ry, PAL[col])
			continue
		LxPixelFont.draw_right(ci, str(int(r.get("score", 0))), right - 34.0, ry, PAL[col])
		LxPixelFont.draw_right(ci, LxStrings.format_time(float(r.get("time", 0.0))), right - 8.0, ry, PAL["stone"])
		if bool(r.get("dawn", false)):
			sun(ci, Vector2(right - 4.0, ry))


## A 5x5 rising sun (the dawn came) with its top-left at `p`.
static func sun(ci: CanvasItem, p: Vector2) -> void:
	var o := p.round()
	ci.draw_rect(Rect2(o + Vector2(1, 1), Vector2(3, 3)), PAL["gold"])
	ci.draw_rect(Rect2(o + Vector2(2, 0), Vector2(1, 1)), PAL["apricot"])
	ci.draw_rect(Rect2(o + Vector2(0, 2), Vector2(1, 1)), PAL["apricot"])
	ci.draw_rect(Rect2(o + Vector2(4, 2), Vector2(1, 1)), PAL["apricot"])
	ci.draw_rect(Rect2(o + Vector2(0, 4), Vector2(5, 1)), PAL["coral"])


## `text` cut into lines no wider than `width` px at scale 1 (on spaces).
static func wrap(text: String, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in text.split(" ", false):
		var tryit := word if line == "" else line + " " + word
		if line != "" and float(LxPixelFont.width(tryit)) > width:
			out.append(line)
			line = word
		else:
			line = tryit
	if line != "":
		out.append(line)
	return out


## A burst of palette sparks round `c` (the new high score), `t` seconds in, for `life` seconds.
static func sparks(ci: CanvasItem, c: Vector2, t: float, life: float) -> void:
	if t < 0.0 or t > life or LxHudFx.flash_reduced():
		return
	var u := t / life
	var cols := ["gold", "cream", "apricot", "rose", "sky", "lime"]
	for k in 18:
		var a := TAU * float(k) / 18.0 + float(k % 3) * 0.4
		var r := (18.0 + float(k % 4) * 9.0) * u
		var p := (c + Vector2(cos(a) * r * 1.6, sin(a) * r * 0.8 + 10.0 * u * u)).round()
		ci.draw_rect(Rect2(p, Vector2.ONE if k % 2 else Vector2(2, 1)), PAL[cols[k % cols.size()]])
