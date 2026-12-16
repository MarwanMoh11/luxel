class_name LxReticleGlyph
extends RefCounted
## The manual-aim reticle's glyph with the lantern in hand: range ring, arms, centre pin and the ready pips (zip,
## beam, counter, sunflare, biome buffs). Moved out of ui_root.gd (2026-12-15) to keep it under 600 lines.


static func draw(n: CanvasItem, pos: Vector2, sz: int, col: Color, cfg: Dictionary) -> void:
	LxReticleRange.draw(n, pos, Lx.input != null and Lx.input.last_device == "gamepad")
	var arm: float = float(sz + 2)
	var gap: float = float(sz + 1)
	var zip_ready: bool = false
	var lan_stolen: bool = false
	var beam_ready: bool = false
	var sunflare_ready: bool = false
	var counter_ready: bool = false
	if Lx.player != null and is_instance_valid(Lx.player):
		var mz: Variant = Lx.player.get("muzzle_t")
		if (mz is float or mz is int) and float(mz) > 0.0:
			gap += 1.0
		if Lx.player.has_method("beam_charge_progress"):
			var bp: float = float(Lx.player.call("beam_charge_progress"))
			if bp > 0.01:
				gap = maxf(1.0, roundf(gap + lerpf(2.0, -1.0, bp)))
				beam_ready = bp >= 0.999
		var md_v: Variant = Lx.player.get("move_dash")
		if is_instance_valid(md_v) and md_v is Object:
			var ct_v: Variant = (md_v as Object).get("counter_t")
			counter_ready = (ct_v is float or ct_v is int) and float(ct_v) > 0.0
		var sf_v: Variant = Lx.player.get("move_sunflare")
		if is_instance_valid(sf_v) and sf_v is Object and (sf_v as Object).has_method("can_use"):
			sunflare_ready = bool((sf_v as Object).call("can_use"))
		var lan_v: Variant = Lx.player.get("lantern")
		if is_instance_valid(lan_v) and lan_v is Object:
			if (lan_v as Object).has_method("is_lure_active"):
				zip_ready = bool((lan_v as Object).call("is_lure_active"))
			lan_stolen = int((lan_v as Object).get("state")) == 4
	var outline: Color = LxPalette.PAL["night"]
	var cream: Color = LxPalette.PAL["cream"]
	var draw_col: Color = LxPalette.PAL["coral"] if lan_stolen else (cream if beam_ready else (LxPalette.PAL["apricot"] if zip_ready else col))
	var arms: Array[Rect2] = [
		Rect2(pos.x - gap - arm, pos.y, arm, 1.0),
		Rect2(pos.x + 1.0 + gap, pos.y, arm, 1.0),
		Rect2(pos.x, pos.y - gap - arm, 1.0, arm),
		Rect2(pos.x, pos.y + 1.0 + gap, 1.0, arm),
	]
	if sz == 3:
		arms.append(Rect2(pos.x - gap - arm + 1.0, pos.y - 1.0, arm - 2.0, 3.0))
		arms.append(Rect2(pos.x + 2.0 + gap, pos.y - 1.0, arm - 2.0, 3.0))
		arms.append(Rect2(pos.x - 1.0, pos.y - gap - arm + 1.0, 3.0, arm - 2.0))
		arms.append(Rect2(pos.x - 1.0, pos.y + 2.0 + gap, 3.0, arm - 2.0))
	if sz >= 2 or zip_ready or lan_stolen:
		var d: float = float(sz + 1)
		for corner: Vector2 in [
			Vector2(-d, -d), Vector2(d, -d),
			Vector2(-d, d), Vector2(d, d),
		]:
			arms.append(Rect2(pos + corner, Vector2(1.0, 1.0)))
	for r: Rect2 in arms:
		n.draw_rect(r.grow(1.0), outline)
	for r: Rect2 in arms:
		n.draw_rect(r, draw_col)
	if sz == 3:
		n.draw_rect(Rect2(pos.x - gap - arm + 2.0, pos.y, arm - 3.0, 1.0), cream)
		n.draw_rect(Rect2(pos.x + 2.0 + gap, pos.y, arm - 3.0, 1.0), cream)
		n.draw_rect(Rect2(pos.x, pos.y - gap - arm + 2.0, 1.0, arm - 3.0), cream)
		n.draw_rect(Rect2(pos.x, pos.y + 2.0 + gap, 1.0, arm - 3.0), cream)
	# Dark-outlined center pinpoint stays razor-sharp on bright stone and dark floors.
	n.draw_rect(Rect2(pos.x - 1.0, pos.y, 3.0, 1.0), outline)
	n.draw_rect(Rect2(pos.x, pos.y - 1.0, 1.0, 3.0), outline)
	n.draw_rect(Rect2(pos.x, pos.y, 1.0, 1.0), cream)
	if counter_ready and not lan_stolen:
		var cd: float = gap + 2.0
		for cp: Vector2 in [Vector2(-cd, -cd), Vector2(cd, -cd), Vector2(-cd, cd), Vector2(cd, cd)]:
			n.draw_rect(Rect2(pos + cp - Vector2.ONE, Vector2(3.0, 3.0)), outline)
			n.draw_rect(Rect2(pos + cp, Vector2(1.0, 1.0)), LxPalette.PAL["ice"])
	if sunflare_ready and not lan_stolen:
		var no_flash: bool = bool(cfg.get("flash_reduction", false))
		var sf_col: Color = LxPalette.PAL["gold"] if (no_flash or true) else cream # steady (D3_UI.md)
		var sd: float = gap + arm + 2.0
		for sp: Vector2 in [Vector2(-sd, 0.0), Vector2(sd, 0.0), Vector2(0.0, -sd), Vector2(0.0, sd)]:
			n.draw_rect(Rect2(pos + sp - Vector2.ONE, Vector2(3.0, 3.0)), outline)
			n.draw_rect(Rect2(pos + sp, Vector2(1.0, 1.0)), sf_col)
	var biome_col: Color = biome_color()
	if biome_col.a > 0.5 and not lan_stolen:
		var no_flash_b: bool = bool(cfg.get("flash_reduction", false))
		var tick_b: int = 0 if no_flash_b else 0 # steady pips (was a 1.2 Hz swap)
		var bd: float = gap + 4.0
		var b_pts: Array[Vector2] = [Vector2(-bd, -bd), Vector2(bd, -bd), Vector2(-bd, bd), Vector2(bd, bd)]
		for bi: int in range(b_pts.size()):
			var bp: Vector2 = b_pts[bi]
			var pip_c: Color = cream if (not no_flash_b and ((bi + tick_b) % 2 == 0)) else biome_col
			n.draw_rect(Rect2(pos + bp - Vector2.ONE, Vector2(3.0, 3.0)), outline)
			n.draw_rect(Rect2(pos + bp, Vector2(1.0, 1.0)), pip_c)


static func biome_color() -> Color:
	var rules: LxBiomeRules = LxBiomeRules.active_instance
	var mech: LxBiomeMechanics = LxBiomeMechanics.active_instance
	if rules != null and is_instance_valid(rules):
		if rules.beam_buff_t > 0.0: return LxPalette.PAL["ice"]
		if rules.starlight_surge_t > 0.0: return LxPalette.PAL["sky"]
	if mech != null and is_instance_valid(mech):
		if mech.molten_charges > 0: return LxPalette.PAL["coral"]
		if mech.tailwind_t > 0.0: return LxPalette.PAL["rose"]
		if mech.mirror_echo_active and rules != null and is_instance_valid(rules) and rules.lunar_phase > 0.65: return LxPalette.PAL["ice"]
		if mech.dawn_seals_broken > 0 and rules != null and is_instance_valid(rules) and rules.island_id == 8: return LxPalette.PAL["gold"]
	return Color(0.0, 0.0, 0.0, 0.0)
