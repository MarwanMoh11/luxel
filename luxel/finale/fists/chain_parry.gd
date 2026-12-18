class_name LxChainParry
extends Node2D
## The dropped lantern frees the Lens binding. Catch exactly one incoming blow
## with the steel between Wick's hands. No invulnerability, target search or
## area hit. A missed catch leaves him planted for a short recovery.

const M := LxFists.Move
const P := LxFists.Phase
const S := LxEnemyBrain.State
const ACTION := "lx_lens"
const LEARNED := "fin_chain_parried"
const WINDOW := 0.18
const MISS := 0.22
const SNAP := 0.32
const COOLDOWN := 0.56
const PAL := LxPalette.PAL

var host: LxWick
var kit: LxFistsState
# The little crest, steel edges and sparks all share the contact layer.
var path: Array[Vector2] = []
var tint := Color.WHITE
var behind := false
var tapped := false
var down := false
var queued := 0.0
var cool := 0.0
var attacker: LxBroodBrain
var cue := -1.0 # seconds until contact, or negative while no teaching cue
var cue_length := 0.0


static func attach(w: LxWick, s: LxFistsState) -> LxChainParry:
	var layer := CanvasLayer.new()
	layer.layer = LxWickContact.LAYER
	layer.follow_viewport_enabled = true
	var guard := LxChainParry.new()
	guard.host = w
	guard.kit = s
	layer.add_child(guard)
	w.add_child(layer)
	return guard


func reset() -> void:
	path = []
	attacker = null
	tapped = false
	down = Lx.input != null and Lx.input.is_action_active(ACTION)
	queued = 0.0
	cool = 0.0
	cue = -1.0
	queue_redraw()


func _input(event: InputEvent) -> void:
	# Wick's regular input poll consumes its latch before the kit ticks, even
	# without the Lens. Keep taps released inside hit-stop for the next step.
	if event.is_echo() or not event.is_action_pressed(ACTION) or down:
		return
	if Lx.root is LxMain and (Lx.root as LxMain).flow == LxMain.Flow.PLAY and not Lx.input.is_cinematic_hold() \
			and not LxCinematic.on() and not (Lx.ui != null and Lx.ui.is_modal_open()):
		tapped = true


func step(dt: float) -> void:
	if is_instance_valid(attacker):
		_riposte()
	attacker = null
	cool = maxf(0.0, cool - dt)
	queued = maxf(0.0, queued - dt)
	var pressed := Lx.input != null and Lx.input.is_action_active(ACTION)
	var edge := tapped or (pressed and not down)
	down = pressed
	tapped = false
	cue = -1.0
	queue_redraw()
	if host.dead or host.is_dashing() or host.is_zipping() or host.is_launched() or host.is_grabbing() \
			or LxCinematic.on() or Lx.input == null or Lx.input.is_cinematic_hold():
		queued = 0.0
		return
	if edge:
		queued = 0.10
	# Both hands are tied up while the loose end is flying or snared.
	if cool > 0.0 or (kit.move in [M.WRAP, M.YANK] and kit.phase != P.RECOVER):
		return
	if queued > 0.0:
		queued = 0.0
		cool = COOLDOWN
		kit.clear_move()
		kit.buf_light = 0.0
		kit.buf_heavy = 0.0
		kit.chain = M.NONE
		kit.move = M.PARRY
		kit.phase = P.ACTIVE
		kit.dir = LxFists.aim_dir(host)
		host.facing = kit.dir
		host.emit_sfx("e4_hook_clack", host.global_position, true)
		return
	if not LxFinale.flag(LEARNED) and LxPipHints.enabled() and not host.is_invulnerable():
		_teach()


func advance(dt: float) -> void:
	kit.move_t += dt
	kit.t += dt
	host.facing = kit.dir
	var catch := kit.move == M.PARRY
	var live := WINDOW if catch else 0.14
	var duration := WINDOW + MISS if catch else SNAP
	if kit.move_t < live:
		LxFists._root(host, kit, 0.0)
	elif kit.phase == P.ACTIVE:
		kit.phase = P.RECOVER
		kit.t = 0.0
	if kit.move_t >= duration:
		kit.clear_move()
	if kit.move == M.NONE or (not catch and kit.phase == P.RECOVER):
		if Lx.input.is_action_active("lx_fire"):
			kit.buf_light = LxFists.BUFFER_S
		LxFists._try_start(host, kit)


## The damage callback only carries kind and position. BroodBrain emits its own
## exact position synchronously after setting hit_done. Match both and COMMIT,
## never a neighbouring wind-up, a hazard, a generic contact or a leftover tell.
static func intercept(w: LxWick, source: String, from_pos: Vector2) -> bool:
	var s := LxFists._existing(w)
	if s == null or s.move != M.PARRY or s.phase != P.ACTIVE or not LxFists.active():
		return false
	if not is_instance_valid(s.guard) or s.pose_t < s.pose_len or w.is_dashing() or LxCinematic.on():
		return false
	for foe: Object in w.world_get_enemies(w._world_ctx):
		var b := foe as LxBroodBrain
		if is_instance_valid(b) and b.kind == source and b.state == S.COMMIT and b.hit_done \
				and b.pos.is_equal_approx(from_pos) and w.is_entity_alive(b):
			s.guard._catch(b)
			return true
	return false


func _catch(b: LxBroodBrain) -> void:
	attacker = b
	kit.move = M.PARRY_SNAP
	kit.move_t = 0.0
	kit.t = 0.0
	kit.stats.parries += 1
	Lx.state.story_flags[LEARNED] = true
	# Face the blow on contact only. Attacking and throwing always use manual aim.
	var normal := host.global_position.direction_to(b.pos)
	if not normal.is_zero_approx():
		kit.dir = normal
	host.facing = kit.dir
	var at := host.global_position + Vector2(0, -9) + kit.dir * 9.0
	var reduced := LxHudFx.flash_reduced()
	kit.add_fx("deflect", at, kit.dir, 0.23)
	kit.add_fx("dust", host.global_position, -kit.dir, 0.22)
	host.trigger_hitstop(0.04 if reduced else 0.078)
	host.trigger_shake(0.16)
	Lx.camera.add_kick(-kit.dir, 2.0)
	Lx.input.rumble(0.22, 0.44, 0.105)
	host.emit_sfx("shield_clang", at, true)
	host.emit_sfx("perfect_counter", at, true)
	host.queue_redraw()
	queue_redraw()


func _riposte() -> void:
	# The Husk's drop ends inside the callback's calling step. Hitting it there
	# would overwrite the guard break with RECOVER (even a killing hit). Resolve
	# once on the first resumed sim step, before either combatant can move.
	if not host.is_entity_alive(attacker) or attacker.is_queued_for_deletion():
		return
	var hit := LxHit.make(LxFistsHit.SRC_HEAVY, 0.55, kit.dir, host.global_position, 1.0, true, false, host, true)
	hit.set_meta(&"lx_chain_parry", true)
	hit.set_meta(&"lx_contact", attacker.pos + Vector2(0,-7) - kit.dir * 4.0)
	var result := host.apply_hit_to_entity(attacker, hit)
	if result == LxEnemyBrain.HitResult.OPENED:
		attacker.knock = kit.dir * 112.0
		kit.stats.counters += 1


func _teach() -> void:
	for foe: Object in host.world_get_enemies(host._world_ctx):
		var b := foe as LxBroodBrain
		if not is_instance_valid(b) or not b.state in [S.TELL, S.COMMIT] or not host.is_entity_alive(b):
			continue
		if b.state == S.COMMIT and b.hit_done:
			continue
		var lead := 0.10 # bell drop
		if b is LxBroodWispBrain:
			lead = _travel(b, LxBroodWispBrain.LANE_HALF, LxBroodWispBrain.LUNGE_LEN, LxBroodWispBrain.LUNGE_SECS)
		elif b is LxBroodMawBrain:
			lead = 0.14 if b.atk == "slam" else _travel(b, LxBroodMawBrain.BITE_HALF + LxBroodMawBrain.JAW,
					LxBroodMawBrain.BITE_LEN, LxBroodMawBrain.BITE_SECS)
		cue = b.state_timer + lead if b.state == S.TELL else lead - b.atk_t
		cue_length = b.last_tell_duration + lead
		return


func _travel(b: LxBroodBrain, pad: float, length: float, seconds: float) -> float:
	var start := b.pos if b.state == S.TELL else b.atk_from
	return seconds * clampf((host.global_position.distance_to(start) - pad) / length, 0.0, 1.0)


func _draw() -> void:
	if not host.is_visible_in_tree() or not LxFists.active() or LxCinematic.on() or kit.pose_t < kit.pose_len:
		return
	# Keep the metal readable above the night wash. A rear cast is already
	# behind the body on Wick's own layer. Only lift the part clear of him.
	draw_set_transform(host.global_position.round())
	LxFistsChain.wake(self, kit, path, tint)
	var steel := path
	if behind:
		steel = []
		for i: int in range(path.size() - 1, -1, -1):
			if Rect2(-10, -24, 21, 25).has_point(path[i]):
				break
			steel.push_front(path[i])
	var closed := kit.move == M.YANK and kit.phase == P.WIND
	var hot := (kit.move in [M.PARRY, M.PARRY_SNAP] and kit.phase == P.ACTIVE) or LxFistsDraw.struck(kit)
	if steel.size() >= 2:
		LxChainLinks.draw(self, steel, not closed, Color(tint, tint.a * (0.82 if not hot else 1.0)), hot)
	LxFistsDraw.marks(self, host, kit)
	draw_set_transform(Vector2.ZERO)
	if cue >= 0.0 and kit.move != M.PARRY:
		# A pressed key and an incoming barb meeting a gold chain shield, in
		# lockstep with the first tell. Disappears permanently on a real catch.
		var p := host.global_position.round() + Vector2(0, -33)
		if host.get_global_transform_with_canvas().origin.y < 45.0 * LxView.layer_k:
			p.y += 47.0
		var now := cue <= WINDOW - 0.025
		var glyph := LxStrings.sanitize(Lx.input.get_glyph(ACTION), 5)
		LxCueFx.keycap(self, p + Vector2(-8, 1 if now else 0), glyph, now, 1.0)
		var x := roundf(7.0 * clampf((cue - WINDOW) / maxf(0.1, cue_length - WINDOW), 0.0, 1.0))
		shield(self, p + Vector2(-1, -4), now, false)
		for i: int in range(-2, 3):
			draw_rect(Rect2(p + Vector2(10 + x + absi(i), i), Vector2(2, 1)), PAL["cream"] if now else PAL["rose"])
	for f: Dictionary in kit.fx:
		if f.k == "deflect":
			_deflect(f.p, f.d, float(f.t) / float(f.life))


func _deflect(at: Vector2, d: Vector2, u: float) -> void:
	var soft := LxHudFx.flash_reduced()
	var n := d.orthogonal()
	var reach := (6.0 if soft else 11.0) * (0.6 + u)
	for side: int in [-1, 1]:
		for i: int in range(1, roundi(reach) + 1):
			var p := at + n * i * side + d * (u * 9.0 - pow(i / reach, 2.0) * 4.0)
			var color: Color = PAL["gold"] if soft or i > reach * 0.6 else PAL["cream"]
			draw_rect(Rect2(p.round(), Vector2(2, 2 if i < reach * 0.6 else 1)), Color(color, 1.0 - u))
		for j: int in (1 if soft else 3):
			var q := at + (d + n * side * (0.42 + j * 0.6)).normalized() * (4 + sqrt(u) * (16 - 3 * j))
			draw_rect(Rect2(q.round(), Vector2(2, 2)), Color(PAL["apricot"] if j else PAL["gold"], 1.0 - u))


## A chain bent into a shield with a gold fastener, also the tray icon.
static func shield(ci: CanvasItem, at: Vector2, live: bool, dim: bool) -> void:
	var rim: Color = PAL["mauve" if dim else ("gold" if live else "ice")]
	var fill: Color = PAL["night" if dim else ("apricot" if live else "dusk")]
	for y: int in 9:
		var inset := maxi(0, y - 4)
		ci.draw_rect(Rect2(at + Vector2(inset, y), Vector2(11 - inset * 2, 1)), PAL["void"])
		if y != 8:
			ci.draw_rect(Rect2(at + Vector2(1 + inset, y), Vector2(9 - inset * 2, 1)), rim)
		if y > 0 and y < 7:
			ci.draw_rect(Rect2(at + Vector2(2 + inset, y), Vector2(7 - inset * 2, 1)), fill)
	var glint: Color = PAL["dusk" if dim else ("cream" if live else "gold")]
	ci.draw_rect(Rect2(at + Vector2(5, 1), Vector2(1, 5)), glint)
	ci.draw_rect(Rect2(at + Vector2(4, 3), Vector2(3, 1)), glint)
