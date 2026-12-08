extends RefCounted
## Drawing for the Chandelier (luxel/bosses/chandelier/brain.gd). Three layers:
## - draw_chains: the guy chains (crown -> pillar capital) and the king chain (crown -> up out of the room), on a
##   world node above the props and under the darkness veil, so the dark really hides them. Cold iron: night links with
##   stone links. Brittle (War): coral links with two cream cracks, fading back to iron as the window closes. In the dark
##   only a stub at the crown shows, lit by its own candles.
## - draw_overlay: above the darkness veil (the GazeOverlay layer): the floor tells while the ballroom is dark (so
##   no hit is ever unseen), the king chain's hum in the tone's colour, and the open heart while the room is dark.
## - draw_body_extra: on the boss node: the cage bars flashing on a turned bolt (the sprite draws the heart).
## Cause and effect, wordless (Marwan's "how do you kill the Chandelier"): the bells' songs run along the chains as beads,
## dotted threads tie each bell to what it moves (War -> a clinked chain, Dawn -> the snuffed sconces, both -> the king
## chain). D4C N4 (Marwan: "too many details ... a pixel mess"): the sprite is the creature (its candles, its caged or
## open heart); this file only draws what teaches the fight, once: no second set of candles or heart, no half rings,
## no rust flakes or plaster, no flicker faster than a slow fade, 1 px dark drops instead of thick void outlines.

const PAL: Dictionary = LxPalette.PAL
const Ordeal := preload("res://luxel/bosses/chandelier/chandelier_ordeal.gd")
const FADE_LEN: float = 20.0 # the king chain's last links thin out over this many px
const Chains := preload("res://luxel/bosses/chandelier/chandelier_chains.gd")
const DrawChain := preload("res://luxel/bosses/chandelier/draw_chain.gd")
const BS := LxBossBase.BossState
const Chained := preload("res://luxel/core/boss_hud_chains.gd")
const UI := preload("res://luxel/bosses/chandelier/chandelier_ui.gd")
const Edge := preload("res://luxel/bosses/chandelier/chandelier_edge.gd")


static func draw_chains(ci: Node2D, b: LxChandelierBoss) -> void:
	DrawChain.draw_chains(ci, b) # D4J: links, slack, brake, the bead (draw_chain.gd)


## D4J: on the floor under the actors: the wax pools, the lean, and (while lit) the moving zones.
static func draw_floor(ci: Node2D, b: LxChandelierBoss) -> void:
	if not is_instance_valid(b) or b.state == LxEnemyBrain.State.DEAD:
		return
	b.floor_fx.draw(ci, b)
	if b.room_lit(): b.zones.draw(ci, b)


## A dotted thread from a bell to what its song moves; `run` slides the dots toward b.
static func _thread(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, alpha: float, run: float) -> void:
	var length: float = a.distance_to(b)
	if length < 4.0 or alpha <= 0.01: return
	var dir: Vector2 = (b - a) / length
	var n: int = int(length / 5.0)
	for i: int in range(n):
		var d: float = fmod(float(i) * 5.0 + run, length)
		if i % 2 != 0: continue
		var p: Vector2 = (a + dir * d).round()
		LxTellFx.dot(ci, p, col, alpha)


static func _heart(ci: CanvasItem, c: Vector2, col: Color, hi: Color) -> void:
	var rows: Array[Vector2i] = [Vector2i(-3, 7), Vector2i(-3, 7), Vector2i(-2, 5), Vector2i(-1, 3), Vector2i(0, 1)]
	var drop: Color = PAL["void"] as Color # a 1 px dark drop under the shape, not a box round it
	for i: int in range(rows.size()):
		ci.draw_rect(Rect2(c + Vector2(float(rows[i].x), float(i) - 2.0), Vector2(float(rows[i].y), 1.0)), drop)
	ci.draw_rect(Rect2(c + Vector2(-2.0, -4.0), Vector2(2.0, 1.0)), col)
	ci.draw_rect(Rect2(c + Vector2(1.0, -4.0), Vector2(2.0, 1.0)), col)
	for i: int in range(rows.size()):
		ci.draw_rect(Rect2(c + Vector2(float(rows[i].x), float(i) - 3.0), Vector2(float(rows[i].y), 1.0)), col)
	ci.draw_rect(Rect2(c + Vector2(-2.0, -3.0), Vector2(1.0, 1.0)), hi)


static func draw_overlay(ci: Node2D, b: LxChandelierBoss) -> void:
	if not is_instance_valid(b) or b.state == LxEnemyBrain.State.DEAD:
		hide_veil(ci)
		return
	var fred: bool = LxHudFx.flash_reduced()
	if b.veil_amt > 0.01:
		_draw_veil(ci, b)
	else:
		hide_veil(ci)
	if not b.room_lit() and b.ground != null: # the floor tells' fills over the veil (D4H: their edges are above it anyway)
		b.ground.draw_ground(ci, Vector2.ZERO)
	if not b.room_lit():
		b.zones.draw(ci, b, clampf(b.veil_amt + 0.3, 0.0, 1.0)) # D4J: bands and candle rows never hide in the dark
		DrawChain.draw_seams(ci, b, clampf(b.veil_amt, 0.0, 1.0)) # a cracked-through link glows in the dark
	if UI.on(): UI.draw_chain_bars(ci, b) # D8 CHANDUI: a chain's own bar above it, the foe grammar
	else: draw_chain_icons(ci, b, fred) # D7 (`-- chandui=0`): each chain's shackle icon by its pillar, the bar's twin
	b.brood.draw_overlay(ci, b) # the falling candle rings, War's cracks; in the dark the brood's flames and leap marks
	b.cues.draw_over(ci, b) # D4J feedback: deflects, the clamps, the sconces' light, Wick's lantern pool
	var crown: Vector2 = b.hook_point()
	var run: float = 0.0 if fred else b.anim_t * 6.0 # a slow drift along the thread, never a crawl
	for lf: Dictionary in b.link_fx:
		_thread(ci, lf["a"] as Vector2, lf["b"] as Vector2, PAL[str(lf["col"])] as Color, 1.0 - float(lf["t"]) / float(lf["dur"]), run)
	# in the dark, the Dawn bell threads gold to every snuffed sconce: that bell brings them back
	var dawn: LxInteractable = b.bell_of("dawn")
	if dawn != null and not b.room_lit() and b.veil_amt > 0.3:
		for p: LxInteractable in b._pillars():
			if not bool(p.get("lit")):
				_thread(ci, dawn.pos + Vector2(0.0, -10.0), p.pos + Vector2(0.0, -21.0), PAL["gold"] as Color, 0.75 * b.veil_amt, run)
	# the king chain (D4J): every bell threads into it; each song that reached it climbs it as a band of its colour
	if b.king_ready() and b.boss_state != LxBossBase.BossState.DEATH:
		var kp: Vector2 = crown + Vector2(0.0, -14.0)
		var bands: Dictionary = b.king_bands()
		var bi: int = 0
		for tone: String in Ordeal.TONES:
			var col: Color = PAL[Ordeal.col_of(tone)] as Color
			var on: float = float(bands.get(tone, 0.0))
			var bl: LxInteractable = b.bell_of(tone)
			if bl != null:
				var al: float = 0.35 if on > 0.0 else (0.75 + (0.0 if fred else 0.25 * sin(b.anim_t * 4.0)))
				_thread(ci, bl.pos + Vector2(0.0, -10.0), kp, col, al, run if on <= 0.0 else 0.0)
			bi += 1
	# a cracked-through chain: the Dusk bell threads blue to its pillar (its brake is the answer)
	if "dusk" in b.answer_tones() and not b.king_ready():
		var dk: LxInteractable = b.bell_of("dusk")
		if dk != null:
			for c: Dictionary in b.chains:
				if Ordeal.through(c):
					_thread(ci, dk.pos + Vector2(0.0, -10.0), (c["anchor"] as Vector2), PAL["sky"] as Color, 0.7, run)
	# the open heart, above the dark only while the ballroom is dark (lit, the sprite's own gold heart is the target)
	if b.heart_open() and b.boss_state != LxBossBase.BossState.DEATH and b.veil_amt > 0.3:
		var hc: Vector2 = (b.pos + b._visual_offset() + Vector2(0.0, -22.0)).round()
		_heart(ci, hc, PAL["gold"] as Color, PAL["cream"] as Color)
	# the bell that is the answer, when the camera (always on Wick) has left it off-screen: a pip at the screen edge
	var view: Rect2 = view_rect(ci)
	b.cues.finale.draw_over(ci, b, view) # D4J: the king chain's charge-up, BAM and the open heart (chandelier_finale.gd)
	if UI.on(): UI.draw_tear_fly(ci, b, view) # D8: a torn chain's link flies into her bar
	b.cues.edge.draw(ci, view) # D4J: off-screen badges (the next bell, a tear, a rising waltzer, a reseal; edge_pips below are the bells' list)
	# D4J feedback: the strongest cue goes on what to do next: the answer bell, on screen, sends out a slow ring of its
	# colour (off screen it has its edge badge)
	# D7 CHANDCLAR (her phase three read weakest: rings stack on the threat): the answer bell's ring waits while she
	# winds up or swings (the danger first), and on the king chain the three floor lamps carry the cue on their own
	var busy: bool = b.boss_state in [BS.TELL, BS.COMMIT] or b.king_ready()
	for tone: String in ([] as Array[String] if busy else answer_tones(b)):
		var abl: LxInteractable = b.bell_of(tone)
		if abl == null or not view.grow(-2.0).intersects(Edge.bell_body(abl)): continue # D8: the badge's own test
		var ph: float = 0.0 if fred else fmod(b.anim_t, 1.6) / 1.6
		var ac: Vector2 = (abl.pos + Vector2(0.0, -10.0)).round()
		var acol: Color = PAL[Ordeal.col_of(tone)] as Color
		ci.draw_arc(ac, roundf(7.0 + 13.0 * ph), 0.0, TAU, 20, Color(acol, (0.9 if fred else 1.0 - ph)), 1.0)
		ci.draw_arc(ac, 6.0, 0.0, TAU, 16, Color(acol, 0.8), 1.0)


static func draw_body_extra(b: LxChandelierBoss, off: Vector2) -> void:
	## Over the sprite (which draws its candles and its caged or open heart): only a bolt turned by the cage flashes its
	## bars for a beat, so a blocked hit reads on the cage, never on the heart.
	var c: Vector2 = off.round()
	if b.cage_flash_t > 0.0 and not b.heart_open() and b.boss_state != LxBossBase.BossState.DEATH:
		var hc: Vector2 = c + Vector2(0.0, -22.0) + preload("res://luxel/bosses/chandelier/chandelier_motion.gd").core_shift(b)
		for bx: float in [-2.0, 2.0]: # her two inner ribs across the heart (D4E sheet)
			b.draw_rect(Rect2(hc + Vector2(bx, -5.0), Vector2(1.0, 9.0)), PAL["cream"] as Color)
		# D4H: a glint on the bar where the bolt rang (a 5 px cross, cream core), so the turned shot reads at its contact
		var gp: Vector2 = (b.cage_at - b.global_position).round()
		var arm: float = 1.0 if LxHudFx.flash_reduced() else 2.0
		b.draw_rect(Rect2(gp + Vector2(-arm, 0.0), Vector2(arm * 2.0 + 1.0, 1.0)), PAL["ice"] as Color)
		b.draw_rect(Rect2(gp + Vector2(0.0, -arm), Vector2(1.0, arm * 2.0 + 1.0)), PAL["ice"] as Color)
		b.draw_rect(Rect2(gp, Vector2.ONE), PAL["cream"] as Color)


## The blackout: Bell Isle's night shader never goes below a readable floor, so the snuffed ballroom is drawn here,
## above it: night over everything but Wick's lantern pool (a soft two-step edge), then the Chandelier's own candles,
## the only other light. The floor tells are drawn after it (draw_overlay), so no hit is ever unseen.
## D7 CHANDCLAR (blind round 5, C #1 "make each chain's progress show on the chain at 1x"; C #2 "Dusk conceals the
## targets"): the bar's shackle icon (luxel/core/boss_hud_chains.gd) drawn again on each guy chain, two thirds of the way
## to its pillar and lifted off the line, above the night: three link cells fill bolt by bolt, it pulses when a link
## cracks, greys when a bolt clinks off cold iron, goes coral cracked through and snaps in two when the chain tears
## (the broken icon shows for a moment, then goes). Same icon, same place in the order, on the bar and in the room.
const ICON_U: float = 0.67
static func draw_chain_icons(ci: CanvasItem, b: LxChandelierBoss, fred: bool) -> void:
	if b.chains.is_empty() or b.king_ready() or b.grounded or b.boss_state == BS.DEATH or not b.engaged:
		return
	var window: bool = b.brittle_t > 0.0 and b.can_crack() and b.room_lit()
	var t: float = float(Time.get_ticks_msec()) * 0.001
	for c: Dictionary in b.chains:
		var pd: Dictionary = Ordeal.pip_of(b, c)
		if bool(pd["cut"]) and float(pd["cut_age"]) > 1.2: continue
		var a: Vector2 = b.hook_point()
		var e: Vector2 = c["anchor"] as Vector2
		var nrm: Vector2 = (e - a).normalized().orthogonal()
		if nrm.y > 0.0: nrm = -nrm
		var at: Vector2 = (Ordeal.chain_point(b, c, ICON_U) + nrm * 9.0).round()
		var top: float = at.y - floorf(Chained.ICON_H * 0.5)
		if bool(pd["cut"]): Chained._broken(ci, pd, at.x, top, fred)
		else: Chained._icon(ci, pd, at.x, top, window, fred, t)


static func _draw_veil(ci: Node2D, b: LxChandelierBoss) -> void:
	var a: float = clampf(b.veil_amt, 0.0, 1.0)
	var night: Color = PAL["night"] as Color
	var wick_p: Vector2 = (Lx.player as Node2D).global_position + Vector2(0.0, -6.0) if is_instance_valid(Lx.player) else b.pos
	var lan_p: Vector2 = wick_p
	if is_instance_valid(Lx.player) and Lx.player is LxWick and (Lx.player as LxWick).lantern != null:
		lan_p = (Lx.player as LxWick).lantern.pos
	# D7 CHANDCLAR: one shader rect with holes (chandelier_veil.gdshader) instead of the two annuli round the lantern:
	# Wick keeps a hole while his lantern is away, every live add keeps one, so their rims show in her dark
	var vr: ColorRect = _veil_rect(ci)
	var view: Rect2 = view_rect(ci).grow(8.0)
	vr.position = view.position.floor(); vr.size = view.size.ceil()
	var mat: ShaderMaterial = vr.material as ShaderMaterial
	mat.set_shader_parameter("veil_col", Color(night, 0.80 * a))
	mat.set_shader_parameter("lan", lan_p)
	mat.set_shader_parameter("wick", wick_p + Vector2(0.0, -2.0))
	mat.set_shader_parameter("wick_k", 0.85 if wick_p.distance_to(lan_p) > 30.0 else 0.0)
	var ap := PackedVector2Array()
	for e: LxEnemyBrain in b.brood.alive(b):
		if ap.size() >= 6: break
		ap.append(e.global_position + Vector2(0.0, -8.0))
	var n_adds: int = ap.size()
	while ap.size() < 6: ap.append(Vector2(-9999.0, -9999.0))
	mat.set_shader_parameter("adds", ap)
	mat.set_shader_parameter("n_adds", n_adds)
	vr.visible = true
	# the two bells keep a glint of brass in the dark: the Dawn bell is the way back to the light
	if b.world_ctx != null and is_instance_valid(b.world_ctx) and b.world_ctx.has_method("get_interactables"):
		var fred: bool = LxHudFx.flash_reduced()
		for it_v: Variant in (b.world_ctx.call("get_interactables") as Array):
			if not (is_instance_valid(it_v) and it_v is LxInteractable) or str((it_v as LxInteractable).kind) != "bell": continue
			var bell: LxInteractable = it_v as LxInteractable
			var tone_b: String = str(bell.props.get("tone", ""))
			var bp: Vector2 = bell.pos.round() + Vector2(0.0, -10.0)
			var pulse: float = 1.0 if fred else 0.75 + 0.25 * sin(b.anim_t * 3.0)
			var col: Color = Color(PAL[Ordeal.col_of(tone_b)] as Color, a * pulse)
			ci.draw_rect(Rect2(bp + Vector2(-3.0, -2.0), Vector2(6.0, 5.0)), Color(PAL["void"] as Color, 0.6 * a))
			ci.draw_rect(Rect2(bp + Vector2(-2.0, -1.0), Vector2(4.0, 3.0)), col)
			ci.draw_rect(Rect2(bp + Vector2(-1.0, -3.0), Vector2(2.0, 2.0)), col)
			ci.draw_rect(Rect2(bp + Vector2(0.0, 2.0), Vector2(1.0, 1.0)), Color(PAL["cream"] as Color, a))
	# the candles: a warm glint on each one still lit (D4E: where the sheet's flames are, her two raised hands and the
	# four sconces on her hoops; chandelier_damage.py's schedule says which are broken or out at this damage level)
	var c: Vector2 = (b.pos + b._visual_offset()).round()
	var lv: int = maxi(0, b.hurt_fx.level)
	for i: int in range(6):
		if lv >= int(FLAME_OFF[i]) or lv >= 5: continue
		var p: Vector2 = c + FLAMES[i]
		if b.pend.showing: # D4H: swung from the tiara (40 px above her feet) with her
			var piv: Vector2 = c + Vector2(0.0, -39.5)
			p = (piv + (p - piv).rotated(deg_to_rad(b.pend.drawn_deg(b)))).round()
		ci.draw_rect(Rect2(p - Vector2(1.0, 2.0), Vector2(2.0, 3.0)), Color(PAL["apricot"] as Color, a))
		ci.draw_rect(Rect2(p - Vector2(0.0, 3.0), Vector2.ONE), Color(PAL["cream"] as Color, a))


## The sheet's six flames (front view, from the anchor) and the damage level each one is gone at (broken off or put out).
const FLAMES: Array[Vector2] = [Vector2(-21, -27), Vector2(21, -27), Vector2(-19, -39), Vector2(19, -39), Vector2(-24, -20), Vector2(23, -20)]
const FLAME_OFF: Array[int] = [4, 1, 2, 3, 2, 1]


## The veil's rect, a child of the overlay drawn behind the overlay's own drawing (made once; hidden with the veil).
static func _veil_rect(ci: CanvasItem) -> ColorRect:
	var vr: ColorRect = ci.get_node_or_null(^"ChandVeil") as ColorRect
	if vr == null:
		vr = ColorRect.new()
		vr.name = "ChandVeil"
		vr.show_behind_parent = true
		vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://luxel/bosses/chandelier/chandelier_veil.gdshader")
		vr.material = mat
		vr.color = Color.WHITE
		ci.add_child(vr)
	return vr


static func hide_veil(ci: CanvasItem) -> void:
	var vr: Node = ci.get_node_or_null(^"ChandVeil")
	if vr != null: (vr as CanvasItem).visible = false


static func _annulus(ci: Node2D, c: Vector2, r0: float, r1: float, col: Color) -> void:
	var n: int = 40
	for i: int in range(n):
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		var pts := PackedVector2Array([
			c + Vector2.from_angle(a0) * r0, c + Vector2.from_angle(a0) * r1,
			c + Vector2.from_angle(a1) * r1, c + Vector2.from_angle(a1) * r0])
		ci.draw_colored_polygon(pts, col)


## The bells that are the answer right now (BOSS-8): War to make the chains brittle; Dawn in the blackout; on the king
## chain the one that isn't humming (both before either rings). Nothing during the intro, a stagger, or once it is down.
static func answer_tones(b: LxChandelierBoss) -> Array[String]:
	if b.boss_state in [BS.INTRO, BS.DEATH, BS.STAGGER, BS.PHASE_SHIFT]:
		return [] as Array[String]
	return b.answer_tones()


## The world rect the camera shows (the overlay layer follows the viewport).
static func view_rect(ci: CanvasItem) -> Rect2:
	var vp: Viewport = ci.get_viewport()
	if vp == null: return Rect2()
	var inv: Transform2D = vp.get_canvas_transform().affine_inverse()
	return Rect2(inv.origin, inv.basis_xform(vp.get_visible_rect().size)).abs()


## An edge pip per answer bell outside `view`: {tone, at (on the view's edge, inset), dir (toward the bell)}.
static func edge_pips(b: LxChandelierBoss, view: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not view.has_area(): return out
	var inner: Rect2 = view.grow(-EDGE_INSET)
	for tone: String in answer_tones(b):
		var bl: LxInteractable = b.bell_of(tone)
		if bl == null: continue
		var bp: Vector2 = bl.pos + Vector2(0.0, -8.0)
		if view.grow(-2.0).has_point(bp): continue
		var c: Vector2 = inner.get_center()
		var d: Vector2 = bp - c
		var k: float = 1.0
		if absf(d.x) > 0.01: k = minf(k, (inner.size.x * 0.5) / absf(d.x))
		if absf(d.y) > 0.01: k = minf(k, (inner.size.y * 0.5) / absf(d.y))
		out.append({"tone": tone, "at": (c + d * k).round(), "dir": d.normalized()})
	return out


const EDGE_INSET: float = 9.0
