extends Node2D
## The arcade's play HUD (320x180, the arcade's own canvas): the lantern's gauge along the top, hearts, level, the
## clock, the score rolling up, the combo and its multiplier with the chain's draining bar, the dash's readiness,
## stage and foe banners, score pop-ups over the world, and edge pips for owls locking on and magpies off screen.
## Every colour from the Last Light palette (LxPalette).

const VIEW := Vector2(320.0, 180.0)
const ROLL_RATE := 9.0 # the shown score closes this fraction of the gap per second (and at least 1 a frame)
const POP_LIFE := 0.9
const BANNER_LIFE := 2.6
const WARN_LIFE := 0.2
const HEART_ROWS: Array[String] = [".XX.XX.", "XXXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."]

var run ## arcade_run.gd
var best := 0 ## the best score before this run (NEW BEST shows once it is passed)
var shown_score := 0.0
var _pops: Array[Dictionary] = [] # {text, pos (world), t, colour}
var _banners: Array[Dictionary] = [] # {text, sub, t, colour}
var _warns: Array[Dictionary] = [] # {pos (world), kind, t}
var _best_said := false
var _flash := 0.0 # s of the hurt flash left
var _mult_pulse := 0.0
var _last_mult := 1


func setup(r) -> void:
	run = r
	run.popped.connect(_on_pop)
	run.stage_changed.connect(_on_stage)
	run.debut.connect(_on_debut)
	run.hurt.connect(func(_hp: int) -> void: _flash = 0.25)


func reset(best_score: int) -> void:
	best = best_score
	shown_score = 0.0
	_pops.clear()
	_banners.clear()
	_warns.clear()
	_best_said = false
	_flash = 0.0
	_last_mult = 1


## An off-screen threat at world `pos` (owl locking on, magpie): an edge pip for a moment.
func warn(pos: Vector2, kind: String) -> void:
	for w: Dictionary in _warns:
		if w["kind"] == kind and (w["pos"] as Vector2).distance_to(pos) < 24.0:
			w["pos"] = pos
			w["t"] = 0.0
			return
	_warns.append({"pos": pos, "kind": kind, "t": 0.0})


## A banner across the upper middle: `text` large, `sub` small under it.
func banner(text: String, sub: String, colour: String) -> void:
	_banners.append({"text": text, "sub": sub, "t": 0.0, "colour": colour})


func _process(delta: float) -> void:
	if run == null:
		return
	var gap := float(run.score) - shown_score
	if gap > 0.0:
		shown_score = minf(float(run.score), shown_score + maxf(gap * ROLL_RATE * delta, 1.0))
	else:
		shown_score = float(run.score)
	var frozen: bool = run.paused
	if not frozen:
		for p: Dictionary in _pops:
			p["t"] = float(p["t"]) + delta
		_pops = _pops.filter(func(p: Dictionary) -> bool: return float(p["t"]) < POP_LIFE)
		for b: Dictionary in _banners:
			b["t"] = float(b["t"]) + delta
		while not _banners.is_empty() and float(_banners[0]["t"]) >= BANNER_LIFE:
			_banners.pop_front()
		for w: Dictionary in _warns:
			w["t"] = float(w["t"]) + delta
		_warns = _warns.filter(func(w: Dictionary) -> bool: return float(w["t"]) < WARN_LIFE)
		_flash = maxf(_flash - delta, 0.0)
		_mult_pulse = maxf(_mult_pulse - delta, 0.0)
	var m: int = run.multiplier()
	if m > _last_mult:
		_mult_pulse = 0.35
	_last_mult = m
	if not _best_said and best > 0 and run.score > best and run.started:
		_best_said = true
		banner(LxStrings.text("ARCADE_NEW_BEST"), "", "gold")
		run.fx.play("hub_medal_gold", 0.0)
	queue_redraw()


func _draw() -> void:
	if run == null or not run.started:
		return
	_draw_gauge()
	_draw_hearts()
	_draw_score()
	_draw_combo()
	_draw_dash()
	_draw_pops()
	_draw_warns()
	_draw_banners()
	if _flash > 0.0 and not LxHudFx.flash_reduced():
		var c: Color = LxPalette.PAL["coral"]
		c.a = 0.35 * _flash / 0.25
		draw_rect(Rect2(Vector2.ZERO, VIEW), c, false, 2.0)


func _c(name: String) -> Color:
	return LxPalette.PAL[name]


func _draw_gauge() -> void:
	draw_rect(Rect2(0, 0, VIEW.x, 4), _c("void"))
	draw_rect(Rect2(0, 0, VIEW.x, 3), _c("dusk"))
	var f: float = clampf(run.prog.fill(), 0.0, 1.0)
	var w := roundf(VIEW.x * f)
	if w > 0.0:
		draw_rect(Rect2(0, 0, w, 3), _c("gold"))
		draw_rect(Rect2(0, 0, w, 1), _c("cream"))
	if run.levelup_pending() and fmod(run.anim_time, 0.2) < 0.1:
		draw_rect(Rect2(0, 0, VIEW.x, 3), _c("cream"))
	LxPixelFont.draw(self, LxStrings.fmt("ARCADE_HUD_LEVEL", [run.prog.level]), Vector2(4, 15), _c("apricot"))
	var t: String = LxStrings.format_time(run.run_time)
	LxPixelFont.draw_centered(self, t, VIEW.x * 0.5, 6.0, _c("cream"))


func _draw_hearts() -> void:
	var p = run.player
	for i in int(p.max_hp):
		var full: bool = i < int(p.hp)
		var at := Vector2(4 + i * 9, 6)
		_heart(at, _c("coral") if full else _c("dusk"), _c("night"))
		if full:
			draw_rect(Rect2(at + Vector2(1, 1), Vector2(1, 1)), _c("rose"))


func _heart(at: Vector2, fill: Color, edge: Color) -> void:
	for y in HEART_ROWS.size():
		var row: String = HEART_ROWS[y]
		for x in row.length():
			if row[x] == "X":
				draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), fill)
			elif (x > 0 and row[x - 1] == "X") or (x < row.length() - 1 and row[x + 1] == "X"):
				draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), edge)


func _draw_score() -> void:
	var s := str(int(shown_score))
	LxPixelFont.draw_right(self, s, VIEW.x - 4.0, 6.0, _c("cream"), 2)


func _draw_combo() -> void:
	if run.combo <= 0:
		return
	var m: int = run.multiplier()
	var colour := "lime" if m < 4 else "gold" if m < 7 else "cream"
	var sc := 2 if _mult_pulse <= 0.0 or LxHudFx.flash_reduced() else 3
	LxPixelFont.draw_right(self, "x%d" % m, VIEW.x - 4.0, 19.0, _c(colour), sc)
	LxPixelFont.draw_right(self, LxStrings.fmt("ARCADE_HUD_COMBO", [run.combo]), VIEW.x - 4.0, 19.0 + 6.0 * sc, _c("stone"))
	var u: float = clampf(run.combo_t / maxf(run.combo_window(), 0.01), 0.0, 1.0)
	var y := 26.0 + 6.0 * sc
	draw_rect(Rect2(VIEW.x - 44.0, y, 40.0, 2.0), _c("dusk"))
	draw_rect(Rect2(VIEW.x - 44.0, y, roundf(40.0 * u), 2.0), _c(colour if u > 0.3 else "coral"))


func _draw_dash() -> void:
	var p = run.player
	var r: float = p.dash_ready()
	var at := Vector2(4, VIEW.y - 9)
	var ink := "gold" if r >= 1.0 else "mauve"
	LxPixelFont.draw(self, LxStrings.text("ARCADE_HUD_DASH"), at, _c(ink))
	draw_rect(Rect2(at + Vector2(20, 1), Vector2(22, 3)), _c("dusk"))
	draw_rect(Rect2(at + Vector2(20, 1), Vector2(roundf(22.0 * r), 3)), _c(ink))


func _draw_pops() -> void:
	var o: Vector2 = run.view.origin()
	for p: Dictionary in _pops:
		var u: float = float(p["t"]) / POP_LIFE
		var at: Vector2 = (p["pos"] as Vector2) - o + Vector2(0, -10.0 * u)
		var c: Color = _c(str(p["colour"])) if u < 0.7 else _c("mauve")
		LxPixelFont.draw_centered(self, str(p["text"]), roundf(at.x), roundf(at.y), c)


func _draw_warns() -> void:
	var o: Vector2 = run.view.origin()
	var centre := VIEW * 0.5
	for w: Dictionary in _warns:
		var d: Vector2 = (w["pos"] as Vector2) - o - centre
		if d.length() < 1.0:
			continue
		var k := minf((centre.x - 6.0) / maxf(absf(d.x), 0.01), (centre.y - 6.0) / maxf(absf(d.y), 0.01))
		var at: Vector2 = (centre + d * minf(k, 1.0)).round()
		var c := _c("coral") if w["kind"] == "owl" else _c("sky")
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(5, 5)), _c("night"))
		draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), c)


func _draw_banners() -> void:
	if _banners.is_empty():
		return
	var b: Dictionary = _banners[0]
	var u: float = float(b["t"]) / BANNER_LIFE
	var p := clampf(minf(u * 6.0, (1.0 - u) * 4.0), 0.0, 1.0)
	LxPixelFont.draw_faded(self, str(b["text"]), Vector2(VIEW.x * 0.5, 44.0), p, str(b["colour"]), 2,
		HORIZONTAL_ALIGNMENT_CENTER)
	if str(b["sub"]) != "":
		LxPixelFont.draw_faded(self, str(b["sub"]), Vector2(VIEW.x * 0.5, 58.0), p, "stone", 1,
			HORIZONTAL_ALIGNMENT_CENTER)


func _on_pop(text: String, pos: Vector2, colour: String) -> void:
	_pops.append({"text": text, "pos": pos, "t": 0.0, "colour": colour})
	if _pops.size() > 24:
		_pops.pop_front()


func _on_stage(k: int) -> void:
	banner(LxStrings.text("ARCADE_STAGE_%d" % mini(k, 4)), LxStrings.fmt("ARCADE_STAGE_BONUS", [k * run.STAGE_BONUS]), "coral")


func _on_debut(id: String) -> void:
	var key := "ARCADE_FOE_" + id.to_upper()
	if LxStrings.has_id(key):
		banner(LxStrings.text(key), "", "apricot")
