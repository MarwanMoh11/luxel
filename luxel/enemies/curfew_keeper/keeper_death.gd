extends RefCounted
## The Curfew Keeper's fall, a boss's death (blind round 3, 2026-12-05: after a 140 s fight "a small burst and an
## Ember Piece"; the jaunty pickup chime played the moment he died). Look and sound only, after the kill: nothing about
## the fight changes. Static helpers on the brain (its _die, _process and the DEAD branch of draw.gd).
## 0.0   the killing blow: a long hit-stop, then slow motion; the boss defeat burst; cream fissures run across his bell;
##       the last toll (keeper_kill: a cracked D under a low Eb); his dread music cuts to dead air.
## 0.55  the bell splits: a ring of light, shards of it fly.
## 1.3   he is down: the bell hits the ground (a deep slam, dust, a shake). The bell falls silent.
## 1.6   the jackpot and the Ember Piece pop out (LxIsland1TutorialFlow waits REWARD_S; both are credited at the kill).
## 2.6   the room's own music comes back.

const REWARD_S: float = 1.6
const SPLIT_S: float = 0.55
const DOWN_S: float = 1.3
const MUSIC_BACK_S: float = 2.6
const CRACK_S: float = 1.1 # the fissures show this long
const PAL: Dictionary = LxPalette.PAL
## The fissures: polylines from the bell's centre, in px (side view facing right; mirrored when it faces left).
const CRACKS: Array = [[Vector2(0, 0), Vector2(3, -4), Vector2(2, -8), Vector2(5, -11)],
	[Vector2(0, 0), Vector2(-4, -2), Vector2(-6, -6), Vector2(-9, -7)],
	[Vector2(0, 0), Vector2(2, 4), Vector2(-1, 7), Vector2(1, 10)]]


static func begin(k: LxCurfewKeeperBrain) -> void:
	LxDamageFx.spawn_boss_defeat_burst(k)
	if Lx.hitstop != null and is_instance_valid(Lx.hitstop):
		Lx.hitstop.trigger(0.24)
		Lx.hitstop.trigger_slowmo(0.35, 0.9)
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("add_kick"):
		Lx.camera.add_kick(Vector2.UP, 3.0)
	k.emit_sfx("keeper_kill")
	k.emit_sfx("keeper_line_open")
	LxCurfewKeeperBrain.DreadScript.music_cut() # through the brain: no preload cycle (brain -> death -> draw -> brain)
	k.set_meta(&"lx_death_stage", 0)


static func bell(k: LxCurfewKeeperBrain) -> Vector2:
	var e: Vector2 = LxCurfewKeeperBrain.DrawScript.point("eye", k.facing)
	if not e.is_finite():
		e = Vector2(0.0, -52.0)
	return k.pos + e + Vector2(0.0, -4.0)


static func tick(k: LxCurfewKeeperBrain) -> void:
	var st: int = int(k.get_meta(&"lx_death_stage", 3))
	var w: Node = Lx.player
	if st == 0 and k.death_t >= SPLIT_S:
		k.set_meta(&"lx_death_stage", 1)
		var b: Vector2 = bell(k)
		k.emit_sfx("keeper_break_bell")
		if w != null and is_instance_valid(w) and w.has_method("spawn_ring"):
			w.call("spawn_ring", b, 4.0, 52.0, 0.42, PAL["cream"] as Color, 2.0)
			for i: int in range(5):
				w.call("spawn_sparks", b, Vector2.from_angle(-PI * 0.5 + float(i - 2) * 0.55), 4, PAL["gold"] as Color, 40.0, 120.0, 0.5)
		if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
			LxDarknessLayer.active_instance.add_burst_light(b, 90.0, 0.85 if LxHudFx.flash_reduced() else 1.2, 0.45)
	elif st == 1 and k.death_t >= DOWN_S:
		k.set_meta(&"lx_death_stage", 2)
		k.emit_sfx("keeper_vault_land")
		k.emit_sfx("bell_slam")
		if Lx.events != null:
			Lx.events.shake_requested.emit(0.2 if LxHudFx.flash_reduced() else 0.4)
		if w != null and is_instance_valid(w) and w.has_method("spawn_sparks"):
			for i: int in range(6):
				w.call("spawn_sparks", k.pos, Vector2.from_angle(float(i) * TAU / 6.0), 3, PAL["stone"] as Color, 30.0, 80.0, 0.5)
	elif st == 2 and k.death_t >= MUSIC_BACK_S:
		k.set_meta(&"lx_death_stage", 3)
		k.music_on = false
		LxCurfewKeeperBrain.DreadScript.music_restore()


## The fissures across his bell (the DEAD branch of draw.gd, after the body): cream lines with a void edge, growing
## from the bell's centre in the first 0.3 s, gone by CRACK_S.
static func draw(k: LxCurfewKeeperBrain) -> void:
	if k.death_t >= CRACK_S:
		return
	var grow: float = clampf(k.death_t / 0.3, 0.0, 1.0)
	var a: float = 1.0 - clampf((k.death_t - CRACK_S * 0.6) / (CRACK_S * 0.4), 0.0, 1.0)
	var fx: float = -1.0 if cos(k.facing) < 0.0 else 1.0
	var c0: Vector2 = (bell(k) - k.position).round()
	for path_v: Variant in CRACKS:
		var path: Array = path_v as Array
		var n: int = maxi(2, int(ceilf(float(path.size()) * grow)))
		for i: int in range(mini(n, path.size()) - 1):
			var p0: Vector2 = c0 + Vector2((path[i] as Vector2).x * fx, (path[i] as Vector2).y)
			var p1: Vector2 = c0 + Vector2((path[i + 1] as Vector2).x * fx, (path[i + 1] as Vector2).y)
			k.draw_line(p0 + Vector2(1.0, 1.0), p1 + Vector2(1.0, 1.0), Color(PAL["void"] as Color, a), 1.0)
			k.draw_line(p0, p1, Color(PAL["cream"] as Color, a), 1.0)
