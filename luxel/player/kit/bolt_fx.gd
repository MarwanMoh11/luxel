class_name LxBoltFx
extends Node2D
## D4L BOLTFEEL (docs/fullgame/compete/work/D4L_BOLTFEEL.md): Wick's bolts, their muzzle burst and their impact star,
## drawn ABOVE the night. Under the darkness veil a gold bolt in the dark was crushed to a dim olive 2-3 px dot (the
## blind review: "tiny 2-3 px yellow-green dots, negligible muzzle flash"); light is never dimmed by the night.
##   - the bolt: a pixel fireball, a 5x5 gold head with a cream heart and a nose, outlined as a teardrop (round in
##     front, pointed behind), then a few embers left behind with gaps between them. Round 2 (the v13c blind review
##     read the round-1 comet, an outlined 22x7 bar from Wick's hand, as "a glowing paddle / club" held in his hand):
##     no outline along the trail, the trail grows with the distance flown, and nothing of the bolt is drawn until its
##     head is clear of Wick's body by 2 px (pixels of a trail still over him are cut), so it is seen leaving him;
##   - the muzzle: ONE frame of an outlined pop at the lantern, then sparks thrown forward off it (2 frames), never
##     joined to the bolt;
##   - the impact: a bold four-point star at the contact (Pipistrello-like: oversized for a frame, gone in ~0.1 s),
##     biggest on the first contact of a burst and on a kill (a coral ring too), small on the rest of a held stream.
##     Its first frame holds while the world is frozen, so the hit-stop shows as a held frame.
## D6 HITFEEL (Marwan 2026-12-06): impacts are never the bolt's gold: every clean contact is white-hot (PAL_HIT: cream,
## ice, sky); a bolt's star stays small (bolts stay quiet); a heavy blow (throw, recall, zip, dash, a back hit, a chain
## cracked) is the SLAM: an eight-point burst driven along the blow, a shock ring and sparks (slam(); LxHitReact calls
## it). Guarded blows are LxDeflectFx's grey ricochet, drawn on this same layer (overlay_layer()).
## Drawing only: no position, timer, hitbox, damage or hit-stop number is read or changed here (bolt.gd owns them).
## `-- boltfeel=0` draws the old look (LxWickFxExtra.draw_bolts) and no muzzle burst or star, for A/B captures.

const LAYER: int = 6 # above the darkness (5), below the HUD (10), as LxTellOverlay
const LAYER_NAME: String = "GazeOverlay" # the world-overlay name the capture tools keep visible
const FIRST_GAP: float = 0.40 # = LxWickCombat.BOLT_HS_GAP: a landed bolt this long after the last is a first contact
const MAX_FX: int = 24
## The trail's embers behind the head: (px behind the head centre, size, palette index); drawn while x - 6 <= the reach.
const EMBERS: Array[Vector3i] = [Vector3i(7, 1, 3), Vector3i(8, 1, 2), Vector3i(10, 2, 2), Vector3i(13, 1, 2),
	Vector3i(15, 1, 1), Vector3i(18, 1, 1), Vector3i(21, 1, 1)]
## Wick's drawn body round his feet (the moth, his lantern and antennae), and the clear gap a bolt keeps from it.
const BODY: Rect2 = Rect2(-9.0, -20.0, 18.0, 22.0)
const BODY_GAP: float = 2.0

const C_VOID: Color = Color("0d0b1e")
const C_NIGHT: Color = Color("211a3b")
const C_WINE: Color = Color("a0466a")
const C_CORAL: Color = Color("e2725b")
const C_APRICOT: Color = Color("f5a96a")
const C_GOLD: Color = Color("ffd98c")
const C_CREAM: Color = Color("fff4dc")
const C_BLUE: Color = Color("3e6db0")
const C_SKY: Color = Color("78a9da")
const C_ICE: Color = Color("c7e5ef")

## typed consts, never an untyped literal returned as Array[Color] (it broke the title on web and mobile, STATUS)
const PAL_GOLD: Array[Color] = [C_VOID, C_CORAL, C_APRICOT, C_GOLD, C_CREAM]
const PAL_BLUE: Array[Color] = [C_VOID, C_BLUE, C_SKY, C_ICE, C_CREAM]
const PAL_CORAL: Array[Color] = [C_VOID, C_WINE, C_CORAL, C_APRICOT, C_CREAM]
## D6 HITFEEL (Marwan 2026-12-06, "Heavy hits hit harder": impacts never the bolt's gold): every clean contact is
## white-hot (cream heart, ice body, sky edge), whatever light made it; the gold stays the shot's own colour.
const PAL_HIT: Array[Color] = [C_VOID, C_SKY, C_ICE, C_CREAM, C_CREAM]
const SLAM_LIFE: float = 0.20 ## a heavy contact (throw, zip, recall, dash, a back hit): its whole burst

static var on: bool = true
static var d6: bool = true ## D6 HITFEEL's look and weight; `-- hitfeel=0` = the round-4 look (A/B captures only)
static var _args_read: bool = false
static var _inst: LxBoltFx = null
static var _last_land_t: float = -99.0
static var _last_muzzle_t: float = -99.0

var _clip: Rect2 = Rect2() ## while bolts draw: Wick's body + gap; nothing of a bolt is drawn inside it
var _clip_on: bool = false

var wick: LxWick = null
var fx: Array[Dictionary] = [] ## {k: "muzzle" | "star", p, d, age, life, big, kill, pal}


static func enabled() -> bool:
	if not _args_read:
		_args_read = true
		for a: String in OS.get_cmdline_user_args():
			if a == "boltfeel=0": on = false
			if a == "hitfeel=0": d6 = false
	return on


## D6 HITFEEL on (reads the switches once): the heavier blows, contact poses and the white-hot / grey impact language.
static func hitfeel() -> bool:
	enabled()
	return d6


## Called from Wick's draw in place of LxWickFxExtra.draw_bolts: the new look lives on the overlay.
static func draw_bolts(w: LxWick, off: Vector2) -> void:
	if not enabled() or _for(w) == null:
		LxWickFxExtra.draw_bolts(w, off)


## A bolt just left the lantern along `d` (LxMoveBolt._fire_bolt; `p` is the bolt's start). The pop is drawn at the
## lantern itself (LxWickFx's hand: 6 px along his facing, 6 px up), where the eye looks for the shot.
static func muzzle(w: LxWick, p: Vector2, d: Vector2, b: LxMoveBolt.Bolt) -> void:
	if not enabled(): return
	var o: LxBoltFx = _for(w)
	if o == null: return
	var f: Vector2 = w.facing.normalized() if w.facing.length_squared() > 0.0001 else d
	var lantern: Vector2 = w.global_position + f * 6.0 + Vector2(0.0, -6.0)
	_last_muzzle_t = w._clock_t
	o._add("muzzle", lantern if lantern.distance_to(p) < 16.0 else p, d, 0.075, false, false, _pal(b))


## True while this overlay draws the bolt's muzzle pop: Wick's own hand star (4 frames on his outline) stays off.
static func owns_muzzle(w: LxWick) -> bool:
	return enabled() and _inst != null and is_instance_valid(_inst) and _inst.wick == w and w._clock_t - _last_muzzle_t <= 0.07


## True if a bolt landing now is the first contact of a burst. Read before the hit is applied (LxHitReact's flinch
## reads it from the hit's meta); _last_land_t moves only when the hit lands (impact()).
static func first_land(w: LxWick) -> bool:
	var gap: float = w._clock_t - _last_land_t
	return gap < 0.0 or gap >= FIRST_GAP


## A bolt reached a foe: a star at the contact when it landed (rejections are LxDeflectFx's; the Keeper's swallow is
## his own mark).
static func impact(w: LxWick, hit: LxHit, res: int, contact: Vector2, b: LxMoveBolt.Bolt) -> void:
	if res <= 0 or hit == null or hit.resisted:
		return
	var first: bool = bool(hit.get_meta(&"lx_first_land", true))
	_last_land_t = w._clock_t
	if not enabled() or hit.has_meta(&"swallowed"): return
	var o: LxBoltFx = _for(w)
	if o == null: return
	var killed: bool = res == LxEnemyBrain.HitResult.KILLED
	var into: Vector2 = hit.dir.normalized() * 3.0 # the contact is the hurt shape's padded edge: a touch into the body
	var foe: Variant = hit.get_meta(&"lx_struck", null) # D4L round 3: the star rides on a foe that is shoved
	if res == LxEnemyBrain.HitResult.OPENED and d6: # D6: a bolt into an open back is a heavy contact, not a bolt's star
		o._slam_at(contact + into, hit.dir, killed, foe as Node2D if (foe is Node2D and is_instance_valid(foe)) else null)
		return
	var big: bool = first or killed or res == LxEnemyBrain.HitResult.OPENED
	o._add("star", contact + into, hit.dir, (0.15 if killed else 0.12) if big else 0.07, big, killed, PAL_HIT if d6 else _pal(b))
	if foe is Node2D and is_instance_valid(foe):
		o.fx[-1]["host"] = foe; o.fx[-1]["off"] = contact + into - (foe as Node2D).global_position


## D6 HITFEEL: a heavy contact (throw, zip, recall, dash, a back hit, a chain cracked) at `at` (world): the big
## white-hot burst, a shock ring and sparks thrown on along the blow, above the night; it rides `host` if shoved.
static func slam(at: Vector2, d: Vector2, killed: bool = false, host: Node2D = null) -> void:
	if not enabled() or not d6: return
	var o: LxBoltFx = _for(Lx.player as LxWick if (Lx.player != null and is_instance_valid(Lx.player)) else null)
	if o != null:
		o._slam_at(at, d, killed, host)


## The overlay layer above the night (a child of Wick) that the impact and deflect marks draw on; null without Wick.
static func overlay_layer() -> CanvasLayer:
	var o: LxBoltFx = _for(Lx.player as LxWick if (Lx.player != null and is_instance_valid(Lx.player)) else null)
	return o.get_parent() as CanvasLayer if o != null else null


func _slam_at(at: Vector2, d: Vector2, killed: bool, host: Node2D) -> void:
	_add("slam", at, d, SLAM_LIFE + (0.05 if killed else 0.0), true, killed, PAL_HIT)
	if host != null and is_instance_valid(host):
		fx[-1]["host"] = host; fx[-1]["off"] = at - host.global_position


## [outline, deep, mid, bright, heart] for a bolt's light: gold, blue (prism / blue light), coral (lance, molten).
static func _pal(b: LxMoveBolt.Bolt) -> Array[Color]:
	if b != null and (b.is_prism or b.light_color == LxHit.COLOR_BLUE or b.biome_tint == "ice" or b.biome_tint == "sky"):
		return PAL_BLUE
	if b != null and (b.is_pierce or b.biome_tint == "coral"):
		return PAL_CORAL
	return PAL_GOLD


static func _for(w: LxWick) -> LxBoltFx:
	if w == null or not is_instance_valid(w) or not w.is_inside_tree():
		return null
	if _inst != null and is_instance_valid(_inst) and not _inst.is_queued_for_deletion() and _inst.wick == w:
		return _inst
	var cl := CanvasLayer.new()
	cl.name = LAYER_NAME # a child of Wick: no sibling of this name, so captures see it as a world overlay
	cl.layer = LAYER
	cl.follow_viewport_enabled = true
	var o := LxBoltFx.new()
	o.name = "BoltFx"
	o.wick = w
	o.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cl.add_child(o)
	w.add_child.call_deferred(cl) # never inside Wick's draw
	_inst = o
	return o


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


func _add(k: String, p: Vector2, d: Vector2, life: float, big: bool, kill: bool, pal: Array[Color]) -> void:
	if fx.size() >= MAX_FX:
		fx.pop_front()
	var dn: Vector2 = d.normalized() if d.length_squared() > 0.0001 else Vector2.RIGHT
	fx.append({"k": k, "p": p, "d": dn, "age": 0.0, "rt": 0.0, "n": 0, "life": life, "big": big, "kill": kill, "pal": pal})
	queue_redraw()


func _process(delta: float) -> void:
	if wick == null or not is_instance_valid(wick):
		return
	# The world stops on a hit-stop: the star's first frame holds with it (the stop reads as a held frame).
	var frozen: bool = Lx.hitstop != null and Lx.hitstop.is_frozen()
	var dt: float = 0.0 if frozen else minf(delta, 0.05)
	var i: int = fx.size() - 1
	while i >= 0:
		var q: Dictionary = fx[i]
		q["age"] = float(q["age"]) + dt
		q["rt"] = float(q["rt"]) + minf(delta, 0.05) # real time: the held star still breathes once while frozen
		q["n"] = int(q["n"]) + 1 # frames drawn: the muzzle pop is one frame, whatever the frame rate
		var hv: Variant = q.get("host", null)
		if is_instance_valid(hv) and hv is Node2D:
			q["p"] = (hv as Node2D).global_position + (q["off"] as Vector2)
		if float(q["age"]) >= float(q["life"]):
			fx.remove_at(i)
		i -= 1
	queue_redraw()


func _draw() -> void:
	if wick == null or not is_instance_valid(wick) or not wick.visible or not enabled(): # off: Wick draws the old bolts
		return
	var fred: bool = LxHudFx.flash_reduced()
	_clip = Rect2(LxInterp.snap(wick.global_position) + BODY.position, BODY.size).grow(BODY_GAP)
	_clip_on = true
	for b_var: Variant in wick.bolts:
		var b: LxMoveBolt.Bolt = b_var as LxMoveBolt.Bolt
		if b != null:
			_draw_bolt(b)
	_clip_on = false
	for q: Dictionary in fx: # over the bolts: the burst the bolt leaves from, the star it lands in
		match str(q["k"]):
			"muzzle": _draw_muzzle(q, fred)
			"slam": _draw_slam(q, fred)
			_: _draw_star(q, fred)


# ---- pixels ---------------------------------------------------------------------------------------------------------

func _rc(r: Rect2, c: Color) -> void:
	## draw_rect, minus Wick's body while bolts draw (up to four pieces round the cut).
	if not _clip_on or not r.intersects(_clip):
		draw_rect(r, c); return
	var cl: Rect2 = _clip
	if r.position.y < cl.position.y: draw_rect(Rect2(r.position, Vector2(r.size.x, cl.position.y - r.position.y)), c)
	if r.end.y > cl.end.y: draw_rect(Rect2(Vector2(r.position.x, cl.end.y), Vector2(r.size.x, r.end.y - cl.end.y)), c)
	var y0: float = maxf(r.position.y, cl.position.y)
	var y1: float = minf(r.end.y, cl.end.y)
	if y1 <= y0: return
	if r.position.x < cl.position.x: draw_rect(Rect2(Vector2(r.position.x, y0), Vector2(cl.position.x - r.position.x, y1 - y0)), c)
	if r.end.x > cl.end.x: draw_rect(Rect2(Vector2(cl.end.x, y0), Vector2(r.end.x - cl.end.x, y1 - y0)), c)


func _px(p: Vector2, s: int, c: Color) -> void:
	## An s x s block centred on p (odd s centres on the pixel, even s leans up-left).
	var h: int = s >> 1
	_rc(Rect2(Vector2(roundf(p.x) - h, roundf(p.y) - h), Vector2(s, s)), c)


func _blob(p: Vector2, r: int, c: Color) -> void:
	## A pixel disc: a (2r+1) square minus its corners (r 1 = plus, r 2 = 5x5 round, r 3 = 7x7 round).
	var x: float = roundf(p.x)
	var y: float = roundf(p.y)
	var n: float = float(r * 2 + 1)
	if r <= 0:
		_rc(Rect2(Vector2(x, y), Vector2.ONE), c); return
	_rc(Rect2(Vector2(x - r + 1, y - r), Vector2(n - 2.0, n)), c)
	_rc(Rect2(Vector2(x - r, y - r + 1), Vector2(n, n - 2.0)), c)


func _ray(p: Vector2, d: Vector2, length: int, w: int, c: Color) -> void:
	## A pixel ray from p along d: w px wide for its first half, 1 px to its tip.
	for s: int in range(1, length + 1):
		_px(p + d * float(s), w if s * 2 <= length else 1, c)


func _draw_bolt(b: LxMoveBolt.Bolt) -> void:
	var d: Vector2 = b.dir.normalized() if b.dir.length_squared() > 0.0001 else Vector2.RIGHT
	var pal: Array[Color] = _pal(b)
	var p: Vector2 = LxInterp.snap(LxInterpDraw.blend(b.prev_pos, b.pos)) # big screens A2: between its last two ticks (= pos off)
	if Rect2(p - Vector2(3.0, 3.0), Vector2(7.0, 7.0)).intersects(_clip):
		return # still over Wick: unseen until it has left him (the muzzle pop shows the shot)
	if b.is_split_shard: # prism split shards stay small sparks
		_blob(p, 2, C_VOID); _blob(p, 1, C_ICE); _px(p, 1, C_CREAM)
		for s: int in range(2, mini(8, int(b.dist) + 2)):
			_px(p - d * float(s), 1, C_SKY if s < 5 else C_BLUE)
		return
	var special: bool = b.is_counter or b.is_pierce or b.bounce_count >= 2 or not b.biome_tint.is_empty()
	var reach: int = clampi(int(b.dist * 0.6) - 1, 0, 15 if special else 12) # embers grow with the flight: none at first
	# the outline: a teardrop round the head, pointed behind (no outline along the trail: a shot, not a club)
	_blob(p, 3, pal[0])
	_blob(p - d * 2.5, 2, pal[0])
	_blob(p - d * 5.0, 1, pal[0])
	# embers left behind, shrinking, gaps between them
	for e: Vector3i in EMBERS:
		if e.x - 6 > reach: break
		if not LxFineParticles.bolt_ember(self, p - d * float(e.x), e.y, pal[e.z]): _px(p - d * float(e.x), e.y, pal[e.z]) # D2
	_blob(p, 2, pal[3])
	_blob(p - d * 2.5, 1, pal[3])
	_px(p - d * 4.0, 1, pal[2]); _px(p - d * 5.0, 1, pal[2])
	_blob(p - d * 0.5, 1, pal[4])
	_px(p + d * 2.0, 1, pal[4]) # the nose
	if b.is_counter or b.bounce_count >= 2: # a charged bolt carries a small cross of light
		var pp := Vector2(-d.y, d.x)
		_px(p + pp * 4.0, 1, pal[4]); _px(p - pp * 4.0, 1, pal[4])


func _draw_muzzle(q: Dictionary, fred: bool) -> void:
	## One frame of pop at the lantern, then sparks flying forward off it: never a shape held on Wick.
	var n: int = maxi(int(q["n"]), 1)
	var p: Vector2 = (q["p"] as Vector2).round()
	var d: Vector2 = q["d"] as Vector2
	var pp := Vector2(-d.y, d.x)
	var pal: Array[Color] = q["pal"] as Array[Color]
	var sc: float = 0.7 if fred else 1.0
	if n == 1: # the pop: small, no outline (no dark mass on Wick: agy round 2), its longest ray forward
		_blob(p, 2, pal[2])
		_ray(p, d, roundi(5.0 * sc), 1, pal[2]); _ray(p, pp, roundi(4.0 * sc), 1, pal[1]); _ray(p, -pp, roundi(4.0 * sc), 1, pal[1])
		_blob(p, 1, pal[3])
		_ray(p, d, roundi(4.0 * sc), 1, pal[3]); _ray(p, pp, roundi(3.0 * sc), 1, pal[2]); _ray(p, -pp, roundi(3.0 * sc), 1, pal[2])
		_px(p, 1, pal[4] if not fred else pal[3])
	elif n == 2: # nothing left at the lantern: three sparks thrown forward, two to the sides
		for k: Vector2 in [d, (d * 2.0 + pp).normalized(), (d * 2.0 - pp).normalized()]:
			_px(p + k * 6.0, 1, pal[2])
		_px(p + pp * 4.0, 1, pal[1]); _px(p - pp * 4.0, 1, pal[1])
	elif n == 3:
		for k: Vector2 in [d, (d * 2.0 + pp).normalized(), (d * 2.0 - pp).normalized()]:
			_px(p + k * 9.0, 1, pal[1])


func _draw_star(q: Dictionary, fred: bool) -> void:
	var age: float = float(q["age"])
	var p: Vector2 = (q["p"] as Vector2).round()
	var d: Vector2 = q["d"] as Vector2
	var big: bool = bool(q["big"])
	var kill: bool = bool(q["kill"])
	var pal: Array[Color] = q["pal"] as Array[Color]
	var sc: float = 0.7 if fred else 1.0
	var arm: int = roundi((11.0 if kill else ((7.0 if d6 else 8.0) if big else (4.0 if d6 else 5.0))) * sc) - (1 if float(q["rt"]) > 0.045 else 0) # a 1 px pull-in on the 3rd frame
	var axes: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
	var diag: Array[Vector2] = [Vector2(1, 1).normalized(), Vector2(1, -1).normalized(), Vector2(-1, 1).normalized(), Vector2(-1, -1).normalized()]
	if age < 0.034: # the hit frame, 2 frames plus the hit-stop it holds through: a bold outlined four-point star
		for a: Vector2 in axes:
			_ray(p, a, arm + 1, 3 if big else 1, pal[0])
		_blob(p, 3 if big else 2, pal[0])
		for a: Vector2 in axes:
			_ray(p, a, arm, 3 if big else 1, pal[3])
		if big:
			for a: Vector2 in diag:
				_ray(p, a, roundi(4.0 * sc), 1, pal[2])
		_blob(p, 2 if big else 1, pal[3])
		_blob(p, 1 if big else 0, pal[4] if not fred else pal[3])
		if big: _px(p + d * 2.0, 1, pal[4]) # the light carries on through
	elif age < (0.08 if kill else 0.06): # it bursts: a thin star and a dotted ring
		var r: float = (9.0 if kill else 6.0) * sc
		for a: Vector2 in axes:
			_ray(p, a, roundi(arm * 0.6), 1, pal[2])
		_px(p, 1, pal[3])
		if big:
			for k: int in range(8):
				_px(p + Vector2.from_angle(TAU * float(k) / 8.0 + PI / 8.0) * r, 1, pal[3] if kill else pal[2])
		if kill:
			for k: int in range(12):
				_px(p + Vector2.from_angle(TAU * float(k) / 12.0) * (r + 3.0), 1, C_CORAL)
	else: # the last sparks fly on along the hit
		var r2: float = (13.0 if kill else (9.0 if big else 5.0)) * sc
		for a: Vector2 in diag:
			_px(p + a * r2, 1, pal[1])
		if big: _px(p + d * (r2 + 2.0), 1, pal[2])


func _draw_slam(q: Dictionary, fred: bool) -> void:
	## D6 HITFEEL: the heavy contact. Frame 1 (held through the hit-stop): an outlined eight-point burst, its long ray
	## driven on along the blow, a white heart; then a ring opening and sparks thrown on along the blow; never gold.
	var age: float = float(q["age"])
	var p: Vector2 = (q["p"] as Vector2).round()
	var d: Vector2 = q["d"] as Vector2
	var pp := Vector2(-d.y, d.x)
	var kill: bool = bool(q["kill"])
	var sc: float = 0.7 if fred else 1.0
	var diag: Array[Vector2] = [(d + pp).normalized(), (d - pp).normalized(), (-d + pp).normalized(), (-d - pp).normalized()]
	if age < 0.034:
		var fw: int = roundi(15.0 * sc)
		var bk: int = roundi(8.0 * sc)
		var sd: int = roundi(11.0 * sc)
		var dg: int = roundi(7.0 * sc)
		for a: Vector2 in diag: _ray(p, a, dg + 1, 1, C_VOID)
		_ray(p, d, fw + 1, 3, C_VOID); _ray(p, -d, bk + 1, 3, C_VOID)
		_ray(p, pp, sd + 1, 3, C_VOID); _ray(p, -pp, sd + 1, 3, C_VOID)
		_blob(p, 4, C_VOID)
		for a: Vector2 in diag: _ray(p, a, dg, 1, C_SKY)
		_ray(p, d, fw, 3, C_ICE); _ray(p, -d, bk, 3, C_ICE)
		_ray(p, pp, sd, 3, C_ICE); _ray(p, -pp, sd, 3, C_ICE)
		_ray(p, d, fw - 4, 1, C_CREAM); _ray(p, pp, sd - 3, 1, C_CREAM); _ray(p, -pp, sd - 3, 1, C_CREAM)
		_blob(p, 3, C_ICE)
		_blob(p, 2, C_CREAM if not fred else C_ICE)
		_blob(p + d * 5.0, 1, C_CREAM) # the blow carries on through
		return
	var u: float = clampf((age - 0.034) / maxf(0.01, float(q["life"]) - 0.034), 0.0, 1.0)
	var r: float = lerpf(8.0, 20.0, 1.0 - pow(1.0 - u, 2.0)) * sc
	var ring_c: Color = C_CREAM if u < 0.3 else (C_ICE if u < 0.65 else C_SKY)
	var n: int = 12
	for k: int in range(n): # a ring of light opening: 2 px beads with a 1 px void drop below, so it reads on pale paving
		var rp: Vector2 = (p + Vector2.from_angle(TAU * float(k) / float(n)) * r).round()
		_rc(Rect2(rp + Vector2(0.0, 1.0), Vector2(2.0, 2.0)), C_VOID)
		_rc(Rect2(rp, Vector2(2.0, 2.0)), ring_c)
	if kill:
		for k: int in range(16):
			_px(p + Vector2.from_angle(TAU * float(k) / 16.0 + 0.2) * (r + 4.0), 1, C_CORAL)
	if u < 0.4: # the burst thins out
		var L: int = roundi(9.0 * sc * (1.0 - u))
		_ray(p, d, L + 3, 1, C_ICE); _ray(p, pp, L, 1, C_ICE); _ray(p, -pp, L, 1, C_ICE); _ray(p, -d, maxi(1, L - 3), 1, C_ICE)
		_px(p, 1, C_CREAM)
	for i: int in range(5): # sparks thrown on along the blow
		var a: float = (float(i) - 2.0) * 0.42
		var ta: float = age - 0.034
		var sp: Vector2 = (p + d.rotated(a) * (10.0 + 110.0 * ta) * sc + Vector2(0.0, 60.0 * ta * ta)).round()
		var big_s: bool = u < 0.6
		_px(sp, 4 if big_s else 3, C_VOID)
		_px(sp, 2 if big_s else 1, C_CREAM if u < 0.3 else (C_ICE if u < 0.7 else C_SKY))
