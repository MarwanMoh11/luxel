class_name LxArcadePayout
extends RefCounted
## Shards the Arcade sends home to Bell Isle. A night started from the island's lantern booth (LxArcade.launch
## ("booth")) earns shards for the main game by how long Wick lasted, how many he put out and the minute bosses he
## beat; a night started from the title earns none. The amount waits in the Arcade's own file ([payout] pending, so
## quitting before collecting loses nothing) until the booth takes it when Wick is back (take()) and pays it with
## the main game's shard burst.
## Limits, so the Arcade can't buy out the island's shop (640 shards in all): 45 a night at most, 60 for a dawn, and
## at most SAVE_CAP for one save's whole game (a new game in that slot starts again from 0).

const ORIGINS_PAID: Array[String] = ["booth", "island"] ## launches from inside the main game
const PER_MINUTE := 2.5
const KILLS_PER_SHARD := 300
const KILL_SHARDS_MAX := 8
const PER_BOSS := 5
const NIGHT_MAX := 45 ## a night that ends before the dawn
const DAWN := 60 ## the dawn pays this, always the most a night can earn
const SAVE_CAP := 240 ## one save's whole game


## True if a night opened from `origin` pays Bell Isle.
static func pays(origin: String) -> bool:
	return ORIGINS_PAID.has(origin)


## The shards a night's summary is worth before the save's cap.
static func worth(summary: Dictionary) -> int:
	if bool(summary.get("won", false)):
		return DAWN
	var minutes := float(summary.get("time", 0.0)) / 60.0
	var kill_part := mini(int(summary.get("kills", 0)) / KILLS_PER_SHARD, KILL_SHARDS_MAX)
	var bosses := int(summary.get("bosses_n", -1))
	if bosses < 0:
		var b: Variant = summary.get("bosses_killed", 0)
		bosses = (b as Array).size() if b is Array else ((b as Dictionary).size() if b is Dictionary else int(b))
	var n := int(floorf(minutes * PER_MINUTE)) + kill_part + PER_BOSS * bosses
	return clampi(n, 0, NIGHT_MAX)


## A night ended: works out its shards for a night launched from `origin`, adds them to the pending pile and returns
## {"shards": paid this night, "worth": before the cap, "full": true if the save's cap cut it}. Nothing for the title.
static func note_night(summary: Dictionary, origin: String) -> Dictionary:
	if not pays(origin):
		return {"shards": 0, "worth": 0, "full": false}
	var w := worth(summary)
	var key := _save_key()
	_new_game_check(key)
	var given := int(LxArcade.value("payout", "given_" + key, 0))
	var n := clampi(w, 0, maxi(SAVE_CAP - given, 0))
	LxArcade.put("payout", "given_" + key, given + n)
	set_pending(pending() + n)
	return {"shards": n, "worth": w, "full": n < w}


static func pending() -> int:
	return int(LxArcade.value("payout", "pending", 0))


## Sets the amount waiting for Bell Isle (saved at once).
static func set_pending(n: int) -> void:
	LxArcade.put("payout", "pending", maxi(n, 0))
	LxArcade.flush()


## Hands over what waits and clears it (saved at once). The booth calls this when Wick is back.
static func take() -> int:
	var n := pending()
	if n > 0:
		set_pending(0)
	return n


## The save the shards count against: its file name (demo, jam and full games keep their own slots).
static func _save_key() -> String:
	if Lx.save == null or Lx.state == null or not Lx.save.has_method("slot_path"):
		return "none"
	var p: String = Lx.save.call("slot_path", int(str(Lx.state.slot_id)))
	return p.get_file().get_basename()


## A slot whose play time went back below what it had at the last payout is a new game: its count starts again.
static func _new_game_check(key: String) -> void:
	if Lx.state == null:
		return
	var t := float(Lx.state.play_time_s)
	var seen := float(LxArcade.value("payout", "time_" + key, -1.0))
	if seen >= 0.0 and t + 1.0 < seen:
		LxArcade.put("payout", "given_" + key, 0)
	LxArcade.put("payout", "time_" + key, t)
