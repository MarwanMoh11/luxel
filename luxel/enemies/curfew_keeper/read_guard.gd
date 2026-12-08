extends Node2D
## D11 KEEPREAD, guard vs open (blind round 7, K1 #1: "his guard makes the boss look invincible or bugged"; K1 #3: the
## recovery showed "open now" while his front still turned bolts). The question is WHERE a blow lands, so the answer is
## drawn on the ground round his feet, above the night (LxTellOverlay), cut out under his body and Wick's:
##   - his guard: a low ice shield wall standing on the ground ring over exactly the arc his ward blocks (ward_half():
##     70 deg each side while he stands or winds up, 35 in a recovery, none while he whirls); it pulls in visibly as the
##     recovery starts, and flashes cream and stands taller for a beat when it turns a blow;
##   - open now: in a punish window (every recovery, a posture break) the rest of the ring is the standard gold dots, so
##     the open side is where to stand. Nothing while he sleeps, roars, flies, or holds the stolen light.
## Drawing only: the ward's angles and every rule are the brain's (brain.gd take_hit, ward_half).

const PAL: Dictionary = LxPalette.PAL
const S := LxEnemyBrain.State
const RX: float = 30.0 ## the ground ring round his feet (the D7 open mark's size)
const RY: float = 12.0
const WALL_H: float = 5.0
const PLATE: float = 0.45 ## rad per shield plate
const GAP: float = 0.06 ## rad between plates (a 1-2 px seam)
const WH_EASE: float = 2.6 ## rad/s: 70 -> 35 deg in about a quarter second, seen happen

var keeper: LxCurfewKeeperBrain = null
var _wh: float = 0.0
var _a: float = 0.0


static func col(key: String, a: float = 1.0) -> Color: return Color(PAL[key] as Color, a)


func _process(dt: float) -> void:
	if keeper == null or not is_instance_valid(keeper):
		queue_free()
		return
	global_position = Vector2.ZERO
	var k: LxCurfewKeeperBrain = keeper
	var hide: bool = _hidden(k)
	var wh: float = 0.0 if hide else k.ward_half()
	_wh = move_toward(_wh, wh, dt * WH_EASE) if _a > 0.05 else wh
	var want: float = 0.0
	if not hide:
		want = 0.55 if (k.state == S.TELL or k.state == S.COMMIT) else 1.0 # the danger shape leads while he attacks
	_a = move_toward(_a, want, dt * 5.0)
	queue_redraw()


static func _hidden(k: LxCurfewKeeperBrain) -> bool:
	if not LxKeepRead.enabled() or not k.is_visible_in_tree() or k.killed_wick:
		return true
	if k.state in [S.DEAD, S.ROUTINE, S.NOTICE, S.RETURN] or k.is_shifting():
		return true
	return k.moves != null and bool(k.moves.call("is_airborne"))


static func _open(k: LxCurfewKeeperBrain) -> float:
	if k.state == S.RECOVER:
		return 0.9
	if k.state == S.STAGGER and k.mode == "break":
		return 0.95 if LxHudFx.flash_reduced() else 0.8 + 0.2 * sin(k.anim_t * 5.0)
	return 0.0


static func _pt(c: Vector2, a: float, grow: float = 0.0) -> Vector2:
	return (c + Vector2(cos(a) * (RX + grow), sin(a) * (RY + grow * 0.4))).round()


func _draw() -> void:
	if _a <= 0.01 or keeper == null or not is_instance_valid(keeper):
		return
	var k: LxCurfewKeeperBrain = keeper
	var c: Vector2 = (k.pos + Vector2(0.0, 1.0)).round()
	var boxes: Array[Rect2] = [] # Wick only: his own body must not hide the wall when he faces up the screen (it stands
	var w: Node = Lx.player       # between him and Wick, so it is drawn over his legs, like an outline seen through him)
	if w is Node2D and is_instance_valid(w):
		boxes.append(Rect2((w as Node2D).global_position + LxTellFx.WICK_BOX.position, LxTellFx.WICK_BOX.size))
	LxTellFx._emit(self, [LxTellFx.K_CLIP, boxes])
	if _wh > 0.04:
		_wall(k, c)
	var oa: float = _open(k) * _a
	if oa > 0.01:
		_open_arc(c, k.facing + _wh, k.facing + TAU - _wh, oa)
	LxTellFx._flush(self)


## The shield wall: plates of ice on the ground ring over the guarded arc, each a pale face with a bright top edge, a
## dark foot and seams; the end plates stand a pixel taller (the guard's edge).
func _wall(k: LxCurfewKeeperBrain, c: Vector2) -> void:
	var fl: bool = k.ward_flash_t > 0.0 and not LxHudFx.flash_reduced()
	var h: float = WALL_H + (2.0 if k.ward_flash_t > 0.0 else 0.0)
	var top_c: Color = col("cream", _a) if fl else col("ice", _a)
	var a0: float = k.facing - _wh
	var a1: float = k.facing + _wh
	var n: int = maxi(1, int(ceil((a1 - a0) / PLATE)))
	var step: float = (a1 - a0) / float(n)
	for i: int in range(n):
		var p0: float = a0 + step * float(i) + (GAP * 0.5 if i > 0 else 0.0)
		var p1: float = a0 + step * float(i + 1) - (GAP * 0.5 if i < n - 1 else 0.0)
		var hh: float = h + (1.0 if i == 0 or i == n - 1 else 0.0)
		var ground := PackedVector2Array()
		var top := PackedVector2Array()
		var m: int = maxi(2, int(ceil((p1 - p0) * RX / 2.0)) + 1)
		for j: int in range(m):
			var a: float = lerpf(p0, p1, float(j) / float(m - 1))
			var g: Vector2 = _pt(c, a)
			ground.append(g)
			top.append(g - Vector2(0.0, hh))
		var face := PackedVector2Array(ground)
		for j: int in range(m - 1, -1, -1):
			face.append(top[j])
		LxTellFx._emit(self, [LxTellFx.K_POLY, face, col("blue", 0.62 * _a)])
		var foot := PackedVector2Array()
		for g: Vector2 in ground:
			foot.append(g + Vector2(0.0, 1.0))
		LxTellFx._emit(self, [LxTellFx.K_LINE, foot, false, 0, col("void", 0.8 * _a)])
		var lip := PackedVector2Array()
		for q: Vector2 in top:
			lip.append(q - Vector2(0.0, 1.0))
		LxTellFx._emit(self, [LxTellFx.K_LINE, lip, false, 0, col("void", 0.7 * _a)])
		LxTellFx._emit(self, [LxTellFx.K_LINE, top, false, 0, top_c])
		var top2 := PackedVector2Array()
		for q: Vector2 in top:
			top2.append(q + Vector2(0.0, 1.0))
		LxTellFx._emit(self, [LxTellFx.K_LINE, top2, false, 0, col("sky", _a)])
		if i == 0: LxTellFx._emit(self, [LxTellFx.K_LINE, PackedVector2Array([ground[0], top[0]]), false, 0, top_c])
		if i == n - 1: LxTellFx._emit(self, [LxTellFx.K_LINE, PackedVector2Array([ground[m - 1], top[m - 1]]), false, 0, top_c])


## Open now: the standard gold dots (DEMO_STANDARDS section 6), on the part of the ring the wall leaves free.
func _open_arc(c: Vector2, a0: float, a1: float, a: float) -> void:
	var n: int = maxi(6, int((a1 - a0) * (RX + 2.0) / 3.0))
	var last := Vector2.INF
	for i: int in range(n + 1):
		var p: Vector2 = _pt(c, lerpf(a0, a1, float(i) / float(n)), 2.0)
		if p.distance_to(last) < 2.0:
			continue
		last = p
		LxTellFx._emit(self, [LxTellFx.K_POLY, _sq(p - Vector2.ONE, 3.0), col("void", 0.8 * a)])
		LxTellFx._emit(self, [LxTellFx.K_POLY, _sq(p, 2.0), col("gold", a)])


static func _sq(p: Vector2, s: float) -> PackedVector2Array:
	return PackedVector2Array([p, p + Vector2(s, 0.0), p + Vector2(s, s), p + Vector2(0.0, s)])
