extends RefCounted
## The temporary kits reuse the player's bindings without unlocking permanent island moves.

static func cooling(mid: String, kit: LxSuperLantern) -> bool:
	if kit != null:
		if mid == "sunflare":
			return kit.super_charge < 50.0 or (Lx.player as LxWick).move_sunflare.cooldown_left > 0.0
		if mid == "throw":
			return kit.sim.bomb.state == LxSuperBomb.State.SWALLOWED
	elif mid == "throw" and LxFists.active():
		var fists := LxFists._existing(Lx.player)
		return fists != null and fists.heavy_cool > 0.0
	return false


## The broken chain kit (FINALE2): LMB lash = a whip of links curling to a gold tip, RMB wrap = the loose end
## flying out to an open snare loop. 2 px links on the pixel grid with a void underlay, like the chain in play.
static func draw(ci: CanvasItem, mid: String, at: Vector2, dim: bool, kit: LxSuperLantern) -> bool:
	var chain := LxFists.active() and mid in ["bolt", "throw"]
	if not chain and kit == null:
		return false
	var cream := LxPalette.color("stone" if dim else "cream")
	var lime := LxPalette.color("mauve" if dim else "lime")
	var gold := LxPalette.color("mauve" if dim else "gold")
	if chain:
		if mid == "throw":
			_guard_slot(ci, at + Vector2(21, 0))
		var void_c := LxPalette.color("void")
		var link_a := LxPalette.color("dusk" if dim else "stone")
		var link_b := LxPalette.color("night" if dim else "mauve")
		var links: Array[Vector2] = []
		# Wrap: an open snare loop with its gap toward Wick's side.
		var loop: Array[Rect2] = []
		if mid == "bolt":
			links.assign([Vector2(0, 7), Vector2(2, 6), Vector2(4, 4), Vector2(6, 3), Vector2(8, 3)])
		else:
			links.assign([Vector2(0, 5), Vector2(2, 5), Vector2(4, 5)])
			loop.assign([Rect2(7, 2, 3, 1), Rect2(7, 8, 3, 1), Rect2(10, 3, 1, 5), Rect2(6, 3, 1, 1), Rect2(6, 7, 1, 1)])
		for p: Vector2 in links:
			ci.draw_rect(Rect2(at + p - Vector2.ONE, Vector2(4, 4)), void_c)
		for r: Rect2 in loop:
			ci.draw_rect(Rect2(at + r.position - Vector2.ONE, r.size + Vector2(2, 2)), void_c)
		for i: int in links.size():
			ci.draw_rect(Rect2(at + links[i], Vector2(2, 2)), link_a if i % 2 == 0 else link_b)
		if mid == "bolt":
			ci.draw_rect(Rect2(at + Vector2(10, 2), Vector2(1, 2)), gold)
			ci.draw_rect(Rect2(at + Vector2(10, 1), Vector2(1, 1)), cream)
			ci.draw_rect(Rect2(at + Vector2(7, 0), Vector2(3, 1)), cream)
		else:
			for r: Rect2 in loop:
				ci.draw_rect(Rect2(at + r.position, r.size), link_a)
			ci.draw_rect(Rect2(at + Vector2(10, 4), Vector2(1, 2)), gold)
			ci.draw_rect(Rect2(at + Vector2(9, 2), Vector2(1, 1)), cream)
		return true
	match mid:
		"bolt":
			for i: int in range(-1, 2):
				var head := at + Vector2(8 - 2 * absi(i), 4 + 3 * i)
				ci.draw_rect(Rect2(head - Vector2(4, i), Vector2(4, 1)), lime)
				ci.draw_rect(Rect2(head - Vector2(1, 1), Vector2(3, 3)), gold)
				ci.draw_rect(Rect2(head, Vector2.ONE), cream)
		"beam":
			for i: int in 3:
				var tip := at + Vector2(3 + i * 3, 5 - i * 2)
				for j: int in 3:
					ci.draw_rect(Rect2(tip + Vector2(-j - 1, j), Vector2(2, 1)), lime)
				ci.draw_rect(Rect2(tip, Vector2(2, 2)), cream)
		"throw":
			ci.draw_rect(Rect2(at + Vector2(3, 1), Vector2(5, 7)), gold)
			ci.draw_rect(Rect2(at + Vector2(2, 2), Vector2(7, 5)), gold)
			ci.draw_rect(Rect2(at + Vector2(4, 3), Vector2(3, 3)), cream)
			ci.draw_rect(Rect2(at + Vector2(8, 0), Vector2(3, 2)), lime)
		"sunflare":
			LxHudOverlays.draw_move_icon(ci, mid, at, gold, dim)
			ci.draw_rect(Rect2(at + Vector2(0, 8), Vector2(11, 1)), LxPalette.color("dusk"))
			ci.draw_rect(Rect2(at + Vector2(0, 8), Vector2(roundf(11 * kit.get_charge_ratio()), 1)), LxPalette.color("lime"))
		_:
			return false
	return true


## The Hollow always has exactly three ordinary slots in HUD order
## (lash, dash, wrap). Its temporary guard goes beside wrap, with the
## player's own binding. Never grant the permanent Lens to show its key.
static func _guard_slot(ci: CanvasItem, at: Vector2) -> void:
	var s := LxFists._existing(Lx.player)
	if s == null or not is_instance_valid(s.guard) or Lx.input == null:
		return
	var live := s.move in [LxFists.Move.PARRY, LxFists.Move.PARRY_SNAP] and s.phase == LxFists.Phase.ACTIVE
	var dim := not live and (s.guard.cool > 0.0 or (s.move in [LxFists.Move.WRAP, LxFists.Move.YANK] and s.phase != LxFists.Phase.RECOVER))
	var box := Rect2(at - Vector2(2, 2), Vector2(15, 13))
	LxPixelFont.draw_panel(ci, box, "void" if dim else "night", "dusk" if dim else ("gold" if live else "ice"), "void")
	LxChainParry.shield(ci, at, live, dim)
	var text := LxStrings.sanitize(Lx.input.get_glyph(LxChainParry.ACTION).to_upper(), 5)
	ci.draw_rect(Rect2(at + Vector2(-4, 11), Vector2(19, 7)), Color(LxPalette.color("void"), 0.72))
	LxPixelFont.draw_centered(ci, text, at.x + 5.5, at.y + 12.0, LxPalette.color("mauve" if dim else "cream"), 1)
