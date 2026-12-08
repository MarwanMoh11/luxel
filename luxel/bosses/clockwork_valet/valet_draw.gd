extends RefCounted
## Drawing for the Clockwork Valet (luxel/bosses/clockwork_valet/brain.gd), split out of the brain (600-line cap).
## Static, on the boss node, over his sprite (D4C N4: the sprite is the creature; these are the few marks that teach the
## fight): his gaze to a light, a blocked hit's glint, the exposed key and its gold breath, the polish pips, and the
## stall nudge's glance (valet_nudge.gd). His trays and the banked key are the sprite's, never drawn twice.

const PAL: Dictionary = LxPalette.PAL
const TURN_BEAT_S: float = 0.45


static func draw(v: LxClockworkValetBoss, off: Vector2) -> void:
	if v.boss_state == LxBossBase.BossState.DEATH:
		return
	var c: Vector2 = off.round()
	var fred: bool = v.is_flash_reduced()
	var fv: Vector2 = Vector2.from_angle(v.facing)
	# the sprite's view (as LxSpriteSheet.draw_actor picks it), so the marks sit on the drawn body
	var view: int = 1 if fv.y >= 0.0 else 2 # 0 side, 1 front, 2 back
	if absf(fv.y) <= absf(fv.x) * 1.15: view = 0
	var sgn: float = -1.0 if fv.x < 0.0 else 1.0
	# his gaze, only when it means something: a gold dotted line from his eye (the monocle) to the light he turns
	# to (a thrown or hung lantern, a lamp, the stall nudge's glance). On Wick he just faces him: no line.
	var eye: Vector2 = c + (Vector2(5.0 * sgn, -48.0) if view == 0 else (Vector2(3.0, -47.0) if view == 1 else Vector2(0.0, -46.0)))
	var at_l: Vector2 = v.attention_pos() - v.pos
	var on_light: bool = v.lure != LxClockworkValetBoss.Lure.NONE or v._lantern_free() or v._intro_show
	var nudge: Vector2 = v.nudge.glance_at() if v.nudge != null else Vector2.INF
	if nudge != Vector2.INF and not on_light:
		at_l = nudge - v.pos
		on_light = true
		_glance_mark(v, at_l, fred)
	var tt: float = v._clock - float(v.get_meta(&"lx_turn_at", -99.0)) # D6: seconds since he turned to a light
	if on_light and v.boss_state != LxBossBase.BossState.STAGGER and at_l.distance_to(eye) > 12.0:
		var gd: Vector2 = (at_l - eye).normalized()
		LxTellFx.dots(v, eye + gd * 4.0, eye + gd * maxf(4.0, at_l.distance_to(eye) - 6.0), PAL["gold"] as Color, 0.9, 5.0, 4.0)
		if tt >= 0.0 and tt < TURN_BEAT_S:
			_turn_beat(v, eye, at_l, tt, fred)
	# a blocked hit rings off the front tray: one small cream glint where it struck (the sprite is the tray)
	if v.clank_t > 0.0 and not v.is_key_exposed():
		var sp: Vector2 = (c + fv * 12.0 + Vector2(0.0, -24.0)).round()
		var dull: bool = LxClockworkValetBoss.v3() # D10 (B #2): a guarded blow is dull grey, never a bright glint (D6 HITFEEL)
		for d: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			v.draw_rect(Rect2(sp + d, Vector2.ONE), (PAL["stone"] if dull and d == Vector2.ZERO else (PAL["mauve"] if dull else PAL["cream"])) as Color)
	# the winding key, only while it is open to a hit (the sprite draws it banked on his back the rest of the time, and
	# warm in his `attend` pose): gold over the sprite's key hub, turning, with one slow gold breath round it: the target.
	# D4E: the key sits on his left shoulder blade, so from the front its bow sticks up over that shoulder (screen right)
	if v.is_key_exposed():
		var kp: Vector2 = key_at(v, c)
		var op: LxValetOpening = v.opening
		var beat: bool = tt >= 0.0 and tt < 0.6 # D6: the turn to a light: the key goes big for a beat (Codex: it lost to the lantern)
		var big: bool = (op != null and op.waiting) or beat # the opening: his back is the target, the key big, bright and pulsing
		var plate: bool = LxClockworkValetBoss.v3() and not (op != null and op.waiting)
		if plate: # D10 (B #2): the open back is a lit plate, steady for the whole window, gone the moment it shuts
			_back_plate(v, kp, view, sgn)
		if not plate: # the plate draws its own key (dark across the lit plate)
			var bw: Vector2 = Vector2.from_angle(0.0 if fred else v._key_spin) * (5.0 if big else 3.0)
			v.draw_line((kp - bw).round() + Vector2(0.0, 1.0), (kp + bw).round() + Vector2(0.0, 1.0), PAL["void"] as Color, 2.0 if big else 1.0)
			v.draw_line((kp - bw).round(), (kp + bw).round(), PAL["gold"] as Color, 2.0 if big else 1.0)
			v.draw_rect(Rect2(kp - (Vector2.ONE if big else Vector2.ZERO), Vector2.ONE * (2.0 if big else 1.0)), PAL["cream"] as Color)
		if big and not beat:
			_opening_glow(v, c, kp, fv, fred)
		elif op != null and op.woke_t >= 0.0 and op.woke_t < 0.5:
			_opening_sparks(v, kp, op.woke_t, fred)
		elif beat: # D6: the key flares the moment he turns away: the back is open now
			if tt < 0.5: _opening_sparks(v, kp, tt, fred)
			LxTellFx.arc(v, kp, roundf(5.0 + 14.0 * minf(1.0, tt / 0.6)), 0.0, TAU, PAL["gold"] as Color, 1.0 - tt / 0.6, 2.0)
			LxTellFx.arc(v, kp, 4.0, 0.0, TAU, PAL["cream"] as Color, 0.9, 2.0)
		if v.lure != LxClockworkValetBoss.Lure.NONE and v.boss_state != LxBossBase.BossState.STAGGER and not (op != null and op.waiting):
			# D6: the shared "open now" mark (DEMO_STANDARDS 6: a gold dotted ellipse at the feet) while a lure holds his back open
			LxTellFx.open_mark(v, (c - fv * 6.0 + Vector2(0.0, 1.0)).round(), v.body_radius + 3.0, 0.95 if beat else 0.6)
		elif v.boss_state != LxBossBase.BossState.STAGGER and not plate: # D10: the plate holds steady instead of a breath
			var kk: float = 0.5 if fred else fmod(v._clock * 1.6, 1.0)
			LxTellFx.arc(v, kp, roundf(5.0 + 4.0 * kk), 0.0, TAU, PAL["gold"] as Color, 0.7 * (1.0 - kk * 0.6), 2.0)
	# polish pips: blocked bolts he will return with compliments (the Return Service is charging)
	if v.polish > 0 and not v.is_key_exposed():
		for i: int in range(mini(v.polish, LxClockworkValetBoss.POLISH_MAX)):
			var pp: Vector2 = (c + Vector2(-6.0 + float(i) * 4.0, v.body_radius + 6.0)).round()
			LxTellFx.dot(v, pp, PAL["cream"] as Color if v.polish >= LxClockworkValetBoss.POLISH_MAX else PAL["stone"] as Color, 1.0)


## D10 VALET3 (blind round 6, B #2: "the opening teaches the dodge more clearly than the punish ... the exposed back a
## distinct lit plate"): while his key is open (a lure, a stumble, the unwind) a brass plate behind the key is lit gold,
## steady, for the whole window ("open now" is Wick's gold, DEMO_STANDARDS 6), with a void edge so it holds on his dark
## coat and the key turning dark across it; valet_art.gd lays a small warm pool on it so it reads in the night.
static func _back_plate(v: LxClockworkValetBoss, kp: Vector2, view: int, sgn: float) -> void:
	var sz: Vector2 = Vector2(11.0, 9.0) if view == 2 else (Vector2(5.0, 9.0) if view == 0 else Vector2(7.0, 7.0))
	var o: Vector2 = (kp - (sz * 0.5).floor() + (Vector2(sgn * -1.0, 0.0) if view == 0 else Vector2.ZERO)).round()
	if v.pose_anim() == "kneel_fix": o += Vector2(-3.0, 5.0) # he is down on one knee: the key sits lower on his back
	# D10 INTEGRATE (VALET3 open item): the plate warns before it shuts: in a timed window's last 0.4 s it flickers to
	# apricot every 0.06 s (flash reduction: steady apricot), so the punish window's end is read, not guessed.
	var left: float = _plate_left(v)
	var dim: bool = left < 0.4 and (v.is_flash_reduced() or int(floorf(left / 0.06)) % 2 == 0)
	v.draw_rect(Rect2(o - Vector2.ONE, sz + Vector2(2.0, 2.0)), PAL["void"] as Color)
	v.draw_rect(Rect2(o, sz), (PAL["apricot"] if dim else PAL["gold"]) as Color)
	v.draw_rect(Rect2(o, Vector2(sz.x, 1.0)), (PAL["gold"] if dim else PAL["cream"]) as Color) # lit top edge
	v.draw_rect(Rect2(o + Vector2(0.0, sz.y - 1.0), Vector2(sz.x, 1.0)), PAL["apricot"] as Color)
	var mid: Vector2 = (o + (sz * 0.5).floor()).round()
	var bw: Vector2 = (Vector2.from_angle(0.0 if v.is_flash_reduced() else v._key_spin) * (minf(sz.x, sz.y) * 0.5 - 1.0)).round()
	v.draw_line(mid - bw, mid + bw, PAL["night"] as Color, 1.0)                       # the key, dark across the light
	v.draw_rect(Rect2(mid, Vector2.ONE), PAL["void"] as Color)


## How long his open back has left where it can be known (the unwind, a stumble, a jam's fix, a fetch's walk, a trim's
## pinch); INF while it can't (a bow ends when Wick takes the lantern).
static func _plate_left(v: LxClockworkValetBoss) -> float:
	if v.boss_state == LxBossBase.BossState.STAGGER: return v.state_timer
	var sc: float = maxf(1.0, v.get_tell_scale())
	match v.lure:
		LxValetLures.L_STUMBLE: return LxValetLures.STUMBLE_S * sc - v.lure_t
		LxValetLures.L_JAM: return (LxValetLures.JAM_FIX_S * sc - v.lure_fix) if v.lure_fix > 0.0 else INF
		LxValetLures.L_FETCH:
			return minf(4.0 - v.lure_t, maxf(0.0, v.pos.distance_to(v._get_lantern_pos()) - 18.0) / LxValetLures.FETCH_SPEED)
		LxValetLures.L_LAMP:
			var lamp: Object = v.lure_lamp
			if lamp != null and is_instance_valid(lamp) and float(lamp.get("trim_t")) > 0.0:
				return LxValetLures.PINCH_S - float(lamp.get("trim_t"))
	return INF


## Where his key sits on the drawn body (local to the node; c = the draw offset), by the view the sprite shows.
static func key_at(v: LxClockworkValetBoss, c: Vector2) -> Vector2:
	var fv: Vector2 = Vector2.from_angle(v.facing)
	var view: int = 1 if fv.y >= 0.0 else 2 # 0 side, 1 front, 2 back
	if absf(fv.y) <= absf(fv.x) * 1.15: view = 0
	var sgn: float = -1.0 if fv.x < 0.0 else 1.0
	return (c + (Vector2(-15.0 * sgn, -28.0) if view == 0 else (Vector2(-4.5, -23.0) if view == 2 else Vector2(9.0, -41.0)))).round()


## The opening (valet_opening.gd): the key breathes a bright gold core and a ring, and the gold "open" oval lies at his
## feet on his back's side (the same gold as every opening, LxTellFx.open_mark): hit here.
static func _opening_glow(v: LxClockworkValetBoss, c: Vector2, kp: Vector2, fv: Vector2, fred: bool) -> void:
	var k: float = 0.5 if fred else fmod(v.opening.t * 1.1, 1.0)
	LxTellFx.arc(v, kp, roundf(6.0 + 8.0 * k), 0.0, TAU, PAL["gold"] as Color, 0.95 * (1.0 - k * 0.75), 2.0)
	LxTellFx.arc(v, kp, 4.0, 0.0, TAU, PAL["cream"] as Color, 0.8 if fred else 0.55 + 0.4 * (1.0 - k), 2.0)
	var feet: Vector2 = (c - fv * 6.0 + Vector2(0.0, 1.0)).round()
	LxTellFx.open_mark(v, feet, v.body_radius + 3.0, 0.85 if fred else 0.7 + 0.25 * sin(v.opening.t * 4.0))


## The opening blow: sparks fly off the key as it slips back a few teeth.
static func _opening_sparks(v: LxClockworkValetBoss, kp: Vector2, t: float, fred: bool) -> void:
	var n: int = 3 if fred else 6
	var a: float = 1.0 - t / 0.5
	for i: int in range(n):
		var d: Vector2 = Vector2.from_angle(-PI * 0.5 + (float(i) - float(n - 1) * 0.5) * 0.55)
		var p: Vector2 = (kp + d * (3.0 + t * 46.0) + Vector2(0.0, t * t * 30.0)).round()
		v.draw_rect(Rect2(p, Vector2.ONE), Color(PAL["cream" if i % 2 == 0 else "gold"] as Color, a))


## Where the nudge's glance lands: a gold ring breathing on the hook or lamp (local coords on the boss node).
static func _glance_mark(v: LxClockworkValetBoss, at_l: Vector2, fred: bool) -> void:
	var k: float = v.nudge.glance_k()
	var r: float = roundf(7.0 + (0.0 if fred else (1.0 - k) * 4.0))
	var p: Vector2 = at_l.round()
	LxTellFx.arc(v, p, r, 0.0, TAU, PAL["gold"] as Color, k, 2.0)


## D6 (blind round 4: "his turn to the bait is hard to learn"): the moment he turns to a light, his look runs out from
## the monocle to it as a solid gold line (0.15 s), the light gets a gold ring that opens out, then the line settles
## to the usual dotted gaze. With the key's flare (above) it shows cause and effect in one beat: light there, back open.
static func _turn_beat(v: LxClockworkValetBoss, eye: Vector2, at_l: Vector2, tt: float, fred: bool) -> void:
	var u: float = clampf(tt / 0.15, 0.0, 1.0)
	var a: float = 1.0 - clampf((tt - 0.15) / (TURN_BEAT_S - 0.15), 0.0, 1.0)
	var gd: Vector2 = (at_l - eye).normalized()
	var ln: float = maxf(4.0, at_l.distance_to(eye) - 6.0)
	var tip: Vector2 = eye + gd * (4.0 + (ln - 4.0) * u)
	v.draw_line((eye + gd * 4.0).round() + Vector2(0.0, 1.0), tip.round() + Vector2(0.0, 1.0), Color(PAL["void"] as Color, 0.8 * a), 2.0)
	v.draw_line((eye + gd * 4.0).round(), tip.round(), Color(PAL["gold"] as Color, a), 2.0 if not fred else 1.0)
	if u >= 1.0:
		var k: float = clampf((tt - 0.15) / (TURN_BEAT_S - 0.15), 0.0, 1.0)
		LxTellFx.arc(v, at_l.round(), roundf(5.0 + 12.0 * k), 0.0, TAU, PAL["gold"] as Color, 1.0 - k, 2.0)
