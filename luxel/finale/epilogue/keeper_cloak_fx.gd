class_name LxKeeperCloakFx
extends Node
## Post-finale runtime for the Keeper's cloak and Bell Isle dawn roaming (FINALE2 EPILOGUE).
## - Keeper's Sight: while wearing the Keeper's cloak (LxHoodCloak.keeper_cloak_active()), hidden moths,
##   ember chests, cracked walls, and unclaimed secrets in view glint with cold blue Keeper eye glints.
## - Deference Notice: ordinary foes notice Wick wearing the Keeper's cloak, glance at him with a brief
##   recognition pause, and let him pass without attacking.
## - Dawn Roam: keeps Bell Isle outdoor rooms warmly bathed in first dawn with gentle sunlit motes and
##   manages the calm `"dawn_roam"` music loop when roaming after the finale.

const GLANCE_META: StringName = &"lx_kcloak_glance"
const GLANCE_S: float = 1.1
const GLANCE_CD_S: float = 9.0
const OVERLAY_LAYER: int = 8  # above darkness (5) and foe_lights (7), below HUD (10)
const DAWN_WASH_LAYER: int = 6

static var current: LxKeeperCloakFx = null

var _world_layer: CanvasLayer = null
var _world_draw: Node2D = null
var _screen_layer: CanvasLayer = null
var _screen_draw: Node2D = null
var _clock: float = 0.0
var _sight_targets: Array[Dictionary] = []
var _glance_marks: Array[Dictionary] = []


static func ensure(host: Node) -> LxKeeperCloakFx:
	if current != null and is_instance_valid(current):
		return current
	var fx := LxKeeperCloakFx.new()
	fx.name = "LxKeeperCloakFx"
	current = fx
	if host != null and is_instance_valid(host):
		host.add_child.call_deferred(fx)
	return fx


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_world_layer = CanvasLayer.new()
	_world_layer.name = "KeeperSightLayer"
	_world_layer.layer = OVERLAY_LAYER
	_world_layer.follow_viewport_enabled = true
	add_child(_world_layer)

	_world_draw = _WorldOverlay.new()
	_world_draw.set("owner_fx", self)
	_world_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_layer.add_child(_world_draw)

	_screen_layer = CanvasLayer.new()
	_screen_layer.name = "DawnAtmosphereLayer"
	_screen_layer.layer = DAWN_WASH_LAYER
	add_child(_screen_layer)

	_screen_draw = _ScreenOverlay.new()
	_screen_draw.set("owner_fx", self)
	_screen_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen_layer.add_child(_screen_draw)


func _exit_tree() -> void:
	if current == self:
		current = null


func _process(dt: float) -> void:
	if not LxFinale.enabled():
		_world_draw.visible = false
		_screen_draw.visible = false
		return
	_clock += dt
	var in_play: bool = Lx.root != null and int(Lx.root.get("flow")) == LxMain.Flow.PLAY
	var cine: bool = LxCinematic.on() or LxEpilogue.running()
	var cloak_on: bool = in_play and not cine and LxHoodCloak.keeper_cloak_active()
	var dawn_on: bool = in_play and not cine and LxFinale.flag(LxFinale.FLAG_DONE) and _is_bell_isle_outdoor()

	_sight_targets.clear()
	_glance_marks.clear()
	if cloak_on:
		_sight_targets = collect_sight_targets(Lx.world)
		_collect_glance_marks(Lx.world)

	_world_draw.visible = cloak_on and (not _sight_targets.is_empty() or not _glance_marks.is_empty())
	if _world_draw.visible:
		_world_draw.queue_redraw()

	_screen_draw.visible = dawn_on
	if _screen_draw.visible:
		LxView.centre_layer(_screen_layer)
		_screen_draw.queue_redraw()


func _is_bell_isle_outdoor() -> bool:
	if Lx.state == null or Lx.state.island_id != 1:
		return false
	if Lx.world == null or not is_instance_valid(Lx.world):
		return false
	return not bool(Lx.world.get("is_dungeon"))


## Enemy deference hook called from LxEnemyBrain.tick(dt) when LxHoodCloak.keeper_cloak_active().
## Enemies notice Wick wearing the Keeper's cloak, glance toward him calmly, and let him pass without attacking.
static func watch_foe(b: LxEnemyBrain, dt: float) -> void:
	if b == null or not is_instance_valid(b) or b.state == LxEnemyBrain.State.DEAD:
		return
	if b.is_boss or b.kind == "curfew_keeper":
		return
	if not LxHoodCloak.keeper_cloak_active():
		return
	# Abort any aggressive state cleanly so putting the cloak on disengages foes peacefully.
	if b.state in [LxEnemyBrain.State.NOTICE, LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN, LxEnemyBrain.State.TELL]:
		b._release_token()
		b.state = LxEnemyBrain.State.ROUTINE
		b.state_timer = 0.0
		b.alert_t = 0.0
	var st: Dictionary = b.get_meta(GLANCE_META, {"t": 0.0, "cd": 0.0}) as Dictionary
	var t_left: float = maxf(0.0, float(st.get("t", 0.0)) - dt)
	var cd_left: float = maxf(0.0, float(st.get("cd", 0.0)) - dt)

	var wp: Vector2 = Vector2(99999.0, 99999.0)
	if Lx.player is Node2D and is_instance_valid(Lx.player):
		wp = (Lx.player as Node2D).global_position
	var dist: float = b.pos.distance_to(wp)
	var nr: float = maxf(48.0, b.notice_radius)
	if dist <= nr and t_left <= 0.0 and cd_left <= 0.0:
		t_left = GLANCE_S
		cd_left = GLANCE_CD_S
	if t_left > 0.0 and dist <= nr * 1.35:
		var ang: float = (wp - b.pos).angle()
		b.facing = wrapf(b.facing + clampf(angle_difference(b.facing, ang), -7.0 * dt, 7.0 * dt), -PI, PI)
	b.set_meta(GLANCE_META, {"t": t_left, "cd": cd_left})


## Collects hidden moths, unopened ember/secret chests, cracked walls, and unclaimed secrets in view.
static func collect_sight_targets(region: Node, check_view: bool = true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if region == null or not is_instance_valid(region) or not region.has_method("get_interactables"):
		return out
	var items: Array = region.call("get_interactables") as Array
	for it_v: Variant in items:
		if not (it_v is LxInteractable) or not is_instance_valid(it_v):
			continue
		var it: LxInteractable = it_v as LxInteractable
		var tag: String = _classify_secret(it)
		if tag.is_empty():
			continue
		var p: Vector2 = it.global_position if it.is_inside_tree() else it.pos
		if check_view and Lx.camera != null and is_instance_valid(Lx.camera):
			if not Lx.camera.is_on_screen(p, 20.0):
				continue
		out.append({"id": it.id, "kind": tag, "pos": p})
	return out


static func _classify_secret(it: LxInteractable) -> String:
	if it.kind == "moth":
		if it is LxMoth and not (it as LxMoth).caught and it.active:
			return "moth"
		return ""
	if it.kind == "ow_hide_moth":
		if not bool(it.get("found")) and it.active:
			return "hide_moth"
		return ""
	if it.kind == "chest":
		if it is LxChest and not (it as LxChest).opened:
			var rk: String = (it as LxChest).reward_kind
			if rk in ["ember_piece", "half_lantern"] or not str(it.props.get("secret_id", "")).is_empty():
				return "ember_chest"
			return "chest"
		return ""
	if it.kind == "cracked_wall":
		if it.active and it.visible and not bool(it.get("broken")):
			return "secret_wall"
		return ""
	if not str(it.props.get("secret_id", "")).is_empty() and it.active:
		if bool(it.get("opened")) or bool(it.get("claimed")) or bool(it.get("caught")):
			return ""
		return "secret"
	return ""


func _collect_glance_marks(region: Node) -> void:
	if region == null or not is_instance_valid(region) or not region.has_method("get_enemies"):
		return
	for e_v: Variant in (region.call("get_enemies") as Array):
		if not (e_v is LxEnemyBrain) or not is_instance_valid(e_v):
			continue
		var e: LxEnemyBrain = e_v as LxEnemyBrain
		if e.state == LxEnemyBrain.State.DEAD or not e.has_meta(GLANCE_META):
			continue
		var st: Dictionary = e.get_meta(GLANCE_META) as Dictionary
		var t_left: float = float(st.get("t", 0.0))
		if t_left > 0.0:
			_glance_marks.append({"pos": e.pos + Vector2(0.0, -30.0), "u": t_left / GLANCE_S})


func draw_world_overlay(ci: CanvasItem) -> void:
	var reduced: bool = LxHudFx.flash_reduced()
	# Keeper's Sight (EPIFIX): over every hidden moth, unopened ember chest and secret in view, the Keeper's cold eye
	# opens: a 9x5 lidded eye with a void rim (reads on grass and paving), an ice iris, a deep slit, and a blink.
	for i: int in _sight_targets.size():
		var tgt: Dictionary = _sight_targets[i]
		var p: Vector2 = ((tgt["pos"] as Vector2) + Vector2(0.0, -16.0)).round()
		p.y += 0.0 if reduced else roundf(sin(_clock * 1.6 + float(i)) * 1.0)
		var phase: float = fposmod(_clock * 0.9 + float(i) * 0.37, 3.2)
		var shut: bool = not reduced and phase > 3.0 # a blink every 3.2 s
		_draw_eye(ci, p, shut)
		if not reduced and phase < 0.5:
			var r: float = 6.0 + phase * 18.0
			LxEpilogueDraw._ring(ci, p.x, p.y, r, r * 0.55, Color(LxPalette.color("sky"), (0.5 - phase) * 1.2), 1.0)
	# Deference: a foe that has noticed the cloaked Wick shows the same cold eye over its head, then lowers it
	for gm: Dictionary in _glance_marks:
		var u: float = clampf(float(gm["u"]), 0.0, 1.0)
		var q: Vector2 = (gm["pos"] as Vector2).round() - Vector2(0.0, roundf((1.0 - u) * 3.0))
		_draw_eye(ci, q, u < 0.18)


## A 9x5 cold eye on the pixel grid: void rim, sky white, ice iris, deep slit. `shut` = the lid line only.
static func _draw_eye(ci: CanvasItem, p: Vector2, shut: bool) -> void:
	var c_void: Color = LxPalette.color("void")
	if shut:
		ci.draw_rect(Rect2(p + Vector2(-5.0, -1.0), Vector2(11.0, 3.0)), c_void)
		ci.draw_rect(Rect2(p + Vector2(-4.0, 0.0), Vector2(9.0, 1.0)), LxPalette.color("blue"))
		return
	for row: Array in [[-3, 3], [-2, 5], [-1, 6], [0, 6], [1, 5], [2, 3]]:
		var y: float = float(row[0])
		var hw: float = float(row[1])
		ci.draw_rect(Rect2(p.x - hw, p.y + y, hw * 2.0 + 1.0, 1.0), c_void)
	for row: Array in [[-2, 2], [-1, 4], [0, 4], [1, 2]]:
		ci.draw_rect(Rect2(p.x - float(row[1]), p.y + float(row[0]), float(row[1]) * 2.0 + 1.0, 1.0), LxPalette.color("sky"))
	ci.draw_rect(Rect2(p + Vector2(-1.0, -2.0), Vector2(3.0, 4.0)), LxPalette.color("ice"))
	ci.draw_rect(Rect2(p + Vector2(0.0, -2.0), Vector2(1.0, 4.0)), LxPalette.color("deep"))
	ci.draw_rect(Rect2(p + Vector2(-4.0, -2.0), Vector2(1.0, 1.0)), LxPalette.color("ice")) # the wet glint


## The first dawn over Bell Isle: a warm gold sky edge, two slanting sun bands and drifting motes. `k` 1 = the landing,
## about 0.4 = roaming afterwards. Screen space; alpha washes only (the art keeps its palette underneath).
static func draw_dawn_grade(ci: CanvasItem, sr: Rect2, k: float, clock: float, reduced: bool) -> void:
	if k <= 0.01:
		return
	ci.draw_rect(sr, Color(LxPalette.color("apricot"), 0.10 * k))
	ci.draw_rect(Rect2(sr.position.x, sr.position.y, sr.size.x, 26.0), Color(LxPalette.color("gold"), 0.16 * k))
	ci.draw_rect(Rect2(sr.position.x, sr.position.y, sr.size.x, 9.0), Color(LxPalette.color("cream"), 0.12 * k))
	for b: int in 2: # sun bands slanting down from the east
		var x0: float = sr.position.x + sr.size.x * (0.55 + 0.25 * float(b))
		var poly := PackedVector2Array([Vector2(x0, sr.position.y), Vector2(x0 + 22.0, sr.position.y),
			Vector2(x0 - 70.0, sr.end.y), Vector2(x0 - 104.0, sr.end.y)])
		ci.draw_colored_polygon(poly, Color(LxPalette.color("gold"), 0.07 * k))
	if reduced:
		return
	for i: int in 16:
		var mx: float = sr.position.x + fposmod(LxEpilogueDraw._h(i + 17) * sr.size.x + clock * (3.5 + float(i % 3)), sr.size.x)
		var my: float = sr.position.y + fposmod(LxEpilogueDraw._h(i + 53) * sr.size.y - clock * (2.5 + float(i % 2)), sr.size.y)
		ci.draw_rect(Rect2(roundf(mx), roundf(my), 1.0, 1.0), Color(LxPalette.color("cream" if i % 2 == 0 else "gold"), (0.3 + 0.25 * sin(clock * 1.8 + float(i))) * k))


func draw_screen_overlay(ci: CanvasItem) -> void:
	draw_dawn_grade(ci, LxView.screen_rect(ci), 0.4, _clock, LxHudFx.flash_reduced())


class _WorldOverlay extends Node2D:
	var owner_fx: Object = null
	func _draw() -> void:
		if owner_fx != null:
			owner_fx.call("draw_world_overlay", self)


class _ScreenOverlay extends Node2D:
	var owner_fx: Object = null
	func _draw() -> void:
		if owner_fx != null:
			owner_fx.call("draw_screen_overlay", self)
