class_name LxHitVisible
extends Node2D
## D4L round 3 (Marwan 2026-12-05, "Flash + knockback"; DEMO_STANDARDS section 6, amended quiet-hits rule; notes
## docs/fullgame/compete/work/D4L_BOLTFEEL.md "Round 3"): three blind rounds read hits as not landing at 1x in motion,
## where 3-4 frames of hit-stop and a 2 px flinch don't show. Called by LxHitReact on a landed hit from Wick's kit
## (bolt, beam, throw, recall, zip, dash, sunflare); never a block, a glance or a resisted chip, never the Curfew Keeper
## (LxHitReact returns before: he swallows the light).
##  - FLASH: the foe's whole silhouette, cream then ice, for 2 drawn frames, ABOVE the night (CanvasLayer 6): the frame
##    the foe drew this frame (LxSpriteSheet `lx_rec_draws`, as LxFoeLights' rim), all of it, through hit_flash.gdshader:
##    its own pixels lifted toward the colour, the dark outline kept, so it reads as the foe flashing. Exactly 2 drawn
##    frames, then the canvas is redrawn empty (a CanvasItem keeps its last draw: never leave a flash behind); it runs
##    while the tree is paused too. Bosses too, at most every FLASH_CD_BOSS_F frames. Reduced flashes: ice, every other pixel.
##    Not gold (Wick's) and not wine (danger).
##  - KNOCK: a non-boss foe out of its attack is shoved along the hit, ~7 px for a bolt (KNOCK_BOLT_V under the brain's
##    600 px/s/s knock decay, ~6 px of it in the first 0.1 s) and ~13 px for a heavy blow: its own `knock` is topped up
##    along the hit, never lowered, and LxEnemyBrain moves it through _collide_move and the leash (never through a wall,
##    off a ledge or into a pit). Never in TELL / COMMIT / STAGGER / DEAD or on a kill, never a boss, the Keeper or a
##    slag slime; a foe that starts a tell while still sliding stops dead (LANE HOLD below). A
##    foe walking in (NOTICE / POSITION / WAIT_TOKEN) takes it at most once per KNOCK_CD_APPROACH on Wick's sim clock, so
##    a held stream can't hold it off (the plaza frog's lesson); unaware, recovering or going home, once per KNOCK_CD.
## The brains on the base LxEnemyBrain.take_hit (firedog, tick clock, chandelet, footman, wax waltzer, and a few on
## islands 2-8) keep their own 110 px/s knock but ask may_knock() first: the same states and rate limit (follow-up to
## round 3: they used to slide on every hit, mid-tell and mid-attack too).
## LANE HOLD (round 3, second follow-up): whatever set it (a hit's knock in any brain, a knock from before the tell),
## a non-boss foe in TELL or COMMIT is never moved by its knock: LxEnemyBrain's tick drops it (lane_live). Designed
## reactions change the state first (the thornhog's flip, the eagle's reel, a dusk stun's skid), so they still move;
## the one designed knock inside an attack, a thornhog bouncing back along its own lane after its roll struck Wick
## (braking), is let through. `-- lanehold=0` turns it off (A/B checks only).
## No squash, scale or screen shake. `-- hitvis=0` turns the flash and the top-up off (not may_knock: that is the rule).
## D6 HITFEEL (Marwan 2026-12-06, "Heavy hits hit harder"; notes docs/fullgame/compete/work/D6_HITFEEL.md): bolts stay
## as above; throw, recall, zip, dash and any hit on an open back (is_blow) shove to KNOCK_HEAVY_V (~24 px, beam ticks
## keep 125) and show a CONTACT POSE for POSE_FRAMES frames (the sheet's hurt / flinch / stagger frame, drawn only: the
## hurt shape keeps the AI's frame), both never inside a live tell or attack, never on a boss; a brain's own knock on
## that hit is topped up to it. LxBoltFx.slam draws their impact (big, white-hot, above the night).

const LAYER: int = 6 # above the darkness (5), below the HUD (10)
const LAYER_NAME: String = "GazeOverlay" # a world overlay the capture tools keep visible (a child of the foe: no clash)
const NODE_NAME: StringName = &"LxHitVisible"
const FLASH_FRAMES: int = 2
const FLASH_CD_F: int = 7 # frames shown: a regular foe flashes on every bolt of a stream (0.18 s apart)
const FLASH_CD_BOSS_F: int = 18 # a big body at most ~3 times a second (frames, never `delta`: hit-stop slows delta)
const KNOCK_BOLT_V: float = 92.0
const KNOCK_BEAM_V: float = 125.0 ## beam ticks and the sunflare keep the round-3 heavy shove (a held beam must not sweep foes off)
const HEAVY_BLOWS: PackedStringArray = ["throw", "recall", "zip", "dash"] ## D6: these (and any hit on an open back) hit harder
const STAG_KEEP_KINDS: PackedStringArray = ["thornhog", "lectern_eagle"] ## staggers whose place is designed: no D6 top-up
const KNOCK_HEAVY_V: float = 170.0 ## D6 HITFEEL ("Heavy hits hit harder"): ~24 px under the 600 px/s/s decay (was 125, ~13)
const POSE_FRAMES: int = 9 ## D6: a heavy blow's contact pose, frames shown (through the hit-stop, then a few in motion)
const POSE_KEYS: PackedStringArray = ["hurt", "flinch", "stagger"] ## the first a sheet has is its contact pose
const KNOCK_CD: float = 0.25
const KNOCK_CD_APPROACH: float = 0.60
const WICK_SOURCES: PackedStringArray = ["bolt", "prism_bolt", "beam", "throw", "recall", "zip", "dash", "sunflare"]
const C_CREAM: Color = Color("fff4dc")
const C_ICE: Color = Color("c7e5ef")
const SHADER: Shader = preload("res://luxel/enemies/hit_flash.gdshader")

static var on: bool = true
static var lane_hold: bool = true
static var _args_read: bool = false
static var _mat: ShaderMaterial = null

var host: LxEnemyBrain = null
var flash_f0: int = -99 ## the process frame of the last flash's hit: it shows on frames f0 and f0 + 1 only
var flash_drawn: int = 0 ## rendered frames that showed a flash, all hits (checks read it)
var last_knock: float = 0.0 ## px/s this node added along the last hit (checks read it)
var _flash_ok_f: int = -99 ## the first process frame a new flash may start
var _drawn: bool = false ## the canvas still holds a flash: it must be redrawn empty (a CanvasItem keeps its last draw)
var _counted_f: int = -1
var _pending: bool = false ## a hit waiting for its first drawn frame (at most 3 frames: never shown late)
var _hit_f: int = -99


static func enabled() -> bool:
	if not _args_read:
		_args_read = true
		for a: String in OS.get_cmdline_user_args():
			if a == "hitvis=0": on = false
			if a == "lanehold=0": lane_hold = false
	return on


## True while a foe's warned lane is live (see LANE HOLD in the header): its knock must not move it.
static func lane_live(e: LxEnemyBrain) -> bool:
	if e.state != LxEnemyBrain.State.TELL and e.state != LxEnemyBrain.State.COMMIT:
		return false
	enabled() # reads the switches once
	if not lane_hold or e.is_boss or e is LxBossBase or e.kind == "curfew_keeper":
		return false
	return not (e.kind == "thornhog" and e.get("braking") == true)


## The struck foe's node, made on its first landed hit (under `hr`, its LxHitReact). Null if off.
static func of(e: Node) -> LxHitVisible:
	if e == null or not is_instance_valid(e): return null
	return e.get_node_or_null(NodePath("%s/%s/%s" % [String(LxHitReact.NODE_NAME), LAYER_NAME, String(NODE_NAME)])) as LxHitVisible


## A landed hit (LxHitReact.on_hit, after its blocked / resisted return). True if the foe was shoved (or its own knock
## along the hit already was a shove), so LxHitReact skips its drawn flinch.
static func on_landed(hr: Node, e: LxEnemyBrain, hit: Object, result: int, heavy: bool, boss: bool) -> bool:
	if not enabled() or hr == null or e == null or hit == null or not WICK_SOURCES.has(str(hit.get("source"))):
		return false
	hit.set_meta(&"lx_struck", e) # LxBoltFx's impact star rides on the foe it struck (a shoved foe never leaves it behind)
	var v: LxHitVisible = _make(hr, e)
	if v == null:
		return false
	v._start_flash(boss)
	if heavy and not boss and result != LxEnemyBrain.HitResult.KILLED and is_blow(hit, result) and LxBoltFx.hitfeel():
		_pose(e)
	return v._knock(hit, result, heavy, boss)


## D6 HITFEEL: throw, recall, zip, dash, or any hit on an open back (OPENED): the blows that hit harder.
static func is_blow(hit: Object, result: int) -> bool:
	return result == LxEnemyBrain.HitResult.OPENED or HEAVY_BLOWS.has(str(hit.get("source")))


## D6 HITFEEL: a heavy blow shows the foe's contact pose (its sheet's hurt / flinch / stagger frame) for POSE_FRAMES
## frames shown. Drawing only (LxSpriteSheet.draw_actor swaps the frame it draws; the hurt shape stays the AI's frame);
## never in a live tell or attack, never a boss or the Keeper, never stacked on a real stagger.
static func _pose(e: LxEnemyBrain) -> void:
	if e.is_boss or e is LxBossBase or e.kind == "curfew_keeper" or LxHitReact.is_boss_like(e):
		return
	if e.state in [LxEnemyBrain.State.TELL, LxEnemyBrain.State.COMMIT, LxEnemyBrain.State.STAGGER, LxEnemyBrain.State.DEAD]:
		return
	e.set_meta(&"lx_pose_f", Engine.get_process_frames() + POSE_FRAMES)
	e.queue_redraw()


## For LxSpriteSheet.draw_actor: [src Rect2, anchor Vector2] of the contact pose to draw in place of `anim_name`'s
## frame on `canvas` (a foe), or [] when no pose is live. Keeps a foe's variant prefix (the frog's bare_ / torn_).
static func pose_src(sheet: LxSpriteSheet, canvas: CanvasItem, anim_name: String, dir_key: String) -> Array:
	var until: int = int(canvas.get_meta(&"lx_pose_f", -1))
	if Engine.get_process_frames() > until:
		canvas.remove_meta(&"lx_pose_f")
		return []
	var e: LxEnemyBrain = canvas as LxEnemyBrain
	if e == null or not on or e.state in [LxEnemyBrain.State.TELL, LxEnemyBrain.State.COMMIT, LxEnemyBrain.State.STAGGER, LxEnemyBrain.State.DEAD]:
		return []
	var pre: String = ""
	for p: String in ["bare_", "torn_"]:
		if anim_name.begins_with(p): pre = p
	for k: String in POSE_KEYS:
		for key: String in ([pre + k, k] if not pre.is_empty() else [k]):
			var an: Variant = sheet.animations.get(key, null)
			if not (an is Dictionary): continue
			var dirs: Variant = (an as Dictionary).get("dirs", null)
			if not (dirs is Dictionary) or not (dirs as Dictionary).has(dir_key): return []
			var di: Variant = (dirs as Dictionary)[dir_key]
			var rects: Variant = (di as Dictionary).get("rects", null) if di is Dictionary else null
			if not (rects is Array) or (rects as Array).is_empty(): return []
			return [LxSpriteSheet._to_rect2((rects as Array)[0]), LxSpriteSheet._to_vec2((an as Dictionary).get("anchor", null), sheet.default_anchor)]
	return []


## May a hit knock this foe now? Never in TELL / COMMIT / STAGGER / DEAD; once per KNOCK_CD (KNOCK_CD_APPROACH while it
## walks in). True also takes the slot. For brains that set their own knock in take_hit (LxEnemyBrain's base).
static func may_knock(e: LxEnemyBrain) -> bool:
	if e.state in [LxEnemyBrain.State.TELL, LxEnemyBrain.State.COMMIT, LxEnemyBrain.State.STAGGER, LxEnemyBrain.State.DEAD]:
		return false
	var approach: bool = e.state in [LxEnemyBrain.State.NOTICE, LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN]
	var now: float = _now()
	var last: float = float(e.get_meta(&"lx_knock_t", -99.0))
	if now >= last and now - last < (KNOCK_CD_APPROACH if approach else KNOCK_CD):
		return false
	e.set_meta(&"lx_knock_t", now)
	return true


## The rate limit's clock: Wick's sim clock (it stops with the hit-stop, like the foe), else physics frames (bare arenas).
static func _now() -> float:
	var w: LxWick = Lx.player as LxWick if (Lx.player != null and is_instance_valid(Lx.player)) else null
	return w._clock_t if w != null else float(Engine.get_physics_frames()) / 60.0


static func _make(hr: Node, e: LxEnemyBrain) -> LxHitVisible:
	var cl: CanvasLayer = hr.get_node_or_null(LAYER_NAME) as CanvasLayer
	if cl == null:
		cl = CanvasLayer.new()
		cl.name = LAYER_NAME
		cl.layer = LAYER
		cl.follow_viewport_enabled = true
		hr.add_child(cl)
	var v: LxHitVisible = cl.get_node_or_null(String(NODE_NAME)) as LxHitVisible
	if v == null:
		v = LxHitVisible.new()
		v.name = NODE_NAME
		v.host = e
		v.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _mat == null:
			_mat = ShaderMaterial.new()
			_mat.shader = SHADER
		v.material = _mat
		v.process_mode = Node.PROCESS_MODE_ALWAYS # a pause or a card must never hold a flash on screen
		cl.add_child(v)
	return v


func _start_flash(boss: bool) -> void:
	var now: int = Engine.get_process_frames()
	if now < _flash_ok_f:
		return
	var fred: bool = LxHudFx.flash_reduced()
	_hit_f = Engine.get_process_frames() # the 2 frames count from the first frame it is drawn, in frames shown, never in
	_pending = true # _draw calls (two can land in one frame)
	_flash_ok_f = now + (FLASH_CD_BOSS_F if boss else FLASH_CD_F) * (2 if fred else 1)
	if not host.has_meta(&"lx_rec_draws"): # its next draw notes the frame (LxSpriteSheet._rec_draw)
		host.set_meta(&"lx_rec_draws", [])
		host.queue_redraw()
	set_process(true)
	queue_redraw()


func _knock(hit: Object, result: int, heavy: bool, boss: bool) -> bool:
	last_knock = 0.0
	var e: LxEnemyBrain = host
	if boss or e.is_boss or e is LxBossBase or e.kind == "curfew_keeper" or LxWickWorld.NUDGE_SKIP_KINDS.has(e.kind):
		return false
	# D6: a heavy blow that staggers (or lands on a stagger) still throws the foe back, except where the stagger is a
	# designed reaction tied to where the foe lies: the thornhog on its back (the dash loop) and the lectern eagle's reel
	# (r3's portrait glare band: a 24 px shove carried it out and a bot's throw-and-mix win failed). Never a bolt.
	var blow_stag: bool = e.state == LxEnemyBrain.State.STAGGER and heavy and is_blow(hit, result) and LxBoltFx.hitfeel() \
			and not (e.kind in STAG_KEEP_KINDS)
	if result == LxEnemyBrain.HitResult.KILLED or e.state in [LxEnemyBrain.State.TELL, LxEnemyBrain.State.COMMIT,
			LxEnemyBrain.State.DEAD] or (e.state == LxEnemyBrain.State.STAGGER and not blow_stag):
		return false
	var approach: bool = e.state in [LxEnemyBrain.State.NOTICE, LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN]
	var now: float = _now()
	var last: float = float(e.get_meta(&"lx_knock_t", -99.0))
	var own: bool = (is_equal_approx(now, last) or blow_stag) and e.knock.length() > 1.0 # its own take_hit knocked it this very hit
	if own and not heavy:
		return true # already a shove
	if not own and now >= last and now - last < (KNOCK_CD_APPROACH if approach else KNOCK_CD):
		return false
	var d_v: Variant = hit.get("dir")
	var d: Vector2 = (d_v as Vector2) if d_v is Vector2 else Vector2.ZERO
	if d.length_squared() < 0.001:
		var o_v: Variant = hit.get("origin")
		d = (e.pos - (o_v as Vector2)) if o_v is Vector2 else Vector2.ZERO
	if d.length_squared() < 0.001:
		return own
	d = d.normalized()
	var target: float = (KNOCK_HEAVY_V if (is_blow(hit, result) and LxBoltFx.hitfeel()) else KNOCK_BEAM_V) if heavy else KNOCK_BOLT_V
	var along: float = e.knock.dot(d)
	if along < target:
		e.knock += d * (target - along)
		last_knock = target - along
	e.set_meta(&"lx_knock_t", now)
	return true


func _process(_delta: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	if _pending or _flash_age() < FLASH_FRAMES or _drawn:
		queue_redraw() # also the frame after the last flash, which clears it
	else:
		set_process(false)


func _flash_age() -> int:
	return Engine.get_process_frames() - flash_f0


func _draw() -> void:
	_drawn = false # whatever this draws replaces the last frame's flash; drawing nothing clears it
	var now: int = Engine.get_process_frames()
	var rec: Variant = host.get_meta(&"lx_rec_draws", null) if (host != null and is_instance_valid(host)) else null
	var drawable: bool = rec is Array and not (rec as Array).is_empty() and host.is_visible_in_tree()
	if _pending:
		if now - _hit_f > 3:
			_pending = false # it never got a frame in time: dropped, never shown late
		elif drawable:
			flash_f0 = now
			_pending = false
	var age: int = now - flash_f0
	if age < 0 or age >= FLASH_FRAMES or not drawable:
		return
	var fred: bool = LxHudFx.flash_reduced()
	var col: Color = C_ICE if (fred or age > 0) else C_CREAM
	col.a = 0.5 if fred else 1.0
	var hx: Transform2D = host.get_global_transform()
	var drew: bool = false
	for ev: Variant in rec as Array:
		var en: Array = ev as Array
		if en.size() < 5 or not (en[0] is Texture2D):
			continue
		var tex: Texture2D = en[0] as Texture2D
		var dst: Rect2 = en[1] as Rect2
		var src: Rect2 = en[2] as Rect2
		draw_set_transform_matrix(hx * Transform2D(0.0, en[4] as Vector2, 0.0, en[3] as Vector2)) # the very draw it made
		draw_texture_rect_region(tex, dst, src, col) # the whole frame, pixel for pixel
		drew = true
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if drew:
		_drawn = true
		if _counted_f != Engine.get_process_frames():
			_counted_f = Engine.get_process_frames()
			flash_drawn += 1
