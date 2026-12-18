class_name LxHollow
extends Node
## The Hollow under the Bell (FINALE_HOLLOW; brief docs/fullgame/opengame/BRIEF_FINALE.md): what runs between the
## Curfew Keeper swallowing the lantern and Wick taking it back. Lives under LxDemoHunt only while LxFinale.enabled().
## - begin_pull(keeper, steal) (FINALE2): at the steal's snatch Wick holds on: the pull and the last link
##   (LxHollowPull, LxHollowShaft), then the crawl toward Pip in 1:hollow_r1 (LxHollowCrawl); the hunt ends (never the
##   THANK YOU card). The rooms' fights build in waves (LxHollowWave); the reunite is LxHollowLantern.
## - in the Hollow (1:hollow_r1..r5): no music (the long drone, bells muffled far above, drips, a breath), the lantern
##   node stays hidden until it is found, Pip's light is the one Wick has, the objective line stays quiet; a room's
##   last test stays done (r5's maw); deaths respawn at the room's way in (the room anchor, as every dungeon room).
## - jumps: `-- finale_at=hollow1..hollow5 | lantern | fall` (debug save), each set up as a player would arrive.

const ROOMS: Array[String] = ["hollow_r1", "hollow_r2", "hollow_r3", "hollow_r4", "hollow_r5"]
const LAST_ROOM: String = "hollow_r5"
const MUSIC_PATH: String = "res://luxel/finale/music/finale_music.gd"
const FLAG_FALL_SEEN: String = "fin_fall_seen"
const FLAG_MAW_DOWN: String = "fin_hollow_r5"
const MAW_ID: String = "maw_hr5"
## The far sounds of the Hollow: [sfx id, weight] (pack aliases in i1_hollow.json: pitched-down bells, drips, a breath).
const AMBIENT: Array = [["hollow_far_bell", 5], ["hollow_far_bell_hi", 2], ["hollow_drip", 3], ["hollow_breath", 2]]

static var _cur: LxHollow = null

var fall: Node = null
var _jump: String = ""
var _jump_wait: int = 0
var _amb_t: float = 5.0
var _settling := false
var _room: String = ""
var _anchor: Vector2
var _cue := preload("res://luxel/finale/hollow/hollow_cue.gd").new()


static func current() -> LxHollow:
	return _cur if (_cur != null and is_instance_valid(_cur)) else null


static func in_hollow() -> bool:
	return Lx.state != null and Lx.state.island_id == 1 and Lx.state.region_id in ROOMS


## 1..5, or 0 outside the Hollow.
static func room_index() -> int:
	return ROOMS.find(Lx.state.region_id) + 1 if in_hollow() else 0


## Bare-handed: lost and not yet found (LxFists answers the same; this one needs no other session's file).
static func lantern_lost() -> bool:
	return LxFinale.flag(LxFinale.FLAG_LOST) and not LxFinale.flag(LxFinale.FLAG_FOUND)


## A static function of another session's script, by path, so a missing or half-written file is a warning in the log
## and never a parse error in the Hollow.
static func call_static(path: String, method: String, args: Array = []) -> Variant:
	if not ResourceLoader.exists(path):
		push_warning("HOLLOW: %s missing (%s not called)" % [path, method])
		return null
	var s: Variant = load(path)
	if not (s is GDScript) or not (s as GDScript).can_instantiate():
		push_warning("HOLLOW: %s doesn't load (%s not called)" % [path, method])
		return null
	return (s as GDScript).callv(method, args)


## SCORE2's finale soundtrack (LxFinaleMusic, loaded by path: a half-written file is a warning, not a parse error).
static func music() -> Node:
	var m: Variant = call_static(MUSIC_PATH, "ensure", [null])
	return m as Node if m is Node else null


## FINALE2: called by the steal at its snatch (finale on): the pull (LxHollowPull) instead of the lantern torn away.
static func begin_pull(keeper: Node, steal: Node) -> bool:
	var h: LxHollow = current()
	if h == null or is_instance_valid(h.fall):
		return false
	h._start_pull(keeper, steal)
	return true


## Round 1's hook (the steal reached the dark): only if the pull didn't start; plays the pull without a steal.
static func begin_fall(keeper: Node) -> bool:
	var h: LxHollow = current()
	if h == null:
		return false
	h.call_deferred("start_fall", keeper)
	return true


## Pip in the Hollow: a lime-gold mote that lights a little more than its own pool elsewhere (Wick has nothing else).
static func pip_light(pip: LxFireflyCompanion) -> Vector4:
	var h := current()
	if h != null and is_instance_valid(h.fall) and not pip.visible:
		return Vector4.ZERO
	var breathe: float = 0.5 + 0.5 * sin(pip._anim_t * 2.1)
	# HOLLOWFIX (review item 6): was 66 px at 0.95, a white wash over the floor and over Wick himself (the actor light
	# lights him like the floor at his feet): now a pool that shows the floor round him and leaves him his colours.
	return Vector4(pip.pos.x, pip.pos.y - 3.0, 58.0 + 4.0 * breathe, 0.55 + 0.06 * breathe)


func _enter_tree() -> void:
	_cur = self


func _exit_tree() -> void:
	if _cur == self:
		_cur = null
	if Lx.events != null and Lx.events.region_entered.is_connected(_on_region_entered):
		Lx.events.region_entered.disconnect(_on_region_entered)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 8
	layer.follow_viewport_enabled = true
	add_child(layer)
	layer.add_child(_cue)
	_cue.reset()
	_jump = LxFinale.jump_to()
	if (not LxFinale.ON or not _jump.is_empty()) and not Lx.save.debug_mode:
		Lx.save.setup(true) # -- finale=1 alone isn't a DebugArgs flag. Never write a player's slot.
	if _jump not in ["pull", "crawl", "hollow1", "hollow2", "hollow3", "hollow4", "hollow5", "lantern", "reunite", "fall"]:
		_jump = ""
	if Lx.events != null:
		Lx.events.region_entered.connect(_on_region_entered)
		Lx.events.enemy_killed.connect(_on_kill)


func start_fall(keeper: Node) -> void:
	_start_pull(keeper, null)


func _start_pull(keeper: Node, steal: Node) -> void:
	if fall != null and is_instance_valid(fall):
		return
	Lx.state.story_flags[LxFinale.FLAG_LOST] = true
	LxFireflyState.mark_joined()
	var p := LxHollowPull.new()
	p.keeper = keeper as LxCurfewKeeperBrain
	p.steal = steal
	fall = p
	add_child(p)


## The pull is over (or skipped): the hunt ends (never the THANK YOU card) and Wick lands in the black of room 1.
func land(_pull: Node) -> void:
	var hunt := get_parent() as LxDemoHunt
	if hunt != null:
		if is_instance_valid(hunt.steal):
			hunt.steal.free() # its bars, zoom and dark go with it (the screen is black here)
		hunt.steal = null
		hunt.keeper = null
	_land_in_r1()


## Also a Continue after a close mid-pull: the hunt is over either way (he must never walk into the Hollow).
func _land_in_r1() -> void:
	Lx.state.story_flags.erase(LxDemoHunt.FLAG_HUNT)
	Lx.state.world_vars.erase(LxDemoHunt.VAR_KEY)
	Lx.state.story_flags[LxFinale.FLAG_LOST] = true
	Lx.state.story_flags[FLAG_FALL_SEEN] = true
	LxFireflyState.mark_joined()
	Lx.state.heal_full()
	# The actor-light mask keeps the nodes it saw this frame for its pen draw after; the load below frees the room's
	# (a windowed run read a freed Keeper: FINALE2_HOLLOW.md "Asks"). Forget them first.
	var mk: Object = LxActorLight.mask()
	if mk != null and mk.get("_actors") is Array:
		(mk.get("_actors") as Array).clear()
	if not (Lx.root as LxMain).load_island_region(1, ROOMS[0]):
		push_error("HOLLOW: could not load the first room")
		return
	var c := LxHollowCrawl.new()
	fall = c
	add_child(c)


func _on_region_entered(island_id: int, region_id: String) -> void:
	_cue.reset()
	# The player node survives a trip through the title into a different slot.
	if not _room.is_empty() and not lantern_lost():
		(Lx.player as LxWick).lantern.visible = true
	_room = ""
	_settling = false
	if island_id != 1 or region_id not in ROOMS:
		# A close during the crack saves the old map with LOST. Continue at the landing.
		if lantern_lost() and not LxFinale.flag(FLAG_FALL_SEEN) and not is_instance_valid(fall):
			call_deferred("_resume_landing")
		return
	_room = region_id
	_settling = true # main finishes placing Wick and setting its entry anchor after region_entered
	_amb_t = randf_range(3.0, 6.0)
	var world := Lx.world as LxRegionLoader
	_anchor = world.get_spawn_pos()
	LxFireflyState.mark_joined()
	# A room whose fight is won stays won (FINALE2: r5's whole brood once its last wave is cleared).
	var won: bool = (region_id == LAST_ROOM and (LxFinale.flag(FLAG_MAW_DOWN) or LxFinale.flag(LxFinale.FLAG_FOUND))) \
			or (region_id == "hollow_r3" and LxFinale.flag("fin_hollow_r3"))
	if won:
		for enemy: LxEnemyBrain in world.get_enemies():
			if region_id == LAST_ROOM or enemy.enemy_id == "husk_hr3":
				enemy.queue_free()
		world.prune_freed_enemies()


func _resume_landing() -> void:
	if not in_hollow() and lantern_lost() and not is_instance_valid(fall):
		_land_in_r1()


func _on_kill(enemy: Object, _kind: String, _p: Vector2, _opened: bool) -> void:
	if not in_hollow() or not lantern_lost() or not enemy is LxEnemyBrain:
		return
	var eid: String = (enemy as LxEnemyBrain).enemy_id
	if eid == "husk_hr3": # (r5 is won by its last wave: LxHollowWave raises FLAG_MAW_DOWN)
		Lx.state.story_flags["fin_hollow_r3"] = true
		Lx.events.save_requested.emit("fin_hollow_r3")


func _in_play() -> bool:
	var f: Variant = Lx.root.get("flow") if (Lx.root != null and is_instance_valid(Lx.root)) else null
	return f is int and int(f) == LxMain.Flow.PLAY


func _physics_process(dt: float) -> void:
	if not _jump.is_empty():
		_tick_jump()
		return
	if not in_hollow():
		return
	_cue.visible = false
	if (Lx.root as LxMain).flow == LxMain.Flow.TITLE:
		return
	var w: LxWick = Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null
	if w != null and lantern_lost() and w.lantern != null:
		w.lantern.visible = false # he has no lantern down here (it is in the Keeper, then on r5's floor)
	if _settling:
		_settling = false
		_settle_room()
	if not _in_play() or not lantern_lost() or is_instance_valid(fall):
		return
	_cue.step(dt, room_index(), w)
	_amb_t -= dt
	if _amb_t <= 0.0:
		_amb_t = randf_range(7.0, 14.0)
		_play_ambient()


## Once the room has loaded: the music out (the Hollow has only its drone), the objective line quiet, Pip with him.
func _settle_room() -> void:
	if _room != Lx.state.region_id:
		return
	var w := Lx.player as LxWick
	w.set_light_scale(1.0)
	if not LxFinale.flag(LxFinale.FLAG_DONE):
		Lx.events.objective_changed.emit("")
	# LxSkyBridge owns a Continue after the catch, including the fusion and sky checkpoints.
	if not lantern_lost():
		return
	# Continue loads the precise quit position. A subsequent death still returns to the room's start.
	(Lx.world as LxRegionLoader).set_room_anchor(_anchor)
	Lx.audio.silence_music(0.3)
	w.facing = Vector2.UP if room_index() == 3 else Vector2.RIGHT
	Lx.input.last_aim_dir = w.facing


func _play_ambient() -> void:
	if Lx.audio == null or (fall != null and is_instance_valid(fall)):
		return
	var total: int = 0
	for a: Array in AMBIENT:
		total += int(a[1])
	var r: int = randi() % total
	for a2: Array in AMBIENT:
		r -= int(a2[1])
		if r < 0:
			Lx.audio.play_sfx(str(a2[0]), Vector2.ZERO, false)
			return


# ---- jumps (debug) ------------------------------------------------------------------------------------------

## `-- finale_at=hollowN | lantern | fall`: once the boot has reached the title, a fresh debug game as a player would
## arrive: the Manor done, the beacons lit, dash learned, Pip joined; then the room (or the forecourt's dark for `fall`).
func _tick_jump() -> void:
	if Lx.root == null or not is_instance_valid(Lx.root) or Lx.state == null:
		return
	_jump_wait += 1
	if _jump_wait < 4:
		return
	var stage: String = _jump
	_jump = ""
	LxHollowJump.run(stage)
