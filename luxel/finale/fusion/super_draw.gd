class_name LxSuperDraw
extends Node2D
## World-space pixel-grid renderer (CanvasLayer 7, above darkness) for LxSuperLantern.
## Renders the reborn Pip-lime lantern in Wick's hand, explosive spread bolts, homing comets,
## flying/orbiting/swallowed Sun Bomb, Shift-dash Fire Trail, Nova rays, light pickups,
## and the recoil when the two beams trade ground. The clash itself is drawn above the cloak by beam_clash.gd.

const Beam := preload("res://luxel/finale/sky/beam_clash.gd")

var ctrl: LxSuperLantern = null
var beam_power: float = 0.0
var _last_pressure: float = -1.0
var _last_thrust: float = -1.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


# Trigger at most once per impact, even if more than one viewport draws the scene.
func _physics_process(dt: float) -> void:
	if not is_instance_valid(ctrl) or not ctrl.is_beam_clash_active():
		if _last_pressure >= 0.0:
			queue_redraw()
		beam_power = 0.0
		_last_pressure = -1.0
		_last_thrust = -1.0
		return
	if LxSkyWin.running():
		queue_redraw()
		return
	var reduced := LxHudFx.flash_reduced()
	var lit := ctrl.get_beam_push() > 0.05
	var rate: float = 3.0 if reduced else (6.0 if lit else 4.5)
	beam_power = move_toward(beam_power, 1.0 if lit else 0.0, rate * dt)
	var p: float = ctrl._clash_advantage
	var now: float = ctrl._clock
	if _last_pressure >= 0.0 and LxHudFx.shake_enabled() and not reduced and is_instance_valid(Lx.camera):
		if p < _last_pressure - 0.12:
			Lx.camera.add_kick(Vector2.DOWN, 2.6)
		elif lit and p > _last_pressure + 0.02 and now - _last_thrust > 0.45:
			Lx.camera.add_kick(Vector2.UP, 1.6)
			_last_thrust = now
	_last_pressure = p


func _draw() -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	# The burst is world-space, below this layer. Don't pop a second lamp
	# onto the white as soon as the kit releases the beam at the explosion.
	if LxSkyWin.running():
		var win := LxSkyWin.current()
		if win.t < LxSkyWin.T_REVEAL:
			if ctrl.is_beam_clash_active():
				Beam.draw_flood(self, win, LxHudFx.flash_reduced())
			return
	# Above the Keeper, in one pass including the raised lamp. The kit's old
	# hand sparks and charge pips would otherwise land at Wick's feet.
	if ctrl.is_beam_clash_active() and LxSkyFinale.running():
		return
	var wick: LxWick = ctrl._wick
	if wick == null or not is_instance_valid(wick) or not wick.visible:
		return
	var sim: LxSuperSim = ctrl.sim
	if sim == null:
		return
	var fred: bool = LxHudFx.flash_reduced()
	var t: float = ctrl._clock

	# 1. Dash Fire Trail patches
	_draw_fires(sim, t, fred)

	# 2. Swallowed-light pickup orbs
	_draw_pickups(sim, t, fred)

	# 3. Nova starburst rays
	if sim.nova_rays_t > 0.0:
		_draw_nova_rays(sim, fred)

	# 4. Reborn Super Lantern in Wick's hand (or mini Pip-lime spark when Sun Bomb is out)
	var hand: Vector2 = ctrl.get_hand_world()
	_draw_hand_lantern(hand, wick, sim, t, fred)

	# 5. Flying / Swallowed / Orbiting Sun Bomb
	_draw_sun_bomb(hand, sim, t, fred)

	# 6. Explosive spread bolts + homing Pip-comets
	_draw_bolts(sim, fred)
	_draw_comets(sim, fred)

	# 7. Shockwave rings, starburst explosions, sparks
	_draw_rings_bursts_sparks(sim, fred)


func _draw_fires(sim: LxSuperSim, t: float, fred: bool) -> void:
	for f: Dictionary in sim.fires:
		var pos: Vector2 = (f["pos"] as Vector2).round()
		var age: float = float(f["age"])
		var life: float = maxf(0.01, float(f["life"]))
		var u: float = clampf(age / life, 0.0, 1.0)
		var a: float = clampf(1.0 - maxf(0.0, (u - 0.65) / 0.35), 0.0, 1.0)
		var sd: float = float(f["seed"])
		var frame: int = int(floorf((t * (5.0 if fred else 11.0)) + sd)) % 4
		LxFusionArt.px_disc(self, pos + Vector2(0.0, 1.0), 6.0 * a, Color(LxFusionArt.C_APRICOT, 0.20 * a), true)
		LxFusionArt.draw_frame(self, "fire_ember.png", frame, 12, 12, pos + Vector2(0.0, -3.0), false, Color(1.0, 1.0, 1.0, a))


func _draw_pickups(sim: LxSuperSim, t: float, fred: bool) -> void:
	for p: Dictionary in sim.pickups:
		var pos: Vector2 = p["pos"] as Vector2
		var age: float = float(p["age"])
		var bob: float = 0.0 if fred else roundf(sin(t * 7.0 + age * 4.0) * 1.5)
		var c: Vector2 = (pos + Vector2(0.0, bob)).round()
		LxFusionArt.px_disc(self, c, 7.0, Color(LxFusionArt.C_LIME, 0.24 if fred else 0.34), true)
		LxFusionArt.draw_frame(self, "bolt_super.png", 3, 12, 12, c, false, Color.WHITE)


func _draw_hand_lantern(hand: Vector2, wick: LxWick, sim: LxSuperSim, t: float, fred: bool) -> void:
	var pulse: float = 0.0 if fred else sin(t * 8.0) * 1.4
	if sim.bomb_state == LxSuperSim.BombState.NONE:
		LxFusionArt.px_disc(self, hand, 10.0 + pulse, Color(LxFusionArt.C_LIME, 0.16 if fred else 0.24), true)
		var lf: int = int(floorf(t * 8.0)) % 4
		LxFusionArt.draw_frame(self, "super_lantern_hand.png", lf, 20, 16, hand, false, Color.WHITE)
	else:
		# Pip's fused lime-gold spark stays alive at Wick's hand while the Sun Bomb flies/orbits
		LxFusionArt.px_disc(self, hand, 5.0 + pulse * 0.5, Color(LxFusionArt.C_LIME, 0.30), true)
		LxFusionArt.px_rect(self, hand.x - 1.0, hand.y - 1.0, 3.0, 3.0, LxFusionArt.C_LIME)
		LxFusionArt.px_rect(self, hand.x, hand.y, 1.0, 1.0, LxFusionArt.C_CREAM)

	# Subtle Nova charge pip halo over Wick when Nova >= 50% ready
	var ratio: float = ctrl.get_charge_ratio()
	if ratio >= 0.50:
		var ready_full: bool = ratio >= 0.999
		var count: int = 3 if ready_full else 2
		var c_w: Vector2 = wick.global_position + Vector2(0.0, -7.0)
		for si: int in range(count):
			var sa: float = t * (2.2 if fred else 3.8) + float(si) * (TAU / float(count))
			var sp: Vector2 = (c_w + Vector2(cos(sa) * 11.0, sin(sa) * 6.0)).round()
			var col: Color = LxFusionArt.C_CREAM if (ready_full and si == 0) else LxFusionArt.C_LIME
			LxFusionArt.px_rect(self, sp.x, sp.y, 2.0 if ready_full else 1.0, 2.0 if ready_full else 1.0, col)

	# Nova windup inhale glow
	if sim.nova_windup_t > 0.0:
		var u: float = 1.0 - clampf(sim.nova_windup_t / LxSuperSim.NOVA_WINDUP_S, 0.0, 1.0)
		var c_n: Vector2 = wick.global_position + Vector2(0.0, -6.0)
		LxFusionArt.px_disc(self, c_n, lerpf(4.0, 14.0, u), Color(LxFusionArt.C_CREAM, 0.55 if fred else 0.80), false)


func _draw_sun_bomb(hand: Vector2, sim: LxSuperSim, t: float, fred: bool) -> void:
	if sim.bomb_state == LxSuperSim.BombState.NONE:
		return
	var bp: Vector2 = sim.bomb_pos.round()
	var sf: int = int(floorf(t * (7.0 if fred else 14.0))) % 4

	if sim.bomb_state == LxSuperSim.BombState.SWALLOWED:
		# Pulsing cracks bursting INSIDE the swallowing boss before detonation!
		var u: float = clampf(sim.bomb_timer / LxSuperSim.BOMB_SWALLOW_HOLD_S, 0.0, 1.0)
		LxFusionArt.px_disc(self, bp, lerpf(8.0, 18.0, u), Color(LxFusionArt.C_LIME, 0.45 if fred else 0.72), true)
		for ci: int in range(6):
			var ang: float = float(ci) * (TAU / 6.0) + u * 0.6
			var tip: Vector2 = bp + Vector2(cos(ang), sin(ang)) * lerpf(6.0, 26.0, u)
			LxFusionArt.px_line(self, bp, tip, LxFusionArt.C_LIME, 2)
			LxFusionArt.px_line(self, bp, bp.lerp(tip, 0.7), LxFusionArt.C_CREAM, 1)
		LxFusionArt.draw_frame(self, "super_lantern_sun.png", sf, 24, 24, bp, false, Color.WHITE)
		return

	# Dotted lime-gold tether from Wick to Sun Bomb
	var steps: int = 8
	for si: int in range(1, steps):
		var tp: Vector2 = hand.lerp(bp, float(si) / float(steps)).round()
		var tc: Color = LxFusionArt.C_LIME if (si + int(t * 12.0)) % 2 == 0 else LxFusionArt.C_GOLD
		LxFusionArt.px_rect(self, tp.x, tp.y, 1.0, 1.0, Color(tc, 0.72))

	# Outer solar corona glow + crisp Sun Bomb sprite
	LxFusionArt.px_disc(self, bp, 15.0, Color(LxFusionArt.C_GOLD, 0.16 if fred else 0.24), true)
	LxFusionArt.px_disc(self, bp, 10.0, Color(LxFusionArt.C_LIME, 0.20 if fred else 0.30), true)
	LxFusionArt.draw_frame(self, "super_lantern_sun.png", sf, 24, 24, bp, false, Color.WHITE)
	if sim.bomb_state == LxSuperSim.BombState.ORBITING:
		var frac: float = clampf(1.0 - sim.bomb_timer / LxSuperSim.BOMB_ORBIT_S, 0.0, 1.0)
		LxFusionArt.px_ring(self, bp, 13.0, Color(LxFusionArt.C_LIME, 0.55 * frac), 1, true, int(t * 14.0))


func _draw_bolts(sim: LxSuperSim, _fred: bool) -> void:
	for b: Dictionary in sim.bolts:
		var pos: Vector2 = b["pos"] as Vector2
		var dir: Vector2 = b["dir"] as Vector2
		var frame: int = int(b["frame"])
		var tr: Array = b["trail"] as Array
		var tr_col: Color = LxFusionArt.C_GOLD if frame == 0 else LxFusionArt.C_LIME
		for ti: int in range(tr.size()):
			var tp: Vector2 = (tr[ti] as Vector2).round()
			var sz: float = 2.0 if ti >= tr.size() - 2 else 1.0
			LxFusionArt.px_rect(self, tp.x - sz * 0.5, tp.y - sz * 0.5, sz, sz, Color(tr_col, 0.35 + 0.16 * float(ti)))
		LxFusionArt.draw_frame_rot(self, "bolt_super.png", frame, 12, 12, pos, dir.angle(), Color.WHITE)


func _draw_comets(sim: LxSuperSim, _fred: bool) -> void:
	for c: Dictionary in sim.comets:
		var pos: Vector2 = c["pos"] as Vector2
		var dir: Vector2 = c["dir"] as Vector2
		var tr: Array = c["trail"] as Array
		for ti: int in range(tr.size()):
			var tp: Vector2 = (tr[ti] as Vector2).round()
			var sz: float = 3.0 if ti == tr.size() - 1 else (2.0 if ti >= tr.size() - 3 else 1.0)
			var col: Color = LxFusionArt.C_CREAM if ti == tr.size() - 1 else (LxFusionArt.C_LIME if ti >= 2 else LxFusionArt.C_JADE)
			LxFusionArt.px_rect(self, tp.x - sz * 0.5, tp.y - sz * 0.5, sz, sz, Color(col, 0.30 + 0.12 * float(ti)))
		LxFusionArt.draw_frame_rot(self, "bolt_super.png", 2, 12, 12, pos, dir.angle(), Color.WHITE)


func _draw_nova_rays(sim: LxSuperSim, fred: bool) -> void:
	var u: float = 1.0 - clampf(sim.nova_rays_t / 0.42, 0.0, 1.0)
	var inv: float = 1.0 - u
	var c: Vector2 = sim.nova_rays_origin
	var len_r: float = lerpf(16.0, LxSuperSim.NOVA_RADIUS, minf(1.0, u * 1.8))
	for ri: int in range(8):
		var a: float = float(ri) * (TAU / 8.0) + (0.0 if fred else u * 0.35)
		var d := Vector2(cos(a), sin(a))
		var col: Color = LxFusionArt.C_CREAM if ri % 2 == 0 else LxFusionArt.C_LIME
		LxFusionArt.px_line(self, c + d * 6.0, c + d * len_r, Color(col, inv * (0.55 if fred else 0.90)), 3 if u < 0.35 else 2)


func _draw_rings_bursts_sparks(sim: LxSuperSim, fred: bool) -> void:
	for r: Dictionary in sim.rings:
		var u: float = clampf(float(r["age"]) / maxf(0.01, float(r["life"])), 0.0, 1.0)
		var rad: float = lerpf(float(r["r0"]), float(r["r1"]), u)
		var col: Color = r["col"] as Color
		LxFusionArt.px_ring(self, r["pos"] as Vector2, rad, Color(col, (1.0 - u * 0.85) * (0.72 if fred else 1.0)), int(r["w"]))
	for b: Dictionary in sim.bursts:
		var u: float = clampf(float(b["age"]) / maxf(0.01, float(b["life"])), 0.0, 1.0)
		var fi: int = clampi(int(floorf(u * 4.0)), 0, 3)
		LxFusionArt.draw_frame(self, "burst_star.png", fi, 24, 24, b["pos"] as Vector2, false, Color.WHITE)
	for s: Dictionary in sim.sparks:
		var u: float = clampf(float(s["age"]) / maxf(0.01, float(s["life"])), 0.0, 1.0)
		var p: Vector2 = (s["pos"] as Vector2).round()
		var col: Color = s["col"] as Color
		LxFusionArt.px_rect(self, p.x, p.y, 2.0 if u < 0.35 else 1.0, 2.0 if u < 0.35 else 1.0, Color(col, 1.0 - u * 0.8))
