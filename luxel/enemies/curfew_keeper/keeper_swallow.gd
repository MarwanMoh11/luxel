extends Node2D
## The Curfew Keeper swallows the light (2026-12-03, Marwan: "he swallows the light bullets into the darkness rather
## than being hit marked like any enemy, emphasizing how unbeatable he is"; docs/fullgame/compete/work/D3_BOSS_VALET.md).
## Visual only: damage, HP, the ward, tells and every rule are untouched. The Keeper opts out of every generic hit mark
## (meta `no_hit_react`: no flash, bruise, recoil, sparks, chips, rings, boss hit-stop or kick from LxHitReact; the
## hit is tagged `swallowed` so Wick's own sparks and rings skip it too). Instead everything that strikes him flows IN,
## bright until it is gone, so it reads at 1x in his dark yard as light absorbed, not a miss (v2, the trailer review):
## the bolt stays gold and cream as it bends into the bell's mouth (the dark opening his eye sits in, per facing), the
## nearby light is inhaled as bright motes, the bell's lip flashes a cream rim as the light goes in, a gold glow lights
## inside the mouth for a beat and is snuffed, and the dark closes on it (the gulp: keeper_drink). A heavy hit (the
## lantern, a dash) swallows bigger; beam ticks are small and rate-limited.

const PAL: Dictionary = LxPalette.PAL
const DrawScript := preload("res://luxel/enemies/curfew_keeper/draw.gd")
const MAX_ITEMS: int = 10
const ARRIVE: float = 0.34 ## share of the swallow the light takes to reach the mouth
## Bolts are caught in his dark before they reach his coat (Marwan, 2026-12-04: "suck the bullets at a further radius
## ... rather than it reaching near his body"; then "the radius should be dynamic depending on how close to head level
## I dont want the abrupt change in direction"). The catch zone is an oval round his head: a bolt at head level is taken
## CATCH_RX out, one above or below it closer in, and from CATCH_RY off head level (his feet) only his body takes it (as any foe).
## From where it is caught the light keeps its own heading and speed and bends into the mouth (no stop, no turn). The
## hit itself (ward, damage, heal) is the same one a touch would have given; only where it is taken moves out.
const CATCH_RX: float = 46.0
const CATCH_RY: float = 36.0
## The dull deflect (blind round 3; Marwan, 2026-12-05: "Dull deflect read"): a blow his guard takes does him no harm
## and must not read like one that did. Guarded = BLOCKED (the ward in front) or GLANCED (asleep, his roar, Wick out of
## his yard, in the air). No swallow: since D6 the grey ricochet every guard uses (LxDeflectFx, above the night: a grey
## tink, the shot seen bouncing back off him, grey sparks; it was a cold spark under the night) and a high metallic tink (keeper_tink; heavy
## blows keep the brain's ward clang). No gold, no drink chime, no hit-stop or bar loss. Feedback only: the ward, the heal
## (its mote is drawn sky now, draw.gd) and every number are as before. A real hit keeps the gold swallow below.
const DULL_LIFE: float = 0.26
const TINK_GAP_S: float = 0.09
## Bells (D4K round 3; Marwan, 2026-12-05: "make it so that the bell doesnt effect him he just swallows the light from
## the bell too"). No bell does anything to him (no stun, wake, weaken, slow, opening or broken tell): he answers a ring
## wave himself (brain.on_ring_wave), so the Island 1 rule never treats him as an unanswered foe. The stretch of the
## wave front that reaches him is cut out of the ring (LxRingWave.eat_arc; it closes again past him) and bends into his
## mouth in the bell's own colours, keeping its outward run before it curves in; the lip flashes, a gulp, his eye flares
## a little, and a low swallow (keeper_bell_gulp). The rest of the wave carries on and works on everything else.
const BELL_LIFE: float = 0.62
const BELL_ARRIVE: float = 0.45
const BELL_HALF_W: float = 15.0 ## px of the wave front he takes: about his body's half width
const BELL_STRANDS: int = 7


## His head (the mouth the light goes into) in world space.
static func head_world(keeper: LxCurfewKeeperBrain) -> Vector2:
	var mv: Object = keeper.moves
	var air: Vector2 = Vector2(0.0, -roundf(float(mv.call("air_h")))) if mv != null else Vector2.ZERO
	var e: Vector2 = DrawScript._eye_local(keeper)
	if not e.is_finite():
		e = DrawScript.point("head_top", keeper.facing) + Vector2(0.0, 14.0)
	return keeper.pos + air + e


## Where on the segment a -> b (world space) a bolt enters his catch oval: 0..1, or -1 if it passes outside.
static func catch_t(keeper: LxCurfewKeeperBrain, a: Vector2, b: Vector2) -> float:
	if keeper == null or keeper.state == LxEnemyBrain.State.DEAD:
		return -1.0
	var c: Vector2 = head_world(keeper)
	var sq := Vector2(1.0, CATCH_RX / CATCH_RY) # squash the oval into a circle of radius CATCH_RX
	var a2: Vector2 = (a - c) * sq
	var b2: Vector2 = (b - c) * sq
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, a2, b2).length() > CATCH_RX:
		return -1.0
	return LxHurtShape._circle_entry(Vector2.ZERO, CATCH_RX, a2, b2)

var k: LxCurfewKeeperBrain = null
var items: Array[Dictionary] = []
var dulls: Array[Dictionary] = [] # guarded blows: {t, at (local), dir, heavy}
var bells: Array[Dictionary] = [] # bell light swallowed: {t, tone, from: Array[Vector2] (local), out: Vector2 px/s per strand, sounded}
var _tink_cd: float = 0.0
var _gulp_cd: float = 0.0
var _tick_cd: float = 0.0


static func on_hit(keeper: LxCurfewKeeperBrain, hit: Object, result: int = LxEnemyBrain.HitResult.CHIPPED) -> void:
	if keeper == null or hit == null or not keeper.is_inside_tree():
		return
	hit.set_meta(&"swallowed", true) # Wick's landed-hit sparks and rings skip it (wick_combat.on_hit_landed)
	_node(keeper).call("add", hit, result)


static func _node(keeper: LxCurfewKeeperBrain) -> Node2D:
	var sw: Node2D = keeper.get_node_or_null(^"KeeperSwallow") as Node2D
	if sw == null:
		sw = (load("res://luxel/enemies/curfew_keeper/keeper_swallow.gd") as GDScript).new() as Node2D
		sw.name = "KeeperSwallow"
		sw.set("k", keeper)
		keeper.add_child(sw)
	return sw


## A ring wave reached him (see BELL_LIFE): nothing happens to him but the swallow.
static func on_bell(keeper: LxCurfewKeeperBrain, wave: Object, tone: String, _dir: Vector2) -> void:
	if keeper == null or wave == null or not keeper.is_inside_tree() or keeper.state == LxEnemyBrain.State.DEAD:
		return
	keeper.set_meta(&"lx_bell_gulps", int(keeper.get_meta(&"lx_bell_gulps", 0)) + 1)
	_node(keeper).call("add_bell", wave, tone)


func add_bell(wave: Object, tone: String) -> void:
	var o_v: Variant = wave.get("origin")
	var origin: Vector2 = o_v as Vector2 if o_v is Vector2 else k.global_position + Vector2(0.0, 40.0)
	var c: Vector2 = k.global_position + _centre()
	var dist: float = maxf(8.0, origin.distance_to(c))
	var ang: float = (c - origin).angle()
	var hw: float = clampf(atan(BELL_HALF_W / dist), 0.06, 1.3)
	if wave.has_method("eat_arc"):
		wave.call("eat_arc", ang, hw, dist - k.body_radius - 4.0, dist + 30.0)
	var spd: float = float(wave.get("speed")) if (wave.get("speed") is float) else 135.0
	var from: Array[Vector2] = []
	var outs: Array[Vector2] = []
	for j: int in range(BELL_STRANDS):
		var a: float = ang + hw * lerpf(-1.0, 1.0, float(j) / float(BELL_STRANDS - 1))
		from.append(origin + Vector2.from_angle(a) * (dist - 6.0) - k.global_position)
		outs.append(Vector2.from_angle(a) * spd)
	if bells.size() >= 4:
		bells.pop_front()
	bells.append({"t": 0.0, "tone": tone, "from": from, "out": outs, "sounded": false})
	set_process(true)


func add(hit: Object, result: int = LxEnemyBrain.HitResult.CHIPPED) -> void:
	var src: String = str(hit.get("source"))
	var heavy: bool = hit.has_method("is_heavy") and bool(hit.call("is_heavy"))
	var tick: bool = src == "beam"
	if tick:
		if _tick_cd > 0.0:
			return
		_tick_cd = 0.12
	var size: float = 0.55 if tick else (1.6 if heavy else 1.0)
	var o_v: Variant = hit.get("origin")
	var c: Vector2 = _centre()
	var from: Vector2 = c + Vector2(-8.0, 0.0)
	if o_v is Vector2:
		var rel: Vector2 = (o_v as Vector2) - k.pos
		from = c + rel.normalized() * (15.0 + 4.0 * size) if rel.length() > 1.0 else from # where it meets his coat
	if hit.has_meta(&"lx_contact"):
		from = (hit.get_meta(&"lx_contact") as Vector2) - k.global_position # where the shot touched his drawn body
	if result <= LxEnemyBrain.HitResult.BLOCKED:
		_add_dull(hit, from, heavy)
		return
	if items.size() >= MAX_ITEMS:
		items.pop_front()
	var bend: float = 10.0 * size * (1.0 if (int(k.get_instance_id() + items.size()) % 2 == 0) else -1.0)
	var motes: Array[Vector2] = []
	var nm: int = int(round(4.0 + 3.0 * size))
	for i: int in range(nm):
		var a: float = TAU * float(i) / float(nm) + float(items.size()) * 0.7
		motes.append(Vector2.from_angle(a) * (12.0 + 7.0 * size) * (0.75 + 0.25 * float(i % 2)))
	var life: float = 0.42 + 0.14 * size
	var arrive: float = ARRIVE
	var fly: Vector2 = Vector2.ZERO # a caught bolt: its heading in px/s, kept as it bends into the mouth
	var dv: Variant = hit.get("dir")
	if hit.has_meta(&"lx_speed") and dv is Vector2 and (dv as Vector2).length() > 0.1:
		var spd: float = maxf(120.0, float(hit.get_meta(&"lx_speed")))
		fly = (dv as Vector2).normalized() * spd
		var travel: float = clampf(from.distance_to((_mouth()[0]) as Vector2) * 1.15 / spd, 0.05, 0.30)
		life = travel + 0.30 + 0.10 * size
		arrive = travel / life
	items.append({"t": 0.0, "life": life, "arrive": arrive, "fly": fly, "from": from, "size": size, "bend": bend, "motes": motes})
	if _gulp_cd <= 0.0 and not tick:
		_gulp_cd = 0.14
		k.emit_sfx("keeper_drink")
	set_process(true)


func _add_dull(hit: Object, at: Vector2, heavy: bool) -> void:
	var dv: Variant = hit.get("dir")
	var d: Vector2 = (dv as Vector2).normalized() if (dv is Vector2 and (dv as Vector2).length() > 0.1) else (at - _centre()).normalized() * -1.0
	if dulls.size() >= MAX_ITEMS:
		dulls.pop_front()
	dulls.append({"t": 0.0, "at": at.round(), "dir": d if d.is_finite() and d != Vector2.ZERO else Vector2.RIGHT, "heavy": heavy, "seq": dulls.size() + items.size()})
	if _tink_cd <= 0.0 and not heavy: # a heavy blow's clang (keeper_ward) comes from the brain
		_tink_cd = TINK_GAP_S
		k.emit_sfx("keeper_tink")
	# D6 HITFEEL (blind round 4: his guard "isn't reading yet at 1x in motion"): the one grey ricochet every guard uses,
	# drawn above the night (under it, in his dark yard, the cold spark was lost): grey tink, the shot seen bouncing off.
	LxDeflectFx.spawn(k.global_position + at, d, LxDeflectFx.Mode.RICOCHET, heavy)
	set_process(true)


func _centre() -> Vector2:
	var mv: Object = k.moves
	var air: Vector2 = Vector2(0.0, -roundf(float(mv.call("air_h")))) if mv != null else Vector2.ZERO
	return air + DrawScript.point("body_centre", k.facing)


## The bell's mouth in the Keeper's local space: [centre, half-size of its lip]. The eye sits in its dark; seen from
## the side the mouth opens toward his facing, from behind only the bell's lower rim shows (the light goes in under it).
func _mouth() -> Array:
	var mv: Object = k.moves
	var air: Vector2 = Vector2(0.0, -roundf(float(mv.call("air_h")))) if mv != null else Vector2.ZERO
	var f: Vector2 = Vector2.from_angle(k.facing)
	var e: Vector2 = DrawScript._eye_local(k)
	if absf(f.y) > absf(f.x) * 1.15:
		if f.y >= 0.0 and e.is_finite():
			return [air + e + Vector2(0.0, 0.5), Vector2(6.0, 3.0)]
		return [air + DrawScript.point("head_top", k.facing) + Vector2(0.0, 20.0), Vector2(7.0, 2.0)]
	var sx: float = -1.0 if f.x < 0.0 else 1.0
	if not e.is_finite():
		return [air + DrawScript.point("head_top", k.facing) + Vector2(4.0 * sx, 12.0), Vector2(2.0, 5.0)]
	return [air + e + Vector2(-1.0 * sx, 0.0), Vector2(2.0, 5.0)]


func _lip(ctr: Vector2, hs: Vector2, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i: int in range(17):
		var a: float = TAU * float(i) / 16.0
		pts.append((ctr + Vector2(cos(a) * hs.x, sin(a) * hs.y)).round())
	draw_polyline(pts, col, w)


func _process(delta: float) -> void:
	_gulp_cd = maxf(0.0, _gulp_cd - delta)
	_tick_cd = maxf(0.0, _tick_cd - delta)
	_tink_cd = maxf(0.0, _tink_cd - delta)
	var b: int = bells.size() - 1
	while b >= 0:
		var bt: float = float(bells[b]["t"]) + delta
		bells[b]["t"] = bt
		if not bool(bells[b]["sounded"]) and bt >= BELL_ARRIVE * BELL_LIFE:
			bells[b]["sounded"] = true
			k.emit_sfx("keeper_bell_gulp")
		if bt >= BELL_LIFE:
			bells.remove_at(b)
		b -= 1
	var j: int = dulls.size() - 1
	while j >= 0:
		dulls[j]["t"] = float(dulls[j]["t"]) + delta
		if float(dulls[j]["t"]) >= DULL_LIFE:
			dulls.remove_at(j)
		j -= 1
	var i: int = items.size() - 1
	while i >= 0:
		items[i]["t"] = float(items[i]["t"]) + delta
		if float(items[i]["t"]) >= float(items[i]["life"]):
			items.remove_at(i)
		i -= 1
	queue_redraw()
	if items.is_empty() and dulls.is_empty() and bells.is_empty() and _gulp_cd <= 0.0 and _tink_cd <= 0.0:
		set_process(false)


static func _bez(a: Vector2, ctl: Vector2, b: Vector2, u: float) -> Vector2:
	return a.lerp(ctl, u).lerp(ctl.lerp(b, u), u)


func _draw() -> void:
	if k == null or not is_instance_valid(k) or k.state == LxEnemyBrain.State.DEAD:
		return
	var m: Array = _mouth()
	var sink: Vector2 = m[0] as Vector2
	var hs: Vector2 = m[1] as Vector2
	var fred: bool = LxHudFx.flash_reduced()
	# D6: guarded blows are drawn by LxDeflectFx above the night (the dulls list stays as the record checks read)
	var hot: Color = PAL["gold" if fred else "cream"] as Color
	for it: Dictionary in items:
		var u: float = float(it["t"]) / float(it["life"])
		var sz: float = float(it["size"])
		var from: Vector2 = it["from"] as Vector2
		var arrive: float = float(it.get("arrive", ARRIVE))
		var fly: Vector2 = it.get("fly", Vector2.ZERO) as Vector2
		var caught: bool = fly != Vector2.ZERO
		var ctl: Vector2 = from.lerp(sink, 0.5) + (sink - from).orthogonal().normalized() * float(it["bend"])
		if caught: # the curve leaves along the bolt's own heading at its own speed (Bezier start = 2(ctl - from) * h'(0) / T)
			ctl = from + fly * (arrive * float(it["life"])) / (2.0 * 0.85)
		# 0. a touch (lantern, dash, beam): a cream knot snared where it struck for the first frames, never a miss
		if u < 0.16 and not caught:
			var cs: float = roundf(2.0 + 2.0 * sz * (1.0 - u / 0.16))
			var fp: Vector2 = from.round()
			for sd: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(fp, fp + sd * cs, PAL["void"] as Color, 3.0)
				draw_line(fp, fp + sd * cs, PAL["gold"] as Color, 1.0)
			draw_rect(Rect2(fp - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), hot)
		# 1. the light itself, still bright, pulled along a bending path into the mouth (accelerating), a gold tail
		var us: float = clampf(u / arrive, 0.0, 1.0)
		if us < 1.0:
			var head: float = us * (0.85 + 0.15 * us) if caught else us * us # a caught bolt never slows: it speeds up into him
			# his dark reaching out for it: a dotted plum drag line from the light to the mouth, ahead of it
			for di: int in range(1, 6):
				var dp: Vector2 = _bez(from, ctl, sink, lerpf(head, 1.0, float(di) / 6.0)).round()
				draw_rect(Rect2(dp, Vector2.ONE), PAL["plum" if di % 2 == 0 else "mauve"] as Color)
			var tail: float = maxf(0.0, head - 0.35)
			var pts := PackedVector2Array()
			for sidx: int in range(7):
				pts.append(_bez(from, ctl, sink, lerpf(tail, head, float(sidx) / 6.0)).round())
			draw_polyline(pts, PAL["void"] as Color, 4.0)
			draw_polyline(pts, PAL["gold"] as Color, 2.0 if sz >= 0.9 else 1.0)
			var hp: Vector2 = pts[pts.size() - 1]
			var hr: float = (3.0 if sz >= 0.9 else 2.0) + (1.0 if sz > 1.2 else 0.0)
			draw_rect(Rect2(hp - Vector2(hr + 1.0, hr + 1.0), Vector2(hr * 2.0 + 2.0, hr * 2.0 + 2.0)), PAL["void"] as Color)
			draw_rect(Rect2(hp - Vector2(hr, hr), Vector2(hr * 2.0, hr * 2.0)), PAL["gold"] as Color)
			draw_rect(Rect2(hp - Vector2.ONE, Vector2(2.0, 2.0)), hot)
		# 2. the light round about inhaled after it: bright motes rushing into the mouth
		var motes: Array = it["motes"] as Array
		for mi: int in range(motes.size()):
			var mu: float = clampf((u - 0.04 * float(mi % 4)) / 0.5, 0.0, 1.0)
			if mu <= 0.0 or mu >= 1.0:
				continue
			var mp: Vector2 = (sink + (motes[mi] as Vector2)).lerp(sink, mu * mu).round()
			var mcol: Color = (hot if mu < 0.35 else PAL["gold"] as Color) if mu < 0.75 else PAL["apricot"] as Color
			draw_rect(Rect2(mp - Vector2.ONE, Vector2(3.0, 3.0)), PAL["void"] as Color)
			draw_rect(Rect2(mp - Vector2(0.5, 0.5).floor(), Vector2(2.0, 2.0) if mu < 0.6 else Vector2.ONE), mcol)
		_draw_in(sink, hs, sz, (u - arrive) / (1.0 - arrive), hot, PAL["gold"] as Color, PAL["apricot"] as Color)
	for bl: Dictionary in bells:
		_draw_bell(bl, sink, hs, fred)


## 3. it goes in: the lip flashes (hot), the inside of the bell glows (glow, then glow2) for a beat, then the glow is
## snuffed; 4. the dark closes on it; the gulp: a ring of dark round his bell collapsing onto the mouth (inward only).
func _draw_in(sink: Vector2, hs: Vector2, sz: float, ua: float, hot: Color, glow: Color, glow2: Color) -> void:
	if ua < 0.0:
		return
	var ghs: Vector2 = hs * (1.0 + 0.15 * sz)
	if ua < 0.38:
		_lip(sink, ghs + Vector2.ONE, PAL["void"] as Color, 3.0)
		_lip(sink, ghs, hot if ua < 0.18 else glow, 1.0)
		var gl: float = 1.0 - ua / 0.38
		var ih: Vector2 = (hs - Vector2(1.0, 1.0)) * gl
		if ih.x >= 0.5 and ih.y >= 0.5:
			draw_set_transform(sink.round(), 0.0, Vector2(ih.x, ih.y))
			draw_circle(Vector2.ZERO, 1.0, glow if ua < 0.2 else glow2)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif ua < 0.8:
		draw_set_transform(sink.round(), 0.0, Vector2(hs.x, hs.y))
		draw_circle(Vector2.ZERO, 1.0, PAL["void"] as Color)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if ua < 0.8:
		var ru: float = ua / 0.8
		var rr: float = lerpf(13.0 + 6.0 * sz, 2.0, ru * ru)
		_lip(sink, Vector2(rr, rr * 0.8), PAL["void"] as Color, 3.0)
		_lip(sink, Vector2(rr, rr * 0.8), PAL["mauve" if ru < 0.5 else "plum"] as Color, 1.0)


## A bell's light going in: the stolen stretch of the ring runs on outward a beat, then bends into the mouth, drawn as
## one bright band through its strands (the ring's own 1 px core over a dark edge) that narrows into the mouth.
func _draw_bell(bl: Dictionary, sink: Vector2, hs: Vector2, fred: bool) -> void:
	var trip: Array[Color] = LxToyDraw.color_triplet(str(bl["tone"]))
	var hot: Color = trip[1] if fred else trip[2]
	var u: float = float(bl["t"]) / BELL_LIFE
	var us: float = clampf(u / BELL_ARRIVE, 0.0, 1.0)
	var froms: Array = bl["from"] as Array
	var outs: Array = bl["out"] as Array
	if us < 1.0:
		var head: float = us * (0.85 + 0.15 * us)
		var tail: float = maxf(0.0, head - 0.3)
		var band := PackedVector2Array()
		var tails: Array[PackedVector2Array] = []
		for j: int in range(froms.size()):
			var f: Vector2 = froms[j] as Vector2
			var ctl: Vector2 = f + (outs[j] as Vector2) * (BELL_ARRIVE * BELL_LIFE) / (2.0 * 0.85)
			band.append(_bez(f, ctl, sink, head).round())
			if j % 3 == 0:
				var tl := PackedVector2Array()
				for si: int in range(5):
					tl.append(_bez(f, ctl, sink, lerpf(tail, head, float(si) / 4.0)).round())
				tails.append(tl)
		for tl2: PackedVector2Array in tails:
			draw_polyline(tl2, PAL["void"] as Color, 3.0)
			draw_polyline(tl2, trip[0], 1.0)
		draw_polyline(band, PAL["void"] as Color, 3.0)
		draw_polyline(band, trip[1], 2.0 if us < 0.6 else 1.0)
		for bi: int in range(0, band.size(), 2):
			draw_rect(Rect2(band[bi], Vector2.ONE), hot)
	var ua: float = (u - BELL_ARRIVE) / (1.0 - BELL_ARRIVE)
	_draw_in(sink, hs, 1.1, ua, hot, trip[1], trip[0])
	if ua >= 0.0 and ua < 0.55 and LxKeeperEye.on(): # FINALE3 PULL: the masked eye deepens (no cross on the hood)
		k.set_meta(&"lx_eye_flare", maxf(float(k.get_meta(&"lx_eye_flare", 0.0)), 1.0 - ua / 0.55))
	elif ua >= 0.0 and ua < 0.55: # his eye flares a little as it goes down
		var e: Vector2 = DrawScript._eye_local(k)
		if e.is_finite():
			var mv: Object = k.moves
			var air: Vector2 = Vector2(0.0, -roundf(float(mv.call("air_h")))) if mv != null else Vector2.ZERO
			var ep: Vector2 = (e + air).round()
			var arm: float = roundf(3.0 - ua * 3.0) if not fred else 1.0
			var arms: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
			if arm >= 1.0:
				for sd: Vector2 in arms:
					draw_line(ep + sd, ep + sd * (arm + 1.0), PAL["void"] as Color, 3.0)
				for sd2: Vector2 in arms:
					draw_line(ep + sd2, ep + sd2 * (arm + 1.0), trip[2] if ua < 0.25 else trip[1], 1.0)
			draw_rect(Rect2(ep, Vector2.ONE), PAL["cream"] as Color)
