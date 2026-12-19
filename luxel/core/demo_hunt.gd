class_name LxDemoHunt
extends Node
## The demo's ending (Marwan, 2026-12-04, docs/fullgame/compete/work/D4K_HUNT.md): once the Clapper seats into the
## Belfry door, the forecourt's lamps die, the dread hits and the Curfew Keeper comes. From then on he follows Wick into
## every room (the overworld, the town, back into the Manor): a beat after Wick arrives he walks in by the door Wick
## came through, with his dread entrance, and fights. Same character, same fight, never eased. His yard rules don't
## apply in the hunt: the whole room is his yard, no rope, no exit locks, no walking home. He can't be stopped: the
## blow that would fell him, or the one that would kill Wick, ends it the same way. He sprints in, snatches the
## lantern from Wick's hand and swallows it (LxDemoSteal), the dark closes, THANK YOU FOR PLAYING (LxDemo's card).
## Demo only (a child of LxDemo). The hunt survives a reload: story flag demo_hunt, his HP and phase in
## world_vars.demo_hunt. After the ending the save keeps demo_hunt_done: continuing it shows the card again.

const FLAG_HUNT: String = "demo_hunt"
const FLAG_DONE: String = "demo_hunt_done"
const FLAG_BELL_SEEN: String = "demo_curfew_bell_seen" # cutscene A played (once per save; demo_curfew_bell.gd)
const BELL_SCENE: String = "res://luxel/core/demo_curfew_bell.gd"
const CALM_R: float = 150.0 # the bell waits while an awake foe is this close (never during a fight)
const VAR_KEY: String = "demo_hunt"
const KEEPER_ID: String = "demo_hunt_keeper"
const START_REGION: String = "belfry_forecourt"
const LAMPS_OUT_S: float = 1.0      # after the Clapper's ceremony: the forecourt's lamps die
const ENTRY_DELAY_S: float = 1.6    # a beat after Wick arrives (past the 1 s arrival grace) he walks in
const ENTRY_CLEAR_R: float = 56.0   # ...once Wick has stepped this far from the door
const ENTRY_MAX_WAIT_S: float = 4.0 # ...or this long after arriving
const DOOR_NEAR_PX: float = 96.0    # an arrival this close to an exit came in by it (LxMapWayBack)
const STUCK_S: float = 2.5          # stalking but blocked (a wall, furniture) this long: he steps out of the dark nearer
const STEP_R: float = 104.0
## The lights the hunt puts out (the forecourt at the start, every room at the steal). Progress lights (beacons, great
## lamps, waystones) and lights that hold a room's puzzle state (the Foundry furnace, the kitchen range) are left alone.
const LAMP_KINDS: Array[String] = ["road_lamp", "bf_vow_lamp", "brazier", "timed_brazier", "ws_bench_lamp", "mn_door_candle", "mb_pillar"]
const NPC_FLEE_S: float = 1.1    # town folk in a room he walks into hurry off this long, then are gone
const NPC_FLEE_SPEED: float = 64.0
const MARK_LAYER: int = 10       # the edge marker while he is off camera (with the HUD)
const DreadScript := preload("res://luxel/enemies/curfew_keeper/dread.gd")

static var current: LxDemoHunt = null
static var enabled: bool = true # tests turn it off for rooms that set the seat flag by hand

var keeper: LxCurfewKeeperBrain = null
var _keeper_hold: LxSpriteSheet = null
const KEEPER_SHEET: String = "res://luxel/art/enemies/curfew_keeper.json"
var steal: Node = null
var bell_scene: Node = null # cutscene A while it plays
var _room_key: String = ""
var _arrive_t: float = 0.0
var _door: Vector2 = Vector2.INF
var _beat_t: float = -1.0
var _quiet_snuff: bool = false
var _stuck_t: float = 0.0
var _stuck_at: Vector2 = Vector2.INF
var entries: int = 0 # rooms he has walked into (hunt_check reads it)
var npcs_fled: int = 0 # town folk that left a room he walked into (hunt_check reads it)
var ground_fixes: int = 0 # times he was put back on walkable ground (hunt_check reads it)
var _npcs: Array[Dictionary] = [] # {it, to, t}
var _last_ground: Vector2 = Vector2.INF
var _mark_layer: CanvasLayer = null
var _mark: Node2D = null
var _loads: int = 0 # region loads seen (a reload of the same room is a new arrival too)


static func flag(id: String) -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(id, false))


static func hunting() -> bool:
	return LxDemo.active() and flag(FLAG_HUNT) and not flag(FLAG_DONE)


static func done() -> bool:
	return LxDemo.active() and flag(FLAG_DONE)


## The steal (until the card closes) or the Curfew Bell is on screen: the reticle, the HUD badges and the DEMO tag stay hidden.
static func scene_playing() -> bool:
	if current == null or not is_instance_valid(current):
		return false
	if LxHollow.current() != null and is_instance_valid(LxHollow.current().fall):
		return true
	return (current.steal != null and is_instance_valid(current.steal)) or (current.bell_scene != null and is_instance_valid(current.bell_scene))


## LxBossHud: a hunting Keeper's bar shows once he has been on screen (blind round 3: the bar sat over an empty
## screen for 3 s while he walked in off camera; the camera stays on Wick, so the edge marker points at him instead).
static func bar_hidden(e: LxEnemyBrain) -> bool:
	if e == null or not e.has_meta(&"lx_hunt") or e.has_meta(&"lx_hunt_seen"):
		return false
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.is_on_screen(e.pos + Vector2(0.0, -20.0), -6.0):
		e.set_meta(&"lx_hunt_seen", true)
		return false
	return true

## LxWickCombat: the blow that would kill Wick while the Keeper is in the room ends the demo his way instead.
static func spare_wick(w: LxWick) -> bool:
	if current == null or not is_instance_valid(current) or not current._keeper_here():
		return false
	w.mercy_t = maxf(w.mercy_t, 999.0)
	current.begin_steal("wick")
	return true


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null
	if Lx.events != null and Lx.events.region_entered.is_connected(_on_region_entered):
		Lx.events.region_entered.disconnect(_on_region_entered)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if LxFinale.enabled():
		add_child(LxHollow.new())
	_mark_layer = CanvasLayer.new()
	_mark_layer.layer = MARK_LAYER
	add_child(_mark_layer)
	_mark = _EdgeMark.new()
	_mark.set("owner_hunt", self)
	_mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mark_layer.add_child(_mark)
	if Lx.events != null:
		Lx.events.region_entered.connect(_on_region_entered)


func _on_region_entered(_island_id: int, _region_id: String) -> void:
	_loads += 1
	if steal != null and is_instance_valid(steal):
		steal.queue_free() # a room change mid-scene (a test, a debug warp): the scene can't outlive its room
	steal = null
	if bell_scene != null and is_instance_valid(bell_scene):
		bell_scene.queue_free() # it plays again on the next seat (no flag set until it finishes)
	bell_scene = null


func _keeper_here() -> bool:
	return hunting() and keeper != null and is_instance_valid(keeper) and keeper.state != LxEnemyBrain.State.DEAD \
		and keeper.is_inside_tree()


func _in_play() -> bool:
	if Lx.root == null or not is_instance_valid(Lx.root) or Lx.state == null:
		return false
	var f: Variant = Lx.root.get("flow")
	return f is int and int(f) == LxMain.Flow.PLAY


func _physics_process(dt: float) -> void:
	if not LxDemo.active() or not enabled or not _in_play() or done():
		return
	if steal != null and is_instance_valid(steal):
		return # the steal drives itself
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w) or not (Lx.player is LxWick) or Lx.state.island_id != LxDemo.ISLAND:
		return
	var key: String = "%s:%d:%d" % [Lx.state.region_id, w.get_instance_id(), _loads]
	if key != _room_key or (keeper != null and not is_instance_valid(keeper)):
		if key != _room_key:
			_new_room(key)
		keeper = null
	_arrive_t += dt
	if not flag(FLAG_HUNT):
		if bell_scene == null or not is_instance_valid(bell_scene):
			_tick_start(dt)
		return
	# PERF 2026-12-19: hold his sheet for the whole hunt, so leaving a room never lets the cache drop it (his wide
	# twin is 223 MiB, near the web budget) and reload it mid-room when he walks in 1.6 s after Wick.
	_keeper_hold = LxSpriteSheet.load_sheet(KEEPER_SHEET)
	if _keeper_hold != null and _keeper_hold.tex != null:
		LxSpriteSheet.img_pins[LxHdArt.src_path(_keeper_hold.tex)] = true # and his audit image (rims, eye)
	if Lx.state.region_id == START_REGION and not _quiet_snuff and _arrive_t >= 0.15:
		_quiet_snuff = true
		snuff_lamps(false) # the forecourt stays dark for the rest of the hunt
	if keeper == null:
		_tick_entry()
	else:
		_save_keeper()
		_keep_on_ground()
		_tick_stuck(dt)
	_tick_npcs(dt)


func _new_room(key: String) -> void:
	_room_key = key
	_arrive_t = 0.0
	_beat_t = -1.0
	_quiet_snuff = false
	_stuck_t = 0.0
	_stuck_at = Vector2.INF
	_last_ground = Vector2.INF
	_npcs.clear()
	_door = _entry_door()
	if hunting():
		DreadScript.music_cut() # dead air until he comes in: no room's own music under the hunt


# ---- the start: the Clapper seats, the forecourt's lamps die ----------------------------------------------

func _tick_start(dt: float) -> void:
	if Lx.state.region_id != START_REGION or not flag(LxDemo.FLAG_DONE) or not flag(LxDemo.FLAG_HOME):
		return
	var door: Variant = Lx.world.call("find_interactable", LxDemo.DOOR_ID) if Lx.world.has_method("find_interactable") else null
	if door is LxBfBelfryDoor and is_instance_valid(door) and (door as LxBfBelfryDoor).ceremony_running():
		_beat_t = -1.0
		return
	if LxHudFx.is_ceremony_active() or LxDemo._door_unseen(): # the door on screen first: he comes once Wick has seen it
		return
	_beat_t = maxf(_beat_t, 0.0) + dt
	if _beat_t < LAMPS_OUT_S:
		return
	if not flag(FLAG_BELL_SEEN):
		if _foe_awake_near():
			return # never during a fight: the bell waits for calm
		play_bell()
		return
	start()


## Cutscene A (demo_curfew_bell.gd): the bell tolls, the lamps die toward Wick, an eye opens; it calls start(keeper).
func play_bell() -> Node:
	if bell_scene != null and is_instance_valid(bell_scene):
		return bell_scene
	var s: Node = (load(BELL_SCENE) as GDScript).new() as Node
	s.set("hunt", self)
	bell_scene = s
	add_child(s)
	return s


func _foe_awake_near() -> bool:
	var w: Node = Lx.world
	if w == null or not w.has_method("get_enemies"):
		return false
	var wp: Vector2 = (Lx.player as Node2D).global_position
	for e: LxEnemyBrain in (w.call("get_enemies") as Array[LxEnemyBrain]):
		if is_instance_valid(e) and e.state != LxEnemyBrain.State.DEAD and e.state != LxEnemyBrain.State.ROUTINE \
				and e.state != LxEnemyBrain.State.RETURN and e.pos.distance_to(wp) < CALM_R:
			return true
	return false


## The hunt begins here: the lamps die, dead air, and the Keeper is on his way (he walks in ENTRY_DELAY_S later).
## After cutscene A he is already standing in the dark (k): no walk-in, his dread beat starts once the letterbox is out.
func start(k: LxCurfewKeeperBrain = null) -> void:
	if k != null and is_instance_valid(k):
		keeper = k
	Lx.state.story_flags[FLAG_HUNT] = true
	Lx.state.world_vars[VAR_KEY] = {}
	snuff_lamps(true)
	DreadScript.music_cut()
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.08 if LxHudFx.flash_reduced() else 0.16)
		Lx.events.objective_changed.emit(LxDemo.objective())
		Lx.events.save_requested.emit(FLAG_HUNT)
	LxPlaytestLog.note("hunt_start", {"region": Lx.state.region_id})
	_arrive_t = 0.0 # he walks in by the door Wick came into the forecourt by (kept from the arrival)


## Every lit lamp in the room goes out (loud = sparks and a snuff each; quiet = a reload of the dark forecourt), and its
## bells stop offering a hand ring (a bolt still rings them).
static func snuff_lamps(loud: bool) -> int:
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w) or not w.has_method("get_interactables"):
		return 0
	var n: int = 0
	for it_v: Variant in (w.call("get_interactables") as Array):
		if not (it_v is LxInteractable) or not is_instance_valid(it_v):
			continue
		var it: LxInteractable = it_v as LxInteractable
		if it.kind == "bell": # D10 (blind round 6, K #9): its E: RING BELL promised something the hunt never pays off
			it.props["strike"] = false
			continue
		if not LAMP_KINDS.has(it.kind) or not bool(it.get("lit")):
			continue
		snuff_one(it, loud)
		n += 1
	return n


## One light out (loud = sparks and a snuff).
static func snuff_one(it: LxInteractable, loud: bool) -> void:
	if it.has_method("set_lit"):
		it.call("set_lit", false)
	else:
		it.set("lit", false)
	it.queue_redraw()
	if loud and Lx.player is LxWick:
		var wk: LxWick = Lx.player as LxWick
		wk.spawn_sparks(it.pos + Vector2(0.0, -12.0), Vector2.UP, 8, LxPalette.color("gold"), 20.0, 70.0, 0.4)
		wk.emit_sfx("star_snuff", it.pos, true)


# ---- each room: he walks in by Wick's door ------------------------------------------------------------------

## Where Wick came in: the exit nearest his arrival (a waystone or a respawn has none: his arrival point itself).
func _entry_door() -> Vector2:
	var w: Node = Lx.world
	var sp: Vector2 = Lx.state.spawn_pos if Lx.state != null else Vector2.ZERO
	if Lx.player is Node2D:
		sp = (Lx.player as Node2D).global_position
	var best: Vector2 = sp
	var bd: float = DOOR_NEAR_PX
	var exits_v: Variant = w.get("exits") if (w != null and is_instance_valid(w)) else null
	for ex_v: Variant in (exits_v as Array if exits_v is Array else []):
		if ex_v is Dictionary:
			var r: Rect2 = LxMapFormat.to_rect2((ex_v as Dictionary).get("rect", []))
			if r.has_area() and r.get_center().distance_to(sp) <= bd:
				bd = r.get_center().distance_to(sp)
				best = r.get_center()
	return best


func _tick_entry() -> void:
	if _arrive_t < ENTRY_DELAY_S or LxHudFx.is_ceremony_active():
		return
	var wp: Vector2 = (Lx.player as Node2D).global_position
	if wp.distance_to(_door) < ENTRY_CLEAR_R and _arrive_t < ENTRY_MAX_WAIT_S:
		return
	spawn_keeper()


func spawn_keeper() -> LxCurfewKeeperBrain:
	var w: Node = Lx.world
	if w == null or not w.has_method("spawn_enemy"):
		return null
	var b: Rect2 = w.call("get_bounds") as Rect2 if w.has_method("get_bounds") else Rect2(0.0, 0.0, 320.0, 180.0)
	var p: Vector2 = _door
	if not p.is_finite():
		p = _entry_door()
	p = Vector2(clampf(p.x, b.position.x + 16.0, b.end.x - 16.0), clampf(p.y, b.position.y + 16.0, b.end.y - 16.0))
	if w.has_method("find_nearest_safe_point"):
		p = w.call("find_nearest_safe_point", p) as Vector2
	var wp: Vector2 = (Lx.player as Node2D).global_position
	var yard: Array = [b.position.x, b.position.y, b.size.x, b.size.y]
	var spec: Dictionary = {"kind": "curfew_keeper", "id": KEEPER_ID, "zone": "demo_hunt", "shard_drop": 0,
		"pos": [p.x, p.y], "facing": (wp - p).angle(), "territory": yard, "watch": yard}
	var k: LxCurfewKeeperBrain = w.call("spawn_enemy", spec) as LxCurfewKeeperBrain
	if k == null:
		return null
	k.set_meta(&"lx_hunt", true)
	k.set_meta(&"lx_spare", _on_keeper_spared)
	var sv: Variant = Lx.state.world_vars.get(VAR_KEY, {})
	if sv is Dictionary and (sv as Dictionary).has("hp"):
		k.hp = clampf(float((sv as Dictionary)["hp"]), 1.0, k.max_hp)
		k.phase = clampi(int((sv as Dictionary).get("phase", 1)), 1, 2)
	keeper = k
	entries += 1
	_last_ground = p
	_flee_npcs(p)
	LxPlaytestLog.note("hunt_entry", {"region": Lx.state.region_id, "hp": snappedf(k.hp, 0.1)})
	if Lx.player is LxWick:
		(Lx.player as LxWick).spawn_ring(p, 4.0, 30.0, 0.4, LxPalette.color("night"), 2.0)
	return k


## In a hunt room the whole room is his yard, sky and void included: he must never stand over the void (blind round 3:
## he hovered over the starfield off the forecourt). While he is on the ground (not mid-leap) and his feet are over a
## lethal or solid tile, he is put back where he last stood on walkable ground. Moves and timings are untouched.
func _keep_on_ground() -> void:
	var k: LxCurfewKeeperBrain = keeper
	var w: Node = Lx.world
	if k.state == LxEnemyBrain.State.DEAD or not w.has_method("is_point_safe"):
		return
	if k.moves != null and bool(k.moves.call("is_airborne")):
		return
	if bool(w.call("is_point_safe", k.pos)):
		_last_ground = k.pos
		return
	var back: Vector2 = _last_ground if _last_ground.is_finite() else (w.call("find_nearest_safe_point", k.pos) as Vector2)
	k.pos = back
	k.position = back.round()
	ground_fixes += 1


## Town folk don't stand by while he slams the cobbles: a start, then they hurry off toward the nearest way out and
## are gone (for this visit: they are back when the room loads again).
func _flee_npcs(from: Vector2) -> void:
	var w: Node = Lx.world
	if w == null or not w.has_method("get_interactables"):
		return
	for it_v: Variant in (w.call("get_interactables") as Array):
		if not (it_v is LxInteractable) or not is_instance_valid(it_v) or (it_v as LxInteractable).kind != "npc":
			continue
		var it: LxInteractable = it_v as LxInteractable
		if not it.visible:
			continue
		var away: Vector2 = (it.pos - from).normalized() if it.pos.distance_to(from) > 1.0 else Vector2.LEFT
		_npcs.append({"it": it, "dir": away, "t": 0.0})
		it.set_meta(&"lx_fleeing", true) # no talking or wandering while they run (npc.gd)
		it.active = false
		if Lx.player is LxWick:
			(Lx.player as LxWick).spawn_sparks(it.pos + Vector2(0.0, -16.0), Vector2.UP, 4, LxPalette.color("cream"), 20.0, 50.0, 0.3)


func _tick_npcs(dt: float) -> void:
	var w: Node = Lx.world
	for i: int in range(_npcs.size() - 1, -1, -1):
		var e: Dictionary = _npcs[i]
		var it: Variant = e["it"]
		if not is_instance_valid(it):
			_npcs.remove_at(i)
			continue
		var n: LxInteractable = it as LxInteractable
		e["t"] = float(e["t"]) + dt
		var step: Vector2 = (e["dir"] as Vector2) * NPC_FLEE_SPEED * dt
		var to: Vector2 = n.pos + step
		if w != null and w.has_method("collide"):
			to = w.call("collide", to, 4.0) as Vector2
		n.pos = to
		n.global_position = to.round()
		n.modulate.a = clampf(1.0 - (float(e["t"]) - NPC_FLEE_S * 0.5) / (NPC_FLEE_S * 0.5), 0.0, 1.0)
		if float(e["t"]) >= NPC_FLEE_S:
			n.set_meta(&"lx_fled", true) # gone for this visit (npc.gd keeps it hidden)
			n.visible = false
			npcs_fled += 1
			_npcs.remove_at(i)


## Where the edge marker points (INF = no marker): he is awake in this room and off camera.
func mark_target() -> Vector2:
	if not hunting() or scene_playing() or keeper == null or not is_instance_valid(keeper):
		return Vector2.INF
	var k: LxCurfewKeeperBrain = keeper
	if k.state == LxEnemyBrain.State.ROUTINE or k.state == LxEnemyBrain.State.DEAD or not _in_play():
		return Vector2.INF
	if Lx.camera == null or not is_instance_valid(Lx.camera) or Lx.camera.is_on_screen(k.pos + Vector2(0.0, -20.0), -6.0):
		return Vector2.INF
	return k.pos + Vector2(0.0, -20.0)


func _save_keeper() -> void:
	if keeper.state != LxEnemyBrain.State.DEAD:
		Lx.state.world_vars[VAR_KEY] = {"hp": snappedf(keeper.hp, 0.01), "phase": keeper.phase}


## Stalking but making no ground on Wick (a wall or furniture between them): he sinks into the dark and steps out of it
## nearer, on clear ground with a clear line to Wick. Never mid-attack, never onto Wick (STEP_R away).
func _tick_stuck(dt: float) -> void:
	var k: LxCurfewKeeperBrain = keeper
	var ready: bool = k.state == LxEnemyBrain.State.POSITION or k.state == LxEnemyBrain.State.WAIT_TOKEN
	var wp: Vector2 = (Lx.player as Node2D).global_position
	if not ready or k.pos.distance_to(wp) < STEP_R - 16.0:
		_stuck_t = 0.0
		_stuck_at = k.pos
		return
	if not _stuck_at.is_finite() or k.pos.distance_to(_stuck_at) > 10.0:
		_stuck_at = k.pos
		_stuck_t = 0.0
		return
	_stuck_t += dt
	if _stuck_t < STUCK_S:
		return
	_stuck_t = 0.0
	var w: Node = Lx.world
	var best: Vector2 = Vector2.INF
	for i: int in range(16):
		var c: Vector2 = wp + Vector2.from_angle(TAU * float(i) / 16.0) * STEP_R
		if w.has_method("is_point_safe") and not bool(w.call("is_point_safe", c)):
			continue
		if w.has_method("clear_view") and not bool(w.call("clear_view", c, wp)):
			continue
		if not best.is_finite() or c.distance_to(k.pos) < best.distance_to(k.pos):
			best = c
	if not best.is_finite():
		return
	if Lx.player is LxWick:
		var wk: LxWick = Lx.player as LxWick
		wk.spawn_ring(k.pos, 4.0, 26.0, 0.35, LxPalette.color("void"), 2.0)
		wk.spawn_ring(best, 26.0, 4.0, 0.35, LxPalette.color("night"), 2.0)
	k.pos = best
	k.position = best.round()
	k.facing = (wp - best).angle()
	_stuck_at = best
	k.emit_sfx("keeper_idle")


# ---- the end: the steal ------------------------------------------------------------------------------------

func _on_keeper_spared() -> void:
	begin_steal("keeper")


## Either route (the Keeper's last sliver struck, or Wick's last heart): he runs in and takes the light.
func begin_steal(route: String) -> void:
	if steal != null and is_instance_valid(steal):
		return
	if keeper == null or not is_instance_valid(keeper):
		return
	LxPlaytestLog.note("hunt_steal", {"route": route, "region": Lx.state.region_id})
	var s: Node = (load("res://luxel/core/demo_steal.gd") as GDScript).new() as Node
	s.set("keeper", keeper)
	s.set("route", route)
	s.set("on_done", _on_steal_done)
	steal = s
	add_child(s)


func _on_steal_done() -> void:
	Lx.state.story_flags[FLAG_DONE] = true
	if Lx.events != null:
		Lx.events.save_requested.emit(FLAG_DONE)
	var demo: Node = get_parent()
	if demo != null and demo.has_method("show_thanks"):
		demo.call("show_thanks", false)


## A small mark on the screen edge pointing at him while he is off camera (his eye in a dark notch, an arrow tip).
class _EdgeMark extends Node2D:
	var owner_hunt: Object = null

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if owner_hunt == null:
			return
		var tgt: Vector2 = owner_hunt.call("mark_target") as Vector2
		if not tgt.is_finite():
			return
		var vp: Viewport = get_viewport()
		var xf: Transform2D = vp.get_canvas_transform()
		var sp: Vector2 = xf * tgt
		var sr: Rect2 = vp.get_visible_rect()
		if LxView.look: # the wide look: this layer is drawn at the UI scale (round 2, UI.md); classic left as it was
			sp = LxView.world_to_ui(self, tgt)
			sr = LxView.screen_rect(self)
		var mid: Vector2 = sr.get_center()
		var d: Vector2 = sp - mid
		if d.length() < 1.0:
			return
		var inner: Rect2 = sr.grow(-10.0)
		var sx: float = (inner.size.x * 0.5) / maxf(absf(d.x), 0.001)
		var sy: float = (inner.size.y * 0.5) / maxf(absf(d.y), 0.001)
		var p: Vector2 = (mid + d * minf(sx, sy)).round()
		var dir: Vector2 = d.normalized()
		var blink: bool = LxHudFx.flash_reduced() or int(Time.get_ticks_msec() / 280) % 2 == 0
		var tip: Vector2 = (p + dir * 7.0).round()
		var side: Vector2 = Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip + dir, p + dir * 2.0 + side * 4.0, p + dir * 2.0 - side * 4.0]), LxPalette.color("void"))
		draw_colored_polygon(PackedVector2Array([tip, p + dir * 3.0 + side * 3.0, p + dir * 3.0 - side * 3.0]), LxPalette.color("wine"))
		draw_rect(Rect2(p - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), LxPalette.color("void"))
		draw_rect(Rect2(p - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), LxPalette.color("night"))
		draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), LxPalette.color("cream" if blink else "gold"))
