class_name LxHollowEat
extends CanvasLayer
## FINALE3 PULL (Marwan, Dec 17: "the animation of sucking the lantern can be better, the lantern and the chain are not
## given enough service, and the lantern is a layer behind the Curfew Keeper so it goes behind his hood, not inside it").
## The cause: the pull painted the lantern and chain on layer 8 and the Keeper is redrawn above the last-light dark on
## layer 9 (LxHollowKeeperLit), so wherever they crossed him they were behind his body. This layer sits above both (a
## later layer-9 child of the steal) and owns the lantern and chain for the whole pull:
##   - the chain: real links (flat rings and edge-on links on whole pixels, a dark underside), lit by the lantern and
##     dimming away from it, slack then snapping taut on each jerk (the links travel toward the maw as it reels in),
##     trembling under strain, heating link by link toward the jaws in the hang;
##   - the lantern: Wick's brass lantern at twice the old size, its bail on the chain, swinging and tipping toward the
##     maw, its flame dragged out through the glass toward the mouth;
##   - the inhale: the Keeper draws breath (light motes, dust and the flame's tongues spiral into the maw), lifts the
##     lantern off the floor and swallows it: past the lip it is drawn only inside the opening (hollow_eat_clip.gdshader),
##     shrinking into the dark of the bell and going dim, until the jaws snap;
##   - after: the chain runs into his shut jaws; the snap tears the lantern out again (drawn here, in front of him);
##   - the quake's cold light through the cracks (LxHollowQuake.draw_glow), stones shaken off the facade.

const CLIP: Shader = preload("res://luxel/finale/hollow/hollow_eat_clip.gdshader")
const MAW_R: Vector2 = Vector2(7.0, 9.0) # the open maw's inside (eat side frames 2-4, measured on the sheet)

var pull: Node = null
var _front: Node2D
var _inside: Node2D
var _clip: ShaderMaterial
var _motes: Array[Dictionary] = []
var _stones: Array[Dictionary] = []
var _spawn_acc: float = 0.0
var _last_t: float = -1.0


static func attach(p: Node, steal: Node) -> LxHollowEat:
	var l := LxHollowEat.new()
	l.pull = p
	l.layer = 9
	l.follow_viewport_enabled = true
	var host: Node = steal if (steal != null and is_instance_valid(steal)) else p
	host.add_child(l) # after LxHollowKeeperLit: drawn above him
	return l


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_inside = Node2D.new()
	_inside.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_clip = ShaderMaterial.new()
	_clip.shader = CLIP
	_inside.material = _clip
	add_child(_inside)
	_inside.draw.connect(_draw_inside)
	_front = Node2D.new()
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_front)
	_front.draw.connect(_draw_front)


func _p(name: String) -> Variant:
	return pull.get(name)


func _process(dt: float) -> void:
	if pull == null or not is_instance_valid(pull):
		queue_free()
		return
	var t: float = float(_p("t"))
	var on := t < LxHollowPull.SHAFT_AT
	_front.visible = on
	_inside.visible = on
	if not on:
		return
	var vp := get_viewport()
	var xf := vp.get_canvas_transform()
	_clip.set_shader_parameter("centre", xf * (pull.call("_maw") as Vector2))
	_clip.set_shader_parameter("radii", MAW_R * xf.get_scale().x)
	_clip.set_shader_parameter("px", maxf(1.0, xf.get_scale().x))
	_clip.set_shader_parameter("org", xf.origin)
	if t != _last_t:
		_tick(t, t - _last_t if _last_t >= 0.0 else dt)
		_last_t = t
	_front.queue_redraw()
	_inside.queue_redraw()


# ---- the inhale's motes and the quake's stones ----------------------------------------------------------------

func _tick(t: float, dt: float) -> void:
	dt = clampf(dt, 0.0, 0.05)
	var m: Vector2 = pull.call("_maw") as Vector2
	var inhaling := t >= 0.3 and t < LxHollowPull.IN_AT
	if inhaling:
		var rate := 18.0 + 60.0 * smoothstep(LxHollowPull.JERKS[2], LxHollowPull.LIP_AT, t)
		_spawn_acc += rate * dt
		var lp: Vector2 = pull.call("_lantern_pos") as Vector2
		while _spawn_acc >= 1.0:
			_spawn_acc -= 1.0
			var from_lamp := randf() < 0.55
			var at: Vector2 = (lp + Vector2(randf_range(-4, 4), randf_range(-12, -2))) if from_lamp else (m + Vector2.from_angle(randf() * TAU) * randf_range(40.0, 90.0))
			_motes.append({"p": at, "a": 0.0, "spin": randf_range(-1.6, 1.6), "lamp": from_lamp, "k": randi() % 3})
	for i: int in range(_motes.size() - 1, -1, -1):
		var o := _motes[i]
		o["a"] = float(o["a"]) + dt
		var p := o["p"] as Vector2
		var to := m - p
		var d := to.length()
		var speed := 30.0 + 2600.0 / maxf(d, 6.0) + 120.0 * float(o["a"])
		var swirl := to.normalized().orthogonal() * float(o["spin"]) * clampf(d / 50.0, 0.0, 1.0)
		o["p"] = p + (to.normalized() + swirl).normalized() * minf(speed * dt, d)
		if d < 3.0 or float(o["a"]) > 2.5 or t >= LxHollowPull.IN_AT + 0.1:
			_motes.remove_at(i)
	# stones shaken off the facade and the walls, falling and bouncing on the floor that is left
	var q: LxHollowQuake = pull.get("quake") as LxHollowQuake
	if q != null and is_instance_valid(q) and t >= LxHollowPull.IN_AT:
		var v := q.violence(t)
		if randf() < v * 10.0 * dt:
			var vp := get_viewport()
			var top := vp.get_canvas_transform().affine_inverse() * Vector2.ZERO
			var span := LxCinematic.world_half().x * 2.0
			var x := top.x + randf() * span
			_stones.append({"p": Vector2(x, top.y + 18.0), "v": Vector2(randf_range(-10, 10), randf_range(20, 60)),
				"floor": top.y + 40.0 + randf() * 100.0, "a": 0.0, "s": 1 + randi() % 3, "b": 0})
	for i: int in range(_stones.size() - 1, -1, -1):
		var s := _stones[i]
		s["a"] = float(s["a"]) + dt
		s["v"] = (s["v"] as Vector2) + Vector2(0, 520.0) * dt
		var p2 := (s["p"] as Vector2) + (s["v"] as Vector2) * dt
		var hole := q != null and is_instance_valid(q) and q.hole_at(p2)
		if p2.y >= float(s["floor"]) and not hole and int(s["b"]) < 2:
			p2.y = float(s["floor"])
			s["v"] = Vector2((s["v"] as Vector2).x * 0.5, -(s["v"] as Vector2).y * 0.32)
			s["b"] = int(s["b"]) + 1
		s["p"] = p2
		if float(s["a"]) > 2.2:
			_stones.remove_at(i)


# ---- drawing ------------------------------------------------------------------------------------------------

static func _c(key: String, a: float = 1.0) -> Color:
	return Color(LxPalette.color(key), a)


static func _r(cv: CanvasItem, p: Vector2, s: Vector2, key: String, a: float = 1.0) -> void:
	cv.draw_rect(Rect2(p.floor(), s), _c(key, a))


## Where the last light is and how far it reaches (the chain darkens away from it, like everything else).
func _light() -> Array:
	var steal: Variant = pull.get("steal")
	if steal is Node and is_instance_valid(steal):
		return [(steal as Node).get("_light") as Vector2, float((steal as Node).get("_r"))]
	return [pull.call("_lantern_pos") as Vector2, 90.0]


func _draw_front() -> void:
	var t: float = float(_p("t"))
	var q: LxHollowQuake = pull.get("quake") as LxHollowQuake
	if q != null and is_instance_valid(q):
		q.draw_glow(_front)
	for s: Dictionary in _stones:
		var k := int(s["s"])
		var p := s["p"] as Vector2
		_r(_front, p + Vector2(0, 1), Vector2(k + 1, 1), "void", 0.8)
		_r(_front, p, Vector2(k + 1, k), "mauve" if k > 1 else "stone")
	for o: Dictionary in _motes:
		var p := o["p"] as Vector2
		var key := (["cream", "gold", "apricot"] if bool(o["lamp"]) else ["mauve", "stone", "dusk"])[int(o["k"])] as String
		_r(_front, p, Vector2.ONE, key, 0.9)
		if bool(o["lamp"]) and int(o["k"]) == 0: # a light tongue: a 2-3 px streak behind it, pointing at the maw
			var back := ((pull.call("_maw") as Vector2) - p).normalized() * -2.0
			_r(_front, p + back, Vector2.ONE, "apricot", 0.7)
	if float(pull.get("lunge")) >= 0.0:
		return # the dash for the chain: the pull draws that beat on its own layer
	var hands: Vector2 = pull.call("_hands_now") as Vector2
	var maw: Vector2 = pull.call("_maw") as Vector2
	var lt := _light()
	if t < LxHollowPull.LIP_AT:
		var lp: Vector2 = pull.call("_lantern_pos") as Vector2
		var bail := lp + Vector2(0, -16)
		var slack := 3.0 * (1.0 - smoothstep(0.0, LxHollowPull.JERKS[0], t))
		chain(_front, hands, bail, slack, _strain(t), 0.0, t, _reel(t), lt[0], lt[1])
		lantern(_front, lp, t, _lean(t), maw, 1.0)
	elif t < LxHollowPull.SNAP_AT:
		var heat := clampf((t - LxHollowPull.GIVE_AT) / (LxHollowPull.SNAP_AT - LxHollowPull.GIVE_AT), 0.0, 1.0) if t >= LxHollowPull.GIVE_AT else 0.0
		chain(_front, hands, maw, 0.0, _strain(t), heat, t, _reel(t), lt[0], lt[1])
		if heat > 0.7 and not LxHudFx.flash_reduced(): # the link about to go: sparks off it
			var link := hands.lerp(maw, 0.55)
			for s: int in 4:
				_r(_front, link + Vector2.from_angle(t * 30.0 + float(s) * 1.6) * (2.0 + float(s)), Vector2.ONE, "cream" if s % 2 == 0 else "gold")
		if t < LxHollowPull.IN_AT + 0.16: # the jaws snapping on it: a flash in the maw
			var k := 1.0 - clampf((t - LxHollowPull.IN_AT) / 0.16, 0.0, 1.0) if t >= LxHollowPull.IN_AT else 0.0
			if k > 0.0:
				for i: int in 8:
					var d := Vector2.from_angle(float(i) * TAU / 8.0)
					_r(_front, maw + d * (3.0 + 9.0 * (1.0 - k)), Vector2(2, 1) if i % 2 == 0 else Vector2(1, 2), "cream" if i % 2 == 0 else "gold", k)
	else:
		_draw_snap(t, maw)


## Inside the maw (clipped to its opening): the lantern going down into the dark of the bell.
func _draw_inside() -> void:
	var t: float = float(_p("t"))
	if t < LxHollowPull.LIP_AT or t >= LxHollowPull.IN_AT + 0.05:
		return
	var u := clampf((t - LxHollowPull.LIP_AT) / (LxHollowPull.IN_AT - LxHollowPull.LIP_AT), 0.0, 1.0)
	var lp: Vector2 = pull.call("_lantern_pos") as Vector2
	var maw: Vector2 = pull.call("_maw") as Vector2
	lantern(_inside, lp, t, _lean(t), maw, 1.0 - 0.75 * u)
	var hands: Vector2 = pull.call("_hands_now") as Vector2
	var lt := _light()
	chain(_inside, hands.lerp(lp + Vector2(0, -16), 0.7), lp + Vector2(0, -16), 0.0, 1.0, 0.0, t, _reel(t), lt[0], lt[1])


func _strain(t: float) -> float:
	if t < LxHollowPull.JERKS[0]:
		return 0.0
	var s := 0.55
	for j: float in LxHollowPull.JERKS: # each jerk shudders the chain hard, then it settles taut
		if t >= j and t < j + 0.35:
			s = maxf(s, 1.6 * (1.0 - (t - j) / 0.35) + 0.55)
	if t >= LxHollowPull.IN_AT:
		var q: LxHollowQuake = pull.get("quake") as LxHollowQuake
		s = 0.8 + (1.0 * q.violence(t) if q != null and is_instance_valid(q) else 0.6)
	return s


## How far the chain's links have run toward the maw (px): each jerk reels a stretch in, the swallow a long one.
func _reel(t: float) -> float:
	var r := t * 2.0
	for j: float in LxHollowPull.JERKS:
		r += 9.0 * smoothstep(j, j + 0.16, t)
	r += 30.0 * smoothstep(LxHollowPull.INHALE_AT, LxHollowPull.IN_AT, t)
	return r


func _lean(t: float) -> float:
	if t < LxHollowPull.JERKS[0]:
		return roundf(sin(t * 9.0) * 0.6)
	var lean := -float(_p("_fx")) * (1.0 + smoothstep(LxHollowPull.INHALE_AT, LxHollowPull.LIP_AT, t))
	for j: float in LxHollowPull.JERKS:
		if t >= j and t < j + 0.3:
			lean += float(_p("_fx")) * 2.0 * (1.0 - (t - j) / 0.3) # snatched forward, it swings back
	return clampf(roundf(lean + sin(t * 11.0) * 0.6), -3.0, 3.0)


## The snap: the link bursts, the light is torn out of the jaws and drops after him into the hole.
func _draw_snap(t: float, maw: Vector2) -> void:
	var u := clampf((t - LxHollowPull.SNAP_AT) / (LxHollowPull.SHAFT_AT - LxHollowPull.SNAP_AT), 0.0, 1.0)
	var hole: Vector2 = pull.get("_hole") as Vector2
	var into := hole + Vector2(0.0, 30.0)
	var lp := maw.lerp(into, u) + Vector2(0.0, -26.0 * sin(u * PI))
	var feet: Vector2 = pull.call("_hang_feet") as Vector2
	chain(_front, lp + Vector2(0, -16), lp.lerp(feet, 0.5), 6.0, 0.4, 0.3 * (1.0 - u), t, t * 30.0, lp, 60.0)
	lantern(_front, lp, t, roundf(sin(t * 22.0) * 3.0), lp + Vector2(0, -20), 1.0)
	var burst := 1.0 - clampf((t - LxHollowPull.SNAP_AT) / 0.3, 0.0, 1.0)
	if burst > 0.0:
		var at := maw.lerp(hole, 0.45)
		for i: int in 12: # links and sparks flying from the break
			var d := Vector2.from_angle(float(i) * 0.53 + 0.3)
			_r(_front, at + d * (1.0 - burst) * 26.0, Vector2(2, 1) if i % 3 else Vector2(1, 2), "gold" if i % 2 == 0 else "cream", burst)


# ---- the art -------------------------------------------------------------------------------------------------

## The chain from `a` (Wick's fists) to `b` (the bail, or the maw): links every 3 px alternating a ring seen flat
## (4 x 3, its middle open so the ground shows through) and a ring seen edge-on (a 3 px bar over the joint), each with
## a dark line under it; lit by the light (brass near it, plum and dusk away), trembling with `strain`, sagging with
## `sag`, hotter toward `b` with `heat`; `reel` slides the links along it toward `b` (they run into the maw).
static func chain(cv: CanvasItem, a: Vector2, b: Vector2, sag: float, strain: float, heat: float, clock: float, reel: float,
		light: Vector2, light_r: float) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 1.0:
		return
	var dir := d / ln
	var nrm := dir.orthogonal()
	var flat := absf(dir.x) >= absf(dir.y)
	var s := -fposmod(reel, 6.0)
	var i := 0
	var fred := LxHudFx.flash_reduced()
	while s <= ln + 1.0:
		var sc := clampf(s, 0.0, ln)
		var u := sc / ln
		var p := a + dir * sc + Vector2(0.0, sag * 4.0 * u * (1.0 - u))
		if strain > 0.0 and not fred:
			p += nrm * roundf(sin(u * 11.0 + clock * 47.0) * minf(strain, 1.6) * sin(u * PI))
		p = p.floor()
		var lit := clampf(1.0 - p.distance_to(light) / maxf(light_r, 1.0), 0.0, 1.0)
		var hot := heat * smoothstep(0.3, 1.0, u)
		var hi := "cream" if (hot > 0.7 or lit > 0.8) else ("gold" if (hot > 0.35 or lit > 0.45) else ("apricot" if lit > 0.18 else "mauve"))
		var lo := "gold" if hot > 0.7 else ("apricot" if (hot > 0.35 or lit > 0.45) else ("plum" if lit > 0.12 else "dusk"))
		if i % 2 == 0: # a ring seen flat: an open oval
			if flat:
				_r(cv, p + Vector2(-1, -1), Vector2(2, 1), hi)
				_r(cv, p + Vector2(-2, 0), Vector2(1, 1), lo)
				_r(cv, p + Vector2(1, 0), Vector2(1, 1), lo)
				_r(cv, p + Vector2(-1, 1), Vector2(2, 1), lo)
				_r(cv, p + Vector2(-1, 2), Vector2(2, 1), "void", 0.8)
			else:
				_r(cv, p + Vector2(-1, -1), Vector2(1, 2), hi)
				_r(cv, p + Vector2(0, -2), Vector2(1, 1), lo)
				_r(cv, p + Vector2(0, 1), Vector2(1, 1), lo)
				_r(cv, p + Vector2(1, -1), Vector2(1, 2), lo)
				_r(cv, p + Vector2(2, -1), Vector2(1, 2), "void", 0.8)
		else: # edge-on: a bar along the chain over the joint
			var bar := (dir * 1.5).round()
			_r(cv, p - bar + Vector2(0, 1), Vector2.ONE, "void", 0.8)
			_r(cv, p - bar, Vector2.ONE, lo)
			_r(cv, p, Vector2.ONE, hi)
			_r(cv, p + bar, Vector2.ONE, lo)
		s += 3.0
		i += 1


## Wick's brass lantern, `p` = its base, 9 x 16 px: the bail loop (where the chain hooks), the cap and its brim, the
## posts, the glass full of flame (a teardrop with a cream heart), the base. `lean` shears it a pixel per few rows
## (a swing); the flame is dragged toward `toward`; `flame` 0..1 dims it down his throat.
static func lantern(cv: CanvasItem, p: Vector2, clock: float, lean: float, toward: Vector2, flame: float) -> void:
	var o := p.floor()
	var fred := LxHudFx.flash_reduced()
	var row := func(y: int) -> Vector2: return o + Vector2(roundf(lean * float(-y) / 16.0), float(y))
	var lo := flame < 0.35
	var brass := "plum" if lo else "gold"
	var brass2 := "dusk" if lo else "apricot"
	# the bail loop
	_r(cv, row.call(-16) + Vector2(-1, 0), Vector2(3, 1), brass)
	_r(cv, row.call(-15) + Vector2(-1, 0), Vector2(1, 1), brass2)
	_r(cv, row.call(-15) + Vector2(1, 0), Vector2(1, 1), brass2)
	_r(cv, row.call(-14), Vector2(1, 1), brass2)
	# the cap and brim
	_r(cv, row.call(-13) + Vector2(-2, 0), Vector2(5, 1), "night")
	_r(cv, row.call(-13) + Vector2(-1, 0), Vector2(2, 1), "dusk" if lo else "mauve")
	_r(cv, row.call(-12) + Vector2(-4, 0), Vector2(9, 1), "void")
	_r(cv, row.call(-12) + Vector2(-3, 0), Vector2(7, 1), "night")
	_r(cv, row.call(-12) + Vector2(-3, 0), Vector2(2, 1), "dusk")
	# the glass and the flame
	var flick := 0 if fred else int(clock * 12.0) % 2
	var pull_x := clampf((toward.x - o.x) / 24.0, -1.0, 1.0)
	var glass := "wine" if flame < 0.3 else ("coral" if flame < 0.55 else "apricot")
	for y: int in range(-11, -3):
		var b: Vector2 = row.call(y)
		_r(cv, b + Vector2(-4, 0), Vector2(1, 1), "night")
		_r(cv, b + Vector2(4, 0), Vector2(1, 1), "void")
		_r(cv, b + Vector2(-3, 0), Vector2(7, 1), glass)
		var sx := roundf(pull_x * float(-3 - y) * 0.35)
		var w := 3 if (y >= -8 and y <= -5) else (1 if y == -11 else 2) # the teardrop
		var key := "gold" if flame > 0.4 else "apricot"
		_r(cv, b + Vector2(sx - floorf(float(w) * 0.5), 0), Vector2(w, 1), key)
		if y >= -8 + flick and y <= -5 and flame > 0.2:
			_r(cv, b + Vector2(sx, 0), Vector2(1, 1), "cream" if flame > 0.5 else "gold")
	_r(cv, (row.call(-10) as Vector2) + Vector2(-3, 0), Vector2(1, 3), "cream" if flame > 0.6 else "gold", 0.8) # a glint
	# the base
	_r(cv, row.call(-3) + Vector2(-4, 0), Vector2(9, 1), "void")
	_r(cv, row.call(-2) + Vector2(-3, 0), Vector2(7, 1), "night")
	_r(cv, row.call(-2) + Vector2(-3, 0), Vector2(2, 1), "dusk" if lo else "plum")
	_r(cv, row.call(-1) + Vector2(-2, 0), Vector2(5, 1), "void")
	# the flame's tongue dragged out through the cap toward the maw as he drinks it
	if flame > 0.5 and absf(pull_x) > 0.25 and not fred:
		var tip: Vector2 = row.call(-13)
		for k: int in 4:
			_r(cv, tip + Vector2(signf(pull_x) * float(k + 1) * 2.0, -float(k) * 0.5), Vector2(2 if k < 2 else 1, 1), "cream" if k == 0 else ("gold" if k < 3 else "apricot"), 0.95 - 0.2 * float(k))
