class_name LxSkyFinale
extends Node
## FINALE, SKYFALL (round 1, notes/FINALE_SKYFALL.md) re-sequenced by SKY2 (round 2, notes/FINALE2_SKY.md): the climax
## after Wick picks the lantern up again in the Hollow's last room. HOLLOW calls begin(region_root, wick) once. Stages:
##   return    letterboxed: the Curfew Keeper climbs back up out of the tar (his `climb` anim) - SCORE "hopeless"
##   brood     letterboxed: he rings his bell; the brood walk in to Wick's flanks (sky_flow.gd; no tethers)
##   hopeless  he can't be hurt (he drinks the bolts); with the brood he presses Wick to his last heart, never past it
##   fusion    Pip goes into the lantern (FUSION's LxPipFusion); its burst scatters the brood; super lantern
##   hurts     a short fight where he finally hurts (LxSkyKeeper over his sheet) - SCORE "battle"
##   escape    ESCAPE's LxEscape: the second bite, up the shaft, out into the night, the cough, the first wingbeat
##   sky       the fight in flight above Bell Isle; his bell calls a Thornwing and a Toll Jelly - "first_flight"
##   maw       letterboxed: his face cracks and opens slowly into the great maw - SCORE "clash"
##   clash     hold fire to push the light back down his throat
##   win       he ruptures; the lights he ate fly home; his cloak is left hanging
##   release   FUSION's LxPipFusion.release (Pip tumbles out hurt) - "cost"
##   epilogue  EPILOGUE's LxEpilogue (until it lands: round 1's dawn, stinger and card)
## Wick is never killed before the fusion. After it a death costs only the stretch: a short fade, full hearts, the
## stretch again. Only with LxFinale.enabled(): nothing here runs with the switch off.

const Scenes := preload("res://luxel/finale/sky/sky_scenes.gd")
const Backdrop := preload("res://luxel/finale/sky/sky_backdrop.gd")
const Clash := preload("res://luxel/finale/sky/sky_clash.gd")
const Flow := preload("res://luxel/finale/sky/sky_flow.gd")
const KDraw := preload("res://luxel/finale/sky/sky_keeper_draw.gd")

const KEEPER_ID: String = "fin_sky_keeper"
const ReturnKeeper := preload("res://luxel/finale/sky/sky_return.gd")
const Cover := preload("res://luxel/finale/sky/sky_keeper_cover.gd") # FINALE3: he is never see-through
const HOPELESS_MIN: float = 22.0   # at least this long before Pip can't watch any more
const HOPELESS_MAX: float = 26.0   # ...and never longer, whatever Wick's hearts
const LAST_HEART_BEAT: float = 1.4 # after the hit that leaves him on his last heart
const RETRY_FADE: float = 0.55

static var current: LxSkyFinale = null

var stage: String = ""
var t: float = 0.0                 # time in the stage
var total_t: float = 0.0
var region: Node = null
var floor_rect: Rect2 = Rect2()
var climb_at: Vector2 = Vector2.ZERO
var wick_start: Vector2 = Vector2.ZERO
var old_keeper: ReturnKeeper
var keeper: LxSkyKeeper = null
var stage_log: Array[String] = []  # every stage entered, in order (finale_sky_check)
var deaths: int = 0
var old_fair: Array = []
var music: LxFinaleMusic
var kit: LxSuperLantern
var _finished := false
var ground: Node2D
var floored: int = 0               # hits that would have killed Wick before the fusion
var last_heart_t: float = -1.0
var skipped_to: String = ""
var fade: float = 0.0              # the retry fade (0..1, screen black)
var _retry_t: float = -1.0
var _overlay_layer: CanvasLayer = null
var overlay: Node2D = null         # world-space, above the night: tells, cracks, chunks in front
var screen: Node2D = null          # screen-space: flashes, fades, the stinger
var back: Backdrop            # world-space, under everything: the sky (sky stage on)
var sd: Dictionary = {}            # the running set piece's state (sky_scenes.gd)
var clash: Clash
var sky_on: bool = false
var hidden_nodes: Array[CanvasItem] = []
var pulses: Array[Dictionary] = [] # his bell's rings (sky_flow.gd)
var adds: Array[LxEnemyBrain] = [] # what his bell called: brood, Thornwings, Toll Jellies
var add_t: float = 0.0
var add_serial: int = 0
var sky_summons: int = 0
var handed_off: bool = false       # LxEpilogue owns the screen now: leave the letterbox, camera and score alone


static func running() -> bool:
	return current != null and is_instance_valid(current) and current.is_inside_tree() and not current._finished


## HOLLOW's call once the lantern is back in Wick's hand. `from` = a jump: "", "fusion" or "sky".
static func begin(region_root: Node, wick: LxWick, from: String = "") -> LxSkyFinale:
	if running():
		return current
	if not LxFinale.enabled() or region_root == null or wick == null:
		return null
	var c := LxSkyFinale.new()
	c.name = "SkyFinale"
	c.region = region_root
	c.skipped_to = from
	current = c
	region_root.add_child(c)
	return c


## Installed by the demo only when the switch is on.
static func install_jump(owner: Node) -> void:
	if LxFinale.enabled():
		owner.add_child(LxSkyBridge.new())


## Adds a brain built here (a hurled chunk, the new Keeper) to the room like spawn_enemy does.
static func add_brain(world: Node, b: LxEnemyBrain) -> void:
	var root: Node = world.get("_enemies_root") as Node if world != null else null
	if root == null:
		root = world
	root.add_child(b)
	b.position = b.pos.round()
	var list: Variant = world.get("_enemies") if world != null else null
	if list is Array:
		(list as Array).append(b)
		if world.has_method("_on_enemy_tree_exiting"):
			b.tree_exiting.connect(Callable(world, "_on_enemy_tree_exiting").bind(b), Object.CONNECT_ONE_SHOT)


func wick() -> LxWick:
	return Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null
	_cleanup()


func finish() -> void:
	_cleanup()
	queue_free()


func _cleanup() -> void:
	if _finished:
		return
	_finished = true
	if is_instance_valid(music) and not handed_off:
		music.stop(0.0)
	if Lx.events != null and Lx.events.player_damaged.is_connected(_on_damaged):
		Lx.events.player_damaged.disconnect(_on_damaged)
	if stage == "fusion" or stage == "release":
		LxPipFusion.abort()
		if wick() != null:
			LxFusionPipHide.restore_for(wick())
	if stage == "escape" and LxEscape.running():
		LxEscape.abort()
	if is_instance_valid(kit):
		LxSuperLantern.disable(wick())
	Flow.clear_adds(self)
	if wick() != null:
		if stage == "clash":
			wick().set_move_locked("dash", false)
		if _retry_t >= 0.0 and is_instance_valid(Lx.input):
			Lx.input.set_cinematic_hold(false)
		if not handed_off:
			wick().remove_meta(&"lx_float")
			wick().remove_meta(&"lx_fly")
	if is_instance_valid(keeper):
		keeper.hold(true)
		keeper.queue_free()
	if is_instance_valid(old_keeper):
		old_keeper.queue_free()
	_show_room(true)
	if is_instance_valid(region):
		region.call("lock_exits", false)
	if is_instance_valid(LxDarknessLayer.active_instance) and is_instance_valid(Lx.root):
		LxDarknessLayer.active_instance.visible = (Lx.root as LxMain).flow != LxMain.Flow.TITLE
	if handed_off:
		return
	if is_instance_valid(Lx.camera):
		Lx.camera.clear_cinematic_focus(0.0)
	LxCinematic.abort()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 10
	music = LxFinaleMusic.ensure(self)
	for e: LxEnemyBrain in (region as LxRegionLoader).get_enemies():
		if e.enemy_id == "maw_hr5":
			e.visible = false
			e.queue_free()
	floor_rect = _find_floor()
	climb_at = _find_climb()
	var w: LxWick = wick()
	wick_start = w.global_position if w != null else floor_rect.get_center() + Vector2(0.0, 50.0)
	if region.has_method("lock_exits"):
		region.call("lock_exits", true)
	if Lx.events != null:
		Lx.events.player_damaged.connect(_on_damaged)
	back = Backdrop.new()
	back.set("fin", self)
	back.z_index = -40
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back.visible = false
	add_child(back)
	ground = Node2D.new()
	ground.z_index = -1
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.draw.connect(_draw_ground)
	add_child(ground)
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 7 # above the night (5) and the dread (6), under the HUD
	_overlay_layer.follow_viewport_enabled = true
	add_child(_overlay_layer)
	overlay = Node2D.new()
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.draw.connect(_draw_overlay)
	_overlay_layer.add_child(overlay)
	var sl := CanvasLayer.new()
	sl.layer = 9
	add_child(sl)
	screen = Node2D.new()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.draw.connect(_draw_screen)
	sl.add_child(screen)
	add_child(Cover.new())
	LxPlaytestLog.note("fin_sky_begin", {"from": skipped_to})
	match skipped_to:
		"brood":
			_spawn_old_keeper(false)
			_go("brood")
		"fusion":
			_spawn_old_keeper(false)
			if w != null:
				Lx.state.hearts = 1.0
				w._local_hearts = 1.0
			_go("fusion")
		"hurts", "escape", "sky", "flight", "clash", "cost", "home":
			_set_fused()
			_swap_keeper(floor_rect.get_center() + Vector2(0.0, -40.0), PI * 0.5)
			if skipped_to in ["hurts", "escape"]:
				_go(skipped_to)
			else:
				_enter_sky_now()
				match skipped_to:
					"clash": _go("maw")
					"cost": _go("release")
					"home": _go("epilogue")
		_:
			_go("return")


func _arena_design() -> Dictionary:
	var design: Dictionary = (region as LxRegionLoader).region_data.get("design", {})
	return design.get("sky", {})


func _find_floor() -> Rect2:
	var a: Array = _arena_design().get("floor", [80, 96, 320, 192])
	return Rect2(a[0], a[1], a[2], a[3])


func _find_climb() -> Vector2:
	var a: Array = _arena_design().get("climb", [240, 180])
	return Vector2(a[0], a[1])


func _go(s: String) -> void:
	stage = s
	t = 0.0
	stage_log.append(s)
	LxPlaytestLog.note("fin_sky_" + s, {"t": snappedf(total_t, 0.1)})
	match s:
		"return": Scenes.start_return(self)
		"brood": Flow.start_brood(self)
		"fusion": _start_fusion()
		"hurts":
			if music.current_cue() != "battle":
				music.play("battle")
			keeper.setup_stage("ground", floor_rect, Flow.GROUND_HP)
			keeper.on_beaten = _on_ground_beaten
			keeper.on_summon = func() -> void: Flow.BroodCall.summon(self, ["brood_wisp", "brood_maw"] if keeper.phase2 else ["brood_wisp", "brood_husk"])
			keeper.can_summon = func() -> bool: return Flow.BroodCall.room_for_more(self)
			keeper.reel(1.4, 1.0) # the super lantern's first blast: he finally staggers
		"escape":
			Flow.clear_adds(self)
			keeper.hold(true)
			keeper.hazards.clear()
			LxEscape.play(region, wick(), keeper, _enter_sky_now)
		"sky":
			add_t = 0.0
			keeper.setup_stage("sky", floor_rect, LxSkyKeeper.SKY_HP)
			keeper.on_beaten = _on_sky_beaten
		"maw": Flow.start_maw(self)
		"clash":
			keeper.hold(true)
			clash = Clash.new()
			clash.start(self)
		"win": Scenes.start_burst(self)
		"release": Flow.start_release(self)
		"epilogue": Flow.start_epilogue(self)
		"burst": Scenes.start_burst(self)
		"dawn": Scenes.start_dawn(self)
		"stinger": Scenes.start_stinger(self)
		"card": _show_card()


func _physics_process(dt: float) -> void:
	if _finished:
		return
	if is_instance_valid(Lx.root) and (Lx.root as LxMain).flow == LxMain.Flow.TITLE:
		finish()
		return
	if not _in_play():
		return
	if sky_on and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.visible = false
	t += dt
	total_t += dt
	var w: LxWick = wick()
	if w == null:
		return
	if _retry_t >= 0.0:
		_tick_retry(dt)
		screen.queue_redraw()
		ground.queue_redraw()
		overlay.queue_redraw()
		return
	Flow.tick_adds(self, dt)
	match stage:
		"return":
			Scenes.tick_return(self, dt)
		"hopeless":
			_tick_hopeless(dt)
		"brood":
			Flow.tick_brood(self, dt)
		"hurts", "sky":
			_hold_in_arena(w)
			_track_duel(w)
		"maw":
			Flow.tick_maw(self, dt)
		"clash":
			clash.tick(self, dt)
		"burst", "win":
			Scenes.tick_burst(self, dt)
		"release":
			Scenes.fly_home(self, dt)
		"dawn":
			Scenes.tick_dawn(self, dt)
		"stinger":
			Scenes.tick_stinger(self, dt)
	ground.queue_redraw()
	overlay.queue_redraw()
	screen.queue_redraw()
	if back.visible:
		back.queue_redraw()


func _in_play() -> bool:
	if Lx.root == null or not is_instance_valid(Lx.root) or Lx.state == null:
		return false
	var f: Variant = Lx.root.get("flow")
	return f is int and int(f) == LxMain.Flow.PLAY and not get_tree().paused


func _spawn_old_keeper(climbing: bool) -> void:
	var b: Rect2 = region.call("get_bounds") as Rect2
	var yard: Array = [b.position.x, b.position.y, b.size.x, b.size.y]
	var w: LxWick = wick()
	var wp: Vector2 = w.global_position if w != null else climb_at + Vector2(0, 60)
	var spec: Dictionary = {"kind": "curfew_keeper", "id": KEEPER_ID, "zone": "finale", "shard_drop": 0,
		"pos": [climb_at.x, climb_at.y], "facing": (wp - climb_at).angle(), "territory": yard, "watch": yard}
	old_keeper = ReturnKeeper.new()
	old_keeper.setup(spec, (region as LxRegionLoader)._director, region)
	old_keeper.phase = 2
	old_keeper.boss_id = LxCurfewKeeperBrain.NAME_KEY
	old_keeper.state = LxEnemyBrain.State.POSITION
	old_keeper.set_meta(&"stage_anim", "climb" if climbing else "guard")
	old_keeper.set_meta(&"stage_anim_t", 0.0)
	add_brain(region, old_keeper)


func _tick_hopeless(dt: float) -> void: Flow.tick_hopeless(self, dt)

## Before the fusion no hit kills Wick: the one that would leaves him on his last heart (the event fires before the
## death check in LxWickCombat). After it a fatal hit starts the stretch again (a fade, full hearts).
func _on_damaged(_amount: float, _from: Vector2, _dir: Vector2, _src: String) -> void:
	var w: LxWick = wick()
	if is_instance_valid(kit) and _amount > 0.0:
		kit.drain_charge(20.0)
	if w == null or Lx.state == null or Lx.state.hearts > 0.0:
		return
	if stage not in ["hurts", "sky", "clash"]:
		floored += 1
		Lx.state.hearts = 1.0
		w._local_hearts = 1.0
		w.mercy_t = maxf(w.mercy_t, 1.2)
		return
	Lx.state.hearts = 0.01 # not dead: the retry fade takes over
	w._local_hearts = 0.01
	w.mercy_t = 99.0
	deaths += 1
	Lx.state.deaths += 1
	Lx.input.set_cinematic_hold(true)
	w.release_fire()
	kit.set_beam_clash_mode(false)
	_retry_t = 0.0
	if keeper != null and is_instance_valid(keeper):
		keeper.hold(true)
	LxPlaytestLog.note("fin_sky_death", {"stage": stage})


func _tick_retry(dt: float) -> void:
	_retry_t += dt
	fade = clampf(_retry_t / RETRY_FADE, 0.0, 1.0) if _retry_t < RETRY_FADE + 0.4 else clampf(1.0 - (_retry_t - RETRY_FADE - 0.4) / RETRY_FADE, 0.0, 1.0)
	if _retry_t >= RETRY_FADE + 0.2 and not has_meta(&"reset_done"):
		set_meta(&"reset_done", true)
		_restart_stretch()
	if _retry_t >= RETRY_FADE * 2.0 + 0.4:
		_retry_t = -1.0
		fade = 0.0
		remove_meta(&"reset_done")
		Lx.input.set_cinematic_hold(false)
		var w: LxWick = wick()
		if w != null:
			w.mercy_t = 1.0


func _restart_stretch() -> void:
	var w: LxWick = wick()
	Lx.state.hearts = float(Lx.state.max_hearts)
	w._local_hearts = Lx.state.hearts
	w.dead = false
	w.global_position = wick_start if not sky_on else floor_rect.get_center() + Vector2(0.0, floor_rect.size.y * 0.24)
	if w.has_method("reset_for_room"):
		w.reset_for_room(w.global_position)
	var kp: Vector2 = floor_rect.get_center() + Vector2(0.0, -floor_rect.size.y * 0.16)
	keeper.pos = kp
	keeper.position = kp.round()
	kit.sim.clear()
	kit.add_charge(100.0)
	w.mercy_t = 1.0
	match stage:
		"hurts": _go("hurts")
		"sky": _go("sky")
		"clash": _go("clash")


func _set_fused() -> void:
	Lx.state.story_flags[LxFinale.FLAG_FUSED] = true
	kit = LxSuperLantern.enable(wick())
	kit.light_pickup_collected.connect(_on_light)


func _on_light(_pos: Vector2, _charge: float) -> void:
	var heal := minf(1.0, float(Lx.state.max_hearts) - Lx.state.hearts)
	if heal > 0.0 and _retry_t < 0.0 and stage in ["hurts", "sky"]:
		Lx.state.hearts += heal
		wick()._local_hearts = Lx.state.hearts
		Lx.events.player_healed.emit(heal)


func _start_fusion() -> void:
	old_fair = old_keeper.stats["fair"]
	old_keeper.freeze()
	wick().bolts.clear()
	music.play("fusion")
	music.to("battle")
	LxPipFusion.play(wick(), _on_fusion_done, _on_fusion_burst)


## FUSION's burst (9.0 s in): the light throws the brood off their feet where they stand.
func _on_fusion_burst() -> void:
	var w: LxWick = wick()
	Flow.scatter_adds(self, w.global_position if w != null else climb_at)


func _on_fusion_done() -> void:
	if stage != "fusion":
		return
	var w: LxWick = wick()
	Lx.state.hearts = float(Lx.state.max_hearts)
	if w != null:
		w._local_hearts = Lx.state.hearts
		w.mercy_t = maxf(w.mercy_t, 1.0)
	_set_fused()
	var at: Vector2 = old_keeper.pos if (old_keeper != null and is_instance_valid(old_keeper)) else climb_at
	var f: float = old_keeper.facing if (old_keeper != null and is_instance_valid(old_keeper)) else PI * 0.5
	_swap_keeper(at, f)
	wick_start = w.global_position if w != null else wick_start
	if w != null:
		var kp: Vector2 = keeper.pos + Vector2(0.0, -30.0)
		for i: int in 3:
			w.spawn_ring(kp, 2.0 + 4.0 * i, 36.0 + 14.0 * i, 0.35 + 0.1 * i, LxPalette.color("lime" if i == 0 else "gold"), 2.0)
		w.emit_sfx("sunflare_burst", w.global_position, false)
	_go("hurts")


## The hunt Keeper's brain goes; LxSkyKeeper takes his place, same spot, same face, same sheet.
func _swap_keeper(at: Vector2, f: float) -> void:
	if old_keeper != null and is_instance_valid(old_keeper):
		old_keeper.visible = false
		old_keeper.queue_free()
	old_keeper = null
	var k := LxSkyKeeper.new()
	k.setup({"kind": "curfew_keeper", "id": KEEPER_ID + "_fin", "pos": [at.x, at.y], "facing": f, "shard_drop": 0, "zone": "finale"}, region.get("_director") as LxAttackDirector, region)
	k.arena = floor_rect
	k.kit = kit
	add_brain(region, k)
	keeper = k


func _on_ground_beaten() -> void:
	# A volley can finish him inside SuperSim's projectile loop. Flush it only after the loop returns.
	_resolve_defeat.call_deferred("hurts", "escape")


func _on_sky_beaten() -> void:
	_resolve_defeat.call_deferred("sky", "maw")


func _resolve_defeat(previous: String, next: String) -> void:
	if _finished or stage != previous or _retry_t >= 0.0:
		return
	kit.sim.clear()
	_go(next)


func _enter_sky_now() -> void:
	sky_on = true
	if not back.visible:
		var sprite := (region as LxRegionLoader)._ground_sprite
		if sprite != null and sprite.texture != null:
			back.take_floor(sprite.texture, floor_rect, 16, 0.45, 1.0)
	_show_room(false)
	back.visible = true
	back.bank_on = true
	back.cells.clear()
	kit.set_sky_mode(true)
	kit.sim.clear()
	if LxDarknessLayer.active_instance != null:
		LxDarknessLayer.active_instance.visible = false
	Lx.state.story_flags[LxFinale.FLAG_SKY] = true
	var w: LxWick = wick()
	if w != null:
		w.set_meta(&"lx_float", true)
		w.mercy_t = 1.0
		w.global_position = floor_rect.get_center() + Vector2(0.0, floor_rect.size.y * 0.24)
	if keeper != null:
		keeper.pos = floor_rect.get_center() + Vector2(0.0, -floor_rect.size.y * 0.16)
		keeper.position = keeper.pos.round()
		w.set_meta(&"lx_fly", true) # WICK's fly / glide rows (notes/FINALE2_WICK.md)
	if music.current_cue() not in ["sky", "first_flight"]:
		music.play("first_flight")
	_go("sky")


func _on_release_done() -> void:
	if stage == "release":
		_go("epilogue")


func _on_epilogue_done() -> void:
	finish()


func _show_room(on: bool) -> void: Flow.show_room(self, on)

func _hold_in_arena(w: LxWick) -> void: Flow.hold_in_arena(self, w)

func _track_duel(w: LxWick) -> void: Flow.track_duel(self, w)

func _show_card() -> void: Flow.show_card(self)

func _draw_ground() -> void:
	Flow.BroodCall.draw_rises(self, ground)
	if keeper != null and is_instance_valid(keeper) and stage in ["hurts", "sky"]:
		KDraw.draw_overlay(ground, keeper)


func _draw_overlay() -> void:
	var w: LxWick = wick()
	if w != null and stage in ["hopeless", "hurts", "sky"]:
		if stage == "hopeless" and old_keeper != null and is_instance_valid(old_keeper):
			Cover.draw_wick_marker(overlay, old_keeper.pos, w.global_position)
		elif keeper != null and is_instance_valid(keeper) and keeper.visible:
			Cover.draw_wick_marker(overlay, keeper.pos, w.global_position, keeper.lift)
	if keeper != null and is_instance_valid(keeper) and stage in ["hurts", "sky"]:
		KDraw.draw_essence(overlay, keeper)
	Scenes.draw_world(self, overlay)
	Flow.draw_pulses(self, overlay)
	Flow.draw_maw(self, overlay)
	if clash != null and stage == "clash":
		clash.draw_world(self, overlay)


func _draw_screen() -> void:
	Scenes.draw_screen(self, screen)
	if fade > 0.0:
		screen.draw_rect(LxView.screen_rect(screen).grow(4.0), Color(LxPalette.color("void"), fade))
