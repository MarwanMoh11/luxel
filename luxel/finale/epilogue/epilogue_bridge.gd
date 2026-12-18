class_name LxEpilogueBridge
extends Node
## Handles `-- finale=1 finale_at=home` (and `home_plaza`) jumps plus post-finale continue-save restoration
## on Bell Isle at dawn (without the hunt or Keeper posts returning). Installed by LxDemo only when LxFinale.enabled().

var _jump: String = ""
var _delay: int = 3
var _started_jump: bool = false
var _last_flow: int = -1


## Flags a player holds after a real finished run (EPIFIX): the dawn save must not show start-of-game teaching (the
## fallen-lantern cue, Pip's plaza scene, the SHIFT keycap, the throw/zip/bait lessons). Set by apply_dawn_state.
const FINISHED_RUN_FLAGS: Array[String] = [
	"lantern_picked_up", "firefly_joined", "isl1_arrived", "tut_moved", "tut_shot_fired", "tut_first_lamp_lit",
	"tut_plaza_frog_awake", "tut_plaza_warden_dead", "tut_dash_done", "tut_dash_used", "tut_dash_crossed",
	"tut_throw_done", "tut_bait_done", "tut_zip_done", "tut_snatcher_killed", "tut_snatcher_recovered",
	"tut_river_crossed", "hud_throw_taught", "seal_broken_1", "throw_combat_hint_shown", "pip_demo_rescue_started",
	"pip_demo_grabbed", "pip_demo_frog_down", "pip_demo_rescued", "manor_cleared", "manor_clapper",
	LxDemo.FLAG_DONE, LxDemo.FLAG_HOME, LxDemo.FLAG_DOOR_SEEN, LxDemo.FLAG_ARCH_CAVED, LxDemo.FLAG_ARCH_CLEARED,
	LxDemoHunt.FLAG_BELL_SEEN, LxDemoHunt.FLAG_DONE, LxHoodCloak.FLAG_HOOD, LxFinale.FLAG_LOST, LxFinale.FLAG_FOUND,
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_jump = LxFinale.jump_to()
	if _jump not in ["home", "home_plaza"]:
		_jump = ""
	if Lx.events != null and not Lx.events.region_entered.is_connected(_on_region_entered):
		Lx.events.region_entered.connect(_on_region_entered)
	LxKeeperCloakFx.ensure(get_tree().root)


func _exit_tree() -> void:
	if Lx.events != null and Lx.events.region_entered.is_connected(_on_region_entered):
		Lx.events.region_entered.disconnect(_on_region_entered)


func _on_region_entered(island_id: int, region_id: String) -> void:
	if not LxFinale.enabled() or Lx.state == null:
		return
	if not LxFinale.flag(LxFinale.FLAG_DONE):
		return
	LxKeeperCloakFx.ensure(get_tree().root)
	# Continuing a finished finale save saved inside the Hollow: put Wick back home on Bell Isle at dawn.
	if island_id == 1 and region_id.begins_with("hollow_") and not LxEpilogue.running():
		_redirect_to_plaza.call_deferred()
		return
	LxEpilogue.apply_dawn_state()
	if island_id == 1 and region_id == "overworld" and not LxFinale.flag(LxFinale.FLAG_CLOAK) and not LxEpilogue.running():
		LxKeeperCloakPickup.spawn_in_region(Lx.world, LxKeeperCloakPickup.PLAZA_POS)
	_sync_dawn_music()


func _redirect_to_plaza() -> void:
	var main := Lx.root as LxMain
	if main == null or not is_instance_valid(main) or LxEpilogue.running():
		return
	LxEpilogue.apply_dawn_state()
	main.load_island_region(1, "overworld", LxEpilogue.SUNDIAL_POS)


func _physics_process(_dt: float) -> void:
	if not LxFinale.enabled():
		return
	var main := Lx.root as LxMain
	if main == null or not is_instance_valid(main):
		return
	var flow: int = int(main.flow)
	if flow != _last_flow:
		_last_flow = flow
		if flow == LxMain.Flow.TITLE:
			_stop_dawn_music()
		elif flow == LxMain.Flow.PLAY and LxFinale.flag(LxFinale.FLAG_DONE):
			LxKeeperCloakFx.ensure(get_tree().root)
			_on_region_entered(Lx.state.island_id, Lx.state.region_id)

	if _jump.is_empty() or _started_jump:
		return
	if _delay > 0:
		_delay -= 1
		return
	if flow == LxMain.Flow.TITLE:
		Lx.save.debug_mode = true
		main.start_new_game(1, false)
		return
	if flow != LxMain.Flow.PLAY:
		return
	var w := Lx.player as LxWick
	if w == null or not is_instance_valid(w):
		return
	_started_jump = true
	_run_debug_jump(main, w)


func _run_debug_jump(main: LxMain, w: LxWick) -> void:
	Lx.save.debug_mode = true
	if Lx.state != null:
		for f: String in FINISHED_RUN_FLAGS:
			Lx.state.story_flags[f] = true
		Lx.state.story_flags[LxFinale.FLAG_FUSED] = false
		Lx.state.story_flags[LxFinale.FLAG_CLOAK] = false
		Lx.state.story_flags[LxFinale.FLAG_CLOAK_ON] = false
		for mv: String in ["bolt", "dash", "throw"]:
			Lx.state.unlocked_moves[mv] = true
		w.sync_unlocks_from_state()
		Lx.state.hearts = float(Lx.state.max_hearts)
		w._local_hearts = Lx.state.hearts
	if _jump == "home_plaza":
		LxEpilogue.apply_dawn_state()
		if Lx.state.region_id != "overworld":
			main.load_island_region(1, "overworld", LxEpilogue.SUNDIAL_POS)
		var lw := Lx.player as LxWick
		if lw != null:
			lw.reset_for_room(LxEpilogue.SUNDIAL_POS)
			lw.facing = Vector2.DOWN
		LxKeeperCloakPickup.spawn_in_region(Lx.world, LxKeeperCloakPickup.PLAZA_POS)
		_sync_dawn_music()
		return
	# `-- finale_at=home`: full Beat 11 Afterimage -> Beat 12a The way home -> Sundial Plaza arrival!
	LxEpilogue.play(Lx.world, w)


func _sync_dawn_music() -> void:
	if LxEpilogue.running() or Lx.root == null or int(Lx.root.get("flow")) != LxMain.Flow.PLAY:
		return
	if Lx.state == null or Lx.state.island_id != 1:
		return
	var m := LxFinaleMusic.ensure(self)
	if m != null and m.current_cue() not in ["afterimage", "home", "dawn_roam"]:
		m.play("dawn_roam", 0.5)


func _stop_dawn_music() -> void:
	var m := LxFinaleMusic.ensure(self)
	if m != null and m.is_active() and m.current_cue() in ["afterimage", "home", "dawn_roam"]:
		m.stop(0.45)


## Marks the finale complete & Bell Isle bathed in first dawn (also used on continued saves).
static func apply_dawn_state() -> void:
	if Lx.state == null:
		return
	Lx.state.story_flags[LxFinale.FLAG_DONE] = true
	Lx.state.story_flags[LxDemoHunt.FLAG_DONE] = true
	Lx.state.story_flags[LxFinale.FLAG_SKY] = false
	Lx.state.story_flags[LxFinale.FLAG_FUSED] = false
	Lx.state.story_flags[LxFinale.FLAG_FOUND] = true
	for f: String in LxEpilogueBridge.FINISHED_RUN_FLAGS:
		Lx.state.story_flags[f] = true
	if not Lx.state.relit_islands.has(1):
		Lx.state.relit_islands.append(1)
	for sk: String in ["bell_arch_seal", "1:overworld:door_ward_barrier", "1:overworld:bridge_of_light_1"]:
		if not Lx.state.broken_seals.has(sk): # opened in a finished run: never a seal shatter (scorch) replayed at dawn
			Lx.state.broken_seals.append(sk)
		if sk.begins_with("1:") and not Lx.state.opened_doors.has(sk):
			Lx.state.opened_doors.append(sk)
	for bid: String in ["beacon_orchard", "beacon_observatory", "beacon_bridge"]:
		if not Lx.state.lit_beacons.has(bid):
			Lx.state.lit_beacons.append(bid)
	if Lx.vars != null and str(Lx.vars.get_var("island:1", "bell_hour", "evening")) == "midnight":
		Lx.vars.set_var("island:1", "bell_hour", "evening")
	if not Lx.state.lit_waystones.has("ws_plaza"):
		Lx.state.lit_waystones.append("ws_plaza")
	Lx.state.last_waystone_island = 1
	Lx.state.last_waystone_id = "ws_plaza"
