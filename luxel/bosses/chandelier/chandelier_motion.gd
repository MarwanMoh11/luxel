extends RefCounted
## The Chandelier's body motion over its sprite (2026-12-01 motion pass, docs/fullgame/compete/work/M3.md): the slow
## sway it always had, anticipation in the tells (it draws back from a swing, hoists before a plunge, shivers before it
## pours), the swing's follow-through (it overshoots where the sweep stopped and settles, with the sheet's damped
## `recover` swing), and a jolt when the cage turns a hit. Draw only: the swing path, the decals and every number stay
## the brain's. The crown carries the same offset (brain.hook_point), so the chains drawn and the chains shot agree.

const BS := LxBossBase.BossState
const PULL_BACK: float = 7.0     # px it draws back against the coming swing
const HOIST: float = 7.0         # px it rises before the plunge drops it
const OVERSHOOT: float = 9.0     # px peak of the follow-through past the swing's end


static func offset(b: LxChandelierBoss) -> Vector2:
	var fred: bool = LxHudFx.flash_reduced()
	var o := Vector2.ZERO
	if not b.grounded:
		if not fred: o.x += sin(b.clock.gait(b) * 1.7) * 1.5
		var atk: String = b.active_attack_id
		var sweep: Vector2 = b._sweep_b - b._sweep_a
		var sdir: Vector2 = sweep.normalized() if sweep.length() > 1.0 else Vector2.ZERO
		if b.boss_state == BS.TELL:
			var prog: float = 1.0 - clampf(b.state_timer / maxf(b.last_tell_duration, 0.05), 0.0, 1.0)
			var e: float = prog * prog * (3.0 - 2.0 * prog)
			match atk:
				"swing": o -= sdir * PULL_BACK * e
				"plunge": o.y -= HOIST * e
				"wax":
					if prog > 0.55 and not fred: o.x += 1.0 if int(b.anim_t * 24.0) % 2 == 0 else -1.0
		elif b.boss_state == BS.RECOVER and atk == "swing":
			var t: float = b.anim_t
			o += sdir * OVERSHOOT * sin(t * 7.0) * exp(-3.0 * t)
	if b.cage_flash_t > 0.0 and not fred:
		o += Vector2(1.0 if int(b.cage_flash_t * 50.0) % 2 == 0 else -1.0, 0.0) # D4_W2: was a 2 px rattle and a 1 px lift
	return o.round()


## The painted candles (draw.gd) sit where the idle sprite's arms are; while a tilting pose plays (a commit, the
## settle) the sprite's own hot flames carry the light and the painted ones fade out, so they never float off the arms.
static func tick(b: LxChandelierBoss, dt: float) -> void:
	var still: bool = b.boss_state != BS.COMMIT and b.boss_state != BS.RECOVER and b.boss_state != BS.STAGGER
	b.candle_vis = move_toward(b.candle_vis, 1.0 if still else 0.0, dt * (2.5 if still else 8.0))
	_tick_tic(b, dt)
	b.pend.tick(b, dt) # D4H: the pendulum swing (chandelier_pendulum.gd), after the tic so the tic wins
	b.set_meta(&"lx_foe_rim", b.veil_amt < 0.05) # D4H: the moon rim (foe_lights.gd), never through the blackout's veil


## D4E: her idle tic, the sheet's `tic` (a curtsey to the empty ballroom, then a cold stare): played through the base
## draw's anim_override every 5.5-8 s she spends hanging idle between moves; never over a tell, a commit, a recovery,
## a stagger, the intro, a phase shift, death, a hurt pose or once she has fallen. Drawing only.
const TIC_S: float = 1.70 # the sheet's tic frames: 260 + 300 + 140 + 380 + 100 + 320 + 200 ms
const TIC_GAP: Vector2 = Vector2(5.5, 8.0)


static func _tick_tic(b: LxChandelierBoss, dt: float) -> void:
	var idle: bool = b.state == LxEnemyBrain.State.ROUTINE and (b.boss_state == BS.IDLE or b.boss_state == BS.READY) \
		and not b.grounded and b.hurt_fx.hurt_t <= 0.0
	var ov: String = str(b.get_meta(&"anim_override", ""))
	var free: bool = ov == "" or ov.begins_with("pend") # the pendulum's frames give way to the tic
	var playing: float = float(b.get_meta(&"tic_play", 0.0))
	if playing > 0.0:
		playing -= dt
		if not idle or playing <= 0.0 or str(b.get_meta(&"anim_override", "tic")) != "tic":
			playing = 0.0
			if str(b.get_meta(&"anim_override", "")) == "tic": b.remove_meta(&"anim_override")
		b.set_meta(&"tic_play", playing)
		return
	if not idle or not free:
		b.set_meta(&"tic_wait", maxf(float(b.get_meta(&"tic_wait", 0.0)), 2.0))
		return
	var wait: float = float(b.get_meta(&"tic_wait", _gap(b))) - dt
	if wait <= 0.0 and b._sprite_sheet != null and b._sprite_sheet.animations.has("tic"):
		b.set_meta(&"anim_override", "tic")
		b._anim_name = "" # from its first frame
		b.set_meta(&"tic_play", TIC_S)
		wait = _gap(b)
	b.set_meta(&"tic_wait", wait)


## The next gap, varied without touching the global RNG (the fight's dice must not move because of a drawing).
static func _gap(b: LxChandelierBoss) -> float:
	return TIC_GAP.x + fposmod(b.anim_t * 7.31 + 0.37, TIC_GAP.y - TIC_GAP.x)


## The sheet's tilt per frame for the poses that turn about the crown (mirrors MOTION in
## tools/epic/creatures/chandelier.py; keep them in step): [frame seconds, loop, side tilts, end-on roll].
const TILTS: Dictionary = {
	"recover": [0.17, true, [-7.0, -12.0, -8.0, 1.0, 6.0, 4.0, 0.0, -2.0], 0.4],
	"swing": [0.04, false, [10.0, 20.0, 25.0, 24.0, 16.0, 7.0], 0.4],
	"wax": [0.035, false, [-6.0, -14.0, -18.0, -16.0, -11.0, -6.0], 0.5],
}
const CORE_BELOW_CROWN: float = 17.5 # px from the crown ring (the pivot) down to the wax heart in the sprite


## Where the wax heart sits relative to its idle place while the body is turned (draw.gd keeps the caged heart on it).
static func core_shift(b: LxChandelierBoss) -> Vector2:
	if b.pend.showing: # D4H: hanging from the tiara at the pendulum's drawn angle
		var pr: float = deg_to_rad(b.pend.drawn_deg(b))
		return (Vector2(0.0, CORE_BELOW_CROWN).rotated(pr) - Vector2(0.0, CORE_BELOW_CROWN)).round()
	var name: String = ""
	if b.boss_state == BS.RECOVER: name = "recover"
	elif b.boss_state == BS.COMMIT: name = b.active_attack_id
	var tv: Variant = TILTS.get(name)
	if not (tv is Array): return Vector2.ZERO
	var spec: Array = tv as Array
	var tilts: Array = spec[2] as Array
	var fi: int = int(b.anim_t / float(spec[0]))
	fi = posmod(fi, tilts.size()) if bool(spec[1]) else mini(fi, tilts.size() - 1)
	var f: Vector2 = Vector2.from_angle(b.facing)
	var side: bool = absf(f.y) <= absf(f.x) * 1.15
	var deg: float = float(tilts[fi]) * (1.0 if side else float(spec[3]))
	var r: float = deg_to_rad(deg)
	var dx: float = -CORE_BELOW_CROWN * sin(r) * (-1.0 if side and f.x < 0.0 else 1.0)
	return Vector2(dx, CORE_BELOW_CROWN * (cos(r) - 1.0)).round()
