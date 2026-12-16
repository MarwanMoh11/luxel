extends RefCounted
## The high-score table: the ten best nights with three-letter initials, the character, the score, the time and
## whether the dawn came. Local only, in the Arcade's own file ([scores] in arcade.cfg; the jam build's and debug
## runs' files are their own, as LxArcade.path() picks them).
## [scores] carries its own `version` (TABLE_VERSION): a file without it is migrated once by seeding the table with
## the old best score (initials "---"), so a player's record is never dropped.
## A night that makes the table is written at once under the last initials used (so a quit mid-entry keeps it); the
## initials typed on the results then replace them (set_initials).

const SIZE := 10
const TABLE_VERSION := 1
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const DEFAULT_INITIALS := "AAA"
const SEED_INITIALS := "---"


## The table, best first. Each row: {"i": initials, "score", "time", "char", "dawn", "night", "id"}.
static func table() -> Array:
	_ensure()
	var t: Variant = LxArcade.value("scores", "table", [])
	return (t as Array).duplicate(true) if t is Array else []


static func _ensure() -> void:
	if int(LxArcade.value("scores", "version", 0)) >= TABLE_VERSION:
		return
	var rows: Array = []
	var best := int(LxArcade.record().get("best_score", 0))
	if best > 0:
		rows.append({"i": SEED_INITIALS, "score": best, "time": float(LxArcade.record().get("best_time", 0.0)),
			"char": "wick", "dawn": false, "night": "night", "id": 0})
	LxArcade.put("scores", "version", TABLE_VERSION)
	LxArcade.put("scores", "table", rows)
	LxArcade.put("scores", "next_id", 1)
	if LxArcade.unlocked() or best > 0:
		LxArcade.flush()


## 1..10 where `score` would rank, 0 when it doesn't make the table (a score of 0 never does).
static func rank_for(score: int) -> int:
	if score <= 0:
		return 0
	var t := table()
	for i in t.size():
		if score > int((t[i] as Dictionary).get("score", 0)):
			return i + 1
	return t.size() + 1 if t.size() < SIZE else 0


## Writes a night into the table under the last initials; returns {"rank": 1..10 or 0, "id": row id}.
static func submit(summary: Dictionary, character: String) -> Dictionary:
	var score := int(summary.get("score", 0))
	var rank := rank_for(score)
	if rank == 0:
		return {"rank": 0, "id": -1}
	var t := table()
	var id := int(LxArcade.value("scores", "next_id", 1))
	var row := {"i": last_initials(), "score": score, "time": float(summary.get("time", 0.0)), "char": character,
		"dawn": bool(summary.get("won", false)), "night": str(summary.get("night", "night")), "id": id}
	t.insert(rank - 1, row)
	while t.size() > SIZE:
		t.pop_back()
	LxArcade.put("scores", "table", t)
	LxArcade.put("scores", "next_id", id + 1)
	LxArcade.flush()
	return {"rank": rank, "id": id}


## Puts `initials` on row `id` and remembers them for the next entry.
static func set_initials(id: int, initials: String) -> void:
	var clean := _clean(initials)
	var t := table()
	for r in t:
		if int((r as Dictionary).get("id", -1)) == id:
			(r as Dictionary)["i"] = clean
	LxArcade.put("scores", "table", t)
	LxArcade.put("scores", "last", clean)
	LxArcade.flush()


static func last_initials() -> String:
	return _clean(str(LxArcade.value("scores", "last", DEFAULT_INITIALS)))


## Row `id`'s place in the table now (1..10, 0 if it fell off).
static func rank_of(id: int) -> int:
	var t := table()
	for i in t.size():
		if int((t[i] as Dictionary).get("id", -1)) == id:
			return i + 1
	return 0


static func _clean(s: String) -> String:
	var out := ""
	for ch in s.to_upper():
		if LETTERS.contains(ch):
			out += ch
	while out.length() < 3:
		out += "A"
	return out.substr(0, 3)
