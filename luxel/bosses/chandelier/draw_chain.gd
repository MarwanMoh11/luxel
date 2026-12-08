extends RefCounted
## D4J: the Chandelier's chains as drawn (world node above the props, under the darkness veil, so the dark hides them).
## A guy chain: 1 px iron from the crown to its pillar's capital, its three shackle links on it (prop `chain_link` from
## the ballroom sheet once the art lands: cold, brittle, crack1, crack2, through, sealed; placeholders until then):
##   cold      night iron, stone links
##   brittle   (War) coral links, the line wine; fades back to iron as the window closes
##   cracked   each link shows its crack step; a link cracked through glows with a coral seam
##   slack     all three through: the chain sags in a curve and sways (it can't snap like that)
##   braked    (Dusk) hauled taut and straight; the pulley clamp is the pillar's to draw
## The wax bead runs down a chain to seal a link. The king chain rises straight up and fades out at the floor's edge.

const PAL: Dictionary = LxPalette.PAL
const Ordeal := preload("res://luxel/bosses/chandelier/chandelier_ordeal.gd")
const Chains := preload("res://luxel/bosses/chandelier/chandelier_chains.gd")
const Cues := preload("res://luxel/bosses/chandelier/chandelier_cues.gd")
const FADE_LEN: float = 20.0
const SEGS: int = 8

static var _sheet: LxSpriteSheet = null


static func _props() -> LxSpriteSheet:
	if _sheet == null: _sheet = LxSpriteSheet.load_sheet("res://luxel/art/props/manor_ballroom.json")
	return _sheet


static func _line(ci: CanvasItem, pts: PackedVector2Array, dark: Color, link: Color, phase: float, thick: float = 1.0) -> void:
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i].round()
		var e: Vector2 = pts[i + 1].round()
		ci.draw_line(a + Vector2(0.0, thick), e + Vector2(0.0, thick), PAL["void"] as Color, 1.0) # a 1 px drop, not a halo
		ci.draw_line(a, e, dark, 1.0)
		if thick > 1.0: ci.draw_line(a + Vector2(0.0, 1.0), e + Vector2(0.0, 1.0), dark, 1.0)
	var total: float = 0.0
	for i: int in range(pts.size() - 1): total += pts[i].distance_to(pts[i + 1])
	var n: int = maxi(2, int(total / 4.0))
	for k: int in range(n):
		if (k + int(phase)) % 2 != 0: continue
		var p: Vector2 = _along(pts, (float(k) * 4.0 + 1.0) / maxf(total, 0.01)).round()
		ci.draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), link)


static func _along(pts: PackedVector2Array, u: float) -> Vector2:
	var total: float = 0.0
	for i: int in range(pts.size() - 1): total += pts[i].distance_to(pts[i + 1])
	var want: float = clampf(u, 0.0, 1.0) * total
	for i: int in range(pts.size() - 1):
		var seg: float = pts[i].distance_to(pts[i + 1])
		if want <= seg or i == pts.size() - 2:
			return pts[i].lerp(pts[i + 1], clampf(want / maxf(seg, 0.01), 0.0, 1.0))
		want -= seg
	return pts[pts.size() - 1]


static func chain_points(b: LxChandelierBoss, c: Dictionary) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var sway: float = 0.0 if LxHudFx.flash_reduced() else sin(b.anim_t * 2.2 + float(str(c["id"]).hash() % 7)) * 1.5
	var sg: float = Ordeal.sag(b, c)
	# D4J feedback (drawing only; hits read Ordeal.chain_point): going slack it drops and bounces; when the clamps bite
	# a braked chain jerks taut and stops
	var st: float = float(c.get("slack_t", 0.0))
	var bounce: float = 0.0
	if sg > 0.0 and st < 0.9 and not LxHudFx.flash_reduced(): bounce = 5.0 * sin(st * 13.0) * exp(-4.5 * st)
	var jerk: float = 0.0
	if b.ordeal.is_braked() and Ordeal.through(c) and b.cues.bite_t < 0.4 and not LxHudFx.flash_reduced():
		jerk = 2.0 * sin(b.cues.bite_t * 48.0) * exp(-9.0 * b.cues.bite_t)
	var nrm: Vector2 = ((c["anchor"] as Vector2) - b.hook_point()).normalized().orthogonal()
	for i: int in range(SEGS + 1):
		var u: float = float(i) / float(SEGS)
		var p: Vector2 = Ordeal.chain_point(b, c, u)
		if sg > 0.0: p.x += sway * sin(PI * u)
		p.y += bounce * sin(PI * u)
		p += nrm * jerk * sin(PI * u)
		pts.append(p)
	return pts


static func draw_chains(ci: Node2D, b: LxChandelierBoss) -> void:
	if not is_instance_valid(b) or b.state == LxEnemyBrain.State.DEAD:
		return
	var crown: Vector2 = b.hook_point()
	var lit: bool = b.room_lit()
	var fred: bool = LxHudFx.flash_reduced()
	var t: float = b.anim_t
	for c: Dictionary in b.chains:
		if bool(c["cut"]):
			continue
		var anc: Vector2 = c["anchor"] as Vector2
		if b.ball.active and b.ball.draw_guy(ci, b, c): continue # CUT BALL: hidden, running out, slack (chandelier_ball.gd)
		if not lit:
			var stub: Vector2 = crown + (anc - crown).normalized() * 10.0
			_line(ci, PackedVector2Array([crown, stub]), PAL["night"] as Color, PAL["dusk"] as Color, 0.0)
			continue
		var through: bool = Ordeal.through(c)
		var heated: bool = b.brittle_look() > 0.0 and not through
		# D4J feedback: War's window is the opportunity, drawn in its language (gold, never wine): the chain is gold
		# while it can be cracked, spreading out from her crown with the song, and the gold shrinks from both ends to
		# the middle as the window runs out (its timer; every link still cracks until the last of it goes). The intro's
		# lesson (heat that can't crack yet) is War's own coral on plum iron.
		var open_now: bool = heated and b.brittle_t > 0.0 and b.can_crack()
		var link: Color = PAL["stone"] as Color
		var dark: Color = PAL["night"] as Color
		var dmg_k: float = clampf(Ordeal.damage(c) / (Ordeal.LINK_HP * 3.0), 0.0, 1.0) # the more cracked, the warmer
		if dmg_k > 0.0: dark = (PAL["night"] as Color).lerp(PAL["plum"] as Color, minf(1.0, dmg_k * 1.6))
		if heated and not open_now:
			dark = PAL["plum"] as Color; link = PAL["coral"] as Color
		var thick: float = 1.0
		if through: # cracked through it hangs heavy (2 px plum), hauled taut by the brake (2 px deep)
			thick = 2.0
			dark = (PAL["deep"] if b.ordeal.is_braked() else PAL["plum"]) as Color
			link = PAL["coral"] as Color
		if float(c["flash_t"]) > 0.0: link = PAL["ice"] as Color
		var pts: PackedVector2Array = chain_points(b, c)
		_line(ci, pts, dark, link, 0.0, thick)
		if open_now:
			var win: float = clampf(b.brittle_t / maxf(0.01, b.HANG_BRITTLE_S * b.get_tell_scale()), 0.0, 1.0)
			var reach: float = clampf(b.cues.war_t / Cues.SONG_S, 0.0, 1.0)
			_gold_span(ci, pts, maxf(0.0, 0.5 - 0.6 * win), minf(reach, 0.5 + 0.6 * win), t, fred)
		if bool(c.get("vault", false)): draw_vault_mark(ci, b, c, t, fred)
		for li: int in range(3):
			draw_link(ci, b, c, li, heated, t, fred)
			if open_now and Ordeal.stage_of(float((c["links"] as Array)[li])) < 3:
				_gold_rim(ci, Ordeal.link_pos(b, c, li).round(), t + float(li), fred)
	# the bead of hot wax running down to seal a link
	var bp: Vector2 = b.ordeal.bead_pos(b)
	if bp.is_finite() and lit:
		_draw_bead_path(ci, b, bp, t, fred)
		draw_bead(ci, bp.round(), t, fred)
	# the king chain: one heavy chain straight up from the crown, fading out at the dance floor's north edge
	if not b.chord_done and not b.grounded:
		var top_y: float = minf(Chains.king_top_y(b), crown.y - 16.0)
		var near_len: float = 16.0 if not lit else maxf(16.0, crown.y - top_y - FADE_LEN)
		var k_top: Vector2 = crown + Vector2(0.0, -near_len)
		var kd: Vector2 = crown + Vector2(0.0, -2.0)
		ci.draw_line(kd.round() + Vector2(0.0, 1.0), k_top.round() + Vector2(0.0, 1.0), PAL["void"] as Color, 2.0)
		ci.draw_line(kd.round(), k_top.round(), PAL["night"] as Color, 2.0)
		var n: int = int(near_len / 4.0)
		for i: int in range(n):
			if i % 2 == 0:
				ci.draw_rect(Rect2((kd + Vector2(-1.0, -float(i) * 4.0 - 1.0)).round(), Vector2(2.0, 2.0)), PAL["stone"] as Color)
		if lit:
			for i: int in range(int(FADE_LEN / 4.0)):
				var fp: Vector2 = (k_top + Vector2(0.0, -2.0 - float(i) * 4.0)).round()
				if fp.y < top_y: break
				var fa: float = 1.0 - float(i) / (FADE_LEN / 4.0)
				ci.draw_rect(Rect2(fp - Vector2(1.0, 1.0), Vector2(3.0, 2.0)), Color(PAL["void"] as Color, 0.6 * fa))
				ci.draw_rect(Rect2(fp - Vector2(0.0, 1.0), Vector2(1.0, 2.0)), Color(PAL["stone"] as Color, fa))
	# the song running out along the chains
	for f: Dictionary in b.song_fx:
		var el: float = float(f["t"]) - float(f["delay"])
		if el < 0.0: continue
		var k3: float = clampf(el / float(f["dur"]), 0.0, 1.0)
		var fa2: Vector2 = f["a"] as Vector2
		var bead: Vector2 = fa2.lerp(f["b"] as Vector2, k3).round()
		var colf: Color = PAL[str(f["col"])] as Color
		ci.draw_line(fa2.round() + Vector2(0.0, 1.0), bead + Vector2(0.0, 1.0), Color(PAL["void"] as Color, 0.6), 1.0)
		ci.draw_line(fa2.round(), bead, colf, 1.0)
		if k3 < 1.0: # the song's head: a bright bead running out to the pillar (D4J feedback: 3 px, a cream core)
			ci.draw_rect(Rect2(bead - Vector2(2.0, 1.0), Vector2(4.0, 4.0)), PAL["void"] as Color)
			ci.draw_rect(Rect2(bead - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), colf)
			ci.draw_rect(Rect2(bead, Vector2.ONE), PAL["cream"] as Color)
	b.cues.draw_world(ci, b) # D4J feedback: the hits, the heat, the wax, the tear (chandelier_cues.gd)


## D4J feedback (an outside read: "steps 1 and 2 look almost identical at 1x"): each crack step cuts a dark notch into
## the link's ring with a cream edge (one, then two; the third is the art's split with its glowing seam), so the damage
## stays readable on the link itself; a wax seal fills them back in (the notches go as the link heals).
static func _notches(ci: CanvasItem, p: Vector2, st: int, sealed: bool) -> void:
	if st <= 0 or st >= 3: return
	var cuts: Array[Vector2] = [Vector2(-3.0, -2.0), Vector2(2.0, 1.0)]
	for i: int in range(mini(st, 2)):
		var q: Vector2 = p + cuts[i]
		ci.draw_rect(Rect2(q, Vector2(2.0, 2.0)), PAL["void"] as Color)
		ci.draw_rect(Rect2(q + Vector2(0.0, -1.0) if i == 0 else q + Vector2(2.0, 0.0), Vector2.ONE), (PAL["apricot"] if sealed else PAL["cream"]) as Color)


## One shackle link: the `chain_link` prop's frame for its state, or a 5x5 ring placeholder.
static func draw_link(ci: CanvasItem, b: LxChandelierBoss, c: Dictionary, li: int, brittle: bool, t: float, fred: bool) -> void:
	var p: Vector2 = Ordeal.link_pos(b, c, li).round()
	var v: float = float((c["links"] as Array)[li])
	var st: int = Ordeal.stage_of(v)
	var sealed: bool = float((c.get("seal_t", [0.0, 0.0, 0.0]) as Array)[li]) > 0.0
	var fr: int = 5 if sealed else (2 + st - 1 if st > 0 else (1 if brittle else 0))
	var sh: LxSpriteSheet = _props()
	if sh != null and sh.props.has("chain_link") and sh.draw_prop(ci, p, "chain_link", 0.0, Color.WHITE, fr):
		_notches(ci, p, st, sealed)
		return
	var rim: Color = PAL["stone"] as Color
	if brittle: rim = PAL["coral"] as Color
	if sealed: rim = PAL["apricot"] as Color
	var inner: Color = PAL["night"] as Color
	ci.draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), PAL["void"] as Color)
	ci.draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(5.0, 1.0)), rim)
	ci.draw_rect(Rect2(p + Vector2(-2.0, 2.0), Vector2(5.0, 1.0)), rim)
	ci.draw_rect(Rect2(p - Vector2(2.0, 1.0), Vector2(1.0, 3.0)), rim)
	ci.draw_rect(Rect2(p + Vector2(2.0, -1.0), Vector2(1.0, 3.0)), rim)
	ci.draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), inner)
	if st >= 1: ci.draw_rect(Rect2(p + Vector2(-1.0, -2.0), Vector2(1.0, 2.0)), PAL["cream"] as Color) # a hairline
	if st >= 2: ci.draw_rect(Rect2(p + Vector2(1.0, 1.0), Vector2(1.0, 2.0)), PAL["cream"] as Color)
	if st >= 3: # through: the seam glows
		var g: float = 1.0 if fred else 0.75 + 0.25 * sin(t * 6.0)
		ci.draw_rect(Rect2(p - Vector2(0.0, 2.0), Vector2(1.0, 5.0)), Color(PAL["coral"] as Color, g))


## D4J (Marwan, 2026-12-05: "That chain starts cracked"): the chain the Velvet Vault worked loose (the right verdict)
## hangs connected but damaged: its links start cracked once (their notches, the link art's first crack frame), its
## shackle at the pillar end is split (one ear sheared, a bright cream face), a hairline of steam rises from it now and
## then, and the split shackle glints once the first time she is seen (chandelier_scar.gd). Lit only (the dark hides it).
static func draw_vault_mark(ci: CanvasItem, b: LxChandelierBoss, c: Dictionary, t: float, fred: bool) -> void:
	var s: Vector2 = preload("res://luxel/bosses/chandelier/chandelier_scar.gd").shackle(b, c).round()
	var drop: Color = PAL["void"] as Color
	var parts: Array[Rect2] = [Rect2(s + Vector2(-2.0, -1.0), Vector2(1.0, 4.0)), Rect2(s + Vector2(-2.0, 3.0), Vector2(5.0, 1.0)),
		Rect2(s + Vector2(2.0, 1.0), Vector2(1.0, 2.0))] # a split shackle: one ear whole, the other sheared short
	for r: Rect2 in parts: ci.draw_rect(Rect2(r.position + Vector2(0.0, 1.0), r.size), drop)
	for r: Rect2 in parts: ci.draw_rect(r, PAL["stone"] as Color)
	var ear: Vector2 = s + Vector2(2.0, 0.0)
	ci.draw_rect(Rect2(ear, Vector2.ONE), PAL["cream"] as Color) # the sheared face
	ci.draw_rect(Rect2(s + Vector2(2.0, -2.0), Vector2.ONE), Color(PAL["stone"] as Color, 0.6)) # the piece that went
	if not fred: # a hairline of steam off the cracked links, now and then
		for li: int in range(3):
			var k: float = fmod(t * 0.45 + float(li) * 0.37, 1.0)
			if k > 0.6: continue
			var p: Vector2 = Ordeal.link_pos(b, c, li) + Vector2(sin(t * 2.0 + float(li)) * 1.0, -3.0 - k * 14.0)
			ci.draw_rect(Rect2(p.round(), Vector2.ONE), Color(PAL["stone"] as Color, 0.7 * (1.0 - k / 0.6)))
	var g: float = b.scar.glint_k() if b.scar != null else 0.0
	if g > 0.0:
		var arm: int = int(roundf((1.0 if fred else 3.0) * g))
		var gc: Color = Color(PAL["ice"] as Color, (0.7 if fred else 1.0) * g)
		for k2: int in range(1, arm + 1):
			for dv: Vector2 in [Vector2(-k2, 0), Vector2(k2, 0), Vector2(0, -k2), Vector2(0, k2)]:
				ci.draw_rect(Rect2(ear + dv, Vector2.ONE), gc)
		ci.draw_rect(Rect2(ear - Vector2.ONE, Vector2(3.0, 3.0)), Color(PAL["cream"] as Color, g))


## The gold span of a breakable chain (u0..u1 of its drawn line): apricot iron, gold links that shimmer, a cream edge
## and a wisp of steam where it is cooling.
static func _gold_span(ci: CanvasItem, pts: PackedVector2Array, u0: float, u1: float, t: float, fred: bool) -> void:
	if u1 <= u0 + 0.01: return
	var n: int = maxi(2, int((u1 - u0) * 24.0))
	var prev: Vector2 = _along(pts, u0).round()
	for i: int in range(1, n + 1):
		var q: Vector2 = _along(pts, lerpf(u0, u1, float(i) / float(n))).round()
		ci.draw_line(prev, q, PAL["apricot"] as Color, 1.0)
		prev = q
	var total: float = 0.0
	for i: int in range(pts.size() - 1): total += pts[i].distance_to(pts[i + 1])
	var step: float = 4.0 / maxf(total, 1.0)
	var ph: float = 0.0 if fred else fmod(t * 0.5, step)
	var u: float = u0 + ph
	var k: int = 0
	while u <= u1:
		var p: Vector2 = _along(pts, u).round()
		ci.draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), (PAL["gold"] if k % 2 == 0 else PAL["cream"]) as Color)
		u += step * 2.0
		k += 1
	for e: float in [u0, u1]: # the cooling edges
		if e <= 0.001 or e >= 0.999: continue
		var p2: Vector2 = _along(pts, e).round()
		ci.draw_rect(Rect2(p2, Vector2.ONE), PAL["cream"] as Color)
		if not fred:
			var rise: float = fmod(t * 1.3 + e * 3.0, 1.0)
			ci.draw_rect(Rect2((p2 + Vector2(sin(t * 4.0 + e * 9.0), -2.0 - rise * 9.0)).round(), Vector2.ONE), Color(PAL["stone"] as Color, 1.0 - rise))


## The opportunity mark round a link that can be cracked now (or the bead that can be popped): a gold dotted ring, a
## slow breath; steady with Reduced flashes.
static func _open_ring(ci: CanvasItem, p: Vector2, r: float, t: float, fred: bool) -> void:
	var a: float = 1.0 if fred else 0.7 + 0.3 * sin(t * 3.0)
	var rot: float = 0.0 if fred else t * 0.8
	for i: int in range(8):
		var q: Vector2 = (p + Vector2.from_angle(rot + TAU * float(i) / 8.0) * r).round()
		ci.draw_rect(Rect2(q + Vector2(0.0, 1.0), Vector2.ONE), Color(PAL["void"] as Color, 0.6 * a))
		ci.draw_rect(Rect2(q, Vector2.ONE), Color(PAL["gold"] as Color, a))


## A link that cracks now: a gold rim hugging it, a cream glint that breathes (the opportunity's colour).
static func _gold_rim(ci: CanvasItem, p: Vector2, t: float, fred: bool) -> void:
	ci.draw_arc(p + Vector2(0.5, 0.5), 4.5, 0.0, TAU, 14, PAL["gold"] as Color, 1.0)
	var a: float = 1.0 if fred else 0.55 + 0.45 * sin(t * 4.0)
	ci.draw_rect(Rect2(p + Vector2(-3.0, -3.0), Vector2.ONE), Color(PAL["cream"] as Color, a))


## Her wax on its way: its drip trail down the chain from her crown, the link it will seal marked in wax (apricot),
## and the bead itself ringed gold (pop it).
static func _draw_bead_path(ci: CanvasItem, b: LxChandelierBoss, bp: Vector2, t: float, fred: bool) -> void:
	var bead: Dictionary = b.ordeal.bead
	if bead.is_empty(): return
	var c: Dictionary = bead["c"] as Dictionary
	var li: int = int(bead["li"])
	var k: float = clampf(float(bead["t"]) / float(bead["dur"]), 0.0, 1.0)
	var prev: Vector2 = Ordeal.chain_point(b, c, 0.0).round()
	for i: int in range(1, 9):
		var q: Vector2 = Ordeal.chain_point(b, c, Ordeal.LINK_U[li] * k * float(i) / 8.0).round()
		ci.draw_line(prev, q, Color(PAL["apricot"] as Color, 0.75), 1.0)
		prev = q
	var target: Vector2 = Ordeal.link_pos(b, c, li).round()
	var a: float = 1.0 if fred else 0.6 + 0.4 * sin(t * 6.0)
	ci.draw_arc(target, 5.0, 0.0, TAU, 12, Color(PAL["apricot"] as Color, a), 1.0)
	_open_ring(ci, bp.round(), 5.0, t, fred)


static func draw_bead(ci: CanvasItem, p: Vector2, t: float, fred: bool) -> void:
	var sh: LxSpriteSheet = _props()
	if sh != null and sh.props.has("wax_bead") and sh.draw_prop(ci, p, "wax_bead", 0.0 if fred else t):
		return
	ci.draw_rect(Rect2(p - Vector2(2.0, 1.0), Vector2(4.0, 3.0)), PAL["void"] as Color)
	ci.draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), PAL["apricot"] as Color)
	ci.draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2.ONE), PAL["cream"] as Color)


## In the dark the chains are hidden, but a link cracked through still glows (drawn above the veil by the overlay).
static func draw_seams(ci: CanvasItem, b: LxChandelierBoss, a: float) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	for c: Dictionary in b.chains:
		if bool(c["cut"]): continue
		for li: int in range(3):
			if Ordeal.stage_of(float((c["links"] as Array)[li])) < 3: continue
			var p: Vector2 = Ordeal.link_pos(b, c, li).round()
			var g: float = (1.0 if fred else 0.75 + 0.25 * sin(b.anim_t * 6.0)) * a
			var sh: LxSpriteSheet = _props()
			if sh != null and sh.props.has("chain_link") and sh.draw_prop(ci, p, "chain_link", 0.0, Color(1, 1, 1, g), 4):
				continue # the art's `through` frame is the one meant to show above the dark
			ci.draw_rect(Rect2(p - Vector2(1.0, 2.0), Vector2(3.0, 5.0)), Color(PAL["void"] as Color, 0.6 * a))
			ci.draw_rect(Rect2(p - Vector2(0.0, 2.0), Vector2(1.0, 5.0)), Color(PAL["coral"] as Color, g))
		if b.ordeal.is_braked() and Ordeal.through(c): # the taut line between its glowing seams, faint, so the tear reads
			var pts: PackedVector2Array = chain_points(b, c)
			for i: int in range(0, pts.size(), 2):
				ci.draw_rect(Rect2(pts[i].round(), Vector2.ONE), Color(PAL["deep"] as Color, 0.8 * a))
