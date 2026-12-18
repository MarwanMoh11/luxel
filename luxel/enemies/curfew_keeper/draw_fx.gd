extends RefCounted
## The Curfew Keeper's Round 2 presence (FRONTIER_GUARDIAN.md R2.2, R2.3, R2.6), drawn in its local space:
## the rush lane telegraph, after-images, kicked dust, the eye trail, the skid streak, the dread eye ignition and
## the scream ring. Palette colours only, pixel-snapped, integer stroke widths; flash_reduced drops every flicker.

const PAL: Dictionary = LxEnemyBrain.PAL
const LANE_HALF: float = 15.0 # = the rush hit radius
const SCREAM_LIFE: float = 0.55
const S := LxEnemyBrain.State


static func c(key: String) -> Color: return PAL[key] as Color


## Ground telegraph for a rush tell: the bold wine lane (LxTellFx.zone_lane, D4H; wine since D4L Round 2) from his feet
## to the stop point, its fill growing as the tell runs; locked: cream edge, full. Drawn once (above the night); the old
## after-body rim pass is gone. D4L (blind round 3: "the cyan triple sweep has no floor warning"): while he runs the
## rest of his path stays painted hot (the strike look, LANE_HALF = the rush's hit radius) until he stops, so a chain's
## run is never an unpainted streak; it dims as he covers it.
## D7 (blind round 5, clip 22): the lane is the swept footprint that resolves the hit, leading body included: it starts
## LANE_HALF behind his feet (the hit's round back end, under his body), runs to paint_to (the stop point plus the
## reach of his flat run pose past it, floor allowing) and he never leaves it (moves.gd runs along it).
static func draw_rush_lane(k: LxCurfewKeeperBrain, o: Vector2, _clk: float, rims_only: bool) -> void:
	var mv: RefCounted = k.moves
	if mv == null or str(mv.get("atk")) != "rush" or rims_only:
		return # rims_only: the zone is drawn above the night and the body (LxTellOverlay), its own edge is the rim
	var a: Vector2 = k.pos + o
	var pt: Variant = mv.get("paint_to")
	var b: Vector2 = ((pt as Vector2) if pt is Vector2 else (mv.get("run_to") as Vector2)) + o
	if a.distance_to(b) < 2.0:
		b = a + Vector2.from_angle(k.facing) * 2.0 # a lane with no room left still shows its round footprint
	var u: float = float(mv.call("progress", k))
	if k.state == S.TELL:
		LxTellFx.zone_lane(k, Vector2.ZERO, (b - a).round(), LANE_HALF, c("wine"), 1.0, u, bool(mv.get("locked")), -LANE_HALF)
	elif k.state == S.COMMIT and bool(mv.call("is_rushing")):
		LxTellFx.strike_lane(k, Vector2.ZERO, (b - a).round(), LANE_HALF, lerpf(0.95, 0.6, u), -LANE_HALF)


## After-images (behind the body): the last positions of the run, dark wine silhouettes fading out. D4L: they are left
## out of the frames the overlays redraw (LxSpriteSheet `lx_rec_draws`): the moon rim above the night outlined every
## after-image in sky and ice, six stacked cyan outlines the blind review read as "a rendering glitch".
static func draw_ghosts(k: LxCurfewKeeperBrain, o: Vector2, name: String, t: float) -> void:
	var mv: RefCounted = k.moves
	var sheet: LxSpriteSheet = k._sprite_sheet
	if mv == null or sheet == null:
		return
	var rec: Variant = (k.get_meta(&"lx_rec_draws") if k.has_meta(&"lx_rec_draws") else null)
	if rec != null:
		k.remove_meta(&"lx_rec_draws")
	_ghosts(k, o, name, t, mv, sheet)
	if rec != null:
		k.set_meta(&"lx_rec_draws", rec)


static func _ghosts(k: LxCurfewKeeperBrain, o: Vector2, name: String, t: float, mv: RefCounted, sheet: LxSpriteSheet) -> void:
	var gs: Array = mv.get("ghosts") as Array
	for i: int in range(gs.size()):
		var g: Dictionary = gs[i] as Dictionary
		var age: float = float(g["t"]) / 0.20
		var a: float = (1.0 - age) * 0.42
		if a <= 0.02: continue
		var col: Color = Color(c("wine"), a) # D4L Round 2: the run is a blow, wine in both phases (was deep blue in phase 1)
		sheet.draw_actor(k, ((g["p"] as Vector2) + o).round(), name, Vector2.from_angle(float(g["f"])), t, col, Vector2.ONE if name.begins_with("run") else Vector2(1.08, 0.94))


## Dust kicked from each footfall, the skid streak, the eye trail (rose: a blow's colour, D4L Round 2; was ice / coral).
static func draw_trail(k: LxCurfewKeeperBrain, o: Vector2) -> void:
	var mv: RefCounted = k.moves
	if mv == null:
		return
	for d: Dictionary in (mv.get("dust") as Array):
		var f: float = clampf(float(d["t"]) / 0.36, 0.0, 1.0)
		var sz: float = 5.0 if f < 0.25 else (3.0 if f < 0.6 else 2.0)
		var p: Vector2 = ((d["p"] as Vector2) + o).round() + Vector2(0.0, -1.0 - roundf(f * 5.0))
		if f < 0.6: k.draw_rect(Rect2(p - Vector2.ONE, Vector2(sz + 2.0, sz + 2.0)), Color(c("void"), 0.6))
		k.draw_rect(Rect2(p, Vector2(sz, sz)), c("stone") if f < 0.4 else c("mauve"))
	var eye: Vector2 = LxCurfewKeeperBrain.DrawScript.point("eye_run" if LxCurfewKeeperBrain.DrawScript.is_flat(k) else "eye", k.facing)
	var gs: Array = mv.get("ghosts") as Array
	if eye.is_finite() and gs.size() >= 2:
		var col: Color = c("rose")
		var prev: Vector2 = Vector2.INF
		for i: int in range(gs.size()):
			var g: Dictionary = gs[i] as Dictionary
			var p2: Vector2 = ((g["p"] as Vector2) + o + eye).round()
			if prev.is_finite() and float(g["t"]) < 0.16:
				k.draw_line(prev, p2, c("dusk") if float(g["t"]) > 0.09 else col, 1.0)
			prev = p2
		if prev.is_finite(): k.draw_line(prev, eye.round(), col, 2.0)
	if bool(mv.call("is_skidding")):
		var rd: Vector2 = mv.get("run_dir") as Vector2
		for side: float in [-5.0, 5.0]:
			var n: Vector2 = Vector2(-rd.y, rd.x) * side
			k.draw_line((n - rd * 18.0).round(), (n - rd * 2.0).round(), c("night"), 2.0)


## The dread beat's eye ignition (cream core, ice cross) and the rush tell's flare; the scream's cold ring.
static func draw_eye_flare(k: LxCurfewKeeperBrain) -> void:
	var e: Vector2 = LxCurfewKeeperBrain.DrawScript.point("eye", k.facing)
	if LxKeeperEye.on(): k.set_meta(&"lx_eye_flare", 0.0)
	if not e.is_finite() or k.state == S.DEAD or k.has_meta(&"stage_anim"):
		return
	if k.state == S.NOTICE and k.has_meta(&"lx_eye_lit"): # KEEPRISE: the Curfew Bell lit it already: never twice
		return
	var fred: bool = LxHudFx.flash_reduced()
	var lit: bool = (k.state == S.NOTICE and k.eye_lit_t >= 0.0) or (k.state == S.TELL and str(k.moves.get("atk")) != "toll") or k.killed_wick
	if LxKeeperEye.on(): # FINALE3 PULL: no cross boxed in void over his hood; the masked eye deepens instead (keeper_eye.gd)
		k.set_meta(&"lx_eye_flare", (1.0 if lit else 0.0) if k.state != S.NOTICE else clampf(k.eye_lit_t / 0.25, 0.0, 1.0) * float(lit))
		return
	if not lit:
		return
	var p: Vector2 = e.round()
	var arm: float = 3.0 if (fred or k.state != S.NOTICE) else 3.0 + clampf(k.eye_lit_t / 0.15, 0.0, 1.0) * 3.0
	var col: Color = c("coral") if k.phase >= 2 else c("ice")
	k.draw_rect(Rect2(p - Vector2(arm + 1.0, 1.0), Vector2(arm * 2.0 + 2.0, 3.0)), c("void"))
	k.draw_rect(Rect2(p - Vector2(1.0, arm + 1.0), Vector2(3.0, arm * 2.0 + 2.0)), c("void"))
	k.draw_rect(Rect2(p - Vector2(arm, 0.0), Vector2(arm * 2.0 + 1.0, 1.0)), col)
	k.draw_rect(Rect2(p - Vector2(0.0, arm), Vector2(1.0, arm * 2.0 + 1.0)), col)
	var core: Color = c("cream") if (fred or int(k.anim_t * 20.0) % 3 != 0) else c("gold")
	k.draw_rect(Rect2(p - Vector2.ONE, Vector2(3.0, 3.0)), core)


static func draw_scream(k: LxCurfewKeeperBrain) -> void:
	if k.scream_t < 0.0 or k.scream_t > SCREAM_LIFE or k.state == S.DEAD:
		return
	var f: float = k.scream_t / SCREAM_LIFE
	var ht: Vector2 = LxCurfewKeeperBrain.DrawScript.point("head_top", k.facing)
	var ctr: Vector2 = ((ht if ht.is_finite() else Vector2(0.0, -64.0)) + Vector2(0.0, 16.0)).round()
	var dv: Color = Color(c("void"), 0.85)
	var r1: float = roundf(8.0 + f * 150.0)
	var r2: float = roundf(6.0 + f * 96.0)
	LxBossTelegraphFx._draw_pixel_rune_arc(k, ctr, r1, 0.0, TAU, c("ice") if f < 0.6 else c("dusk"), dv, 2.0, false)
	if f < 0.75:
		LxBossTelegraphFx._draw_pixel_rune_arc(k, ctr, r2, 0.0, TAU, c("coral") if k.phase >= 2 else c("sky"), dv, 1.0, true, f * 4.0)
