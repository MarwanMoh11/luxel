extends "res://luxel/arcade/ui/arcade_page.gd"
## The chest fanfare (JUICE, ARCADE_VS_SPEC.md 5.6) over the held night (Phase.CHEST): the lid bursts cream to gold
## with a light column (seal_break); each item then spins in on a reel of icons under the column, ticking slower
## and slower (ui_move), and stops on a chime one step higher on the D harmonic minor ladder each time (star_chime),
## with its name and level change under the row; an evolution sweeps the screen gold (hub_medal_gold); last, the
## chest's gold fountains up while the count rolls (shard_tally). Then SPACE: TAKE. A press (accept, dash or a
## click, after the game's 0.5 s guard) before the end shows everything at once; the next one closes the card
## (game.close_chest()). Once all is shown, left/right or the pointer picks an item to read its name.
## Timeline in real seconds: BURST, then ITEM_SECS per item (SPIN_SECS of reel, then a hold), then GOLD_SECS.

const ART := preload("res://luxel/arcade/run/pickups/pickup_art.gd")
const ICONS := preload("res://luxel/arcade/ui/item_icons.gd")
const ITEMS := preload("res://luxel/arcade/run/kit/build_items.gd")
const BURST := 0.4
const ITEM_SECS := 0.9
const SPIN_SECS := 0.62
const GOLD_SECS := 0.9
const SWEEP_SECS := 0.5
const TICK_MIN := 0.05 ## s between reel ticks at the start of a spin...
const TICK_MAX := 0.2 ## ...and at its end
## D harmonic minor from the chime's own note, in semitones: each stop rings the next.
const LADDER: Array[int] = [0, 2, 3, 5, 7, 8, 11, 12, 14, 15]
const CHEST_AT := Vector2(160.0, 140.0)
const CHEST_SCALE := 3.0
const ROW_Y := 66.0
const ROW_GAP := 46.0
const NAME_Y := 92.0
const SUB_Y := 100.0
const GOLD_Y := 118.0
const COINS := 14

var _art: ART
var _items: Array = [] # the reel's items: every entry but the closing gold
var _gold := 0 # the chest's gold (its last entry)
var _t := 0.0 # s since the card opened (jumps to the end on "show all")
var _end := 0.0
var _stopped := 0 # items whose reel has stopped (their chime has rung)
var _tick_t := 0.0 # s since the last reel tick
var _sweep := -1.0 # s since an evolution's sweep began (-1 none)
var _gold_sounded := false
var _reel: Array[String] = [] # icon ids the reel spins through


func open() -> void:
	if _art == null:
		_art = ART.new()
		for id: String in ITEMS.every_id():
			if ICONS.has_icon(id):
				_reel.append(id)
	_items = []
	_gold = 0
	var list: Array = run.chest_items
	for i in list.size():
		var it: Dictionary = list[i]
		if i == list.size() - 1 and str(it.get("kind", "")) == "gold":
			_gold = int(it.get("gold", 0))
		else:
			_items.append(it)
	_t = 0.0
	_stopped = 0
	_tick_t = 0.0
	_sweep = -1.0
	_gold_sounded = false
	screens.sel = -1 # the item whose name shows once all are out (-1: the last stopped); hover and keys set it
	_end = BURST + ITEM_SECS * _items.size() + GOLD_SECS
	run.fx.play("seal_break", 0.0)


func done() -> bool:
	return _t >= _end


func step(delta: float) -> void:
	if _sweep >= 0.0:
		_sweep += delta
		if _sweep > SWEEP_SECS:
			_sweep = -1.0
	if done():
		return
	_t += delta
	_tick_t += delta
	var k := _current()
	if k >= 0 and k < _items.size():
		var u := _spin_u(k)
		if u < 1.0:
			if _tick_t >= lerpf(TICK_MIN, TICK_MAX, u * u):
				_tick_t = 0.0
				run.fx.play("ui_move", 0.0, 1.0 + 0.3 * (1.0 - u))
	while _stopped < _items.size() and _spin_u(_stopped) >= 1.0:
		_stop(_stopped, true)
	if not _gold_sounded and _t >= _gold_start():
		_gold_sounded = true
		if _gold > 0:
			run.fx.play("shard_tally", 0.0)


## Item `k`'s reel stops: its chime (one step up the ladder), an evolution's sweep. `sound` off for "show all".
func _stop(k: int, sound: bool) -> void:
	_stopped = k + 1
	var evo := str((_items[k] as Dictionary).get("kind", "")) == "evolution"
	if not sound:
		return
	run.fx.play("star_chime", 0.0, pow(2.0, float(LADDER[k % LADDER.size()]) / 12.0))
	if evo:
		_sweep = 0.0
		run.fx.play("hub_medal_gold", 0.0)


## The item being revealed now (-1 during the burst, _items.size() once the gold flows).
func _current() -> int:
	if _t < BURST:
		return -1
	return mini(int((_t - BURST) / ITEM_SECS), _items.size())


## 0..1 through item `k`'s spin.
func _spin_u(k: int) -> float:
	return clampf((_t - BURST - ITEM_SECS * k) / SPIN_SECS, 0.0, 1.0)


func _gold_start() -> float:
	return BURST + ITEM_SECS * _items.size()


func key(k: String, mouse: Vector2) -> void:
	match k:
		"accept", "dash", "click":
			if k == "click" and done():
				var h := hit(mouse)
				if h >= 0 and h != screens.sel:
					screens.sel = h
					return
			if not done():
				_show_all()
			else:
				game.close_chest()
		"left":
			_move(-1)
		"right":
			_move(1)


func _move(d: int) -> void:
	if not done() or _items.size() < 2:
		return
	var at: int = screens.sel if screens.sel >= 0 else _items.size() - 1
	screens.sel = posmod(at + d, _items.size())
	run.fx.play("ui_move", 0.0)


## Everything at once (one chime for all, the sweep if anything evolved).
func _show_all() -> void:
	var evo := false
	for k in range(_stopped, _items.size()):
		_stop(k, false)
		evo = evo or str((_items[k] as Dictionary).get("kind", "")) == "evolution"
	_t = _end
	if evo:
		_sweep = 0.0
		run.fx.play("hub_medal_gold", 0.0)
	else:
		run.fx.play("star_chime", 0.0, pow(2.0, 7.0 / 12.0))
	if not _gold_sounded:
		_gold_sounded = true
		if _gold > 0:
			run.fx.play("shard_tally", 0.0)


func hit(p: Vector2) -> int:
	if not done():
		return -1
	for k in _items.size():
		if Rect2(_slot(k) - Vector2(16, 16), Vector2(32, 32)).has_point(p):
			return k
	return -1


## The centre of item `k`'s slot in the row.
func _slot(k: int) -> Vector2:
	var n := _items.size()
	return Vector2(roundf(160.0 + (float(k) - float(n - 1) * 0.5) * ROW_GAP), ROW_Y)


func draw(ci: Node2D) -> void:
	screens.dim(0.6)
	_draw_column(ci)
	_draw_chest(ci)
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_J_CHEST"), 160.0, 14.0, c("gold"), 2)
	for k in _items.size():
		_draw_item(ci, k)
	_draw_name(ci)
	_draw_gold(ci)
	_draw_sweep(ci)
	var line := "ARCADE_J_TAKE" if done() else "ARCADE_J_SHOW"
	if done() and not screens.blink():
		return
	LxPixelFont.draw_centered(ci, LxStrings.text(line), 160.0, 168.0, c("cream" if done() else "stone"))


## The light column out of the chest: wide and cream in the burst, then a steady gold shaft with motes climbing.
func _draw_column(ci: Node2D) -> void:
	var top := CHEST_AT.y - 14.0
	var y0 := -LxView.pad_y()
	var u := clampf(_t / BURST, 0.0, 1.0)
	var w := roundf(lerpf(4.0, 22.0, u)) if _t < BURST else 14.0
	var shaft: Color = c("gold")
	shaft.a = 0.35 if _t >= BURST else 0.55
	ci.draw_rect(Rect2(roundf(160.0 - w * 0.5), y0, w, top - y0), shaft)
	var core: Color = c("cream" if _t < BURST else "apricot")
	core.a = 0.6
	ci.draw_rect(Rect2(158.0, y0, 4.0, top - y0), core)
	var e: float = screens.elapsed
	for k in 8:
		var y := top - fposmod(float(k) * 19.0 + e * 46.0, top - y0)
		var x := 160.0 + (5.0 if k % 2 == 0 else -6.0) + float(k % 3) - 1.0
		ci.draw_rect(Rect2(roundf(x), roundf(y), 1.0, 1.0), c("cream"))


## The chest, 3x, its lid flung up in the burst (the open frame with a cream flash on the band).
func _draw_chest(ci: Node2D) -> void:
	var sz := _art.size(ART.Kind.CHEST) * CHEST_SCALE
	var lift := 0.0
	if _t < BURST:
		lift = -roundf(6.0 * sin(clampf(_t / BURST, 0.0, 1.0) * PI))
	var top := (CHEST_AT - sz * 0.5 + Vector2(0, lift)).round()
	ci.draw_rect(Rect2(top.x + 3.0, CHEST_AT.y + sz.y * 0.5 - 1.0, sz.x - 6.0, 3.0), c("void"))
	var frame := 1 if fmod(screens.elapsed, 0.9) < 0.18 or _t < BURST else 0
	ci.draw_texture_rect_region(_art.texture, Rect2(top, sz),
		Rect2(Vector2(frame * ART.CELL, ART.Kind.CHEST * ART.CELL), _art.size(ART.Kind.CHEST)))
	if _t < BURST * 0.6 and not LxHudFx.flash_reduced():
		var f: Color = c("cream")
		f.a = 0.5 * (1.0 - _t / (BURST * 0.6))
		ci.draw_rect(Rect2(top - Vector2(4, 4), sz + Vector2(8, 8)), f)


func _draw_item(ci: Node2D, k: int) -> void:
	var at := _slot(k)
	if _t < BURST + ITEM_SECS * k:
		ci.draw_rect(Rect2(at - Vector2(13, 13), Vector2(27, 27)), c("night"), false, 1.0)
		return
	var it: Dictionary = _items[k]
	var stopped := k < _stopped
	var on := stopped and (k == _reading())
	var frame_c := "gold" if on else "mauve" if stopped else "apricot"
	ci.draw_rect(Rect2(at - Vector2(16, 16), Vector2(33, 33)), c("void"))
	ci.draw_rect(Rect2(at - Vector2(16, 16), Vector2(33, 33)), c(frame_c), false, 1.0)
	if not stopped:
		# the reel: icons scroll down through the window, slowing; the strip is clipped to the frame by drawing
		# only the icon nearest the window's centre plus a slice line
		var u := _spin_u(k)
		var turns := 10.0 * (1.0 - (1.0 - u) * (1.0 - u) * (1.0 - u))
		var idx := int(turns) % maxi(_reel.size(), 1)
		var id := _reel[(idx + k * 3) % _reel.size()] if not _reel.is_empty() else "gold"
		var off := roundf((turns - floorf(turns)) * 6.0)
		ICONS.draw_icon(ci, id, at + Vector2(0, off - 3.0), false, 0.0)
		ci.draw_rect(Rect2(at + Vector2(-15, -15), Vector2(31, 3)), c("void"))
		ci.draw_rect(Rect2(at + Vector2(-15, 13), Vector2(31, 3)), c("void"))
		return
	var kind := str(it.get("kind", ""))
	var id := str(it.get("evolved_into", "")) if kind == "evolution" else str(it.get("id", ""))
	if kind == "gold" and not ICONS.has_icon(id):
		_art.draw(ci, ART.Kind.BAG, 0, at)
	else:
		ICONS.draw_icon(ci, id, at, on, screens.elapsed)
	var tag := ""
	var tag_c := "cream"
	match kind:
		"evolution":
			tag = LxStrings.text("ARCADE_J_EVOLVED")
			tag_c = "gold"
		"gold":
			tag = LxStrings.fmt("ARCADE_J_GOLD", [int(it.get("gold", 0))])
			tag_c = "gold"
		_:
			if int(it.get("from", 0)) <= 0:
				tag = LxStrings.text("ARCADE_J_NEW")
				tag_c = "lime"
			else:
				tag = LxStrings.fmt("ARCADE_HUD_LEVEL", [int(it.get("to", 0))])
	LxPixelFont.draw_centered(ci, tag, at.x, at.y + 19.0, c(tag_c))


## The item whose name shows: the one picked (hover, left / right) once all are out, else the last stopped.
func _reading() -> int:
	var s: int = screens.sel
	return s if done() and s >= 0 and s < _items.size() else _stopped - 1


## The name (and level change) of the item being read: the last stopped one, or the one picked once all show.
func _draw_name(ci: Node2D) -> void:
	if _stopped <= 0:
		return
	var it: Dictionary = _items[_reading()]
	var kind := str(it.get("kind", ""))
	var id := str(it.get("id", ""))
	if kind == "evolution":
		var into := str(it.get("evolved_into", ""))
		LxPixelFont.draw_centered(ci, ITEMS.name_of(into), 160.0, NAME_Y + 6.0, c("gold"))
		LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_J_EVOLVED"), 160.0, SUB_Y + 6.0, c("apricot"))
		return
	LxPixelFont.draw_centered(ci, ITEMS.name_of(id), 160.0, NAME_Y + 6.0, c("cream"))
	if kind != "gold":
		LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_J_LEVEL", [int(it.get("from", 0)), int(it.get("to", 0))]),
			160.0, SUB_Y + 6.0, c("lime"))


## The gold fountain: coins arc out of the chest, the count rolls up to the chest's gold.
func _draw_gold(ci: Node2D) -> void:
	if _gold <= 0 or _t < _gold_start():
		return
	var u := clampf((_t - _gold_start()) / GOLD_SECS, 0.0, 1.0)
	if u < 1.0:
		for k in COINS:
			var s := clampf(u * 1.6 - float(k) / COINS * 0.6, 0.0, 1.0)
			if s <= 0.0 or s >= 1.0:
				continue
			var dir := -1.0 if k % 2 == 0 else 1.0
			var spread := 10.0 + float((k * 7) % 5) * 9.0
			var p := CHEST_AT + Vector2(dir * spread * s, -14.0 - 46.0 * s + 52.0 * s * s)
			_art.draw(ci, ART.Kind.COIN, int(s * 6.0) % 2, p)
	var shown := roundi(float(_gold) * (1.0 - (1.0 - u) * (1.0 - u)))
	LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_J_GOLD", [shown]), 160.0, GOLD_Y, c("gold"), 2)


## An evolution's sweep: a gold band crossing the screen left to right (a thin line with reduced flashes).
func _draw_sweep(ci: Node2D) -> void:
	if _sweep < 0.0:
		return
	var u := _sweep / SWEEP_SECS
	var bounds := LxArcade.screen_rect(ci)
	var x := roundf(lerpf(bounds.position.x - 40.0, bounds.end.x + 40.0, u))
	if LxHudFx.flash_reduced():
		ci.draw_rect(Rect2(x, bounds.position.y, 2, bounds.size.y), c("gold"))
		return
	var band: Color = c("gold")
	band.a = 0.45 * (1.0 - u)
	ci.draw_rect(Rect2(x - 24.0, bounds.position.y, 48, bounds.size.y), band)
	var core: Color = c("cream")
	core.a = 0.6 * (1.0 - u)
	ci.draw_rect(Rect2(x - 3.0, bounds.position.y, 6, bounds.size.y), core)
