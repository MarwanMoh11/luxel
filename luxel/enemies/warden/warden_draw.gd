class_name LxWardenDraw
extends RefCounted
## The Parasol Toad Warden's drawing (split out of warden/brain.gd, 2026-12-01; the Doorman, D4D 2026-12-04): which
## view of its sheet to draw (umbrella whole / torn / bare, lunge and counter poses, the break and re-form), the
## tell / commit / clank / ricochet overlays, and the frog's body motion (motion pass M1: breathing, the crouch before
## a lunge, the hop of the lunge, the settle after it). Motion is drawing only: it never moves pos or a hitbox.

const FAMILY_PREFIX: Dictionary = {"whole": "", "torn": "torn_", "bare": "bare_"}
const BASE_ANIMS: Array[String] = ["routine", "tell", "commit", "recover", "stagger"]
const TORN_AT: float = 0.45 # the shield reads cracked from here: the brain's own strain clank (shield_strain)
const BREAK_SECS: float = 0.48 # the shield_break one-shot (5 frames)
const REFORM_SECS: float = 0.36 # the shield_reform one-shot (4 frames)
const REFORM_ANIM: String = "shield_reform"


## The Doorman's sheet (D4D) holds three umbrella families (whole, torn, bare) and the frog's own tell / commit for
## the hop-lunge and the counter-swing. Each combination is a view of the one texture under the brain's anim names,
## so the base draw, the anim clock, a Dusk pose hold and the hurt shapes need no change. Kind "warden" only.
static func build_views(b: LxWardenBrain) -> void:
	b._full_sheet = b._sprite_sheet
	b._bare_sheet = null
	b._views = {}
	if b.kind != "warden" or b._full_sheet == null:
		return
	var anims: Dictionary = b._full_sheet.animations
	if not anims.has("bare_routine"):
		return
	for fam: String in FAMILY_PREFIX.keys():
		var pre: String = str(FAMILY_PREFIX[fam])
		for atk: String in ["plain", "lunge", "counter"]:
			var m: Dictionary = {}
			for a: String in BASE_ANIMS:
				var src: String = pre + a
				if atk != "plain" and (a == "tell" or a == "commit"):
					src = "%s%s_%s" % [pre, atk, a]
				if anims.has(src):
					m[a] = anims[src]
			if anims.has(REFORM_ANIM):
				m[REFORM_ANIM] = anims[REFORM_ANIM]
			b._views["%s|%s" % [fam, atk]] = _view(b._full_sheet, m)
	var brk: Dictionary = ((b._views["bare|plain"] as LxSpriteSheet).animations as Dictionary).duplicate()
	if anims.has("shield_break"):
		brk["recover"] = anims["shield_break"] # the break plays as the opening starts, then the bare recover loops on
	b._views["breaking"] = _view(b._full_sheet, brk)


static func _view(src: LxSpriteSheet, anims: Dictionary) -> LxSpriteSheet:
	var v := LxSpriteSheet.new()
	v.tex = src.tex
	v.default_anchor = src.default_anchor
	v.props = src.props
	v.animations = anims
	return v


## Which view to draw: the umbrella's state (whole / torn / bare, the break as it happens) and the attack in hand.
## The re-form one-shot rides the base draw's anim_override (never over a Dusk-held pose).
static func sync_sheet(b: LxWardenBrain) -> void:
	if b._views.is_empty():
		return
	var gone: bool = b.shield_max <= 0.001 or b.shield_hp <= 0.001 or b.shield_gone_t > 0.0
	var fam: String = "bare" if gone else ("torn" if b.shield_hp <= b.shield_max * TORN_AT else "whole")
	var atk: String = "counter" if b.is_counter_attack else ("lunge" if b.lunge_attack else "plain")
	var key: String = "%s|%s" % [fam, atk]
	if gone and b.shield_max > 0.001 and b.state == LxEnemyBrain.State.RECOVER \
			and b.shield_gone_duration - b.shield_gone_t < BREAK_SECS:
		key = "breaking"
	b._sprite_sheet = b._views.get(key, b._full_sheet) as LxSpriteSheet
	if b._was_gone and not gone and b.shield_max > 0.001:
		b._reform_until = b.anim_t + REFORM_SECS
	b._was_gone = gone
	if b.has_meta(&"lx_pose_hold"):
		return
	var ov: Variant = b.get_meta(&"anim_override") if b.has_meta(&"anim_override") else null
	var reforming: bool = b._reform_until > b.anim_t and b.state != LxEnemyBrain.State.TELL \
			and b.state != LxEnemyBrain.State.COMMIT and b.state != LxEnemyBrain.State.STAGGER
	if reforming and ov == null:
		b.set_meta(&"anim_override", REFORM_ANIM)
	elif not reforming and ov != null and str(ov) == REFORM_ANIM:
		b.remove_meta(&"anim_override")


## Where the canopy is drawn, from the feet (side: held out in front; front: over the belly; back: past the head).
static func canopy_point(b: LxWardenBrain, c: Vector2) -> Vector2:
	var fwd: Vector2 = Vector2.from_angle(b.facing)
	if absf(fwd.y) > absf(fwd.x) * 1.15:
		return c + (Vector2(-1.0, -8.0) if fwd.y > 0.0 else Vector2(0.0, -21.0))
	return c + Vector2(8.0 * signf(fwd.x), -15.0) # the sheet is drawn at 0.75 (warden_pose.py SIZE)


static func draw_extra(b: LxWardenBrain, off: Vector2) -> void:
	var c := Vector2(roundf(off.x), roundf(off.y))
	var fwd: Vector2 = Vector2.from_angle(b.facing)
	var side := Vector2(-fwd.y, fwd.x)
	if b.kind != "warden" and (b.tutorial_wait_lantern or b.shield_max <= 0.001) and b.state == LxEnemyBrain.State.ROUTINE:
		_old_eye(b, c, fwd) # the subclasses keep their look; the Doorman's eyes and ember are in its frames (D4D)
	var cn: Vector2 = canopy_point(b, c) if not b._views.is_empty() else c + fwd * (b.body_radius + 3.5)
	if b.clank_t > 0.0: # the umbrella rings: three short 1 px spokes off its canopy, gone in 0.14 s
		var cp: float = clampf(b.clank_t / 0.14, 0.0, 1.0)
		var sc := Vector2(roundf(cn.x + fwd.x * 2.0), roundf(cn.y + fwd.y * 2.0))
		for i: int in range(-1, 2):
			var sd: Vector2 = Vector2.from_angle(b.facing + float(i) * 0.6)
			b.draw_line((sc + sd).round(), (sc + sd * (3.0 + (1.0 - cp) * 2.0)).round(), Color(LxPalette.PAL["gold"] as Color, cp), 1.0)
	if b._has_active_shield() and b.deflect_charge > 0:
		var hot_d: bool = b.deflect_charge >= LxWardenBrain.RICOCHET_NEED - 1
		var pc: Color = (LxPalette.PAL["rose"] if LxHudFx.flash_reduced() else (LxPalette.PAL["cream"] if int(b.anim_t * 16.0) % 2 == 0 else LxPalette.PAL["rose"])) if hot_d else (LxPalette.PAL["rose"] as Color) # Round 2: a threat, never gold
		for di: int in range(mini(b.deflect_charge, 2)):
			var s_off: float = (float(di) - 0.5) * 4.0 if b.deflect_charge >= 2 else 0.0
			var dp := Vector2(roundf(cn.x + fwd.x * 2.5 + side.x * s_off), roundf(cn.y + fwd.y * 2.5 + side.y * s_off))
			b.draw_rect(Rect2(dp - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), LxPalette.PAL["void"] as Color, true)
			b.draw_rect(Rect2(dp, Vector2(1.0, 1.0)), pc, true)
	# The swing's reach (or the hop-lunge's lane) on the ground: LxTellFx's bold zones (D4H), the one grammar for every foe.
	var reach: float = b.body_radius + 12.0
	if b.state == LxEnemyBrain.State.TELL:
		var locked_t: bool = b.state_timer <= 0.14 * b._assist_tell_scale()
		var ta: float = LxTellFx.tell_alpha(b)
		var tp: float = LxTellFx.tell_prog(b)
		var col: Color = (LxPalette.PAL["gold"] as Color) if (b.is_counter_attack and not locked_t) else (LxPalette.PAL["coral"] as Color)
		var a0: float = b.facing - b.swing_arc * 0.95
		var a1: float = b.facing + b.swing_arc * 0.95
		if b.lunge_attack:
			var far: Vector2 = c + fwd * (b.lunge_speed * LxWardenBrain.LUNGE_SWING_TIME)
			LxTellFx.zone_lane(b, c, far, roundf(b.swing_r * 0.6), col, ta, tp, locked_t, b.body_radius + 3.0)
			LxTellFx.zone_sector(b, far, reach, a0, a1, col, ta, tp, locked_t)
		else: # the swing's wedge: its hit radius plus half the step it takes into the swing (it lunges as it sweeps)
			LxTellFx.zone_sector(b, c, _swing_zone_r(b, reach), a0, a1, col, ta, tp, locked_t, roundf(b.body_radius * 0.5))
	elif b.state == LxEnemyBrain.State.COMMIT: # the sweep itself: the swept wedge solid, following the parasol, fading
		var dur: float = LxWardenBrain.LUNGE_SWING_TIME if b.lunge_attack else LxWardenBrain.SWING_TIME
		var prog: float = 1.0 - clampf(b.state_timer / maxf(dur, 0.05), 0.0, 1.0)
		var s0: float = b.facing - b.swing_arc * 0.95
		var s1: float = lerpf(s0 + 0.35, b.facing + b.swing_arc * 0.95, prog)
		var zr: float = reach + 1.0 if b.lunge_attack else _swing_zone_r(b, reach)
		LxTellFx.strike_sector(b, c, zr, s0, s1, 1.0 - 0.6 * prog, roundf(b.body_radius * 0.5))


static func _swing_zone_r(b: LxWardenBrain, reach: float) -> float:
	return roundf(maxf(reach, b.swing_r) + LxWardenBrain.SWING_LUNGE_SPEED * LxWardenBrain.SWING_TIME * 0.5)


static func _old_eye(b: LxWardenBrain, c: Vector2, fwd: Vector2) -> void:
	var ec: Color = (LxPalette.PAL["gold"] if (LxHudFx.flash_reduced() or int(b.anim_t * 3.0) % 2 == 0) else LxPalette.PAL["coral"]) as Color
	if absf(fwd.x) >= absf(fwd.y):
		var ex: float = c.x + (4.0 if fwd.x >= 0.0 else -6.0)
		b.draw_rect(Rect2(ex, c.y - 9.0, 2.0, 2.0), LxPalette.PAL["coral"] as Color)
		b.draw_rect(Rect2(ex + (1.0 if fwd.x >= 0.0 else 0.0), c.y - 9.0, 1.0, 1.0), ec)
	elif fwd.y > 0.0:
		for sx: float in [-4.0, 2.0]:
			b.draw_rect(Rect2(c.x + sx, c.y - 8.0, 2.0, 1.0), LxPalette.PAL["coral"] as Color)
			b.draw_rect(Rect2(c.x + sx, c.y - 8.0, 1.0, 1.0), ec)


## Motion pass (M1): where the frog's body is drawn and how it squashes, from its state. Only the plain frog
## (kind "warden"); subclasses keep their old look. Returns [offset, scale]. Drawing only.
static func motion(b: LxWardenBrain, dt_draw: float) -> Array:
	var fred: bool = LxHudFx.flash_reduced()
	var fwd: Vector2 = Vector2.from_angle(b.facing)
	var horiz: bool = absf(fwd.x) >= absf(fwd.y)
	var off := Vector2.ZERO
	var sc := Vector2.ONE
	var moved: float = b.pos.distance_to(b._mo_prev)
	b._mo_prev = b.pos
	match b.state:
		LxEnemyBrain.State.TELL:
			var prog: float = 1.0 - clampf(b.state_timer / maxf(b.last_tell_duration, 0.05), 0.0, 1.0)
			var k: float = 1.0 if (b.lunge_attack or b.is_counter_attack) else 0.6
			off = -fwd * (3.0 * prog * k) # it gathers itself back, away from the lane
			sc = Vector2(1.0 + 0.10 * prog * k, 1.0 - 0.14 * prog * k)
			if b.state_timer <= 0.14 * b._assist_tell_scale() and not fred:
				off.x += 1.0 if int(b.anim_t * 30.0) % 2 == 0 else -1.0 # the last shiver before it springs
			return [off, sc]
		LxEnemyBrain.State.COMMIT:
			var dur: float = LxWardenBrain.LUNGE_SWING_TIME if b.lunge_attack else LxWardenBrain.SWING_TIME
			var prog: float = 1.0 - clampf(b.state_timer / maxf(dur, 0.05), 0.0, 1.0)
			if b.lunge_attack:
				off = Vector2(0.0, -sin(prog * PI) * 9.0) # the leap: up off the ground and down on the far side
				var st: float = 0.16 * sin(prog * PI)
				sc = Vector2(1.0 + st, 1.0 - st * 0.6) if horiz else Vector2(1.0 - st * 0.6, 1.0 + st)
			else:
				off = fwd * (2.0 * sin(prog * PI)) + Vector2(0.0, -sin(prog * PI) * 2.0) # thrown into the swing
				sc = Vector2(1.06, 0.95) if horiz else Vector2(0.96, 1.05)
			return [off, sc]
		LxEnemyBrain.State.RECOVER:
			var since: float = b.last_recover_duration - b.state_timer
			var land: float = clampf(1.0 - since / 0.18, 0.0, 1.0) # the landing squash, then it pants
			return [Vector2.ZERO, Vector2(1.0 + 0.14 * land, 1.0 - 0.18 * land)] # the pant is in the frames (D4D)
		LxEnemyBrain.State.STAGGER:
			var wob: float = 0.0 if fred else sin(b.anim_t * 26.0) * 1.5 * clampf(b.state_timer / 0.45, 0.0, 1.0)
			return [Vector2(wob, 0.0), Vector2(1.0 + absf(wob) * 0.03, 1.0 - absf(wob) * 0.03)]
		LxEnemyBrain.State.NOTICE:
			var p: float = 1.0 - clampf(b.state_timer / LxWardenBrain.NOTICE_TIME, 0.0, 1.0)
			return [Vector2(0.0, -sin(p * PI) * 4.0), Vector2(1.0 - 0.06 * sin(p * PI), 1.0 + 0.08 * sin(p * PI))] # a startled hop
	# Moving: every step is a hop. Still: it holds still (the swell of its throat and the blink are in the frames, D4D).
	if moved > 0.05 and dt_draw > 0.0:
		b._mo_hop += moved * 0.16
		var h: float = absf(sin(b._mo_hop))
		return [Vector2(0.0, -roundf(h * 3.0)), Vector2(1.0 - 0.05 * h, 1.0 + 0.06 * h)]
	b._mo_hop = 0.0
	return [Vector2.ZERO, Vector2.ONE]
