extends RefCounted
## What Pip shows in the Chandelier fight (1:manor_r11), asked through LxChandelierBoss.pip_hint (LxPipBossHints asks a
## brain first). Read-only: it only reads the boss and the room. Wordless; Pip never rings, shoots or opens anything.
## Each beat is shown once on its own (`intro`, 1.2 s after it comes up) the first time it comes up in each life (the key
## carries the death count), so a first-timer and a player back from a death both see it early; after that Pip waits to
## be stuck. The short windows (a brittle chain, a hanging heart, a blackout) are new beats every time (the key carries
## the bell's ring count or the chains left): whoever hesitates 1.2 s in one sees it marked; a quick player never does.
##   war    the chains are cold: knock the War bell (its song makes them brittle)
##   bead   a bead of wax runs down to seal a link: the reticle on the bead
##   link   brittle: the reticle on the next link to crack, on the chain nearest to through
##   dusk   a chain is cracked through and slack: knock the Dusk bell (its brake is what lets her tear it)
##   heart  a chain torn, she hangs low: the reticle on her open heart
##   dark   the sconces are out (and no braked chain waits to be torn): knock the Dawn bell
##   king   the king chain alone: one key for the whole chord; Pip goes to the nearest bell whose song is missing
##   ground it has fallen for good: the reticle on its heart until it is done
## While a braked chain waits to be torn Pip shows nothing: she tears it on her next move, and Wick only has to live.

const HUM_KEY: String = "king"


static func hint(c: Object, wick: LxWick) -> Dictionary:
	if wick.dead:
		return {} # nothing while he is down: the next life's first beat is introduced again
	var life: String = "@%d" % (int(Lx.state.deaths) if Lx.state != null else 0)
	var left: int = int(c.call("corners_left"))
	var bpos: Vector2 = c.get("pos") as Vector2
	if bool(c.call("is_grounded")) or bool(c.get("chord_done")):
		return {"key": "ground" + life, "act": "shoot", "pos": bpos, "pace": 0.4, "intro": true, "bolt": true}
	if bool(c.call("heart_open")):
		return {"key": "heart%d%s" % [left, life], "act": "shoot", "pos": bpos, "pace": 0.2, "intro": true, "bolt": true}
	if bool(c.call("king_ready")):
		var missing: Array = c.call("answer_tones") as Array
		var want: String = _nearest_of(c, wick, missing) if not missing.is_empty() else ""
		if want.is_empty(): return {}
		var r: Dictionary = _ring(c, want, HUM_KEY + life)
		r["pace"] = 0.3
		r["intro"] = true
		return r
	var ans: Array = c.call("answer_tones") as Array
	if not bool(c.call("room_lit")):
		if not ans.has("dawn"): return {} # a braked chain waits to be torn: she does it herself
		var d: Dictionary = _ring(c, "dawn", "dark%d%s" % [_rings(c, "dawn"), life])
		d["pace"] = 0.25
		d["intro"] = true
		return d
	if ans.has("dusk"):
		var k: Dictionary = _ring(c, "dusk", "dusk%d_%d%s" % [left, _rings(c, "dusk"), life])
		k["pace"] = 0.3
		k["intro"] = true
		return k
	var bp: Vector2 = c.call("bead_pos") as Vector2
	if bp.is_finite():
		return {"key": "bead%d_%d%s" % [left, _rings(c, "war"), life], "act": "shoot", "pos": bp, "pace": 0.2, "intro": true, "bolt": true}
	if float(c.call("brittle_left")) > 0.0:
		var best: Vector2 = _link_spot(c, wick)
		if best.is_finite():
			return {"key": "chain%d_%d%s" % [left, _rings(c, "war"), life], "act": "shoot", "pos": best, "pace": 0.2, "intro": true, "bolt": true}
	var w: Dictionary = _ring(c, "war", "war" + life)
	w["pace"] = 0.5
	w["intro"] = true
	return w


static func _ring(c: Object, tone: String, key: String) -> Dictionary:
	var b: Variant = c.call("bell_of", tone)
	if not (b is LxInteractable) or not is_instance_valid(b):
		return {}
	return {"key": key, "act": "ring", "pos": (b as LxInteractable).global_position, "id": str((b as LxInteractable).id), "bolt": true}


static func _rings(c: Object, tone: String) -> int:
	var b: Variant = c.call("bell_of", tone)
	return int((b as Object).get("ring_count")) if b is Object and is_instance_valid(b) and (b as Object).get("ring_count") != null else 0


static func _nearest_of(c: Object, wick: LxWick, tones: Array) -> String:
	var best: String = ""
	var bd: float = INF
	for t: Variant in tones:
		var b: Variant = c.call("bell_of", str(t))
		if not (b is Node2D): continue
		var d: float = (b as Node2D).global_position.distance_to(wick.global_position)
		if d < bd:
			bd = d; best = str(t)
	return best


## The next link to crack: on the chain with the most damage already (finish one before starting the next), its
## weakest unbroken link.
static func _link_spot(c: Object, _wick: LxWick) -> Vector2:
	var best: Vector2 = Vector2.INF
	var best_dmg: float = -1.0
	for ch_v: Variant in (c.call("chain_list") as Array):
		var ch: Dictionary = ch_v as Dictionary
		if not bool(ch.get("shootable", true)) or bool(ch.get("through", false)):
			continue
		var dmg: float = float(ch.get("damage", 0.0))
		if dmg <= best_dmg: continue
		for l_v: Variant in (ch.get("links", []) as Array):
			var l: Dictionary = l_v as Dictionary
			if int(l["stage"]) < 3:
				best = l["pos"] as Vector2
				best_dmg = dmg
				break
	return best
