class_name LxDeflectFx
extends Node2D
## A hit that did no harm reads as a rejection (Marwan, 2026-12-03: "the bullets that don't do damage have no feedback
## whatsoever ... the issue was the bullets seemed like they disappeared into thin air ... dont have text just
## feedback, but make it obvious"). Spawned by WickCombat._reject for every blocked, glanced, resisted or swallowed hit
## (that path sees every result, even the brains that return early without reporting). Borrowed grammar, wordless:
##   - Zelda (ALttP, Minish Cap): sword on a shield = a white four-point star at the contact and a sharp "tink";
##   - Hollow Knight: nail on armour = grey sparks, the foe doesn't flinch (LxHitReact shows no hurt on a block);
##   - Enter the Gungeon / Nuclear Throne: a bullet on an armoured foe turns grey and ricochets away, or fizzles;
##   - Hades: armour hits look different from health hits (grey, never the gold burst of a real hit);
##   - Dark Souls / Dead Cells: a shield or wall hit is a dull, short, pitched-down clank (sfx "hit_deflect").
## RICOCHET: the bolt itself is seen bouncing back off the face, gone grey, arcing away and dropping (it never just
## vanishes); a lit white star pops at the contact, a grey fizzle ring, 4-6 grey sparks, a glint line along the face.
## GULP (the Light Thief eats bolts): the gold bolt is seen flying on into the beak and shrinking, then a gold puff
## closes in on it. Drawing only: no hit, timer or AI is touched. Reduced flashes: smaller star, no white core.
## D6 HITFEEL (Marwan 2026-12-06, "guarded = grey ricochet, clean = bright"; blind round 4: "guarded and clean hits look
## the same"): drawn ABOVE the night (the overlay layer LxBoltFx keeps on Wick), where a clean hit's white-hot mark is,
## so the two sit side by side at the same brightness of night and differ only in what they are: a guarded blow is all
## grey (stone, mauve), no white anywhere, a flat tink across the face and the shot seen coming back off it; a clean one
## (LxBoltFx) is white-hot and bigger. One look for every guard: shields, cages, the Keeper's ward, cold chains.

enum Mode { RICOCHET, GULP }

const PAL: Dictionary = LxPalette.PAL
const LIFE: float = 0.36
const MAX_LIVE: int = 12
const BOUNCE_PX: float = 30.0
const LEAD_SPEED: float = 330.0 ## a bolt's speed (moves.json): the last px in take what the shot would have taken
static var _live: int = 0
static var _seq: int = 0

var mode: int = Mode.RICOCHET
var dir: Vector2 = Vector2.RIGHT ## the hit's travel direction (into the surface)
var heavy: bool = false
var bounce_on: bool = true
var fred: bool = false
var t: float = 0.0
var sparks: Array[Vector2] = [] ## velocities, px/s (deterministic spread: never the global RNG seeded runs use)
var bounce: Vector2 = Vector2.LEFT
var mouth: Vector2 = Vector2.ZERO ## GULP: where the light goes (local)
var face: Vector2 = Vector2.ZERO ## CHAND_DEFLECT: the struck face's outward normal (zero: the old face across the shot)
var lead: Vector2 = Vector2.ZERO ## CHAND_DEFLECT: where the bolt was decided (local): it is seen flying in from there
var lead_t: float = 0.0
var ward: bool = false ## CHAND_DEFLECT: the line never met the drawn body: a ward shimmer shows what stopped it


## at: world contact point; d: the hit's travel direction; mouth_at: (GULP) the beak, world.
## p_bounce false: the shot is not drawn coming back (a bolt that flies on, as past a cold chain).
## CHAND_DEFLECT: p_face = the struck face's outward normal (the shot bounces off it, the tink lies along it);
## p_lead_from = where the bolt was decided (world): it is drawn flying the last px in at bolt speed before it turns;
## p_ward = nothing drawn there: an arc of ward bars (the catch circle round mouth_at, the foe's feet) shows the stop.
static func spawn(at: Vector2, d: Vector2, p_mode: int, p_heavy: bool, mouth_at: Vector2 = Vector2.INF, p_bounce: bool = true,
		p_face: Vector2 = Vector2.ZERO, p_lead_from: Vector2 = Vector2.INF, p_ward: bool = false) -> void:
	var host: Node = LxBoltFx.overlay_layer() if LxBoltFx.hitfeel() else null # D6: above the night, as the clean hit's mark
	if host == null:
		host = Lx.world if (Lx.world != null and is_instance_valid(Lx.world)) else null
	if host == null or _live >= MAX_LIVE:
		return
	var fx := LxDeflectFx.new()
	fx.mode = p_mode
	fx.dir = d.normalized() if d.length_squared() > 0.0001 else Vector2.RIGHT
	fx.heavy = p_heavy
	fx.bounce_on = p_bounce
	fx.fred = LxHudFx.flash_reduced()
	_seq += 1
	var side: float = 1.0 if _seq % 2 == 0 else -1.0
	# The bolt comes back off the face, kicked to one side (alternating, so a stream fans out instead of stacking).
	fx.bounce = (-fx.dir).rotated(side * (0.55 + 0.12 * float(_seq % 3)))
	if p_face.length_squared() > 0.0001 and p_mode == Mode.RICOCHET: # off the face it hit: the mirror angle, a little toward the normal
		fx.face = p_face.normalized()
		fx.bounce = (fx.dir.bounce(fx.face).normalized() * 0.7 + fx.face * 0.3).rotated(side * 0.12).normalized()
	fx.ward = p_ward and p_mode == Mode.RICOCHET
	var n: int = (4 if p_heavy else 3) if LxBoltFx.hitfeel() else (3 if p_heavy else 2) # D4_W2: was 6 / 4; D6 one more
	for i: int in range(n):
		var a: float = (float(i) - float(n - 1) * 0.5) * 0.5 - side * 0.25
		fx.sparks.append((fx.bounce if fx.face != Vector2.ZERO else -fx.dir).rotated(a) * (110.0 + 20.0 * float((i + _seq) % 3)))
	fx.z_as_relative = false
	fx.z_index = 20 # over the foe and Wick: the face that turned it is in front of them
	host.add_child(fx)
	var start: Vector2 = (at - fx.dir * 14.0) if p_mode == Mode.GULP else at # GULP: the bolt is seen flying the last bit in
	fx.global_position = start.round()
	if mouth_at != Vector2.INF:
		fx.mouth = (mouth_at - start).round()
	if p_lead_from != Vector2.INF and p_mode == Mode.RICOCHET and p_lead_from.distance_to(start) >= 2.0:
		fx.lead = (p_lead_from - start).round()
		fx.lead_t = minf(fx.lead.length() / LEAD_SPEED, 0.09)
	if p_mode == Mode.RICOCHET and LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		# a small cold spark of light, so a block reads in the dark rooms too (smaller than a real hit's burst)
		LxDarknessLayer.active_instance.add_burst_light(at, 12.0 if p_heavy else 9.0, 0.35 if fx.fred else 0.5, 0.08) # D6: dull, smaller than a clean hit's
	_live += 1


func _exit_tree() -> void:
	_live = maxi(0, _live - 1)


func _process(delta: float) -> void:
	t += minf(delta, 0.05)
	if t >= LIFE + lead_t:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if lead_t > 0.0 and t < lead_t: # CHAND_DEFLECT: the bolt flies the last px in, still gold, then turns off the face
		_draw_lead(t / lead_t)
		return
	var t_all: float = t
	t = maxf(0.0, t - lead_t)
	_draw_turn()
	t = t_all


func _draw_turn() -> void:
	var u: float = clampf(t / LIFE, 0.0, 1.0)
	if mode == Mode.GULP:
		_draw_gulp(u)
		return
	if not LxBoltFx.hitfeel():
		_draw_v4(u)
		return
	var stone: Color = PAL["stone"] as Color
	var mauve: Color = PAL["mauve"] as Color
	var dusk: Color = PAL["dusk"] as Color
	var void_c: Color = PAL["void"] as Color
	var nrm: Vector2 = Vector2(-face.y, face.x) if face != Vector2.ZERO else Vector2(-dir.y, dir.x) # along the face
	var sz: float = 0.8 if fred else 1.0
	# 1. The face it struck: a flat tink across the surface, outlined, stone then mauve then gone (a wall, not a wound).
	if u < 0.45:
		var gl: float = roundf(((12.0 if heavy else 9.0) - u * 9.0) * sz)
		for k: float in [-1.0, 1.0]:
			draw_line((nrm * -gl + Vector2(0.0, k)).round(), (nrm * gl + Vector2(0.0, k)).round(), void_c, 1.0)
		draw_line((nrm * -gl).round(), (nrm * gl).round(), stone if u < 0.2 else mauve, 1.0)
	# 2. The tink: a grey diamond on the face (Hollow Knight's clink), no white core. D6 POLISH (Codex r2: "a guarded
	# bolt hit leaves a tiny grey spark that gets lost in the pink attack ring"): it sits in a 2 px void hole so its
	# grey reads by value over wine/rose warning fills, and holds ~8 frames.
	if t < 0.14:
		var L: float = roundf((6.0 if heavy else 5.0) * sz)
		var pts := PackedVector2Array([Vector2(0.0, -L - 2.0), Vector2(L + 2.0, 0.0), Vector2(0.0, L + 2.0), Vector2(-L - 2.0, 0.0)])
		draw_colored_polygon(pts, void_c)
		var pts2 := PackedVector2Array([Vector2(0.0, -L), Vector2(L, 0.0), Vector2(0.0, L), Vector2(-L, 0.0)])
		draw_colored_polygon(pts2, stone)
		draw_rect(Rect2(Vector2(-1.0, -1.0), Vector2(2.0, 2.0)), dusk)
	# 3. A dull grey ring opening at the face on every guarded blow (bigger on heavy), a solid ring on a void band.
	var ring_s: float = 0.2 if heavy else 0.16
	if t < ring_s:
		var q: float = t / ring_s
		var fr: float = roundf(lerpf(5.0, 14.0 if heavy else 10.0, q))
		draw_arc(Vector2.ZERO, fr, 0.0, TAU, 24, Color(void_c, 0.9 * (1.0 - q)), 3.0)
		draw_arc(Vector2.ZERO, fr, 0.0, TAU, 24, Color(stone, 1.0 - q), 1.0)
	# 4. The shot comes back off the face (Gungeon's ricochet): a grey 3 px head with a tail, arcing off and dropping.
	if bounce_on:
		var bu: float = clampf(t / (LIFE * 0.92), 0.0, 1.0)
		var travel: float = BOUNCE_PX * (1.0 - pow(1.0 - bu, 2.0))
		var head: Vector2 = bounce * (3.0 + travel) + Vector2(0.0, 26.0 * bu * bu) # it falls as it slows
		var tail: Vector2 = head - (bounce * (6.0 - 3.0 * bu) + Vector2(0.0, 6.0 * bu))
		var bc: Color = stone # D6 POLISH: stone throughout (mauve sank into rose/wine warnings)
		var ba: float = 1.0 - clampf((bu - 0.65) / 0.35, 0.0, 1.0)
		draw_line((tail + Vector2(1.0, 1.0)).round(), (head + Vector2(1.0, 1.0)).round(), Color(void_c, ba), 3.0)
		draw_line(tail.round(), head.round(), Color(dusk if bu > 0.5 else mauve, ba), 1.0)
		draw_rect(Rect2(head.round() - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), Color(void_c, ba))
		draw_rect(Rect2(head.round() - Vector2.ONE, Vector2(3.0, 3.0)), Color(bc, ba))
	# 5. Grey sparks thrown back off the face, dark-backed, with short trails.
	for v: Vector2 in sparks:
		var sp: Vector2 = v * t * (1.0 - u * 0.55)
		var sa: float = 1.0 - clampf(u * 1.4, 0.0, 1.0)
		var sc: Color = stone
		draw_line((sp - v.normalized() * 4.0 + Vector2(0.0, 1.0)).round(), (sp + Vector2(0.0, 1.0)).round(), Color(void_c, sa), 3.0)
		draw_line((sp - v.normalized() * 4.0).round(), sp.round(), Color(sc, sa), 1.0)
		draw_rect(Rect2(sp.round(), Vector2(2.0, 2.0)), Color(sc, sa))
	if ward and t < 0.3: _draw_ward(nrm, t / 0.3) # on top: the ward is what stopped it


## CHAND_DEFLECT: the bolt's last px in, from where it was decided to the face: its gold head and a short tail.
func _draw_lead(k: float) -> void:
	var gold: Color = PAL["gold"] as Color
	var void_c: Color = PAL["void"] as Color
	var head: Vector2 = lead.lerp(Vector2.ZERO, k)
	var tail: Vector2 = head - dir * 6.0
	draw_line((tail + Vector2(0.0, 1.0)).round(), (head + Vector2(0.0, 1.0)).round(), void_c, 3.0)
	draw_line(tail.round(), head.round(), gold, 1.0)
	draw_rect(Rect2(head.round() - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), void_c)
	draw_rect(Rect2(head.round() - Vector2.ONE, Vector2(2.0, 2.0)), PAL["cream"] as Color)


## CHAND_DEFLECT: a stop with no drawn body behind it (the shot clipped the catch circle round the feet): that circle
## shows as a ward for a beat, an arc of it either side of the contact (ice, then stone) with short cage bars across.
func _draw_ward(nrm: Vector2, q: float) -> void:
	var a: float = 1.0 - q * q
	var col: Color = PAL["ice"] as Color if q < 0.35 else PAL["stone"] as Color
	var void_c: Color = PAL["void"] as Color
	var r: float = mouth.length()
	if r < 4.0 or r > 40.0: # no centre: a straight grille across the face
		var n: Vector2 = face if face != Vector2.ZERO else -dir
		for i: int in range(-2, 3):
			var c: Vector2 = nrm * float(i) * 3.0
			draw_line((c - n * 3.0 + Vector2(1.0, 1.0)).round(), (c + n * 2.0 + Vector2(1.0, 1.0)).round(), Color(void_c, a), 1.0)
			draw_line((c - n * 3.0).round(), (c + n * 2.0).round(), Color(col, a), 1.0)
		return
	var a0: float = (-mouth).angle() # the contact, seen from the centre
	var span: float = lerpf(1.0, 1.4, q) # it opens a little as it fades
	var cen: Vector2 = mouth.round()
	draw_arc(cen, r, 0.0, TAU, 32, Color(PAL["mauve"] as Color, 0.45 * a), 1.0) # the whole ward, faint: her reach
	draw_arc(cen, r, a0 - span, a0 + span, 14, Color(void_c, 0.85 * a), 3.0)
	draw_arc(cen, r, a0 - span, a0 + span, 14, Color(col, a), 1.0)
	for i: int in range(-2, 3):
		var ang: float = a0 + span * float(i) / 2.5
		var rd: Vector2 = Vector2.from_angle(ang)
		var p0: Vector2 = cen + rd * (r - 2.0)
		var p1: Vector2 = cen + rd * (r + 2.0)
		draw_line((p0 + Vector2(1.0, 1.0)).round(), (p1 + Vector2(1.0, 1.0)).round(), Color(void_c, a), 1.0)
		draw_line(p0.round(), p1.round(), Color(col, a), 1.0)


## The round-4 ricochet (`-- hitfeel=0`, A/B captures only): a cream star and a cream-then-grey bounce, under the night.
func _draw_v4(u: float) -> void:
	var stone: Color = PAL["stone"] as Color
	var cream: Color = PAL["cream"] as Color
	var void_c: Color = PAL["void"] as Color
	var nrm: Vector2 = Vector2(-dir.y, dir.x)
	if u < 0.4:
		var gl: float = (7.0 if heavy else 6.0) - u * 6.0
		draw_line((nrm * -gl + Vector2(0.0, 1.0)).round(), (nrm * gl + Vector2(0.0, 1.0)).round(), Color(void_c, 0.6), 1.0)
		draw_line((nrm * -gl).round(), (nrm * gl).round(), Color(cream if u < 0.1 else stone, 1.0 - u * 1.5), 1.0)
	if t < (0.05 if fred else 0.07):
		var L: float = (4.0 if heavy else 3.0) - (1.0 if fred else 0.0)
		for s: int in range(4):
			var sd: Vector2 = Vector2.from_angle(float(s) * PI * 0.5)
			draw_line((sd + Vector2(1.0, 1.0)).round(), (sd * (L + 1.0) + Vector2(1.0, 1.0)).round(), Color(void_c, 0.7), 1.0)
			draw_line(sd, (sd * (L + 1.0)).round(), cream, 1.0)
		draw_rect(Rect2(Vector2.ZERO, Vector2.ONE), cream)
	if heavy and t < 0.16:
		LxTellFx.arc(self, Vector2.ZERO, roundf(lerpf(2.0, 6.0, t / 0.16)), 0.0, TAU, cream if t < 0.06 else stone, 1.0 - t / 0.16, 1.0)
	var bu: float = clampf(t / (LIFE * 0.92), 0.0, 1.0)
	var head: Vector2 = bounce * (3.0 + BOUNCE_PX * (1.0 - pow(1.0 - bu, 2.0))) + Vector2(0.0, 26.0 * bu * bu)
	var tail: Vector2 = head - (bounce * (5.0 - 3.0 * bu) + Vector2(0.0, 6.0 * bu))
	var bc: Color = cream.lerp(stone, clampf(bu * 4.0, 0.0, 1.0))
	var ba: float = 1.0 - clampf((bu - 0.6) / 0.4, 0.0, 1.0)
	if bounce_on:
		draw_line((tail + Vector2(1.0, 1.0)).round(), (head + Vector2(1.0, 1.0)).round(), Color(void_c, 0.75 * ba), 2.0)
		draw_line(tail.round(), head.round(), Color(bc, ba * 0.85), 1.0)
		draw_rect(Rect2(head.round() - Vector2.ONE, Vector2(2.0, 2.0)), Color(bc, ba))
	for v: Vector2 in sparks:
		var sp: Vector2 = v * t * (1.0 - u * 0.55)
		var sa: float = 1.0 - clampf(u * 1.4, 0.0, 1.0)
		var sc: Color = cream if (t < 0.1 and not fred) else stone
		draw_line((sp - v.normalized() * 3.0 + Vector2(0.0, 1.0)).round(), (sp + Vector2(0.0, 1.0)).round(), Color(void_c, 0.6 * sa), 1.0)
		draw_line((sp - v.normalized() * 3.0).round(), sp.round(), Color(sc, sa), 1.0)


## The Light Thief eats it: the gold bolt flies on into the beak, shrinking, and a gold puff closes in on it.
func _draw_gulp(u: float) -> void:
	var gold: Color = PAL["gold"] as Color
	var cream: Color = PAL["cream"] as Color
	var void_c: Color = PAL["void"] as Color
	var k: float = clampf(u * 1.8, 0.0, 1.0)
	var p: Vector2 = Vector2.ZERO.lerp(mouth, k * k)
	if k < 1.0:
		var sz: float = 4.0 if k < 0.3 else (3.0 if k < 0.6 else (2.0 if k < 0.85 else 1.0))
		var r := Rect2((p - Vector2(sz, sz) * 0.5).round(), Vector2(sz, sz))
		draw_rect(Rect2(r.position + Vector2(1.0, 1.0), r.size), Color(void_c, 0.7))
		draw_rect(r, gold)
		draw_rect(Rect2(r.position, Vector2.ONE), cream)
		var trail: Vector2 = (p - mouth).normalized() * 4.0 if p.distance_to(mouth) > 0.5 else Vector2.ZERO
		draw_line(p.round(), (p + trail).round(), Color(gold, 0.6), 1.0)
	if u > 0.4:
		var w: float = (u - 0.4) / 0.6
		LxTellFx.arc(self, mouth, roundf(lerpf(9.0, 1.0, w)), 0.0, TAU, gold, 1.0 - w * 0.8, 2.0)
		for i: int in range(3):
			var md: Vector2 = Vector2.from_angle(float(i) * TAU / 3.0 + 0.5) * lerpf(10.0, 0.0, w)
			draw_rect(Rect2((mouth + md).round(), Vector2.ONE), Color(cream, 1.0 - w))
