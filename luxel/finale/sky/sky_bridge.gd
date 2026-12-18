class_name LxSkyBridge
extends Node
## The region loader is reused, even on Continue. Only start from a *loaded* save here.
## A live lantern pickup belongs to HOLLOW until its last frame, after FLAG_FOUND.
const ROOM := "hollow_r5"
const START := Vector2(240, 240)
var jump := ""
var delay := 3
var resume := false


func _ready() -> void:
	jump = LxFinale.jump_to()
	if jump not in ["brood", "fusion", "hurts", "escape", "sky", "flight", "clash", "cost", "home"]:
		jump = ""
	Lx.events.region_entered.connect(_on_room)
	set_physics_process(not jump.is_empty())


func _on_room(island: int, room: String) -> void:
	if LxSkyFinale.running():
		LxSkyFinale.current.finish()
	resume = island == 1 and room == ROOM and LxFinale.flag(LxFinale.FLAG_FOUND) and not LxFinale.flag(LxFinale.FLAG_DONE)
	delay = 3
	set_physics_process(resume or not jump.is_empty())


func _physics_process(_dt: float) -> void:
	if delay > 0:
		delay -= 1
		return
	var main := Lx.root as LxMain
	var w := Lx.player as LxWick
	if not is_instance_valid(main) or not is_instance_valid(w):
		return
	if not jump.is_empty() and main.flow == LxMain.Flow.TITLE:
		# finale_at isn't a LxDebugArgs flag. Isolate saves BEFORE start_new_game writes one.
		Lx.save.debug_mode = true
		main.start_new_game(1, false)
	if main.flow != LxMain.Flow.PLAY:
		return
	if not jump.is_empty() and Lx.state.region_id != ROOM:
		Lx.save.debug_mode = true
		for flag: String in ["lantern_picked_up", "firefly_joined", "fin_hollow_r5", LxFinale.FLAG_LOST, LxFinale.FLAG_FOUND]:
			Lx.state.story_flags[flag] = true
		for mv: String in ["bolt", "dash", "throw"]:
			Lx.state.unlock_move(mv)
		w.sync_unlocks_from_state()
		if not main.load_island_region(1, ROOM, START):
			push_error("SKYFALL jump could not load " + ROOM)
			set_physics_process(false)
		return
	set_physics_process(false)
	if not resume or LxSkyFinale.running():
		return
	# A Continue restarts the current phase, without reprising the whole Hollow.
	var stage := jump
	jump = ""
	if stage.is_empty():
		stage = "sky" if LxFinale.flag(LxFinale.FLAG_SKY) else ("hurts" if LxFinale.flag(LxFinale.FLAG_FUSED) else "")
	w.reset_for_room(START)
	w.lantern.visible = true
	Lx.state.hearts = float(Lx.state.max_hearts)
	w._local_hearts = Lx.state.hearts
	LxSkyFinale.begin(Lx.world, w, stage)
