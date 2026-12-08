class_name LxFiredogDraw
extends RefCounted
## The Firedog's own overlays (luxel/enemies/firedog/brain.gd draws its sprite through the base brain): the bound's
## dotted line and slam ring, the cold ring at its feet, the sleeping z, the quench steam (none of the last three while
## the kitchen's hearth dog stands as its andiron).

const PAL: Dictionary = LxEnemyBrain.PAL
const IDLE_AFTER: float = 0.2    # standing still this long: its tic (sheet anim `idle`)
const QUENCH_SECS: float = 0.40  # the `quench` one-shot (60+90+110+140 ms) as a bound comes down in the dark


## Which of the Grate Hound's own poses the sprite shows (D4E; drawing only): the andiron and its wake (the kitchen's
## hearth dogs), asleep, a head-snap as it notices, its tic while it stands still. Returns [custom anim, its time]
## for LxRosterAnim (["", -1] = the brain's own anim). The quench rides the base draw's anim_override for its first
## QUENCH_SECS of a quenched recover (never over a Dusk-held pose).
static func pick(f: LxFiredogBrain) -> Array:
	if f._mo_prev.is_finite() and f.pos.distance_to(f._mo_prev) > 0.05:
		f._still_since = f.anim_t
	f._mo_prev = f.pos
	if f.state != LxEnemyBrain.State.NOTICE:
		f._notice_t0 = -1.0
	elif f._notice_t0 < 0.0:
		f._notice_t0 = f.anim_t
	_sync_quench(f)
	var sh: LxSpriteSheet = f._sprite_sheet
	if sh == null:
		return ["", -1.0]
	if f.andiron != null and f.andiron.showing() and sh.animations.has("transform"):
		return [f.andiron.anim(), f.andiron.anim_t(sh)]
	if f.sleeping:
		return ["sleep", -1.0]
	if f.state == LxEnemyBrain.State.NOTICE and sh.animations.has("notice"):
		return ["notice", maxf(0.0, f.anim_t - f._notice_t0)]
	var still: bool = f.anim_t - f._still_since > IDLE_AFTER
	if still and sh.animations.has("idle") and f.state in [LxEnemyBrain.State.ROUTINE, LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN, LxEnemyBrain.State.RETURN]:
		return ["idle", -1.0]
	return ["", -1.0]


static func _sync_quench(f: LxFiredogBrain) -> void:
	var want: bool = f.state == LxEnemyBrain.State.RECOVER and f.quenched_t > 0.0 \
			and f.last_recover_duration - f.state_timer < QUENCH_SECS and not f.has_meta(&"lx_pose_hold") \
			and f._sprite_sheet != null and f._sprite_sheet.animations.has("quench")
	var ov: Variant = f.get_meta(&"anim_override") if f.has_meta(&"anim_override") else null
	if want and ov == null:
		f.set_meta(&"anim_override", "quench")
	elif not want and ov != null and str(ov) == "quench":
		f.remove_meta(&"anim_override")


const LAND_FLASH: float = 0.18 ## s the slam's ring flashes after it lands (D4L WARNSTYLE)
const SLAM_DRAW_R: float = LxFiredogBrain.SLAM_HIT_R ## the drawn slam ring: never smaller than its hit (SLAM_R 26 was)


static func draw_extra(f: LxFiredogBrain, off: Vector2) -> void:
	var c: Vector2 = off.round()
	var fred: bool = LxHudFx.flash_reduced()
	if f.state == LxEnemyBrain.State.TELL or f.state == LxEnemyBrain.State.COMMIT:
		_draw_bound_line(f, Vector2.ZERO, (f.land_at - f.position).round(), f.aim_locked)
	elif f.state == LxEnemyBrain.State.RECOVER and f.last_recover_duration - f.state_timer < LAND_FLASH:
		# D4L: the slam lands (RECOVER starts only there): its ring flashes and fades, the struck look of every other blow
		LxTellFx.strike_ring(f, Vector2.ZERO, SLAM_DRAW_R, LxTellFx.strike_alpha(f, f.last_recover_duration, LAND_FLASH))
	if f.andiron != null and f.andiron.morph < 0.5:
		# Still (mostly) the hearth's andiron: furniture shows no cold ring, no sleep and no steam.
		return
	LxLightTieOverlay.ensure() # D10: its flames, heat thread and cool-down are drawn above the night there
	if not f.is_hot() and f.state != LxEnemyBrain.State.DEAD and not f.sleeping:
		# Cold: a thin dashed ice ring at its feet says the iron is cold (open to anything).
		# Cold: a faint, still ice ellipse at its feet (the iron is cold: open to anything)
		LxTellFx.arc(f, Vector2(0.0, 2.0), f.body_radius + 3.0, 0.0, TAU, PAL["sky"] as Color, 0.45 if fred else 0.5, 5.0)
	if f.sleeping:
		var zt: float = fmod(f.anim_t * 0.7, 1.0)
		var zp: Vector2 = (c + Vector2(6.0, -14.0 - zt * 6.0)).round()
		f.draw_line(zp, zp + Vector2(3.0, 0.0), PAL["sky"] as Color, 1.0)
		f.draw_line(zp + Vector2(3.0, 0.0), zp + Vector2(0.0, 3.0), PAL["sky"] as Color, 1.0)
		f.draw_line(zp + Vector2(0.0, 3.0), zp + Vector2(3.0, 3.0), PAL["sky"] as Color, 1.0)
	for d: Dictionary in f.puffs:
		var dp: Vector2 = (c + (d["p"] as Vector2)).round()
		var col: Color = (PAL["ice"] if float(d["t"]) < LxFiredogBrain.PUFF_LIFE * 0.5 else PAL["stone"]) as Color
		f.draw_rect(Rect2(dp, Vector2(2.0, 2.0)), col)


## A thin dotted line from the Firedog to where it will land (its path: no harm on the way), and the slam's bold zone
## there (D4H, LxTellFx): its fill growing as the tell runs, coral while it follows Wick, cream-edged once locked and in
## the air.
static func _draw_bound_line(f: LxFiredogBrain, a: Vector2, b: Vector2, locked: bool) -> void:
	var tell: bool = f.state == LxEnemyBrain.State.TELL
	var al: float = LxTellFx.tell_alpha(f) if tell else 1.0
	var seg: Vector2 = b - a
	var ln: float = seg.length()
	if ln > SLAM_DRAW_R + 10.0:
		LxTellFx.dots(f, a, a + seg / ln * (ln - SLAM_DRAW_R), LxTellFx.danger(locked), al, LxTellFx.LOCK_STEP if locked else LxTellFx.DOT_STEP, 10.0)
	LxTellFx.zone_ring(f, b, SLAM_DRAW_R, PAL["coral"] as Color, al, LxTellFx.tell_prog(f) if tell else 1.0, locked or not tell)
