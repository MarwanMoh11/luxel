extends RefCounted
## Bolts against the Chandelier's chains (split out of brain.gd). Static: it reads and writes the brain's fields.
## D4J: a bolt on a brittle, lit guy chain cracks its nearest unbroken link a step (chandelier_ordeal.gd; consumed);
## on cold iron it clinks and flies on; a slack (cracked-through) chain lets it pass; a bolt on the running wax bead
## pops it. The king chain always clinks. The War bell threads its colour to a clinked guy chain (draw.gd draws it).
## It also keeps the in-visit retry record's hp fresh (chandelier_retry.gd).

const PAL: Dictionary = LxPalette.PAL
const Retry := preload("res://luxel/bosses/chandelier/chandelier_retry.gd")
const Ordeal := preload("res://luxel/bosses/chandelier/chandelier_ordeal.gd")
const BS := LxBossBase.BossState


static func tick(b: LxChandelierBoss, dt: float) -> void:
	b._king_flash = maxf(0.0, b._king_flash - dt)
	for c: Dictionary in b.chains:
		c["flash_t"] = maxf(0.0, float(c["flash_t"]) - dt)
	if b.engaged: Retry.note_hp(b)
	if not b.engaged or not (is_instance_valid(Lx.player) and Lx.player is LxWick): return
	var w: LxWick = Lx.player as LxWick
	var lit: bool = b.room_lit()
	var hp_pt: Vector2 = b.hook_point()
	for bi: int in range(w.bolts.size() - 1, -1, -1):
		var bv: Variant = w.bolts[bi]
		if bv == null: continue
		var bp: Vector2 = bv.get("pos") as Vector2
		var bdv: Variant = bv.get("dir")
		var bdir: Vector2 = (bdv as Vector2).normalized() if bdv is Vector2 else Vector2.ZERO
		var consumed: bool = false
		if lit and not b.grounded and b.ordeal.pop_bead_at(b, bp):
			w.bolts.remove_at(bi)
			continue
		if lit and not b.grounded:
			for c: Dictionary in b.chains:
				if bool(c["cut"]): continue
				var a_pt: Vector2 = hp_pt
				var hit_any: bool = false
				var cl: Vector2 = Vector2.INF
				for k: int in range(4): # the chain as drawn (a slack one sags): four short segments
					var u0: float = float(k) / 4.0
					var u1: float = float(k + 1) / 4.0
					var p0: Vector2 = Ordeal.chain_point(b, c, u0)
					var p1: Vector2 = Ordeal.chain_point(b, c, u1)
					var q: Vector2 = Geometry2D.get_closest_point_to_segment(bp, p0, p1)
					if q.distance_to(bp) <= LxChandelierBoss.CHAIN_HIT_PX:
						hit_any = true; cl = q
						break
				if not hit_any or cl.distance_to(a_pt) < 8.0: continue
				if Ordeal.through(c):
					b.cues.pass_slack(b, c, cl) # slack: the bolt passes through the sagging links (a ripple; Dusk is the answer)
					break
				if b.brittle_t > 0.0 and b.can_crack():
					consumed = b.ordeal.crack_at(b, c, cl, bdir)
					if consumed: c["flash_t"] = 0.06
				elif float(c["flash_t"]) <= 0.0:
					clink(b, c, cl, bdir) # cold iron: the dull deflect; the bolt flies on (so a shot at a bell still lands)
				break
		# the king chain rises straight up from the crown to the ceiling (drawn up to the floor's north edge): it clinks
		if not consumed and not b.grounded and not b.chord_done and lit and b._king_flash <= 0.0:
			var top: Vector2 = Vector2(hp_pt.x, king_top_y(b))
			if top.y < hp_pt.y - 10.0 and Geometry2D.get_closest_point_to_segment(bp, hp_pt + Vector2(0, -10), top).distance_to(bp) <= LxChandelierBoss.CHAIN_HIT_PX:
				b._king_flash = 0.12
				b._clinks += 1
				b.cues.dull(b, bp, bdir) # the king chain never breaks to a bolt: the dull deflect
		if consumed: w.bolts.remove_at(bi)


## Where the king chain is last seen: the dance floor's north edge (the arena's top), never over the terrace alcove.
static func king_top_y(b: LxChandelierBoss) -> float:
	var ar: Rect2 = b.get_arena_rect()
	return ar.position.y + 6.0 if ar.has_area() else b.hook_point().y - 120.0


## D4J feedback: a bolt on cold iron does nothing: the dull grey-blue deflect and tink (the Keeper's guard language).
static func clink(b: LxChandelierBoss, c: Dictionary, at: Vector2, dir: Vector2 = Vector2.ZERO) -> void:
	c["dull_at"] = b.ordeal.clock # D7: the bar icon greys for a beat (not now: War first)
	c["flash_t"] = 0.12; b._clinks += 1
	b.cues.dull(b, at, dir)
	# the War bell is tuned to its chains: it trembles and threads its colour to the struck link
	var bl: LxInteractable = b.bell_of("war")
	if bl != null and b._link_cd <= 0.0:
		b._link_cd = 0.5
		b.link_fx.append({"a": bl.pos + Vector2(0.0, -10.0), "b": at, "t": 0.0, "dur": 0.9, "col": "coral"})
		if "_swing_t" in bl: bl.set("_swing_t", 0.45)
		b.stage.play_sfx("prop_chime", bl.pos)


## D4H (blind review 3.7: ~18 s of shooting with no feedback before a player learns the cage turns hits): a bolt the
## cage turns rings on its bar: an ice spark and a glint where it struck (draw.gd), a high iron clink over the generic
## deflect's clank, and (at most every CAGE_CALL_S) the bell that answers her now trembles and threads to the cage:
## War while she hangs lit, Dawn in the blackout. Drawing and sound only: the hit was already turned (no rule changes).
const CAGE_CLINK_S: float = 0.22 # a stream of bolts chimes ~4 times a second, never per bolt (the hits stay quiet)
const CAGE_CALL_S: float = 2.6


static func cage_clink(b: LxChandelierBoss, hit: LxHit) -> void:
	var at: Vector2 = b.hook_point() + Vector2(0.0, 26.0)
	var n: Vector2 = Vector2.UP
	if hit != null and hit.has_meta(&"lx_contact"):
		at = hit.get_meta(&"lx_contact") as Vector2
		if hit.is_bolt() and LxGuardContact.enabled: # CHAND_DEFLECT: the glint and spark on the bar the bolt reached, not where it was decided
			var f: Dictionary = LxGuardContact.find(b, at, hit.dir)
			at = f["at"] as Vector2; n = f["n"] as Vector2
	b.cage_at = at
	if b._cage_clink_cd > 0.0:
		return
	b._cage_clink_cd = CAGE_CLINK_S
	spark(at, PAL["ice"] as Color, n)
	b.stage.play_sfx("prop_chime", at)
	if b._cage_call_cd > 0.0 or b.grounded or b.king_ready() or b.brittle_t > 0.0:
		return
	var bl: LxInteractable = b.bell_of("war" if b.room_lit() else "dawn")
	if bl == null:
		return
	b._cage_call_cd = CAGE_CALL_S
	b.link_fx.append({"a": bl.pos + Vector2(0.0, -10.0), "b": at, "t": 0.0, "dur": 1.1, "col": "coral" if b.room_lit() else "gold"})
	if "_swing_t" in bl: bl.set("_swing_t", 0.6)
	b.stage.play_sfx("prop_chime", bl.pos)


static func spark(at: Vector2, col: Color, n: Vector2 = Vector2.UP) -> void:
	if is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"): Lx.player.call("spawn_sparks", at, n, 5, col, 24.0, 70.0, 0.22)
