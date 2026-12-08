class_name LxWickHurtBeat
extends Node2D
## D11 HITLAND (blind round 7 cost #2: "Wick loses hearts with little recoil or cue" 02 00:16, 12 00:06, 13 00:07; "his
## death at the post is abrupt" 03b, 04; notes docs/fullgame/compete/work/D11_HITLAND.md). Drawing and timing only:
## his hearts, knockback, mercy time and hitbox are the game's own (WickCombat).
##  - HURT POSE: through the hurt hit-stop (HS_HURT 0.12 s) his drawn body is thrown back: it leans LEAN rad away from
##    the blow about his feet and lifts LIFT_PX, then rights itself by POSE_S (with LxWickContact's 3 px recoil and
##    2-frame flash on top). wick_fx draws his sprite through draw_sprite().
##  - HEART: the heart he lost pops over his head and breaks (draw_heart_break, cream, cracked, then four shards that
##    fall away); the HUD's heart breaks the same way (hud_juice.gd), so the loss reads where the eye is and in the HUD.
##  - DEATH: the killing blow holds him in the hurt pose, he falls onto his side (a clean 90 degrees), the last heart
##    breaks over him, the dark closes on him; then the WICK FELL card (LxCards waits death_hold() s, was 0.3).
## `-- hitland=0` = the D10 look (LxHitLand).

const LAYER_NAME: String = "GazeOverlay" ## LxWickContact's layer (8: above the night and every actor, under the HUD)
const NODE_NAME: StringName = &"LxWickHurtBeat"
const LEAN: float = 0.45 ## rad his body leans back on a hurt
const LIFT_PX: float = 3.0
const POSE_HOLD: float = 0.12 ## s at full lean (the hurt hit-stop)
const POSE_S: float = 0.30 ## s until he stands straight again
const FALL_AT: float = 0.16 ## death: s held in the hurt pose before he falls
const FALL_S: float = 0.22 ## s to fall onto his side
const DEATH_HOLD: float = 1.0 ## s from the killing blow to the WICK FELL card
const IRIS_AT: float = 0.45 ## s after the blow the dark starts closing on him
const HEART_S: float = 0.55 ## s a heart takes to break
const HEART_UP: float = 32.0 ## px above his feet the broken heart shows
const PIX: PackedStringArray = [".##..##.", "########", "########", "########", ".######.", "..####..", "...##..."]
const CRACK: Array[Vector2i] = [Vector2i(4, 1), Vector2i(3, 2), Vector2i(4, 3), Vector2i(3, 4), Vector2i(4, 5)]
const SHARD_V: Array[Vector2] = [Vector2(-30.0, -40.0), Vector2(30.0, -40.0), Vector2(-18.0, -14.0), Vector2(18.0, -14.0)]
const GRAV: float = 190.0

var host: Node2D = null
var hurt_t: float = 99.0 ## s since the last heart lost (real time: through the hit-stop)
var death_t: float = -1.0 ## s since he fell (-1 alive)
var lean_sign: float = 1.0
var knock: Vector2 = Vector2.ZERO
var heart_t: float = 99.0
var heart_at: Vector2 = Vector2.ZERO ## world: the heart's top-left
var hurts: int = 0 ## hurt poses shown (checks read it)


static func on_hurt(w: Node2D, kdir: Vector2) -> void:
	if not LxHitLand.enabled() or w == null or not is_instance_valid(w) or not w.is_inside_tree():
		return
	var b: LxWickHurtBeat = _make(w)
	if b == null or b.death_t >= 0.0:
		return
	b.knock = kdir.normalized() if kdir.length_squared() > 0.0001 else Vector2.ZERO
	var fx: float = float(w.get("facing").x) if w.get("facing") is Vector2 else 1.0
	b.lean_sign = signf(b.knock.x) if absf(b.knock.x) > 0.3 else (-signf(fx) if absf(fx) > 0.01 else 1.0)
	b.hurt_t = 0.0
	b.heart_t = 0.0
	b.heart_at = (w.global_position + Vector2(-4.0, -HEART_UP)).round()
	b.hurts += 1
	b.set_process(true)


static func on_died(w: Node2D) -> void:
	var b: LxWickHurtBeat = _make(w) if (LxHitLand.enabled() and w != null and is_instance_valid(w) and w.is_inside_tree()) else null
	if b == null:
		return
	b.death_t = 0.0
	if b.hurt_t > POSE_HOLD: # died without a hurt pose this frame (a fall into the void): show the heart anyway
		b.hurt_t = 0.0; b.heart_t = 0.0; b.heart_at = (w.global_position + Vector2(-4.0, -HEART_UP)).round()
	b.set_process(true)


static func reset(w: Node2D) -> void:
	var b: LxWickHurtBeat = of(w)
	if b != null:
		b.death_t = -1.0; b.hurt_t = 99.0; b.heart_t = 99.0
		b.queue_redraw()


## Seconds the death card waits after the killing blow (LxCards.show_death): `base` with hitland off.
static func death_hold(base: float) -> float:
	return DEATH_HOLD if LxHitLand.enabled() else base


## His hurt flash level for wick_fx: his own, except while he lies dead (the world no longer fades it: it would hold
## him white) it fades over the fall.
static func flash(w: Node) -> float:
	var hf: float = float(w.get("hurt_flash"))
	var b: LxWickHurtBeat = of(w)
	if b == null or b.death_t < 0.0:
		return hf
	return minf(hf, maxf(0.0, 1.0 - b.death_t / (FALL_AT + FALL_S)))


static func dying(w: Node) -> bool:
	var b: LxWickHurtBeat = of(w)
	return b != null and b.death_t >= 0.0


static func of(w: Node) -> LxWickHurtBeat:
	if w == null or not is_instance_valid(w):
		return null
	return w.get_node_or_null(NodePath("%s/%s" % [LAYER_NAME, String(NODE_NAME)])) as LxWickHurtBeat


static func _make(w: Node2D) -> LxWickHurtBeat:
	var cl: CanvasLayer = w.get_node_or_null(LAYER_NAME) as CanvasLayer
	if cl == null:
		cl = CanvasLayer.new()
		cl.name = LAYER_NAME
		cl.layer = LxWickContact.LAYER
		cl.follow_viewport_enabled = true
		w.add_child(cl)
	var b: LxWickHurtBeat = cl.get_node_or_null(String(NODE_NAME)) as LxWickHurtBeat
	if b == null:
		b = LxWickHurtBeat.new()
		b.name = NODE_NAME
		b.host = w
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.process_mode = Node.PROCESS_MODE_ALWAYS # runs while the world is held (hit-stop, the death flow)
		cl.add_child(b)
	return b


## [rotation, offset] of his drawn body now, or [] when no pose is live.
static func pose(w: Node) -> Array:
	var b: LxWickHurtBeat = of(w)
	if b == null:
		return []
	if b.death_t >= 0.0:
		var d: float = b.death_t
		if d < FALL_AT:
			return [LEAN * b.lean_sign, Vector2(0.0, -LIFT_PX)]
		var u: float = clampf((d - FALL_AT) / FALL_S, 0.0, 1.0)
		var r: float = PI * 0.5 if u >= 1.0 else lerpf(LEAN, PI * 0.5, u * u)
		return [r * b.lean_sign, (b.knock * 2.0 * u + Vector2(0.0, -LIFT_PX * (1.0 - u))).round()]
	if b.hurt_t >= POSE_S:
		return []
	var k: float = 1.0 if b.hurt_t < POSE_HOLD else 1.0 - (b.hurt_t - POSE_HOLD) / (POSE_S - POSE_HOLD)
	return [LEAN * b.lean_sign * k, Vector2(0.0, -roundf(LIFT_PX * k))]


## wick_fx's sprite draw: LxSpriteSheet.draw_actor, or the same frame posed (rotated about his feet) while hurt.
static func draw_sprite(sheet: LxSpriteSheet, w: CanvasItem, origin: Vector2, anim_name: String, facing: Vector2, time_s: float, mod: Color, scale: Vector2) -> bool:
	var p: Array = pose(w)
	if p.is_empty() or sheet.tex == null:
		return sheet.draw_actor(w, origin, anim_name, facing, time_s, mod, scale)
	var anim_v: Variant = sheet.animations.get(sheet._resolve_anim_key(anim_name), null)
	if not (anim_v is Dictionary) or not ((anim_v as Dictionary).get("dirs") is Dictionary):
		return sheet.draw_actor(w, origin, anim_name, facing, time_s, mod, scale)
	var dirs: Dictionary = (anim_v as Dictionary)["dirs"] as Dictionary
	var dk: String = "side"
	var flip: bool = facing.x < 0.0
	if absf(facing.y) > absf(facing.x) * 1.15:
		dk = "front" if facing.y >= 0.0 else "back"; flip = false
	if not dirs.has(dk):
		dk = "front" if dirs.has("front") else str(dirs.keys()[0]); flip = dk == "side" and facing.x < 0.0
	var di: Dictionary = dirs[dk] as Dictionary
	var rects: Array = di.get("rects", []) as Array
	if rects.is_empty():
		return sheet.draw_actor(w, origin, anim_name, facing, time_s, mod, scale)
	var ms: Array = di.get("ms", []) as Array
	var src: Rect2 = LxSpriteSheet._to_rect2(rects[LxSpriteSheet._pick_frame(rects.size(), ms, time_s, bool((anim_v as Dictionary).get("loop", true)))])
	var anchor: Vector2 = LxSpriteSheet._to_vec2((anim_v as Dictionary).get("anchor", null), sheet.default_anchor)
	var at: Vector2 = (origin + (p[1] as Vector2)).round()
	var sc := Vector2(-scale.x if flip else scale.x, scale.y)
	w.draw_set_transform(at, float(p[0]), sc)
	w.draw_texture_rect_region(sheet.tex, Rect2(-anchor, src.size), src, mod)
	if w.has_meta(&"lx_rec_draws"): # LxWickContact's flash draws this very frame (its 6th entry: the lean)
		LxSpriteSheet._rec_draw(w, [sheet.tex, Rect2(-anchor, src.size), src, at, sc, float(p[0])])
	w.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## A heart (8 x 7, top-left `tl`) breaking `t` s after the blow: cream for 0.05 s, cracked through the hit-stop,
## then four shards falling away, fading in steps. Shared with the HUD's hearts (hud_juice.gd).
static func draw_heart_break(ci: CanvasItem, tl: Vector2, t: float, fred: bool, dur: float = HEART_S) -> void:
	if t < 0.0 or t >= dur:
		return
	var coral: Color = LxPalette.PAL["coral"] as Color
	var dark: Color = LxPalette.PAL["void"] as Color
	if t < 0.14:
		var fill: Color = (LxPalette.PAL["cream"] as Color) if (t < 0.05 and not fred) else coral
		for y: int in PIX.size():
			for x: int in PIX[y].length():
				if PIX[y][x] != "#": continue
				for o: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
					ci.draw_rect(Rect2(tl + Vector2(x, y) + o, Vector2.ONE), dark)
		for y: int in PIX.size():
			for x: int in PIX[y].length():
				if PIX[y][x] == "#": ci.draw_rect(Rect2(tl + Vector2(x, y), Vector2.ONE), fill)
		if t >= 0.05:
			ci.draw_rect(Rect2(tl + Vector2(1, 1), Vector2.ONE), LxPalette.PAL["rose"] as Color)
			for c: Vector2i in CRACK: ci.draw_rect(Rect2(tl + Vector2(c), Vector2.ONE), dark)
		return
	var tt: float = t - 0.14
	var a: float = 1.0 - floorf(tt / (dur - 0.14) * 4.0) / 4.0
	for y: int in PIX.size():
		for x: int in PIX[y].length():
			if PIX[y][x] != "#" or CRACK.has(Vector2i(x, y)): continue
			var piece: int = (0 if x < 4 else 1) + (0 if y < 3 else 2)
			var v: Vector2 = SHARD_V[piece]
			var q: Vector2 = (tl + Vector2(x, y) + v * tt + Vector2(0.0, 0.5 * GRAV * tt * tt)).round()
			ci.draw_rect(Rect2(q + Vector2.DOWN, Vector2.ONE), Color(dark, a * 0.8))
			ci.draw_rect(Rect2(q, Vector2.ONE), Color(coral if (x + y) % 3 else (LxPalette.PAL["wine"] as Color), a))


func _process(delta: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	var dt: float = minf(delta, 0.05)
	hurt_t += dt
	heart_t += dt
	if death_t >= 0.0:
		death_t += dt
	host.queue_redraw() # the pose is drawn by Wick (his node isn't stepped while the death flow holds the world)
	queue_redraw()
	if death_t < 0.0 and hurt_t > POSE_S + 0.05 and heart_t > HEART_S + 0.05:
		set_process(false)


func _draw() -> void:
	if host == null or not is_instance_valid(host):
		return
	var fred: bool = LxHudFx.flash_reduced()
	draw_heart_break(self, heart_at, heart_t, fred)
	if death_t >= IRIS_AT: # the dark closes on him, then the card's own vignette takes over
		var u: float = clampf((death_t - IRIS_AT) / (DEATH_HOLD - IRIS_AT), 0.0, 1.0)
		var r: float = roundf(lerpf(170.0, 30.0, 1.0 - (1.0 - u) * (1.0 - u)) / 2.0) * 2.0
		var c: Vector2 = (host.global_position + Vector2(0.0, -8.0)).round()
		draw_arc(c, r + 200.0, 0.0, TAU, 72, Color(LxPalette.PAL["void"] as Color, 0.8 * u), 400.0)
