class_name LxIsland1TutorialFlow
extends RefCounted
## Bell Isle tutorial spine (owned by LxIsland1; works beside LxIsland1Rule and the tutorial cues).
## The island is open from the first step (perceived freedom): nothing is walled off and nothing in the world
## changes when the tutorial ends. Guidance is light and landmarks, danger is a choice:
## 1. Objective line: one short ISL1_OBJ_* id per step, emitted on Lx.events.objective_changed when it changes.
## 2. The Orchard Beacon holds the Flare Dash: lighting it grants the dash; the twin dash shrine is removed.
## 3. The Curfew Keeper (docs/fullgame/epic/FRONTIER_GUARDIAN.md, R3.5): one Keeper follows the player behind
##    the scenes and stands at a post (KEEPER_POSTS) only while the player is somewhere they are not meant to be
##    yet. A curfew line behind it stops anyone passing while it stands. Once its post's `until` is met the post
##    is empty for good; beaten at a post it stays down there (flag i1_sentinel_<post>_keeper_down) and pays
##    60 shards + 1 ember piece once.
## 4. Throw habits: a throw that comes back marks tut_throw_done; a throw near a Snatcher marks tut_bait_done.

const ISLAND_ID: int = 1
const BEACONS: Array[String] = ["beacon_orchard", "beacon_observatory", "beacon_bridge"]
const DASH_BEACON: String = "beacon_orchard"
const DASH_SHRINE: String = "shrine_dash"
const ARCH_POS := Vector2(640.0, 236.0)
const PATH_NODE: String = "Island1TutorialPath"
const PathScript := preload("res://luxel/islands/1/overworld/ow_tutorial_path.gd")
const SENTINEL_PREFIX: String = "i1_sentinel_"
## Keeper posts: the places the player is not meant to reach yet. The Keeper stands on a post's `pos` facing the
## entrance (seen on arrival, not yet awake): territory = the yard it never leaves, watch = entering it wakes it,
## line = [x0, x1, y] of the curfew rope. `until` = a list of conditions; any one met empties the post for good.
## A condition is met when every list it names holds: flags (story flags), beacons (lit), bosses (defeated),
## moves (learned). Use only conditions that never turn false again. At most one post per region is manned (the
## first active one), so at most one Keeper is ever awake. `enabled: false` keeps a post on file, unmanned.
## The post id names its save flags (i1_sentinel_<id>_keeper_down), so a post keeps its id when it moves.
const KEEPER_POSTS: Array[Dictionary] = [
	## The lower Foundry before the Flare Dash: its Ring-Dash trial needs the dash, and the dash is the first step
	## of the guided order (the Orchard Beacon). Wander south before lighting it and the Keeper is waiting.
	## The yard holds no interactables or NPCs (waystone and Grandma stand north of it, y 80).
	{"id": "cliff_foundry", "region": "cliff_foundry", "enabled": true, "pos": Vector2(304.0, 144.0), "facing": -PI * 0.5,
		"territory": [48, 104, 512, 96], "watch": [48, 112, 512, 88], "line": [0, 608, 206],
		"until": [{"moves": ["dash"]}, {"beacons": ["beacon_orchard"]}]},
	## Chime Town: removed 2026-11-29 (Marwan: the beacon gate now leads into town, the Keeper has no business
	## there). Kept as the worked example of a post that waits on the three beacons; never manned.
	{"id": "bell_yard", "region": "bell_yard", "enabled": false, "pos": Vector2(384.0, 400.0), "facing": PI * 0.5,
		"territory": [48, 300, 480, 110], "watch": [48, 300, 480, 104], "line": [32, 736, 276],
		"until": [{"beacons": ["beacon_orchard", "beacon_observatory", "beacon_bridge"]}]},
]
const FORCE_ARG: String = "keeper_force" # debug: `-- keeper_force` mans every enabled post, `until` and down flags ignored
const SENTINEL_SPEC: Dictionary = {"kind": "curfew_keeper", "zone": "isl1_sentinel", "shard_drop": 0}
const KEEPER_DOWN_SUFFIX: String = "_keeper_down"
const KEEPER_SHARDS: int = 60
const SNATCHER_BAIT_RANGE: float = 150.0
## D7 ONBOARD3 (Marwan, 2026-12-06: the first fight teaches one verb, shoot; zip is first taught at Pip's rescue).
## The plaza's dark lamp (LxFirstLamp) east of the fallen lantern is a safe first target; the plaza frog waits in its
## routine until the lamp is lit, it is hurt, Wick walks up to it, or FROG_WAKE_AFTER_S pass with the lantern in hand.
const FIRST_LAMP_ID: String = "lamp_plaza_first"
const FIRST_LAMP_POS := Vector2(712.0, 378.0)
const FIRST_LAMP_FLAG: String = "tut_first_lamp_lit"
const FROG_AWAKE_FLAG: String = "tut_plaza_frog_awake"
const PLAZA_FROG_ID: String = "warden_plaza_0"
const FROG_WAKE_AFTER_S: float = 14.0
const FROG_WAKE_NEAR: float = 44.0
static var frog_wait_t: float = 0.0 # seconds with the lantern in hand while the frog waits (LxIsland1TutorialCues ticks it)

## The Bell Isle region Wick was in before this one (the demo arch reads it: out of town = shove the rubble).
static var prev_region: String = ""
static var _loaded_region: String = ""

var _events: LxEventBus = null
var _attached: bool = false
var _region_id: String = ""
var _last_obj: String = ""
var _throw_out: bool = false
var _keeper_heart: bool = false # the Keeper's Ember Piece completed a heart (its news waits for the drop)
var _path: Node2D = null


func attach(events: LxEventBus) -> void:
	detach()
	_events = events
	if _events == null:
		return
	_attached = true
	_events.beacon_lit.connect(_on_beacon_lit)
	_events.lantern_thrown.connect(_on_lantern_thrown)
	_events.lantern_caught.connect(_on_lantern_back)
	_events.lantern_recalled.connect(_on_lantern_back)
	_events.lantern_picked_up.connect(_on_lantern_picked_up)
	_events.enemy_killed.connect(_on_enemy_killed)
	for sig: StringName in [&"enemy_killed", &"boss_defeated", &"great_lamp_relit", &"seal_broken", &"move_unlocked", &"save_requested"]:
		_events.connect(sig, _on_any_progress)


func detach() -> void:
	_unmount_path()
	if not _attached or _events == null or not is_instance_valid(_events):
		_attached = false
		_events = null
		return
	if _events.beacon_lit.is_connected(_on_beacon_lit):
		_events.beacon_lit.disconnect(_on_beacon_lit)
	if _events.lantern_thrown.is_connected(_on_lantern_thrown):
		_events.lantern_thrown.disconnect(_on_lantern_thrown)
	if _events.lantern_caught.is_connected(_on_lantern_back):
		_events.lantern_caught.disconnect(_on_lantern_back)
	if _events.lantern_recalled.is_connected(_on_lantern_back):
		_events.lantern_recalled.disconnect(_on_lantern_back)
	if _events.lantern_picked_up.is_connected(_on_lantern_picked_up):
		_events.lantern_picked_up.disconnect(_on_lantern_picked_up)
	if _events.enemy_killed.is_connected(_on_enemy_killed):
		_events.enemy_killed.disconnect(_on_enemy_killed)
	for sig: StringName in [&"enemy_killed", &"boss_defeated", &"great_lamp_relit", &"seal_broken", &"move_unlocked", &"save_requested"]:
		if _events.is_connected(sig, _on_any_progress):
			_events.disconnect(sig, _on_any_progress)
	_attached = false
	_events = null


func on_region_loaded(region_id: String) -> void:
	_region_id = region_id
	prev_region = _loaded_region
	_loaded_region = region_id
	_unmount_path()
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w):
		return
	if region_id == "overworld":
		if w.has_method("remove_interactable"):
			w.call("remove_interactable", DASH_SHRINE)
		if _beacon_lit(DASH_BEACON):
			_grant_dash()
		_spawn_first_lamp(w)
		_mount_path(w, region_id)
	else:
		var post: Dictionary = active_post(region_id)
		if not post.is_empty():
			_spawn_sentinel(w, post)
			_mount_path(w, region_id)
	refresh_objective()


# --- D7 ONBOARD3: one verb first ------------------------------------------------------------------------

## The safe target, placed at load in the overworld until the plaza frog has fallen (a lit lamp stays for good).
func _spawn_first_lamp(w: Node) -> void:
	if not w.has_method("spawn_interactable") or Lx.state == null or Lx.state.island_id != ISLAND_ID:
		return
	if _flag("tut_plaza_warden_dead") and not _flag(FIRST_LAMP_FLAG):
		return # the fight is long over and the lamp was never needed
	w.call("spawn_interactable", {"id": FIRST_LAMP_ID, "kind": "ow_first_lamp", "pos": [FIRST_LAMP_POS.x, FIRST_LAMP_POS.y],
			"props": {"zone": "plaza"}})


static func first_lamp_present() -> bool:
	return Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("find_interactable") \
			and Lx.world.call("find_interactable", FIRST_LAMP_ID) != null


## The warden brain asks this for warden_plaza_0 (tutorial_wait_lantern): true while it stays in its routine.
## Once any wake reason holds it is saved (FROG_AWAKE_FLAG) and the frog never waits again.
static func plaza_frog_waits(frog: LxEnemyBrain) -> bool:
	var st: LxGameState = Lx.state
	if st == null:
		return false
	if not st.has_lantern():
		return true
	if bool(st.story_flags.get(FROG_AWAKE_FLAG, false)):
		return false
	var wake: bool = bool(st.story_flags.get(FIRST_LAMP_FLAG, false)) or not first_lamp_present() \
			or frog.hp < frog.max_hp - 0.001 or frog_wait_t >= FROG_WAKE_AFTER_S
	if not wake and Lx.player is Node2D and is_instance_valid(Lx.player):
		wake = (Lx.player as Node2D).global_position.distance_to(frog.pos) <= FROG_WAKE_NEAR
	if wake:
		st.story_flags[FROG_AWAKE_FLAG] = true
	return not wake


## The HUD's LMB ZIP! plate (hud.gd): on Bell Isle's overworld it waits until the plaza frog has fallen (the first
## fight teaches shoot only), and in the demo until the Light Thief sits on its nest (zip is first taught there).
static func zip_cue_allowed() -> bool:
	var st: LxGameState = Lx.state
	if st == null or st.island_id != ISLAND_ID or st.region_id != "overworld":
		return true
	if not bool(st.story_flags.get("tut_plaza_warden_dead", false)) and not st.broken_seals.has("bell_arch_seal"):
		return false
	return not LxPipDemo.applies() or LxPipDemo.zip_lesson_open()


# --- tutorial state ---------------------------------------------------------------------------------------

func is_tutorial_done() -> bool:
	var st: LxGameState = Lx.state
	if st == null:
		return true
	if st.relit_islands.has(ISLAND_ID) or st.broken_seals.has("bell_arch_seal") or _flag("seal_broken_1") or _flag("tut_belfry_entered"):
		return true
	for b: String in BEACONS:
		if not _beacon_lit(b):
			return false
	return true


func current_objective() -> String:
	var st: LxGameState = Lx.state
	if st == null:
		return ""
	if LxFinale.enabled() and _flag(LxFinale.FLAG_DONE): return "DEMO_OBJ_DONE" # FINALE2: dawn roam (EXPLORE BELL ISLE)
	if st.relit_islands.has(ISLAND_ID) or _flag("great_lamp_1"):
		return "ISL1_OBJ_EAST"
	if st.defeated_bosses.has("bellkeeper") or _flag("boss_bellkeeper_defeated"):
		return "ISL1_OBJ_LAMP"
	if _flag("tut_belfry_entered") or _flag("isl1_belfry_entered"):
		return "ISL1_OBJ_BELFRY"
	var lit: int = 0
	for b: String in BEACONS:
		if _beacon_lit(b):
			lit += 1
	if lit >= 3:
		if LxDemo.active(): return LxDemo.objective()
		# The Twin Clapper seal also needs both dungeons: point at the unfinished one first.
		if not _flag("undercroft_cleared"):
			return "ISL1_OBJ_UNDERCROFT"
		if not _flag("manor_cleared"):
			return "ISL1_OBJ_MANOR"
		return "ISL1_OBJ_ARCH"
	if not st.has_lantern():
		return "ISL1_OBJ_LANTERN"
	if LxPipDemo.mission_active():
		return "" # the demo's Light Thief: the line goes quiet, Pip's trail of light is the guide
	var on_plaza_isle: bool = _region_id == "overworld" and st.region_id == "overworld" # the live region too (hunt_check fall)
	if lit == 0 and not _flag("tut_plaza_warden_dead") and on_plaza_isle and not _flag(FROG_AWAKE_FLAG) \
			and not _flag(FIRST_LAMP_FLAG) and first_lamp_present():
		return "ISL1_OBJ_FIRST_LAMP" # D7: one verb first: light the dark lamp with a shot, then the frog wakes
	if lit == 0 and not _flag("tut_plaza_warden_dead") and on_plaza_isle:
		return "ISL1_OBJ_WARDEN" # the plaza frog's line, only where he is (blind round 3: it named the Keeper's fight)
	if LxPipDemo.line_quiet():
		return "" # the demo: Pip's beat runs wordless from the frog's fall to the thank-you (no 1 s flash of the Orchard line)
	if LxDemo.active() and not _beacon_lit("beacon_orchard"):
		return "DEMO_OBJ_ORCHARD" # the line, the map ring and Pip all name the Orchard first
	return "ISL1_OBJ_BEACONS"


func refresh_objective() -> void:
	if Lx.state == null or Lx.state.island_id != ISLAND_ID:
		return
	var fl: Variant = Lx.root.get("flow") if Lx.root != null else null
	if fl is int and int(fl) == LxMain.Flow.INTRO:
		return
	var oid: String = current_objective()
	if (oid.is_empty() and not LxPipDemo.applies() and not LxDemo.active()) or oid == _last_obj: # D6: the demo's quiet beats clear the line
		return
	_last_obj = oid
	if Lx.events != null and Lx.events.has_signal("objective_changed"):
		Lx.events.emit_signal("objective_changed", oid)


# --- events -----------------------------------------------------------------------------------------------

func _on_beacon_lit(island_id: int, beacon_id: String) -> void:
	if island_id != ISLAND_ID:
		return
	if beacon_id == DASH_BEACON:
		_grant_dash()
	if is_tutorial_done():
		if Lx.root != null and Lx.root.is_inside_tree():
			Lx.root.get_tree().create_timer(2.2).timeout.connect(_toll_from_arch)
	refresh_objective()


func _toll_from_arch() -> void:
	if Lx.events != null and Lx.state != null and Lx.state.island_id == ISLAND_ID and Lx.state.region_id == "overworld":
		Lx.events.sfx_requested.emit("bell_toll", ARCH_POS, true)


func _on_lantern_thrown(_pos: Vector2, _dir: Vector2) -> void:
	_throw_out = true
	var st: LxGameState = Lx.state
	if st == null or st.island_id != ISLAND_ID or Lx.world == null or not Lx.world.has_method("get_enemies"):
		return
	var wpos: Vector2 = (Lx.player as Node2D).global_position if (Lx.player is Node2D and is_instance_valid(Lx.player)) else Vector2.ZERO
	var arr: Variant = Lx.world.call("get_enemies")
	if arr is Array:
		for e: Variant in (arr as Array):
			if e is LxSnatcherBrain and is_instance_valid(e) and (e as LxSnatcherBrain).is_alive() \
					and not (e as LxSnatcherBrain).is_pip_rescue() \
					and snatcher_in_reach(e as LxSnatcherBrain, wpos, SNATCHER_BAIT_RANGE):
				learn("tut_bait_done")
				return


func _on_lantern_back(_pos: Vector2) -> void:
	if _throw_out:
		learn("tut_throw_done")
	_throw_out = false


## True when Wick is near a bird AND inside its own yard (its zone rect, else its leash round home). The Glasshouse
## bird perches ~110 px from the plaza frog, so distance alone fired the bait lesson in the plaza fight.
static func snatcher_in_reach(sn: LxSnatcherBrain, wpos: Vector2, reach: float) -> bool:
	if sn == null or not is_instance_valid(sn) or sn.pos.distance_to(wpos) > reach:
		return false
	if sn.zone != "" and Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("get_zones"):
		for z: Dictionary in (Lx.world.call("get_zones") as Array[Dictionary]):
			if str(z.get("id", "")) != sn.zone or not (z.get("rect") is Array) or (z["rect"] as Array).size() < 4:
				continue
			var r: Array = z["rect"] as Array
			return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])).has_point(wpos)
	return wpos.distance_to(sn.home) <= sn.leash_radius


func _on_lantern_picked_up(pickup_id: String, _pos: Vector2) -> void:
	LxPipDemo.on_pickup(pickup_id)
	refresh_objective()


## Marks a habit as learned once (its keycaps retire for good) and asks for a save so it survives a reload.
static func learn(fid: String) -> void:
	if Lx.state == null or bool(Lx.state.story_flags.get(fid, false)):
		return
	Lx.state.story_flags[fid] = true
	if Lx.events != null:
		Lx.events.save_requested.emit(fid)


func _on_any_progress(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
	refresh_objective()


## A beaten Keeper stays down for good (save flag) and pays once: 60 shards and an ember piece.
func _on_enemy_killed(enemy: Object, _kind: String, pos: Vector2, _opened: bool) -> void:
	if enemy is LxEnemyBrain and is_instance_valid(enemy):
		if enemy is LxSnatcherBrain:
			LxPipDemo.on_bird_killed(enemy as LxSnatcherBrain)
		var eid: String = (enemy as LxEnemyBrain).enemy_id
		if eid.begins_with(SENTINEL_PREFIX) and not _flag(eid + KEEPER_DOWN_SUFFIX):
			if Lx.state != null: # credited at the kill; shown once he is down (keeper_death.gd: a boss's death)
				Lx.state.shards = maxi(0, Lx.state.shards + KEEPER_SHARDS)
				LxShardDrops.hold(KEEPER_SHARDS) # the HUD counter waits for the jackpot
				if Lx.events != null:
					Lx.events.set_block_signals(true) # the EMBER PIECE banner waits for the drop (_ember_taken)
				_keeper_heart = Lx.state.add_ember_piece()
				if Lx.events != null:
					Lx.events.set_block_signals(false)
				var room: String = _region_id
				var tree: SceneTree = Engine.get_main_loop() as SceneTree
				if tree != null:
					tree.create_timer(LxCurfewKeeperBrain.DeathScript.REWARD_S, false).timeout.connect(func() -> void: _keeper_rewards(pos, room))
			learn(eid + KEEPER_DOWN_SUFFIX)


## The Keeper's jackpot and Ember Piece pop out as he finishes falling (only if Wick is still in that room).
func _keeper_rewards(at: Vector2, room: String) -> void:
	LxShardDrops.release_held(KEEPER_SHARDS)
	if Lx.state == null or _region_id != room or Lx.world == null or not is_instance_valid(Lx.world):
		if Lx.events != null:
			Lx.events.shard_collected.emit(KEEPER_SHARDS) # Wick has left: the counter just rolls up
		return
	var d: LxShardDrops = LxShardDrops.instance()
	if d != null:
		d._spawn(at + Vector2(0.0, -24.0), KEEPER_SHARDS, LxShardValue.Tier.JACKPOT)
	elif Lx.events != null:
		Lx.events.shard_collected.emit(KEEPER_SHARDS)
	_show_ember_drop(at)


## The ember piece is paid at the kill, and still shown (Marwan, 2026-12-03: boss drops are shown, not just granted):
## it pops out of the Keeper and rests glowing on open floor until Wick walks onto it, then the card (LxRewardDrop).
func _show_ember_drop(at: Vector2) -> void:
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w):
		return
	var av: Array[Vector2] = [at]
	LxRewardDrop.spawn(w, LxRewardDrop.Look.EMBER, at, LxRewardDrop.boss_land(w, at, av), {"self_tick": true, "on_take": _ember_taken})


func _ember_taken() -> void:
	if Lx.events != null: # the piece was credited quietly at the kill: its news plays now, as a chest's does
		Lx.events.ember_piece_collected.emit(Lx.state.ember_pieces if Lx.state != null else 0)
		if _keeper_heart:
			Lx.events.narration_requested.emit("CUE_HEART_GAINED", "title", 3.0)
			Lx.events.sfx_requested.emit("heart_pickup", Vector2.ZERO, false)
		_keeper_heart = false
		Lx.events.narration_requested.emit("CUE_EMBER_FOUND", "title", 2.6)
		Lx.events.sfx_requested.emit("ember_pickup", Vector2.ZERO, false)


# --- the dash beacon --------------------------------------------------------------------------------------

func _grant_dash() -> void:
	var st: LxGameState = Lx.state
	if st == null:
		return
	if st.has_move("dash"):
		if not st.claimed_shrines.has(DASH_SHRINE):
			st.claimed_shrines.append(DASH_SHRINE)
		_wake_dash_layers()
		return
	if _events != null:
		_events.shrine_claimed.emit(DASH_SHRINE, "dash")
	if not st.has_move("dash"):
		st.unlock_move("dash")
		if not st.claimed_shrines.has(DASH_SHRINE):
			st.claimed_shrines.append(DASH_SHRINE)
		if Lx.player != null and is_instance_valid(Lx.player) and Lx.player.has_method("sync_unlocks_from_state"):
			Lx.player.call("sync_unlocks_from_state")
	_wake_dash_layers()


## Layers keyed on shrine_dash (the Observatory thornhog, `hog_waits_for_dash`) were only re-read on the next load,
## so the dash exam's hog stayed hidden and frozen on the lawn below the Orchard beacon (Dec 16 jam play).
func _wake_dash_layers() -> void:
	if Lx.world is LxRegionLoader and is_instance_valid(Lx.world):
		(Lx.world as LxRegionLoader).apply_layers(true)


# --- the Keeper's posts ------------------------------------------------------------------------------------

## The post the Keeper mans in this region now, or {} (none, all met, or beaten there).
func active_post(region_id: String) -> Dictionary:
	if LxFinale.enabled() and LxFinale.flag(LxFinale.FLAG_DONE):
		return {}
	var force: bool = OS.get_cmdline_user_args().has(FORCE_ARG)
	for post: Dictionary in KEEPER_POSTS:
		if str(post["region"]) != region_id or not bool(post.get("enabled", true)):
			continue
		if force:
			return post
		if _flag(SENTINEL_PREFIX + str(post["id"]) + KEEPER_DOWN_SUFFIX) or post_met(post):
			continue
		return post
	return {}


## True once any one of the post's `until` conditions holds: the player belongs there now.
func post_met(post: Dictionary) -> bool:
	var st: LxGameState = Lx.state
	if st == null:
		return true
	for cond_v: Variant in (post.get("until", []) as Array):
		var cond: Dictionary = cond_v as Dictionary
		var ok: bool = not cond.is_empty()
		for f: Variant in (cond.get("flags", []) as Array): ok = ok and _flag(str(f))
		for b: Variant in (cond.get("beacons", []) as Array): ok = ok and _beacon_lit(str(b))
		for bo: Variant in (cond.get("bosses", []) as Array): ok = ok and (st.defeated_bosses.has(str(bo)) or _flag("boss_%s_defeated" % str(bo)))
		for m: Variant in (cond.get("moves", []) as Array): ok = ok and st.has_move(str(m))
		if ok:
			return true
	return false


func _spawn_sentinel(w: Node, post: Dictionary) -> void:
	var sid: String = SENTINEL_PREFIX + str(post["id"])
	if not w.has_method("spawn_enemy"):
		return
	var cfg: Dictionary = post
	var p: Vector2 = cfg["pos"] as Vector2
	var spec: Dictionary = SENTINEL_SPEC.duplicate(true)
	spec["id"] = sid
	spec["pos"] = [p.x, p.y]
	spec["facing"] = float(cfg["facing"])
	for key: String in ["territory", "watch", "line"]:
		spec[key] = (cfg[key] as Array).duplicate()
	w.call("spawn_enemy", spec)


# --- overlay ----------------------------------------------------------------------------------------------

func _mount_path(w: Node, region_id: String) -> void:
	var node: Node2D = PathScript.new() as Node2D
	if node == null:
		return
	node.name = PATH_NODE
	w.add_child(node)
	if node.has_method("setup"):
		node.call("setup", self, region_id)
	_path = node


func _unmount_path() -> void:
	if _path != null and is_instance_valid(_path):
		_path.queue_free()
	_path = null
	if Lx.world != null and is_instance_valid(Lx.world):
		var old: Node = Lx.world.get_node_or_null(PATH_NODE)
		if old != null and not old.is_queued_for_deletion():
			old.queue_free()


# --- helpers ----------------------------------------------------------------------------------------------

func _flag(fid: String) -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(fid, false))


func _beacon_lit(bid: String) -> bool:
	if Lx.state == null:
		return false
	if Lx.state.lit_beacons.has(bid) or _flag(bid):
		return true
	if Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("find_interactable") \
			and Lx.state.region_id == "overworld" and Lx.state.island_id == ISLAND_ID:
		var it: Variant = Lx.world.call("find_interactable", bid)
		return it is LxInteractable and is_instance_valid(it) and bool((it as Object).get("lit"))
	return false
