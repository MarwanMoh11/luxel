extends RefCounted
## D4J: the Chandelier's moving danger zones, the ones the shared ground decals can't draw (they strike all at once):
## - bands: her promenade circles the rose; the swept ring (an annulus wedge, r_in..r_out between two angles) is drawn
##   filled from the tell's start and strikes as she passes: a Wick in the band is hit when her sweep reaches his angle.
## - candles: while the floor leans, candles roll downhill along full-width rows; each row is drawn as a lane from the
##   lean's tell on, ahead of its candle (rows run with the slope, so the lean's drift never carries Wick into one).
## Every hit goes through the boss's emit_boss_damage (one hit per attack, the FAIR log). Bots read zones().

const PAL: Dictionary = LxPalette.PAL
const CANDLE_R: float = 6.0
const CANDLE_LANE_W: float = 7.0
const STRIKE_S: float = 0.12

var bands: Array[Dictionary] = [] # {c, r_in, r_out, a_from, a_to, t, tell, sweep, hit}
var rows: Array[Dictionary] = [] # {y, x0, x1, dir, t, tell, speed, x, hit, live}
var crystals: Array[Dictionary] = [] # drawing only: a crystal drop falling onto its warned ring {p, t, tell}
var _sheet: LxSpriteSheet = null


func clear() -> void:
	bands.clear(); rows.clear(); crystals.clear()


## Drawing only (the ring decal under it does the warning and the hit): a crystal falls onto `p` over the tell.
func add_crystal(p: Vector2, tell: float) -> void:
	crystals.append({"p": p, "t": 0.0, "tell": tell})


func add_band(c: Vector2, r_in: float, r_out: float, a_from: float, a_to: float, tell: float, sweep: float) -> void:
	bands.append({"c": c, "r_in": r_in, "r_out": r_out, "a_from": a_from, "a_to": a_to, "t": 0.0, "tell": tell, "sweep": sweep, "hit": false})


## A row of the lean: warned from now for `tell` s, then a candle rolls from the uphill end at `speed`.
func add_row(y: float, x0: float, x1: float, dir: float, tell: float, speed: float) -> void:
	var start: float = x0 if dir > 0.0 else x1
	rows.append({"y": y, "x0": x0, "x1": x1, "dir": dir, "t": 0.0, "tell": tell, "speed": speed, "x": start, "hit": false, "live": true})


func swept_angle(bd: Dictionary) -> float:
	var k: float = clampf((float(bd["t"]) - float(bd["tell"])) / maxf(0.05, float(bd["sweep"])), 0.0, 1.0)
	return lerpf(float(bd["a_from"]), float(bd["a_to"]), k)


static func _in_band(bd: Dictionary, p: Vector2, a_lo: float, a_hi: float) -> bool:
	var rel: Vector2 = p - (bd["c"] as Vector2)
	var r: float = rel.length()
	if r < float(bd["r_in"]) or r > float(bd["r_out"]): return false
	var a0: float = minf(a_lo, a_hi)
	var a1: float = maxf(a_lo, a_hi)
	var mid: float = (a0 + a1) * 0.5
	return absf(angle_difference(mid, rel.angle())) <= (a1 - a0) * 0.5 + 0.0001


func tick(b: LxChandelierBoss, dt: float) -> void:
	for i: int in range(crystals.size() - 1, -1, -1):
		crystals[i]["t"] = float(crystals[i]["t"]) + dt
		if float(crystals[i]["t"]) > float(crystals[i]["tell"]) + 0.5: crystals.remove_at(i)
	var has_w: bool = b._has_player()
	var wp: Vector2 = b._get_wick_pos()
	for i: int in range(bands.size() - 1, -1, -1):
		var bd: Dictionary = bands[i]
		bd["t"] = float(bd["t"]) + dt
		var t: float = float(bd["t"])
		if t >= float(bd["tell"]) and not bool(bd["hit"]) and has_w:
			if _in_band(bd, wp, float(bd["a_from"]), swept_angle(bd)):
				bd["hit"] = true
				b.emit_boss_damage((wp - (bd["c"] as Vector2)).normalized(), 1.0, "promenade", b.pos, true)
		if t >= float(bd["tell"]) + float(bd["sweep"]) + STRIKE_S:
			bands.remove_at(i)
	for i: int in range(rows.size() - 1, -1, -1):
		var rw: Dictionary = rows[i]
		rw["t"] = float(rw["t"]) + dt
		if float(rw["t"]) < float(rw["tell"]): continue
		var dir: float = float(rw["dir"])
		rw["x"] = float(rw["x"]) + dir * float(rw["speed"]) * dt
		var cp: Vector2 = Vector2(float(rw["x"]), float(rw["y"]))
		if not bool(rw["hit"]) and has_w and cp.distance_to(wp) <= CANDLE_R + 3.0:
			rw["hit"] = true
			b.emit_boss_damage(Vector2(dir, 0.0), 1.0, "candle_roll", cp, true)
		var past: bool = float(rw["x"]) > float(rw["x1"]) if dir > 0.0 else float(rw["x"]) < float(rw["x0"])
		if past:
			rows.remove_at(i)


func busy() -> bool: return not bands.is_empty() or not rows.is_empty()


## As the boss's own danger zones (bots): a band is a "sector" with a hole; a row a lane ahead of its candle.
func zones() -> Array:
	var out: Array = []
	for bd: Dictionary in bands:
		out.append({"type": "sector", "c": bd["c"], "r_in": bd["r_in"], "r": bd["r_out"], "a0": minf(float(bd["a_from"]), float(bd["a_to"])),
			"a1": maxf(float(bd["a_from"]), float(bd["a_to"])), "t_left": maxf(0.0, float(bd["tell"]) - float(bd["t"]))})
	for rw: Dictionary in rows:
		var y: float = float(rw["y"])
		var dir: float = float(rw["dir"])
		var a: Vector2 = Vector2(float(rw["x"]), y)
		var e: Vector2 = Vector2(float(rw["x1"]) if dir > 0.0 else float(rw["x0"]), y)
		out.append({"type": "lane", "a": a, "b": e, "w": CANDLE_LANE_W, "t_left": maxf(0.0, float(rw["tell"]) - float(rw["t"])), "src": "candle"})
	return out


# ---- drawing (world coordinates; the overlay draws them above the blackout too) ---------------------------------

func draw(ci: CanvasItem, b: LxChandelierBoss, alpha: float = 1.0) -> void:
	var coral: Color = PAL["coral"] as Color
	for bd: Dictionary in bands:
		var t: float = float(bd["t"])
		var tell: float = float(bd["tell"])
		var a0: float = minf(float(bd["a_from"]), float(bd["a_to"]))
		var a1: float = maxf(float(bd["a_from"]), float(bd["a_to"]))
		if t < tell:
			var prog: float = clampf(t / maxf(0.05, tell), 0.0, 1.0)
			LxTellFx.zone_sector(ci, bd["c"] as Vector2, float(bd["r_out"]), a0, a1, coral, alpha, prog, prog > 0.8, float(bd["r_in"]))
		else:
			# the part still to be swept stays filled; the swept part strikes once
			var sa: float = swept_angle(bd)
			var lo: float = minf(sa, float(bd["a_to"]))
			var hi: float = maxf(sa, float(bd["a_to"]))
			if hi - lo > 0.02:
				LxTellFx.zone_sector(ci, bd["c"] as Vector2, float(bd["r_out"]), lo, hi, coral, alpha, 1.0, true, float(bd["r_in"]))
			LxTellFx.strike_sector(ci, bd["c"] as Vector2, float(bd["r_out"]), minf(float(bd["a_from"]), sa), maxf(float(bd["a_from"]), sa), alpha * 0.6, float(bd["r_in"]))
	for cr: Dictionary in crystals:
		_draw_crystal(ci, cr, alpha)
	for rw: Dictionary in rows:
		var y: float = float(rw["y"])
		var dir: float = float(rw["dir"])
		var x: float = float(rw["x"])
		var end_x: float = float(rw["x1"]) if dir > 0.0 else float(rw["x0"])
		var prog2: float = clampf(float(rw["t"]) / maxf(0.05, float(rw["tell"])), 0.0, 1.0)
		LxTellFx.zone_lane(ci, Vector2(x, y), Vector2(end_x, y), CANDLE_LANE_W, coral, alpha, prog2, prog2 >= 1.0)
		if float(rw["t"]) >= float(rw["tell"]):
			_draw_candle(ci, Vector2(x, y), float(rw["t"]), alpha)


func _draw_candle(ci: CanvasItem, p: Vector2, t: float, alpha: float) -> void:
	if _sheet == null: _sheet = LxSpriteSheet.load_sheet("res://luxel/art/props/manor_ballroom.json")
	var fr: int = int(t * 14.0) % 4
	if _sheet != null and _sheet.props.has("floor_candle") and _sheet.draw_prop(ci, p.round(), "floor_candle", 0.0, Color(1, 1, 1, alpha), fr):
		return
	# placeholder: a dark wax candle on its side, a flame flicking round as it rolls
	var pr: Vector2 = p.round()
	ci.draw_rect(Rect2(pr + Vector2(-4.0, -2.0), Vector2(9.0, 4.0)), Color(PAL["plum"] as Color, alpha))
	ci.draw_rect(Rect2(pr + Vector2(-4.0, -2.0), Vector2(9.0, 1.0)), Color(PAL["mauve"] as Color, alpha))
	var fp: Vector2 = pr + Vector2(5.0 if fr < 2 else -5.0, -1.0 - float(fr % 2))
	ci.draw_rect(Rect2(fp, Vector2(1.0, 2.0)), Color(PAL["apricot"] as Color, alpha))


func _draw_crystal(ci: CanvasItem, cr: Dictionary, alpha: float) -> void:
	var t: float = float(cr["t"])
	var tell: float = float(cr["tell"])
	var k: float = clampf(t / maxf(0.05, tell), 0.0, 1.0)
	var land: Vector2 = (cr["p"] as Vector2).round()
	var fr: int = 0 if k < 1.0 else (1 if t < tell + 0.12 else 2)
	var p: Vector2 = land + Vector2(0.0, -roundf(90.0 * (1.0 - k * k))) if fr == 0 else land
	if fr == 0 and k < 0.35: return # it is still up in her crown
	if _sheet == null: _sheet = LxSpriteSheet.load_sheet("res://luxel/art/props/manor_ballroom.json")
	if _sheet != null and _sheet.props.has("crystal_drop") and _sheet.draw_prop(ci, p, "crystal_drop", 0.0, Color(1, 1, 1, alpha), fr):
		return
	ci.draw_rect(Rect2(p + Vector2(-1.0, -6.0), Vector2(3.0, 6.0)), Color(PAL["ice"] as Color, alpha))
