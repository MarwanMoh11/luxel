class_name LxThornhogDraw
extends RefCounted
## The Thornhog's drawing (luxel/enemies/thornhog/brain.gd draws its sprite through the base brain): which pose of
## the Pincushion's sheet to show (D4E), the roll's dotted lane during the tell, skid dust on a brake or a flip, and
## the dashed ring of a thump or squeal the room can hear. Thin lines, palette colours only.

const PAL: Dictionary = LxEnemyBrain.PAL
const VIEWS_META: StringName = &"lx_hog_views"
## The Pincushion's own poses (tools/epic/creatures/thornhog.py), each drawn under the brain's anim name it replaces.
const OWN: Dictionary = {"brake": "commit", "bounce": "recover", "crash": "stagger", "dazzle": "stagger"}


## Before the base draw (and LxRosterAnim, which times the curl and the spin on the sheet it is given): pick the view
## of the one sheet for this moment, so the base draw, the anim clock, a Dusk pose hold and the hurt shapes need no
## change. Brake = the miss's skid; bounce = it rolled over Wick (pins up, not open); crash and dazzle = the 1.5x
## openings; the plain sheet otherwise (the flip is its stagger: the 2x opening).
static func pick_view(h: LxThornhogBrain) -> void:
	var views: Dictionary = _views(h)
	if views.is_empty():
		return
	var key: String = "plain"
	if h.state == LxEnemyBrain.State.COMMIT and h.braking:
		key = "brake"
	elif h.state == LxEnemyBrain.State.RECOVER and h._after_hit:
		key = "bounce"
	elif h.state == LxEnemyBrain.State.STAGGER and h.crashed:
		key = "crash"
	elif h.state == LxEnemyBrain.State.STAGGER and h.dazzled:
		key = "dazzle"
	h._sprite_sheet = views.get(key, views["plain"]) as LxSpriteSheet


static func _views(h: LxThornhogBrain) -> Dictionary:
	if h.has_meta(VIEWS_META):
		return h.get_meta(VIEWS_META) as Dictionary
	var out: Dictionary = {}
	var full: LxSpriteSheet = h._sprite_sheet
	if full != null and full.animations.has("brake"):
		out["plain"] = full
		for own: String in OWN.keys():
			if full.animations.has(own):
				var v := LxSpriteSheet.new()
				v.tex = full.tex
				v.default_anchor = full.default_anchor
				v.props = full.props
				v.animations = full.animations.duplicate()
				v.animations[str(OWN[own])] = full.animations[own]
				out[own] = v
	if full != null:
		h.set_meta(VIEWS_META, out)
	return out


static func draw_extra(h: LxThornhogBrain, off: Vector2) -> void:
	var c: Vector2 = off.round()
	if h.state == LxEnemyBrain.State.TELL:
		_draw_lane(h, h.aim_locked)
	elif h.state == LxEnemyBrain.State.COMMIT and not h.braking and h.rolled < STRIKE_FADE_PX:
		# the roll struck: what is left of its lane flashes solid and fades over its first STRIKE_FADE_PX (D4H)
		var e: Vector2 = (h.roll_end - h.position).round()
		if e.length() > 12.0:
			LxTellFx.strike_lane(h, Vector2.ZERO, e, LANE_HALF_W, 1.0 - h.rolled / STRIKE_FADE_PX, 8.0)
	elif h.state == LxEnemyBrain.State.COMMIT and h.braking:
		_draw_skid(h, c, 3)
	elif h.state == LxEnemyBrain.State.STAGGER and (h.flipped or h.crashed) and h.knock.length() > 20.0:
		_draw_skid(h, c, 2) # flipped, crashed or dazzled: the generic gold mark at its feet says it is open
	if h.noise_t > 0.0 and h.noise_on:
		# The thump or squeal: a thin dashed ring out to where the room can hear it.
		var k: float = 1.0 - h.noise_t / LxThornhogBrain.NOISE_SHOW
		var rr: float = roundf(lerpf(h.noise_r * 0.35, h.noise_r, k))
		var at: Vector2 = (h.noise_at - h.position).round()
		# a sound, not a blow: faint stone dots, never the danger colour
		LxTellFx.arc(h, at, rr, 0.0, TAU, PAL["stone"] as Color, 0.6 * (1.0 - k), 5.0)


## The tell's shiver once the curl is half done (none with reduced flashes).
static func visual_offset(h: LxThornhogBrain) -> Vector2:
	if h.state == LxEnemyBrain.State.TELL:
		var prog: float = 1.0 - clampf(h.state_timer / maxf(h.last_tell_duration, 0.05), 0.0, 1.0)
		if prog > 0.5 and not LxHudFx.flash_reduced():
			return Vector2(1.0 if int(h.anim_t * 30.0) % 2 == 0 else -1.0, 0.0)
	return Vector2.ZERO


## Skid dust behind the ball: a few stone flecks trailing back along the roll.
static func _draw_skid(h: LxThornhogBrain, c: Vector2, n: int) -> void:
	var rd: Vector2 = h.roll_dir
	for i: int in range(n):
		var p: Vector2 = (c - rd * (8.0 + 6.0 * float(i)) + Vector2(0.0, 3.0) + Vector2(-rd.y, rd.x) * (2.0 if i % 2 == 0 else -2.0)).round()
		h.draw_rect(Rect2(p, Vector2(2.0, 1.0)), PAL["stone"] as Color)


## The roll's lane (D4H, LxTellFx's bold zone): the band the ball will cover to where a straight roll stops, its fill
## growing from the hog as the tell runs; coral, cream-edged once locked.
const LANE_HALF_W: float = LxThornhogBrain.ROLL_HIT_R # D4L: never narrower than the roll's hit (DEMO_STANDARDS: a tell covers its danger area)
const STRIKE_FADE_PX: float = 32.0 # ~0.1 s of the roll: a flash, never a ghost lane


static func _draw_lane(h: LxThornhogBrain, locked: bool) -> void:
	var b: Vector2 = (h.roll_end - h.position).round()
	if b.length() < 4.0:
		return
	LxTellFx.lane(h, Vector2.ZERO, b, locked, LxTellFx.tell_alpha(h), 8.0, LxTellFx.tell_prog(h), LANE_HALF_W)


## Its death: a small impact and the light sewn up in its belly bursts out (apricot, gold and cream sparks).
static func death_burst(h: LxThornhogBrain) -> void:
	LxDamageFx.boss_impact(h.pos, 0.05, 30.0, 40.0, 40.0, 1.3, 0.22)
	var wk: LxWick = Lx.player as LxWick if (Lx.player != null and is_instance_valid(Lx.player) and Lx.player is LxWick) else null
	if wk == null:
		return
	var fred: bool = LxHudFx.flash_reduced()
	for si: int in range(4 if fred else 8):
		var sd: Vector2 = Vector2.from_angle(float(si) * (TAU / (4.0 if fred else 8.0)) + 0.3)
		var col: Color = (PAL["apricot"] if si % 2 == 0 else (PAL["gold"] if si % 4 == 1 else PAL["cream"])) as Color
		wk.spawn_sparks(h.pos, sd, 2, col, 36.0, 88.0, 0.3)
