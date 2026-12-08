class_name LxBossTelegraphFx
extends RefCounted
## Shared ground-projected boss telegraphs, in the one danger language of luxel/enemies/tell_fx.gd (D4H WARNINGS, made
## bold after the trailer review called the old rims "hair-thin"; docs/fullgame/compete/work/D4H_WARNINGS.md, painted into
## the ground by D4L_WARNSTYLE.md): a see-through filled shape (ring, rounded lane, sector) with a glowing rim drawn above
## the night; a stronger wash grows from the source to the edge as the tell runs, ripples drifting through it (it reaches
## the edge on the strike: the timing read); locked (urgency >= 0.8) = the ripples stop, the whole shape full and a cream
## rim. A ground wave is draw_ground_wave (its whole band, never a thin ring). The strike itself is
## LxTellFx.strike_* (kit/ground.gd flashes a detonated decal). No strobe, no chevrons, no rune rings.
## Strictly uses the 20 Last Light colours (LxPalette.PAL); nothing here blinks, so Reduced flashes needs no branch.
## Round 2 (D4L, 2026-12-05): danger is wine with a rose rim whatever `fill_key` a boss passes (LxTellFx._dc); gold is
## Wick's alone. Adds gathering (draw_ground_summon_ring) are mauve, whatever `col_key` says.
## The old private helpers (_draw_pixel_rune_arc, _draw_dither_fill, _draw_pixel_line) stay for the Keeper's own rims.

const PAL: Dictionary = LxPalette.PAL


static func _col(key: String, fallback: String = "wine") -> Color:
	return LxPalette.color(key, fallback)


static func _draw_pixel_rune_arc(
	ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float,
	col: Color, dark_col: Color, thick: float = 2.0, dashed: bool = false, phase: float = 0.0
) -> void:
	var span: float = absf(a1 - a0)
	if span < 0.01 or r < 2.0:
		return
	var arc_len: float = r * span
	var step_px: float = 3.0 if dashed else 2.0
	var count: int = clampi(int(roundf(arc_len / step_px)), 6, 72)
	var bsz := Vector2(thick, thick)
	for i: int in range(count):
		if dashed and (i % 3 == 2):
			continue
		var frac: float = float(i) / float(maxi(1, count - (0 if span >= TAU - 0.02 else 1)))
		var ang: float = lerpf(a0, a1, frac) + phase
		var p: Vector2 = (c + Vector2(cos(ang) * r, sin(ang) * r)).round()
		ci.draw_rect(Rect2(p + Vector2(0.0, 1.0), bsz), dark_col)
		ci.draw_rect(Rect2(p, bsz), col)


static func _draw_dither_fill(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	# A flat pixel-stepped wash, every row (D4C N4: the old every-other-row scanlines read as stripes, a texture on the
	# floor); the alpha is scaled so it reads as faint as the striped one did. Same name for its callers.
	var ri: int = int(roundf(r))
	if ri < 3:
		return
	var flat: Color = Color(col, col.a * 0.55)
	var y: int = -ri + 1
	while y < ri:
		var dx: float = sqrt(maxf(0.0, r * r - float(y * y)))
		var hw: float = floorf(dx)
		if hw >= 1.0:
			ci.draw_rect(Rect2(c.x - hw, c.y + float(y), hw * 2.0, 1.0), flat)
		y += 1


static func _draw_pixel_line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, dark_col: Color, dashed: bool = false) -> void:
	var dist: float = a.distance_to(b)
	if dist < 1.0:
		return
	var step_px: float = 3.0 if dashed else 2.0
	var steps: int = clampi(int(roundf(dist / step_px)), 2, 96)
	for i: int in range(steps + 1):
		if dashed and (i % 3 == 2):
			continue
		var p: Vector2 = a.lerp(b, float(i) / float(steps)).round()
		ci.draw_rect(Rect2(p + Vector2(0.0, 1.0), Vector2(2.0, 1.0)), dark_col)
		ci.draw_rect(Rect2(p, Vector2(2.0, 1.0)), col)


static func _draw_rune_chevron(ci: CanvasItem, tip: Vector2, dir: Vector2, wing: float, back: float, col: Color, dark_col: Color) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var wl: Vector2 = (tip - dir * back - perp * wing).round()
	var wr: Vector2 = (tip - dir * back + perp * wing).round()
	_draw_pixel_line(ci, wl, tip, col, dark_col, false)
	_draw_pixel_line(ci, wr, tip, col, dark_col, false)
	ci.draw_rect(Rect2(tip.round() - Vector2.ONE, Vector2(2.0, 2.0)), col)


const LOCK_U: float = 0.8


static func _rim(u: float, base: Color) -> Color:
	return (PAL["cream"] as Color) if u >= LOCK_U else base


static func draw_ground_danger_ring(ci: CanvasItem, center: Vector2, rad: float, urgency: float, _clk: float, fill_key: String = "wine", _rim_key: String = "rose", hole: float = 0.0) -> void:
	var u: float = clampf(urgency, 0.0, 1.0)
	LxTellFx.zone_ring(ci, center, maxf(4.0, rad), _col(fill_key, "wine"), 1.0, u, u >= LOCK_U, hole)


## `start`: px from `from_p` where the shape begins (clear of the attacker's own body when it stands at `from_p`).
static func draw_ground_danger_lane(ci: CanvasItem, from_p: Vector2, to_p: Vector2, half_w: float, urgency: float, _clk: float, fill_key: String = "wine", _rim_key: String = "rose", start: float = 0.0) -> void:
	var u: float = clampf(urgency, 0.0, 1.0)
	if _rim_key == "charge": # D10 TELLS2: a body charging down it (the Valet's tray lunge): outline + chevrons
		LxTellReach.charge_lane(ci, from_p, to_p, maxf(2.0, half_w), u, u >= LOCK_U, start); return
	LxTellFx.zone_lane(ci, from_p, to_p, maxf(2.0, half_w), _col(fill_key, "wine"), 1.0, u, u >= LOCK_U, start)


## `r_in`: the wedge begins this far out (clear of the attacker at `origin`).
static func draw_ground_danger_sector(ci: CanvasItem, origin: Vector2, ang0: float, ang1: float, rad: float, urgency: float, _clk: float, fill_key: String = "wine", _rim_key: String = "rose", r_in: float = 0.0) -> void:
	var u: float = clampf(urgency, 0.0, 1.0)
	LxTellFx.zone_sector(ci, origin, maxf(6.0, rad), ang0, ang1, _col(fill_key, "wine"), 1.0, u, u >= LOCK_U, r_in)


## A rect danger area (kit/ground.gd's warn_rect): a lane across its long side, growing along it.
static func draw_ground_danger_rect(ci: CanvasItem, rect: Rect2, urgency: float, fill_key: String = "wine") -> void:
	var u: float = clampf(urgency, 0.0, 1.0)
	var a: Vector2
	var b: Vector2
	var hw: float
	if rect.size.x >= rect.size.y:
		a = Vector2(rect.position.x, rect.get_center().y); b = Vector2(rect.end.x, rect.get_center().y); hw = rect.size.y * 0.5
	else:
		a = Vector2(rect.get_center().x, rect.position.y); b = Vector2(rect.get_center().x, rect.end.y); hw = rect.size.x * 0.5
	LxTellFx.zone_lane(ci, a, b, maxf(2.0, hw), _col(fill_key, "wine"), 1.0, u, u >= LOCK_U)


## A ground wave running out from `center` (a shockwave, a ripple of a stomp): its whole hurting band `rad` +- `band`
## painted with a bright front and a dithered tail, dimming as it spends (`f` = 0..1 of its run). Draw it every frame
## the wave runs (LxTellFx.wave, D4L WARNSTYLE): never a bare thin ring.
static func draw_ground_wave(ci: CanvasItem, center: Vector2, rad: float, band: float, f: float, alpha: float = 1.0) -> void:
	LxTellFx.wave(ci, center, rad, maxf(2.0, band), clampf(f, 0.0, 1.0), alpha)


## Adds gathering at a spot (not a blow): the same shape in mauve (Round 2: was the caller's key, gold by default), fainter,
## never locked.
static func draw_ground_summon_ring(ci: CanvasItem, center: Vector2, rad: float, prog: float, _clk: float, _col_key: String = "mauve") -> void:
	LxTellFx.zone_ring(ci, center, maxf(6.0, rad), PAL["mauve"] as Color, 0.75, clampf(prog, 0.0, 1.0), false)
