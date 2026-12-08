extends RefCounted
## D7 CHANDCLAR (blind round 5, C #1: "the boss bar looks like the primary objective and gives almost no feedback
## during the first chain sequence"): the Chandelier's bar while her chains hold her (payload: chandelier_ordeal.gd
## bar_pips, through hud.gd's `pips`; drawn by boss_hud.gd after the bar itself).
## - The share of her life the chains still hold (her HP floor) is drawn CHAINED: plum under a row of iron links, so a
##   full bar no longer reads as the target. Each torn chain unchains a quarter; that segment flashes open.
## - Four shackle icons sit ON the bar, one a guy chain (left to right by pillar). Each has three link cells that fill
##   gold bolt by bolt (3 bolts a link); the frame is gold while War's window runs, ice (white-hot) for a beat when a link
##   cracks (the struck cell flashes), grey for a beat when a bolt clinks off cold iron, coral once cracked through
##   (sky while Dusk's clamps hold it). A tear snaps the icon in two, the halves spring apart and stay broken.
## - Her open heart rims the open part of the bar gold: shoot now.
## Reduced flashes: no growth, no spring, steady colours. Colours from the 20 (LxPalette.PAL).

const ICON_W: float = 21.0
const ICON_H: float = 11.0
const PULSE_S: float = 0.32
const DULL_S: float = 0.22
const SNAP_S: float = 0.5
const OPEN_FLASH_S: float = 0.7


static func draw(ci: CanvasItem, e: Dictionary, p: Dictionary, xy: Vector2, bar_w: float, bar_h: float) -> void:
	var pal: Dictionary = LxPalette.PAL
	var fred: bool = LxHudFx.flash_reduced()
	var t: float = float(Time.get_ticks_msec()) * 0.001
	var mh: float = maxf(1.0, float(e.get("max_hp", 1.0)))
	var cur: float = clampf(float(e.get("hp", 0.0)) / mh, 0.0, 1.0)
	var fl: float = clampf(float(p.get("floor", 0.0)), 0.0, 1.0)
	var ix: float = xy.x + 2.0
	var iw: float = bar_w - 4.0
	var iy: float = xy.y + 2.0
	var ih: float = bar_h - 4.0
	# the chained part of her life: plum under iron links
	var lw: float = floorf(iw * minf(fl, cur))
	if lw > 0.0:
		ci.draw_rect(Rect2(ix, iy, lw, ih), pal["plum"] as Color)
		ci.draw_rect(Rect2(ix, iy + floorf(ih * 0.5), lw, 1.0), pal["night"] as Color)
		var xx: float = 1.0
		while xx + 3.0 <= lw:
			ci.draw_rect(Rect2(ix + xx, iy + 1.0, 3.0, ih - 2.0), pal["stone"] as Color) # a link seen side-on
			ci.draw_rect(Rect2(ix + xx + 1.0, iy + 1.0, 1.0, ih - 2.0), pal["dusk"] as Color) # its hole
			xx += 5.0
		if fl < 0.999: # the lock's edge, where the chains stop holding
			ci.draw_rect(Rect2(ix + lw, xy.y + 1.0, 1.0, bar_h - 2.0), pal["mauve"] as Color)
	# a segment the chains just let go: it flashes open
	var fresh: float = 99.0
	for c: Variant in (p.get("chains", []) as Array):
		if c is Dictionary and bool((c as Dictionary).get("cut", false)):
			fresh = minf(fresh, float((c as Dictionary).get("cut_age", 99.0)))
	var step: float = float(p.get("step", 0.0))
	if fresh < OPEN_FLASH_S and step > 0.0:
		var k: float = 1.0 - fresh / OPEN_FLASH_S
		var sx: float = ix + floorf(iw * fl)
		var sw: float = minf(floorf(iw * step), ix + iw - sx)
		if sw > 0.0:
			ci.draw_rect(Rect2(sx, iy, sw, ih), Color(pal["cream"] as Color, (0.7 if fred else 0.9) * k))
			if not fred: # the iron falling off it
				for i: int in range(5):
					var dx: float = sx + sw * (float(i) + 0.5) / 5.0
					var dy: float = iy + ih + 1.0 + fresh * (22.0 + 6.0 * float(i % 2))
					ci.draw_rect(Rect2(Vector2(dx, dy).round(), Vector2(2.0, 1.0)), Color(pal["stone"] as Color, k))
	# her heart is open: the open part of the bar is rimmed gold (the part a bolt can take now)
	if bool(p.get("open", false)) and cur > fl + 0.001:
		var ox: float = ix + floorf(iw * fl)
		var ow: float = floorf(iw * cur) - floorf(iw * fl)
		var ga: float = 1.0 if fred else 0.7 + 0.3 * sin(t * 7.0)
		ci.draw_rect(Rect2(ox - 1.0, iy - 2.0, ow + 2.0, 1.0), Color(pal["gold"] as Color, ga))
		ci.draw_rect(Rect2(ox - 1.0, iy + ih + 1.0, ow + 2.0, 1.0), Color(pal["gold"] as Color, ga))
		ci.draw_rect(Rect2(ox, iy, ow, 1.0), Color(pal["cream"] as Color, ga))
	# the four shackles
	var cs: Array = p.get("chains", []) as Array
	var n: int = mini(cs.size(), 6)
	var window: bool = bool(p.get("window", false))
	for i: int in range(n):
		if not (cs[i] is Dictionary): continue
		var cx: float = roundf(xy.x + bar_w * (float(i) + 0.5) / float(n))
		var top: float = roundf(xy.y + bar_h * 0.5 - ICON_H * 0.5)
		if bool((cs[i] as Dictionary).get("cut", false)):
			_broken(ci, cs[i] as Dictionary, cx, top, fred)
		else:
			_icon(ci, cs[i] as Dictionary, cx, top, window, fred, t)


static func _icon(ci: CanvasItem, c: Dictionary, cx: float, top: float, window: bool, fred: bool, t: float) -> void:
	var pal: Dictionary = LxPalette.PAL
	var hit: float = float(c.get("hit", 99.0))
	var pulse: float = clampf(1.0 - hit / PULSE_S, 0.0, 1.0)
	var through: bool = bool(c.get("through", false))
	var frame: Color = (pal["stone"] if bool(c.get("dark", false)) else pal["mauve"]) as Color # in her dark a lighter rim
	if through:
		frame = (pal["sky"] if bool(c.get("braked", false)) else pal["coral"]) as Color
	elif window:
		frame = pal["gold"] as Color
	if float(c.get("dull", 99.0)) < DULL_S and pulse <= 0.0:
		frame = pal["stone"] as Color
	if pulse > 0.0: # white-hot (the clean hit's colour, D6 HITFEEL), never War's gold
		frame = pal["ice"] as Color
	var grow: float = 1.0 if (pulse > 0.45 and not fred) else 0.0
	var r := Rect2(cx - floorf(ICON_W * 0.5), top, ICON_W, ICON_H)
	_link_box(ci, Rect2(r.position + Vector2(0.0, 1.0), r.size).grow(1.0 + grow), pal["void"] as Color) # a 1 px drop
	_link_box(ci, r.grow(grow), frame)
	ci.draw_rect(r.grow(-1.0), pal["night"] as Color)
	_quadrant(ci, Vector2(r.position.x + 2.0, r.position.y + 3.0), c)
	var lv: Array = c.get("links", []) as Array
	var hit_li: int = int(c.get("hit_li", -1))
	for j: int in range(mini(lv.size(), 3)):
		var cell := Rect2(r.position.x + 8.0 + 4.0 * float(j), r.position.y + 2.0, 3.0, ICON_H - 4.0)
		var v: float = clampf(float(lv[j]), 0.0, 1.0)
		ci.draw_rect(cell, pal["dusk"] as Color) # an empty link: a dusk ring round a night hole
		ci.draw_rect(Rect2(cell.position.x + 1.0, cell.position.y + 2.0, 1.0, cell.size.y - 4.0), pal["night"] as Color)
		if v >= 0.999: # cracked through: full, a coral seam down it
			ci.draw_rect(cell, pal["apricot"] as Color)
			ci.draw_rect(Rect2(cell.position.x + 1.0, cell.position.y, 1.0, cell.size.y), pal["coral"] as Color)
		elif v > 0.0: # bolt by bolt, from the bottom up
			var fh: float = maxf(1.0, roundf(cell.size.y * v))
			ci.draw_rect(Rect2(cell.position.x, cell.end.y - fh, 3.0, fh), pal["gold"] as Color)
		if pulse > 0.0 and j == hit_li:
			ci.draw_rect(cell, Color(pal["ice"] as Color, 0.4 + 0.6 * pulse))
	if through and not fred and bool(c.get("braked", false)) == false: # slack: a slow coral breath, Dusk is next
		var a: float = 0.5 + 0.5 * sin(t * 4.0)
		ci.draw_rect(Rect2(r.position.x - 1.0, r.position.y - 2.0, r.size.x + 2.0, 1.0), Color(pal["coral"] as Color, a))


## Which pillar (Codex, D7: "give each icon a dark 2x2 badge with the matching pillar quadrant filled in bright gold"):
## a 5x5 map of the room's four corners at the icon's left, the pillar's corner gold, the other three dusk. The same on
## the bar and in the room, so a slot names its chain before a hit.
static func _quadrant(ci: CanvasItem, at: Vector2, c: Dictionary) -> void:
	var cv: Variant = c.get("corner", null)
	if not (cv is Vector2): return
	var k: Vector2 = cv as Vector2
	var pal: Dictionary = LxPalette.PAL
	ci.draw_rect(Rect2(at, Vector2(5.0, 5.0)), pal["void"] as Color)
	for qx: int in [0, 1]:
		for qy: int in [0, 1]:
			var on: bool = (qx == 1) == (k.x > 0.0) and (qy == 1) == (k.y > 0.0)
			ci.draw_rect(Rect2(at + Vector2(3.0 * float(qx), 3.0 * float(qy)), Vector2(2.0, 2.0)), (pal["gold"] if on else pal["dusk"]) as Color)


## A rounded box (its four corner pixels cut): a chain link seen side-on, not a crate.
static func _link_box(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_rect(Rect2(r.position.x + 1.0, r.position.y, r.size.x - 2.0, r.size.y), col)
	ci.draw_rect(Rect2(r.position.x, r.position.y + 1.0, r.size.x, r.size.y - 2.0), col)


static func _broken(ci: CanvasItem, c: Dictionary, cx: float, top: float, fred: bool) -> void:
	var pal: Dictionary = LxPalette.PAL
	var age: float = float(c.get("cut_age", 99.0))
	var snap: float = 1.0 if fred else clampf(age / 0.18, 0.0, 1.0)
	var spread: float = roundf(2.0 * snap)
	var flash: float = 0.0 if fred else clampf(1.0 - age / SNAP_S, 0.0, 1.0)
	var col: Color = (pal["cream"] if flash > 0.5 else (pal["stone"] if flash > 0.0 else pal["dusk"])) as Color # palette steps, no blend
	var hw: float = floorf(ICON_W * 0.5)
	var l := Rect2(cx - hw - spread, top + 1.0, hw, ICON_H)
	var rr := Rect2(cx + 1.0 + spread, top + 1.0, hw, ICON_H)
	for h: Rect2 in [l, rr]:
		_link_box(ci, Rect2(h.position + Vector2(0.0, 1.0), h.size).grow(1.0), pal["void"] as Color)
		_link_box(ci, h, col)
		ci.draw_rect(h.grow(-1.0), pal["night"] as Color)
	ci.draw_rect(Rect2(l.end.x - 1.0, l.position.y + 2.0, 1.0, 3.0), pal["cream"] as Color) # the sheared faces
	ci.draw_rect(Rect2(rr.position.x, rr.end.y - 5.0, 1.0, 3.0), pal["cream"] as Color)


## D8 CHANDUI: what to hit now, wordless, left of her bar (payload `now` from chandelier_ui.gd now_targets): an 11 px
## plate in the off-screen badges' look (void, an accent rim, the glyph in cream) per target, the newest by the bar: her
## heart (gold), the chains (a gold link), a bell in its colour (War coral, Dusk sky, Dawn gold). A new target pops in
## (1 px larger and a cream rim for a beat). Reduced flashes: no pop.
const NOW_POP_S: float = 0.35


static func draw_now(ci: CanvasItem, p: Dictionary, xy: Vector2, bar_h: float) -> void:
	var pal: Dictionary = LxPalette.PAL
	var fred: bool = LxHudFx.flash_reduced()
	var sf: Array = p.get("seg_flash", []) as Array # a torn chain's link just landed: the stretch it held flashes
	if sf.size() == 3 and float(sf[2]) >= 0.0 and float(sf[2]) < 0.6:
		var k: float = 1.0 - float(sf[2]) / 0.6
		var iw: float = 156.0
		var x0: float = xy.x + 2.0 + floorf(iw * float(sf[0]))
		var x1: float = xy.x + 2.0 + floorf(iw * float(sf[1]))
		ci.draw_rect(Rect2(x0, xy.y + 1.0, maxf(1.0, x1 - x0), bar_h - 2.0), Color(pal["cream"] as Color, (0.6 if fred else 0.9) * k))
		if not fred: ci.draw_rect(Rect2(x0 - 1.0, xy.y - 1.0, x1 - x0 + 2.0, bar_h + 2.0), Color(pal["gold"] as Color, k), false, 1.0)
	var now: Array = p.get("now", []) as Array
	if now.is_empty(): return
	var pop: float = 0.0 if fred else clampf(1.0 - float(p.get("now_age", 99.0)) / NOW_POP_S, 0.0, 1.0)
	_draw_say(ci, now[0] as Dictionary, xy, bar_h, pop)
	for i: int in range(mini(now.size(), 3)):
		var e: Dictionary = now[i] as Dictionary
		var acc: Color = LxPalette.color(str(e.get("col", "gold")), "gold")
		var c: Vector2 = Vector2(xy.x - 9.0 - 13.0 * float(i), xy.y + floorf(bar_h * 0.5)).round()
		var g: float = 1.0 if pop > 0.4 else 0.0
		var r := Rect2(c - Vector2(5.0, 5.0), Vector2(11.0, 11.0)).grow(g)
		ci.draw_rect(Rect2(r.position + Vector2(0.0, 1.0), r.size), pal["void"] as Color) # a 1 px drop
		ci.draw_rect(r, pal["void"] as Color)
		ci.draw_rect(r, (pal["cream"] as Color) if pop > 0.0 else acc, false, 1.0)
		var cc: Color = pal["cream"] as Color
		match str(e.get("k", "")):
			"bell": # crown, body, lip, clapper (chandelier_edge.gd's bell)
				ci.draw_rect(Rect2(c + Vector2(-1.0, -3.0), Vector2(3.0, 1.0)), acc)
				ci.draw_rect(Rect2(c + Vector2(-2.0, -2.0), Vector2(5.0, 3.0)), acc)
				ci.draw_rect(Rect2(c + Vector2(-3.0, 1.0), Vector2(7.0, 1.0)), acc)
				ci.draw_rect(Rect2(c + Vector2(-1.0, -2.0), Vector2(1.0, 2.0)), cc) # its shine
				ci.draw_rect(Rect2(c + Vector2(0.0, 2.0), Vector2.ONE), cc)
			"tear": # a link parting (the off-screen badges' tear): her move will tear the braked chain
				ci.draw_rect(Rect2(c + Vector2(-4.0, -1.0), Vector2(3.0, 3.0)), acc, false, 1.0)
				ci.draw_rect(Rect2(c + Vector2(2.0, -1.0), Vector2(3.0, 3.0)), acc, false, 1.0)
				ci.draw_rect(Rect2(c + Vector2(0.0, -3.0), Vector2.ONE), cc)
				ci.draw_rect(Rect2(c + Vector2(0.0, 3.0), Vector2.ONE), cc)
			"chain": # two gold links, one through the other
				ci.draw_rect(Rect2(c + Vector2(-4.0, -2.0), Vector2(5.0, 3.0)), acc, false, 1.0)
				ci.draw_rect(Rect2(c + Vector2(0.0, 0.0), Vector2(5.0, 3.0)), acc, false, 1.0)
				ci.draw_rect(Rect2(c + Vector2(-3.0, -2.0), Vector2.ONE), cc)
			"heart": # a heart, 7 px wide
				ci.draw_rect(Rect2(c + Vector2(-2.0, -2.0), Vector2(2.0, 1.0)), acc)
				ci.draw_rect(Rect2(c + Vector2(1.0, -2.0), Vector2(2.0, 1.0)), acc)
				ci.draw_rect(Rect2(c + Vector2(-3.0, -1.0), Vector2(7.0, 2.0)), acc)
				ci.draw_rect(Rect2(c + Vector2(-2.0, 1.0), Vector2(5.0, 1.0)), acc)
				ci.draw_rect(Rect2(c + Vector2(-1.0, 2.0), Vector2(3.0, 1.0)), acc)
				ci.draw_rect(Rect2(c + Vector2(0.0, 3.0), Vector2.ONE), acc)
				ci.draw_rect(Rect2(c + Vector2(-2.0, -1.0), Vector2.ONE), cc)


## D8 CHANDUI round 6 (Marwan: "sure add the text label"): the plate's line under her bar, centred, in the plate's
## colour on the name pill's backing; a new line's rim flashes cream for a beat (the plate's pop).
static func _draw_say(ci: CanvasItem, e: Dictionary, xy: Vector2, bar_h: float, pop: float) -> void:
	var sid: String = str(e.get("say", ""))
	if sid.is_empty() or not LxStrings.has_id(sid): return
	var txt: String = LxStrings.text(sid)
	var cx: float = xy.x + 80.0
	var y: float = xy.y + bar_h + 3.0
	var w: float = float(LxPixelFont.width(txt, 1))
	var r := Rect2(roundf(cx - w * 0.5 - 3.0), y - 2.0, w + 6.0, 9.0)
	ci.draw_rect(r, Color(LxPalette.PAL["void"] as Color, 0.78))
	if pop > 0.0: ci.draw_rect(r, Color(LxPalette.PAL["cream"] as Color, pop), false, 1.0)
	LxPixelFont.draw_centered(ci, txt, cx, y, LxPalette.color(str(e.get("col", "gold")), "gold"), 1)
