extends Node2D
## The arcade's play HUD (a 320x180 layout; on a phone its corners move to the real, safe edges: _l, _r, _b; JUICE, ARCADE_VS_SPEC.md 5.5): the lantern's gauge
## along the top (cream while a level-up waits), hearts (and TIN WARD's ring when charged), the level, the clock large
## and centred, the night's kills and gold rolling up, the minute boss's bar, the score rolling up, the combo and its
## draining bar, the weapon and passive slots with their level bars (a gold corner when an evolution is ready), the
## dash's readiness, banners (events.banner: bosses, events, the dawn), score pop-ups over the world, and edge pips
## for threats off screen: owls locking on, magpies, and in gold elites, bosses and chests. Last Light palette only.

const VIEW := Vector2(320.0, 180.0)
const TOUCH := preload("res://luxel/arcade/arcade_touch.gd")
const PAUSE_W := 20.0 # px the touch pause button takes in the top right corner
const ICONS := preload("res://luxel/arcade/ui/item_icons.gd")
const ROLL_RATE := 9.0 # a rolling counter closes this fraction of its gap per second (and at least 1 a frame)
const POP_LIFE := 0.9
const BANNER_LIFE := 2.6
const WARN_LIFE := 0.2
const HEART_ROWS: Array[String] = [".XX.XX.", "XXXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."]
const SLOT_W := 10
const GAUGE_H := 5.0 # px, over a 1 px void line
const TOP := 2.0 # px everything under the gauge sits lower than 5.5 says (the gauge was 3 px)
const BOSS_NAME_Y := 30.0 # 5.5 says y 21 / 27; moved under the kills and gold row (y 18), which it would cover
const BOSS_BAR_Y := 36.0
const BOSS_BAR_W := 120.0

var run ## arcade_run.gd
var best := 0 ## the best score before this run (NEW BEST shows once it is passed)
var shown_score := 0.0
var shown_kills := 0.0
var shown_gold := 0.0
var _pops: Array[Dictionary] = [] # {text, pos (world), t, colour}
var _banners: Array[Dictionary] = [] # {text, sub, t, colour}
var _warns: Array[Dictionary] = [] # {pos (world), kind, t}
var _best_said := false
var _flash := 0.0 # s of the hurt flash left
var _mult_pulse := 0.0
var _gold_pulse := 0.0
var _last_mult := 1
var _fill := 0.0 # the gauge's gold, catching up with the light taken (the gap shows cream)
var _fill_level := 0
var _xp_pulse := 0.0
var _chests := PackedVector2Array()
var _l := 0.0 # the left group's shift to the safe left edge
var _r := 320.0 # the right group's edge (left of II on touch)
var _b := 0.0 # the bottom group's lift over the safe bottom edge


func setup(r) -> void:
	run = r
	run.popped.connect(_on_pop)
	run.hurt.connect(func(_hp: int) -> void: _flash = 0.25)
	if run.events != null:
		run.events.xp_gained.connect(func(_v: float) -> void: _xp_pulse = 0.14)
		run.events.banner.connect(banner)
		run.events.gold_changed.connect(func(_t: int, d: int) -> void: _gold_pulse = 0.25 if d > 0 else _gold_pulse)


func reset(best_score: int) -> void:
	best = best_score
	shown_score = 0.0
	shown_kills = 0.0
	shown_gold = 0.0
	_pops.clear()
	_banners.clear()
	_warns.clear()
	_best_said = false
	_flash = 0.0
	_last_mult = 1
	_fill = 0.0
	_xp_pulse = 0.0


## An off-screen threat at world `pos` (owl locking on, magpie): an edge pip for a moment.
func warn(pos: Vector2, kind: String) -> void:
	for w: Dictionary in _warns:
		if w["kind"] == kind and (w["pos"] as Vector2).distance_to(pos) < 24.0:
			w["pos"] = pos
			w["t"] = 0.0
			return
	_warns.append({"pos": pos, "kind": kind, "t": 0.0})


## A banner across the upper middle: `text` large, `sub` small under it, `colour` a palette name.
func banner(text: String, sub: String, colour: String) -> void:
	_banners.append({"text": text, "sub": sub, "t": 0.0, "colour": colour if LxPalette.PAL.has(colour) else "gold"})
	if _banners.size() > 4:
		_banners.pop_front()


func _roll(shown: float, target: float, delta: float) -> float:
	var gap := target - shown
	if gap > 0.0:
		return minf(target, shown + maxf(gap * ROLL_RATE * delta, 1.0))
	return target


func _process(delta: float) -> void:
	if run == null:
		return
	shown_score = _roll(shown_score, float(run.score), delta)
	shown_kills = _roll(shown_kills, float(run.kills()), delta)
	shown_gold = _roll(shown_gold, float(_gold()), delta)
	if not run.paused:
		for p: Dictionary in _pops:
			p["t"] = float(p["t"]) + delta
		_pops = _pops.filter(func(p: Dictionary) -> bool: return float(p["t"]) < POP_LIFE)
		if not _banners.is_empty(): # one at a time: a queued banner waits its turn and gets its whole life
			_banners[0]["t"] = float(_banners[0]["t"]) + delta
			if float(_banners[0]["t"]) >= BANNER_LIFE:
				_banners.pop_front()
		for w: Dictionary in _warns:
			w["t"] = float(w["t"]) + delta
		_warns = _warns.filter(func(w: Dictionary) -> bool: return float(w["t"]) < WARN_LIFE)
		_flash = maxf(_flash - delta, 0.0)
		_mult_pulse = maxf(_mult_pulse - delta, 0.0)
		_gold_pulse = maxf(_gold_pulse - delta, 0.0)
		_xp_pulse = maxf(_xp_pulse - delta, 0.0)
		var f: float = clampf(run.prog.fill(), 0.0, 1.0)
		if int(run.prog.level) != _fill_level or f < _fill: # a new level: the gauge starts over
			_fill_level = int(run.prog.level)
			_fill = 0.0
		_fill = minf(f, _fill + maxf((f - _fill) * 7.0, 0.05) * delta)
	var m: int = run.multiplier()
	if m > _last_mult:
		_mult_pulse = 0.35
	_last_mult = m
	if not _best_said and best > 0 and run.score > best and run.started:
		_best_said = true
		banner(LxStrings.text("ARCADE_NEW_BEST"), "", "gold")
		run.fx.play("hub_medal_gold", 0.0)
	queue_redraw()


func _gold() -> int:
	return 0 if run.pickups == null else int(run.pickups.gold)


func _draw() -> void:
	if run == null or not run.started:
		return
	_l = LxView.safe_l - LxView.pad() if LxView.look else LxView.hud_left()
	_r = LxView.width() - LxView.pad() - LxView.safe_r if LxView.look else VIEW.x + LxView.hud_right()
	_r -= PAUSE_W if TOUCH.touchy() else 0.0
	_b = LxView.safe_b - LxView.pad_y()
	if LxView.look: draw_set_transform(Vector2(0, -LxView.pad_y()))
	_draw_gauge()
	_draw_hearts()
	_draw_counts()
	if not LxView.look or not run.frozen: _draw_boss()
	_draw_score()
	_draw_combo()
	draw_set_transform(Vector2.ZERO)
	_draw_slots()
	_draw_dash()
	_draw_lamps()
	_draw_pops()
	_draw_warns()
	if not LxView.look or not run.frozen: _draw_banners()
	if LxView.look: draw_set_transform(Vector2.ZERO)
	if _flash > 0.0 and not LxHudFx.flash_reduced():
		var c: Color = LxPalette.PAL["coral"]
		c.a = 0.35 * _flash / 0.25
		draw_rect(LxArcade.screen_rect(self), c, false, 2.0)


func _c(name: String) -> Color:
	return LxPalette.PAL[name]


func _draw_gauge() -> void:
	var x0 := LxArcade.screen_rect(self).position.x
	var full := LxView.width()
	draw_rect(Rect2(x0, 0, full, GAUGE_H + 1.0), _c("void"))
	draw_rect(Rect2(x0, 0, full, GAUGE_H), _c("dusk"))
	var got := roundf(full * clampf(run.prog.fill(), 0.0, 1.0))
	var w := minf(roundf(full * _fill), got)
	if got > w: # just taken
		draw_rect(Rect2(x0 + w, 0, got - w, GAUGE_H), _c("cream"))
	if w > 0.0:
		draw_rect(Rect2(x0, 0, w, GAUGE_H), _c("gold"))
		draw_rect(Rect2(x0, 0, w, 1), _c("cream"))
		draw_rect(Rect2(x0, GAUGE_H - 1.0, w, 1), _c("apricot"))
	if got > 0.0 and _xp_pulse > 0.0: # the tip glints with every gem
		draw_rect(Rect2(x0 + got - 1.0, 0, 3, GAUGE_H + 1.0), _c("cream"))
	if run.levelup_pending() and fmod(run.anim_time, 0.2) < 0.1:
		draw_rect(Rect2(x0, 0, full, GAUGE_H), _c("cream"))
	draw_set_transform(Vector2(0.0, TOP - LxView.pad_y()))
	LxPixelFont.draw(self, LxStrings.fmt("ARCADE_HUD_LEVEL", [run.prog.level]), Vector2(_l + 4, 15), _c("apricot"))
	var t: String = LxStrings.format_time(run.run_time)
	LxPixelFont.draw_centered(self, t, VIEW.x * 0.5, 5.0, _c("cream"), 2)


func _draw_hearts() -> void:
	var p = run.player
	var n := int(p.max_hp)
	for i in n:
		var full: bool = i < int(p.hp)
		var at := Vector2(_l + 4 + i * 9, 6)
		_heart(at, _c("coral") if full else _c("dusk"), _c("night"))
		if full:
			draw_rect(Rect2(at + Vector2(1, 1), Vector2(1, 1)), _c("rose"))
	if p.has_method("ward_ready") and p.ward_ready():
		var c := Vector2(_l + 4 + n * 9 + 3, 9)
		draw_arc(c, 3.0, 0.0, TAU, 12, _c("ice"), 1.0)
		draw_rect(Rect2(c - Vector2(0, 1), Vector2(1, 2)), _c("sky"))


func _heart(at: Vector2, fill: Color, edge: Color) -> void:
	for y in HEART_ROWS.size():
		var row: String = HEART_ROWS[y]
		for x in row.length():
			if row[x] == "X":
				draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), fill)
			elif (x > 0 and row[x - 1] == "X") or (x < row.length() - 1 and row[x + 1] == "X"):
				draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), edge)


## Kills (right-aligned to x 156) and the night's gold (from x 164), y 18.
func _draw_counts() -> void:
	var k := str(int(shown_kills))
	LxPixelFont.draw_right(self, k, 156.0, 18.0, _c("stone"))
	var kx := 156.0 - LxPixelFont.width(k) - 5.0
	draw_rect(Rect2(kx + 1, 18, 1, 1), _c("mauve"))
	draw_rect(Rect2(kx, 19, 3, 1), _c("mauve"))
	draw_rect(Rect2(kx, 20, 1, 1), _c("mauve"))
	draw_rect(Rect2(kx + 2, 20, 1, 1), _c("mauve"))
	var g := 164.0
	draw_rect(Rect2(g, 18, 3, 3), _c("apricot"))
	draw_rect(Rect2(g + 1, 18, 1, 3), _c("gold"))
	draw_rect(Rect2(g, 19, 3, 1), _c("gold"))
	draw_rect(Rect2(g + 1, 19, 1, 1), _c("cream"))
	LxPixelFont.draw(self, str(int(shown_gold)), Vector2(g + 5, 18), _c("cream" if _gold_pulse > 0.0 else "gold"))


func _draw_boss() -> void:
	if run.horde == null:
		return
	var bars: Array = run.horde.bosses()
	if bars.is_empty():
		return
	var b: Dictionary = bars[0]
	var name_id := str(b.get("name", ""))
	var label := LxStrings.text(name_id) if LxStrings.has_id(name_id) else name_id
	LxPixelFont.draw_centered(self, label, VIEW.x * 0.5, BOSS_NAME_Y, _c("gold"))
	var x := roundf((VIEW.x - BOSS_BAR_W) * 0.5)
	var u := clampf(float(b.get("hp", 0)) / maxf(float(b.get("max_hp", 1)), 1.0), 0.0, 1.0)
	draw_rect(Rect2(x - 1, BOSS_BAR_Y - 1, BOSS_BAR_W + 2, 5), _c("void"))
	draw_rect(Rect2(x, BOSS_BAR_Y, BOSS_BAR_W, 3), _c("dusk"))
	draw_rect(Rect2(x, BOSS_BAR_Y, roundf(BOSS_BAR_W * u), 3), _c("coral"))
	draw_rect(Rect2(x, BOSS_BAR_Y, roundf(BOSS_BAR_W * u), 1), _c("apricot"))
	if bars.size() > 1:
		LxPixelFont.draw(self, "+%d" % (bars.size() - 1), Vector2(x + BOSS_BAR_W + 4, BOSS_BAR_Y - 1), _c("stone"))


func _draw_score() -> void:
	LxPixelFont.draw_right(self, str(int(shown_score)), _r - 4.0, 6.0, _c("cream"), 2)


func _draw_combo() -> void:
	if run.combo <= 0:
		return
	var m: int = run.multiplier()
	var colour := "lime" if m < 4 else "gold" if m < 7 else "cream"
	var sc := 2 if _mult_pulse <= 0.0 or LxHudFx.flash_reduced() else 3
	LxPixelFont.draw_right(self, "x%d" % m, _r - 4.0, 19.0, _c(colour), sc)
	LxPixelFont.draw_right(self, LxStrings.fmt("ARCADE_HUD_COMBO", [run.combo]), _r - 4.0, 19.0 + 6.0 * sc, _c("stone"))
	var u: float = clampf(run.combo_t / maxf(run.combo_window(), 0.01), 0.0, 1.0)
	var y := 26.0 + 6.0 * sc
	draw_rect(Rect2(_r - 44.0, y, 40.0, 2.0), _c("dusk"))
	draw_rect(Rect2(_r - 44.0, y, roundf(40.0 * u), 2.0), _c(colour if u > 0.3 else "coral"))


## Weapons at (4, 159), passives at (4, 170): a 9x9 picture each, a 1 px level bar under it (y 168 / 179).
func _draw_slots() -> void:
	if run.build == null:
		return
	var list: Array = run.build.slots()
	var wi := 0
	var pi := 0
	for s: Dictionary in list:
		var weapon := str(s.get("kind", "")) == "weapon"
		var i := wi if weapon else pi
		if i >= 6:
			continue
		var at := Vector2(_l + 4 + i * SLOT_W, (159 if weapon else 170) - _b)
		draw_rect(Rect2(at - Vector2.ONE, Vector2(11, 11)), _c("void"))
		ICONS.draw_small(self, str(s.get("icon", s.get("id", ""))), at)
		var lv := int(s.get("level", 0))
		var mx := maxi(int(s.get("max", 1)), 1)
		var bar_y := at.y + 9.0
		draw_rect(Rect2(at.x, bar_y, 9, 1), _c("dusk"))
		draw_rect(Rect2(at.x, bar_y, roundf(9.0 * float(lv) / float(mx)), 1),
			_c("gold" if bool(s.get("evolved", false)) else "cream" if lv >= mx else "lime"))
		if bool(s.get("ready", false)) and fmod(run.anim_time, 0.6) < 0.45:
			draw_rect(Rect2(at + Vector2(6, -1), Vector2(4, 1)), _c("gold"))
			draw_rect(Rect2(at + Vector2(9, -1), Vector2(1, 4)), _c("gold"))
		if weapon:
			wi += 1
		else:
			pi += 1


func _draw_dash() -> void:
	var p = run.player
	var r: float = p.dash_ready()
	var at := Vector2(_l + 70, 171 - _b)
	var ink := "gold" if r >= 1.0 else "mauve"
	LxPixelFont.draw(self, LxStrings.text("ARCADE_HUD_DASH"), at, _c(ink))
	draw_rect(Rect2(at + Vector2(20, 1), Vector2(22, 3)), _c("dusk"))
	draw_rect(Rect2(at + Vector2(20, 1), Vector2(roundf(22.0 * r), 3)), _c(ink))


## Relight the night: one small lamp per arena lamp, bottom right (dark, lit, or flickering as the dark takes it),
## and an edge pip in rose toward a flickering lamp off screen (reach its post in time to save it).
func _draw_lamps() -> void:
	var lamps = run.lamps
	if lamps == null:
		return
	var n: int = lamps.count()
	var at := Vector2(_r - 4.0 - n * 5.0, 171.0 - _b)
	var blink := fmod(run.anim_time, 0.25) < 0.125
	for i in n:
		var x := at.x + i * 5.0
		var lit: bool = lamps.is_lit(i)
		var doomed: bool = lit and lamps.dooming(i)
		var glass := "rose" if doomed and blink else "wine" if doomed else "apricot" if lit else "night"
		draw_rect(Rect2(x, at.y, 3, 4), _c("void"))
		draw_rect(Rect2(x + 1, at.y + 4, 1, 2), _c("mauve"))
		draw_rect(Rect2(x, at.y, 3, 3), _c(glass))
		if lit and not doomed:
			draw_rect(Rect2(x + 1, at.y + 1, 1, 1), _c("cream"))
		else:
			draw_rect(Rect2(x, at.y, 3, 1), _c("dusk"))
	var o: Vector2 = run.view.origin() - LxArcade.screen_rect(self).position
	var rect: Rect2 = run.view_rect()
	for i in n:
		if lamps.is_lit(i) and lamps.dooming(i) and not rect.has_point(lamps.pos(i)):
			_pip(lamps.pos(i) - o, "rose", false)


func _draw_pops() -> void:
	var o: Vector2 = run.view.origin() - LxArcade.screen_rect(self).position
	for p: Dictionary in _pops:
		var u: float = float(p["t"]) / POP_LIFE
		var at: Vector2 = (p["pos"] as Vector2) - o + Vector2(0, -10.0 * u)
		var c: Color = _c(str(p["colour"])) if u < 0.7 else _c("mauve")
		LxPixelFont.draw_centered(self, str(p["text"]), roundf(at.x), roundf(at.y), c)


func _draw_warns() -> void:
	var o: Vector2 = run.view.origin() - LxArcade.screen_rect(self).position
	for w: Dictionary in _warns:
		_pip((w["pos"] as Vector2) - o, "coral" if w["kind"] == "owl" else "sky", false)
	var rect: Rect2 = run.view_rect()
	for e in run.enemies:
		if e.dead or not (e.has_meta("lx_elite") or e.has_meta("lx_boss")) or rect.has_point(e.pos):
			continue
		_pip(e.pos - o, "gold", e.has_meta("lx_boss"))
	if run.pickups != null:
		run.pickups.items.chests(_chests)
		for c in _chests:
			if not rect.has_point(c):
				_pip(c - o, "apricot", false)


## An edge pip toward screen point `p` (off screen): `big` for a boss.
func _pip(p: Vector2, colour: String, big: bool) -> void:
	var centre := VIEW * 0.5
	var d := p - centre
	if d.length() < 1.0:
		return
	var half_x := LxView.width() * 0.5 - maxf(LxView.safe_l, LxView.safe_r)
	var k := minf((half_x - 6.0) / maxf(absf(d.x), 0.01), (centre.y + LxView.pad_y() - 6.0) / maxf(absf(d.y), 0.01))
	var at: Vector2 = (centre + d * minf(k, 1.0)).round()
	var h := 3 if big else 2
	draw_rect(Rect2(at - Vector2(h, h), Vector2(h * 2 + 1, h * 2 + 1)), _c("night"))
	draw_rect(Rect2(at - Vector2(h - 1, h - 1), Vector2(h * 2 - 1, h * 2 - 1)), _c(colour))


func _draw_banners() -> void:
	if _banners.is_empty():
		return
	var b: Dictionary = _banners[0]
	var u: float = float(b["t"]) / BANNER_LIFE
	var p := clampf(minf(u * 6.0, (1.0 - u) * 4.0), 0.0, 1.0)
	# A dark band under the words, so damage numbers and swarm sparks behind them never read as letters.
	var band_h := 28.0 if str(b["sub"]) != "" else 16.0
	var band := Color(_c("void"), 0.72 * p)
	if LxView.look:
		draw_set_transform(Vector2(0, -LxView.pad_y()))
		draw_rect(Rect2(-LxView.pad(), 41.0, LxView.width(), band_h), band)
	else:
		draw_rect(Rect2(0.0, 41.0, VIEW.x, band_h), band)
	LxPixelFont.draw_faded(self, str(b["text"]), Vector2(VIEW.x * 0.5, 44.0), p, str(b["colour"]), 2,
		HORIZONTAL_ALIGNMENT_CENTER)
	if str(b["sub"]) != "":
		LxPixelFont.draw_faded(self, str(b["sub"]), Vector2(VIEW.x * 0.5, 58.0), p, "stone", 1,
			HORIZONTAL_ALIGNMENT_CENTER)


func _on_pop(text: String, pos: Vector2, colour: String) -> void:
	_pops.append({"text": text, "pos": pos, "t": 0.0, "colour": colour})
	if _pops.size() > 24:
		_pops.pop_front()
