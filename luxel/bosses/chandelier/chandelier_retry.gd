extends RefCounted
## The Chandelier's phase checkpoint inside one visit (Marwan, D7 / BOSS-6): a death in the ballroom keeps the guy
## chains Wick already snapped (and the wax it has lost down to that phase's floor); the retry starts from there. A
## fresh visit (walk out and back), a save reload, a new game or the boss's death all reset it. Tells, damage and
## hearts are untouched; only the progress survives.
## How "the same visit" is told apart: main.retry_from_death() bumps Lx.state.boss_retries["chandelier"] before it
## reloads the room; continuing a save or walking back in never does. The record is stamped with that count, so it
## applies only when exactly one retry has happened since it was written (then it is re-stamped for the next retry).
## Any build that doesn't match clears it, so an old visit's chains never leak into a new one.
## Static, in memory only (never saved).

static var _region: String = ""
static var _stamp: int = -1
static var _cut: PackedStringArray = PackedStringArray()
static var _hp: float = -1.0
static var applied: int = 0 # chains restored by the last build (tests read it)


static func _retries(b: LxBossBase) -> int:
	if Lx.state == null: return -1
	var key: String = b.boss_id if not b.boss_id.is_empty() else b.kind
	return int(Lx.state.boss_retries.get(key, 0))


static func _room() -> String:
	return "%d:%s" % [Lx.state.island_id, Lx.state.region_id] if Lx.state != null else ""


static func clear() -> void:
	_region = ""; _stamp = -1; _cut = PackedStringArray(); _hp = -1.0


## A guy chain snapped: remember it for this visit.
static func note_snap(b: LxChandelierBoss) -> void:
	if Lx.state == null: return
	if _region != _room() or _stamp != _retries(b):
		_cut = PackedStringArray()
	_region = _room(); _stamp = _retries(b)
	for c: Dictionary in b.chains:
		var id: String = str(c["id"])
		if bool(c["cut"]) and not _cut.has(id): _cut.append(id)
	_hp = b.hp


static func note_hp(b: LxChandelierBoss) -> void:
	if not _cut.is_empty() and _region == _room() and _stamp == _retries(b): _hp = b.hp


## Called once the chains are built: restore them after a death in this visit, else forget the record.
static func apply(b: LxChandelierBoss) -> void:
	applied = 0
	if _cut.is_empty() or Lx.state == null: return
	var now: int = _retries(b)
	if _region != _room() or now != _stamp + 1:
		clear(); return
	_stamp = now
	for c: Dictionary in b.chains:
		if _cut.has(str(c["id"])) and not bool(c["cut"]):
			c["cut"] = true; applied += 1
	if applied <= 0: return
	if _hp > 0.0: b.hp = clampf(_hp, b._hp_floor(), b.max_hp)
	var np: int = b._phase_for_chains()
	if np > b.phase: b._pending_phase = np # the phase shift (and its blackout) plays once the intro is done
