class_name LxEscapeJump
extends Node
## Jump helper for `-- finale=1 finale_at=escape`.
## Loads 1:hollow_r5 as a player arrives at the end of the super-lantern ground fight
## (FLAG_LOST + FLAG_FOUND + FLAG_FUSED, LxSkyFinale + LxSkyKeeper + LxSuperLantern active),
## then launches LxEscape.play(...) and hands off into SKY2's sky fight.

const ROOM: String = "hollow_r5"
const START: Vector2 = Vector2(240.0, 238.0)

var _delay: int = 3
var _armed: bool = false
var _launched: bool = false


static func install(owner: Node) -> LxEscapeJump:
	if not LxFinale.enabled() or LxFinale.jump_to() != "escape":
		return null
	var node := LxEscapeJump.new()
	node.name = "LxEscapeJump"
	owner.add_child(node)
	return node


func _ready() -> void:
	_armed = LxFinale.enabled() and LxFinale.jump_to() == "escape"
	set_physics_process(_armed)


func _physics_process(_dt: float) -> void:
	if not _armed or _launched:
		set_physics_process(false)
		return
	if _delay > 0:
		_delay -= 1
		return
	var main := Lx.root as LxMain
	var w := Lx.player as LxWick
	if not is_instance_valid(main) or not is_instance_valid(w):
		return
	if main.flow == LxMain.Flow.TITLE:
		Lx.save.debug_mode = true
		main.start_new_game(1, false)
		return
	if main.flow != LxMain.Flow.PLAY:
		return
	if Lx.state.region_id != ROOM:
		Lx.save.debug_mode = true
		for flag: String in ["lantern_picked_up", "firefly_joined", "fin_hollow_r5", LxFinale.FLAG_LOST, LxFinale.FLAG_FOUND, LxFinale.FLAG_FUSED]:
			Lx.state.story_flags[flag] = true
		for mv: String in ["bolt", "dash", "throw"]:
			Lx.state.unlock_move(mv)
		w.sync_unlocks_from_state()
		if not main.load_island_region(1, ROOM, START):
			push_error("ESCAPE jump could not load " + ROOM)
			set_physics_process(false)
		return
	_launched = true
	set_physics_process(false)
	launch_now(Lx.world, w)


## Direct entry point for tests or SKY2's `-- finale_at=escape` case once 1:hollow_r5 is loaded.
static func launch_now(region_root: Node, w: LxWick) -> LxEscape:
	if region_root == null or w == null:
		return null
	w.reset_for_room(START)
	if w.lantern != null:
		w.lantern.visible = true
	Lx.state.hearts = float(Lx.state.max_hearts)
	w._local_hearts = Lx.state.hearts
	var sky: LxSkyFinale = LxSkyFinale.begin(region_root, w, "hurts")
	var k: Node = sky.keeper if (sky != null and is_instance_valid(sky)) else null
	var on_done := func() -> void:
		if sky != null and is_instance_valid(sky) and sky.has_method("_enter_sky_now"):
			sky.call("_enter_sky_now")
	return LxEscape.play(region_root, w, k, on_done)
