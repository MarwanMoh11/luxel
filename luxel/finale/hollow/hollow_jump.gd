class_name LxHollowJump
extends RefCounted
## Debug rehearsals enter through the normal region loader, with the same kit and story as the hunt.


## `lay_at` (pull only; checks): the lantern lies loose there first, as if thrown, so the steal runs it down.
static func run(stage: String, lay_at: Vector2 = Vector2.INF) -> void:
	if not LxFinale.enabled() or not Lx.save.debug_mode:
		return
	var main := Lx.root as LxMain
	main.start_new_game(1, false)
	for key: String in ["lantern_picked_up", "firefly_joined", LxDemo.FLAG_ARCH_CAVED, LxDemo.FLAG_ARCH_CLEARED,
			LxDemo.FLAG_DONE, LxDemo.FLAG_HOME, LxDemo.FLAG_DOOR_SEEN, LxDemoHunt.FLAG_BELL_SEEN]:
		Lx.state.story_flags[key] = true
	for beacon: String in ["beacon_orchard", "beacon_observatory", "beacon_bridge"]:
		Lx.state.story_flags[beacon] = true
		if not Lx.state.lit_beacons.has(beacon):
			Lx.state.lit_beacons.append(beacon)
	for move: String in ["bolt", "throw", "dash"]:
		Lx.state.unlocked_moves[move] = true # as a player arrives: long learned (no "new move" card over the scene)
	(Lx.player as LxWick).sync_unlocks_from_state()
	if stage == "fall":
		main.load_island_region(1, LxDemoHunt.START_REGION, Vector2(288, 104))
		LxHollow.current().start_fall(null)
		return
	if stage == "pull": # the real thing: the hunt on, the Keeper beside Wick, the steal fired as the killing blow would
		main.load_island_region(1, LxDemoHunt.START_REGION, Vector2(288, 104))
		Lx.state.story_flags[LxDemoHunt.FLAG_HUNT] = true
		Lx.state.world_vars[LxDemoHunt.VAR_KEY] = {}
		var hunt := LxDemoHunt.current
		var k := hunt.spawn_keeper()
		if k != null:
			var w := Lx.world as LxRegionLoader
			k.pos = w.find_nearest_safe_point(Vector2(400, 112))
			k.position = k.pos
		var lan := (Lx.player as LxWick).lantern
		if lay_at.is_finite() and lan != null:
			lan.state = LxLantern.State.HANGING
			lan.pos = lay_at
			lan.prev_pos = lay_at
			lan.global_position = lay_at.round()
		hunt.begin_steal("wick") # this frame: the forecourt's lamps are still lit, so they die in the pull
		return
	if stage == "crawl":
		LxHollow.current()._land_in_r1()
		return
	var n := 5 if stage in ["lantern", "reunite"] else int(stage.right(1))
	for i: int in range(1, n):
		Lx.state.story_flags["fin_hollow_r%d" % i] = true
	Lx.state.story_flags[LxFinale.FLAG_LOST] = true
	Lx.state.story_flags[LxHollow.FLAG_FALL_SEEN] = true
	if stage in ["lantern", "reunite"]:
		Lx.state.story_flags[LxHollow.FLAG_MAW_DOWN] = true
		main.load_island_region(1, LxHollow.LAST_ROOM, Vector2(227, 240))
	else:
		main.load_island_region(1, LxHollow.ROOMS[n - 1])
