class_name LxCollectCount
extends RefCounted
## D4M (blind round 2, item 9): a found collectible says how many and toward what, not just FOUND!.
##   LOST MOTH 2/4     (moths on this island; in the demo, the moths in the demo's rooms)
##   EMBER PIECE 3/8   (pieces toward the next heart; 8/8 on the piece that makes it)
##   KEEPER'S FLAME, with the door it opens.
## counted(id) returns "" for any other id, so callers fall back to the plain string.

static var _demo_moths: PackedStringArray = PackedStringArray()


static func counted(string_id: String) -> String:
	match string_id:
		"MOTH_CAUGHT":
			var mc: Vector2i = moths()
			if mc.y <= 0:
				return ""
			return LxStrings.fmt("CUE_MOTH_COUNT_FMT", [mini(mc.x, mc.y), mc.y])
		"CUE_EMBER_FOUND":
			if Lx.state == null:
				return ""
			# D11 UXBUGS item 3: the one heart track every EMBER PIECE (chest, Keeper, boss) joins; 0 = it just made a heart
			var per: int = maxi(1, int(Lx.get_decision("half_lanterns_per_heart", 8)))
			var n: int = int(Lx.state.half_lanterns)
			if n == 0:
				n = per
			return LxStrings.fmt("CUE_EMBER_COUNT_FMT", [n, per])
		"CUE_BOSS_KEY_FOUND":
			return LxStrings.text("CUE_BOSS_KEY_GOAL")
	return ""


## Moths caught / moths there are, on this island (the demo counts only the moths in its own rooms).
static func moths() -> Vector2i:
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	if LxDemo.active() and isl == LxDemo.ISLAND:
		var ids: PackedStringArray = demo_moth_ids()
		var got: int = 0
		for mid: String in ids:
			if LxQuests.current().is_moth_caught(mid):
				got += 1
		return Vector2i(got, ids.size())
	return LxQuests.current().get_moths_for_island(isl)


## The moth ids placed in the demo's rooms (read once from the rooms' files).
static func demo_moth_ids() -> PackedStringArray:
	if not _demo_moths.is_empty():
		return _demo_moths
	var rx := RegEx.new()
	rx.compile("\"(moth_1_[0-9]+)\"")
	var seen: Dictionary = {}
	for room: String in LxDemoSmoke.ROOMS:
		var path: String = "res://luxel/islands/1/%s.json" % room
		if not FileAccess.file_exists(path):
			continue
		var txt: String = FileAccess.get_file_as_string(path)
		for m: RegExMatch in rx.search_all(txt):
			seen[m.get_string(1)] = true
	var out: PackedStringArray = PackedStringArray()
	for k: Variant in seen.keys():
		out.append(str(k))
	out.sort()
	_demo_moths = out
	return out
