extends RefCounted
## The Curfew Keeper's drawing (static): the curfew line, the dead-light ring (it spreads while awake), ground
## telegraphs (LxBossTelegraphFx), the body (sheet anim time-normalised to the real state length, `<anim>_p2` in
## phase 2, or a palette greybox when the sheet or an anim is missing), the ward arc, the hunger crown and drink
## motes; the Round 2 rush and dread effects live in draw_fx.gd. Only the 20 Last Light colours; pixel-snapped.

const PAL: Dictionary = LxEnemyBrain.PAL
const SHEET_JSON: String = "res://luxel/art/enemies/curfew_keeper.json"
const Fx := preload("res://luxel/enemies/curfew_keeper/draw_fx.gd")
const Viol := preload("res://luxel/enemies/curfew_keeper/draw_violence.gd")
const Snuff := preload("res://luxel/enemies/curfew_keeper/draw_snuff.gd")
const Shapes := preload("res://luxel/enemies/curfew_keeper/draw_shapes.gd") # D11 KEEPREAD: one figure per attack
const RUN_ANIM: float = 3.2 # the walk cycle plays this much faster while it charges
## Fallback anchor points (Builder A's measured values); the sheet JSON's "points" key wins when present.
const POINT_DEFAULTS: Dictionary = {
	"eye": {"front": [1, -48], "side": [20, -53], "back": null},
	"head_top": {"front": [0, -68], "side": [13, -63], "back": [0, -69]},
	"body_centre": {"front": [0, -24], "side": [0, -24], "back": [0, -24]},
	"cone_tip_cap": {"front": [-10, 25], "side": [36, 4], "back": [24, -25]},
}
static var _pts: Dictionary = {}
static var _pts_loaded: bool = false
const POST_STEP: float = 112.0
## Body alpha while Wick stands behind it (the same see-through the tall scenery props use), plus a cream marker.
const OCCLUDED_A: float = 0.55
const BODY_HALF_W: float = 24.0
const BODY_H: float = 70.0
const DEATH_ANIM: float = 1.6
const TELL_ANIM: Dictionary = {"rush": "vault_tell", "slam": "cap_tell", "leap": "vault_tell", "whirl": "sweep_tell", "toll": "toll_tell"}
const COMMIT_ANIM: Dictionary = {"slam": "cap_commit", "whirl": "sweep_commit", "toll": "toll_commit"}
const RECOVER_ANIM: Dictionary = {"rush": "sweep_recover", "slam": "cap_recover", "leap": "vault_recover", "whirl": "sweep_recover", "toll": "guard"}

static func c(key: String) -> Color: return PAL[key] as Color


## An art anchor point relative to the feet for a facing angle (front / back / side, side mirrored for left),
## read once from the sheet JSON's "points". Vector2.INF when the point is hidden in that direction.
static func point(id: String, ang: float) -> Vector2:
	if not _pts_loaded:
		_pts_loaded = true
		if FileAccess.file_exists(SHEET_JSON):
			var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(SHEET_JSON))
			if j is Dictionary and (j as Dictionary).get("points") is Dictionary:
				_pts = (j as Dictionary)["points"] as Dictionary
	var f: Vector2 = Vector2.from_angle(ang)
	var key: String = "side"
	var flip: bool = false
	if absf(f.y) > absf(f.x) * 1.15: key = "front" if f.y >= 0.0 else "back"
	else: flip = f.x < 0.0
	var src: Dictionary = _pts if _pts.get(id) is Dictionary else POINT_DEFAULTS
	var dv: Variant = (src.get(id, {}) as Dictionary).get(key)
	if not (dv is Array) or (dv as Array).size() < 2:
		return Vector2.INF
	var v := Vector2(float((dv as Array)[0]), float((dv as Array)[1]))
	return Vector2(-v.x, v.y) if flip else v


static func draw_keeper(k: LxCurfewKeeperBrain) -> void:
	var o: Vector2 = -k.position # world -> local
	var fred: bool = LxHudFx.flash_reduced()
	var clk: float = k.anim_t
	_draw_line(k, o, fred)
	LxKeepRead.ensure_guard(k) # D11: his guard and "open now" on the ground at his feet (read_guard.gd)
	if k.state == LxEnemyBrain.State.DEAD:
		_draw_body(k, Vector2.ZERO, fred)
		LxCurfewKeeperBrain.DeathScript.draw(k) # the fissures across its bell
		return
	var awake: bool = k.state != LxEnemyBrain.State.ROUTINE and k.state != LxEnemyBrain.State.RETURN
	var dead_r: float = lerpf(40.0, 72.0, clampf(k.dread_level / 0.65, 0.0, 1.0)) if awake else 40.0
	LxBossTelegraphFx._draw_dither_fill(k, Vector2.ZERO, roundf(dead_r), Color(c("void"), 0.35))
	_draw_telegraphs(k, o, clk)
	Viol.draw_under(k, o, clk)
	Snuff.draw_under(k, o) # D10: the Snuffer's Pounce
	Fx.draw_rush_lane(k, o, clk, false)
	var mv: RefCounted = k.moves
	var air: Vector2 = Vector2(0.0, -roundf(float(mv.call("air_h")))) if mv != null else Vector2.ZERO
	if k._sprite_sheet == null or air.y < -1.0: _draw_shadow(k, air) # sheet frames carry their own (grounded) shadow
	if mv != null and (bool(mv.call("is_rushing")) or bool(mv.call("is_skidding"))):
		var wn: String = run_anim(k)
		Fx.draw_ghosts(k, o, wn, k.anim_t * (1.0 if wn.begins_with("run") else RUN_ANIM))
	Fx.draw_trail(k, o)
	var away: bool = sin(k.facing) < -0.38 # facing up the screen: the ward sits behind the body
	if away: _draw_ward(k, air, fred, true)
	var occ: bool = _wick_behind(k, air, o)
	var oa: float = move_toward(float(k.get_meta(&"occl_a", 1.0)), OCCLUDED_A if occ else 1.0, 0.12)
	k.set_meta(&"occl_a", oa)
	_draw_open(k, fred)
	_draw_body(k, air, fred, oa)
	if not away: _draw_ward(k, air, fred, false)
	_draw_telegraph_edges(k, o, clk)
	Viol.draw_over(k, o, clk)
	Snuff.draw_over(k, o)
	Shapes.draw(k, o, clk)
	Fx.draw_rush_lane(k, o, clk, true)
	Fx.draw_eye_flare(k)
	_draw_crown(k, air, fred)
	Fx.draw_scream(k)
	if occ: _draw_wick_marker(k, o)
	if mv != null:
		for m: Dictionary in (mv.get("motes") as Array):
			var f: float = clampf(float(m["t"]) / 0.45, 0.0, 1.0)
			var p: Vector2 = ((m["from"] as Vector2).lerp(m["to"] as Vector2, f) + o).round()
			k.draw_rect(Rect2(p - Vector2.ONE, Vector2(3.0, 3.0)), c("void"))
			k.draw_rect(Rect2(p, Vector2(1.0, 1.0)) if f > 0.8 else Rect2(p, Vector2(2.0, 2.0)), c("sky")) # the ward's drink: cold, never a hit's gold

static func _draw_line(k: LxCurfewKeeperBrain, o: Vector2, fred: bool) -> void:
	if not k.has_line:
		return
	var dead: bool = k.state == LxEnemyBrain.State.DEAD
	var fade: float = clampf(k.death_t / 1.4, 0.0, 1.0) if dead else 0.0
	if dead and k.death_t > LxCurfewKeeperBrain.DEATH_SHOW:
		return
	var wp: Vector2 = k._get_real_wick_pos()
	var y: float = roundf(k.line_y + o.y)
	var x0: float = roundf(k.line_x0 + o.x)
	var x1: float = roundf(k.line_x1 + o.x)
	var near: bool = absf(wp.y - k.line_y) <= 32.0 and wp.x >= k.line_x0 and wp.x <= k.line_x1
	if fade < 1.0:
		var x: float = x0
		while x < x1:
			var solid: bool = near and absf(x - (wp.x + o.x)) <= 64.0
			var seg: float = 1.0 if (solid or int((x - x0) / 3.0) % 2 == 0) else 0.0
			if seg > 0.0 and (not dead or fmod(x * 7.0, 1.0 + fade * 3.0) < 1.0):
				k.draw_rect(Rect2(x, y + 1.0, 2.0, 1.0), c("wine"))
				k.draw_rect(Rect2(x, y, 2.0, 1.0), c("coral"))
			x += 2.0
	var n: int = 0
	var px: float = k.line_x0
	while px <= k.line_x1 + 0.5:
		var lp := Vector2(roundf(px + o.x), y)
		var lit: bool = dead and k.death_t >= float(n) * 0.12
		k.draw_rect(Rect2(lp + Vector2(-1.0, -12.0), Vector2(2.0, 12.0)), c("void"))
		k.draw_rect(Rect2(lp + Vector2(-1.0, -12.0), Vector2(1.0, 12.0)), c("stone"))
		if not dead:
			_draw_post_dash_plate(k, lp)
		else:
			k.draw_rect(Rect2(lp + Vector2(-3.0, -17.0), Vector2(6.0, 5.0)), c("night"))
			k.draw_rect(Rect2(lp + Vector2(-2.0, -16.0), Vector2(4.0, 3.0)), c("gold") if lit else c("dusk"))
			k.draw_rect(Rect2(lp + Vector2(1.0, -16.0), Vector2(1.0, 1.0)), c("cream") if lit else c("mauve"))
		px += POST_STEP; n += 1
	if k.line_bump_t > 0.0 and not dead:
		var bp: Vector2 = (k.line_bump_at + o).round() + Vector2(0.0, -5.0 * float(k.line_side))
		var r: float = 2.0 + (0.2 - k.line_bump_t) * 20.0
		var col: Color = c("gold") if (fred or int(k.line_bump_t * 30.0) % 2 == 0) else c("cream")
		for i: int in range(4):
			var d: Vector2 = Vector2.from_angle(float(i) * PI * 0.5 + 0.785) * r
			k.draw_rect(Rect2((bp + d).round(), Vector2(1.0, 1.0)), col)


## NAV-10: while the post is manned each rope post carries the Orchard beacon's coral dash plate (the same glyph):
## this road opens with the dash, learned elsewhere. Where to go, not how to beat him.
static func _draw_post_dash_plate(k: LxCurfewKeeperBrain, lp: Vector2) -> void:
	k.draw_rect(Rect2(lp + Vector2(-5.0, -20.0), Vector2(11.0, 9.0)), c("void"))
	k.draw_rect(Rect2(lp + Vector2(-4.0, -19.0), Vector2(9.0, 7.0)), c("coral"))
	k.draw_rect(Rect2(lp + Vector2(-3.0, -18.0), Vector2(7.0, 5.0)), c("night"))
	k.draw_rect(Rect2(lp + Vector2(-3.0, -18.0), Vector2(2.0, 1.0)), c("coral"))
	k.draw_rect(Rect2(lp + Vector2(-2.0, -16.0), Vector2(3.0, 1.0)), c("coral"))
	k.draw_rect(Rect2(lp + Vector2(-3.0, -14.0), Vector2(2.0, 1.0)), c("coral"))
	k.draw_rect(Rect2(lp + Vector2(1.0, -18.0), Vector2(1.0, 5.0)), c("cream"))
	k.draw_rect(Rect2(lp + Vector2(2.0, -17.0), Vector2(1.0, 3.0)), c("cream"))
	k.draw_rect(Rect2(lp + Vector2(3.0, -16.0), Vector2(1.0, 1.0)), c("cream"))


static func _draw_telegraphs(k: LxCurfewKeeperBrain, _o: Vector2, clk: float) -> void:
	var mv: RefCounted = k.moves
	if mv == null:
		return
	var atk: String = str(mv.get("atk"))
	var st: int = k.state
	var u: float = float(mv.call("progress", k)) if st == LxEnemyBrain.State.TELL else 1.0
	if st == LxEnemyBrain.State.TELL or st == LxEnemyBrain.State.COMMIT:
		if atk == "toll":
			var tr: float = 44.0 if st == LxEnemyBrain.State.TELL else lerpf(12.0, 44.0, float(mv.call("progress", k)))
			LxBossTelegraphFx.draw_ground_danger_ring(k, Vector2.ZERO, tr, u, clk, "wine", "rose")


static func _draw_shadow(k: LxCurfewKeeperBrain, air: Vector2) -> void:
	var sc: float = 1.0 - clampf(-air.y / 40.0, 0.0, 0.45)
	var pts := PackedVector2Array()
	for i: int in range(12):
		var a: float = TAU * float(i) / 12.0
		pts.append(Vector2(roundf(cos(a) * 13.0 * sc + 3.0), roundf(sin(a) * 4.0 * sc + 1.0)))
	k.draw_colored_polygon(pts, Color(c("night"), 0.7))


## The rush's cycle: the flat-out sprint (run), or the old sped-up stalk on a sheet without it.
static func run_anim(k: LxCurfewKeeperBrain) -> String:
	var an: Dictionary = k._sprite_sheet.animations if k._sprite_sheet != null else {}
	var p2: bool = k.phase >= 2
	if an.has("run"): return "run_p2" if (p2 and an.has("run_p2")) else "run"
	return "walk_p2" if (p2 and an.has("walk_p2")) else "walk"


## True while the body is drawn pitched flat (the sprint, a staged lunge): head-anchored marks move or hide.
static func is_flat(k: LxCurfewKeeperBrain) -> bool:
	if k.has_meta(&"stage_anim"): return str(k.get_meta(&"stage_anim")) in ["run", "devour", "grip", "grip_p2", "eat"] # KEEPFIX2 eat: upright, but its bell is thrown about: no crown lamps
	return k.moves != null and bool(k.moves.call("is_rushing")) and k._sprite_sheet != null and k._sprite_sheet.animations.has("run")


static func _anim_name(k: LxCurfewKeeperBrain) -> String:
	if k.has_meta(&"stage_anim"): return str(k.get_meta(&"stage_anim")) # a staged scene poses it (the trailer)
	var atk: String = str(k.moves.get("atk")) if k.moves != null else ""
	if atk == "snuff" and k.state in [LxEnemyBrain.State.TELL, LxEnemyBrain.State.COMMIT, LxEnemyBrain.State.RECOVER]: return str((k.moves.get("snuff") as RefCounted).call("anim", k.moves, k.state))
	match k.state:
		LxEnemyBrain.State.ROUTINE: return "routine"
		LxEnemyBrain.State.NOTICE: return "guard" if k.has_meta(&"lx_eye_lit") else "wake" # KEEPRISE: risen, eye lit
		LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN, LxEnemyBrain.State.RETURN:
			return "walk" if k.moving else "guard"
		LxEnemyBrain.State.TELL: return str(TELL_ANIM.get(atk, "guard"))
		LxEnemyBrain.State.COMMIT:
			if atk == "rush": return run_anim(k).trim_suffix("_p2") if bool(k.moves.call("is_rushing")) else "vault_land"
			if atk == "leap": return "vault_air" if bool(k.moves.call("is_airborne")) else "vault_land"
			return str(COMMIT_ANIM.get(atk, "guard"))
		LxEnemyBrain.State.RECOVER: return str(RECOVER_ANIM.get(atk, "guard"))
		LxEnemyBrain.State.STAGGER: return "phase2" if k.mode == "shift" else "stagger"
		LxEnemyBrain.State.DEAD: return "death"
	return "guard"


## Seconds into the anim: loops run on anim_t; one-shots are stretched over the real (scaled) state length.
static func _anim_time(k: LxCurfewKeeperBrain, sheet: LxSpriteSheet, name: String) -> float:
	if k.has_meta(&"stage_anim_t"): return float(k.get_meta(&"stage_anim_t"))
	if name.begins_with("snuff_torn") and k.moves != null: return float((k.moves.get("snuff") as RefCounted).call("anim_time", k, k.moves))
	if k.moves != null and bool(k.moves.call("is_rushing")):
		return k.anim_t * (1.0 if name.begins_with("run") else RUN_ANIM)
	var anim: Dictionary = sheet.animations.get(name, {}) as Dictionary
	if anim.is_empty() or bool(anim.get("loop", true)):
		return k.anim_t
	var total: float = 0.0
	var dirs: Dictionary = anim.get("dirs", {}) as Dictionary
	if not dirs.is_empty():
		var d0: Dictionary = dirs.values()[0] as Dictionary
		for ms: Variant in (d0.get("ms", []) as Array): total += float(ms) / 1000.0
	var prog: float = 0.0
	match k.state:
		LxEnemyBrain.State.DEAD: prog = clampf(k.death_t / DEATH_ANIM, 0.0, 1.0)
		LxEnemyBrain.State.NOTICE: prog = 1.0 - clampf(k.state_timer / maxf(k.dread_len, 0.01), 0.0, 1.0)
		LxEnemyBrain.State.STAGGER: prog = 1.0 - clampf(k.state_timer / LxCurfewKeeperBrain.SHIFT_TIME, 0.0, 1.0)
		LxEnemyBrain.State.RECOVER: prog = clampf(float(k.moves.get("land_t")) / 0.18, 0.0, 1.0)
		_: prog = float(k.moves.call("progress", k)) if k.moves != null else 0.0
	return prog * total * 0.999


static func _draw_body(k: LxCurfewKeeperBrain, air: Vector2, fred: bool, alpha: float = 1.0) -> void:
	var sheet: LxSpriteSheet = k._sprite_sheet
	var name: String = _anim_name(k)
	if k.phase >= 2 and sheet != null and sheet.animations.has(name + "_p2"):
		name += "_p2"
	var sq: float = 0.0 # no hit flash or squash: it swallows the light instead (keeper_swallow.gd)
	var mod: Color = k._sprite_tint
	mod.a *= alpha
	if sheet != null and sheet.animations.has(name):
		var run: bool = k.moves != null and bool(k.moves.call("is_rushing")) and not name.begins_with("run")
		var sc := Vector2(1.08, 0.94) if run else Vector2(1.0 + 0.06 * sq, 1.0 - 0.05 * sq)
		if sheet.draw_actor(k, air, name, Vector2.from_angle(k.facing), _anim_time(k, sheet, name), mod, sc):
			_draw_eye(k, air, fred, true)
			return
	_draw_greybox(k, air, fred)


static func _eye_local(k: LxCurfewKeeperBrain) -> Vector2:
	if k.has_meta(&"stage_anim"): return Vector2.INF
	return point("eye_run" if is_flat(k) else "eye", k.facing)


static func _draw_eye(k: LxCurfewKeeperBrain, air: Vector2, fred: bool, overlay: bool) -> void:
	var e: Vector2 = _eye_local(k)
	if not e.is_finite() or k.state == LxEnemyBrain.State.DEAD or k.is_breaking():
		return
	var lit: float = k.gaze_lit if k.state == LxEnemyBrain.State.ROUTINE else 1.0
	if overlay and (LxKeeperEye.on() or (k.phase < 2 and k.state != LxEnemyBrain.State.ROUTINE)):
		return # FINALE3 PULL: over his art the eye is light inside him (keeper_eye.gd via foe_lights), never a 2x2 on top
	var col: Color = c("coral") if k.phase >= 2 else (c("ice") if lit > 0.5 else c("dusk"))
	var p: Vector2 = (e + air).round()
	k.draw_rect(Rect2(p - Vector2.ONE, Vector2(2.0, 2.0)), col)
	if lit > 0.9 and not fred and k.state == LxEnemyBrain.State.TELL:
		k.draw_rect(Rect2(p + Vector2(-1.0, -2.0), Vector2(1.0, 1.0)), c("cream"))


## Palette greybox: too tall, thin stilt legs, a tilted bronze bell for a head, one eye, a coat that drips dark,
## an iron pole ending in a snuffer cone. Used until (or wherever) the sheet is missing.
static func _draw_greybox(k: LxCurfewKeeperBrain, air: Vector2, fred: bool) -> void:
	var f: Vector2 = Vector2.from_angle(k.facing)
	var sx: float = -1.0 if f.x < -0.01 else 1.0
	var down: float = 6.0 if (k.is_breaking() or k.state == LxEnemyBrain.State.DEAD) else 0.0
	var b: Vector2 = air + Vector2(0.0, down)
	var flash: bool = false # no hit flash (keeper_swallow.gd)
	var coat: Color = (c("apricot") if fred else c("cream")) if flash else c("deep")
	if k.state != LxEnemyBrain.State.DEAD:
		k.draw_rect(Rect2(b + Vector2(-6.0, -26.0), Vector2(2.0, 26.0 - down)), c("night"))
		k.draw_rect(Rect2(b + Vector2(4.0, -26.0), Vector2(2.0, 26.0 - down)), c("night"))
	var coat_pts := PackedVector2Array([b + Vector2(-9.0, -48.0), b + Vector2(9.0, -48.0), b + Vector2(15.0, -12.0), b + Vector2(-15.0, -12.0)])
	k.draw_colored_polygon(coat_pts, coat)
	k.draw_polyline(PackedVector2Array([coat_pts[0], coat_pts[1], coat_pts[2], coat_pts[3], coat_pts[0]]), c("night"), 1.0)
	k.draw_rect(Rect2(b + Vector2(-14.0, -13.0), Vector2(28.0, 1.0)), c("coral"))
	for i: int in range(3):
		var dy: float = float(int(k.anim_t * 4.0 + float(i) * 1.7) % 4)
		k.draw_rect(Rect2(b + Vector2(-10.0 + float(i) * 9.0, -11.0 + dy), Vector2(1.0, 2.0)), c("void"))
	var tilt: float = 3.0 * sx if k.phase < 2 else 5.0 * sx
	var hb: Vector2 = b + Vector2(tilt, 0.0)
	var bell := PackedVector2Array([hb + Vector2(-4.0, -64.0), hb + Vector2(4.0, -64.0), hb + Vector2(9.0, -50.0), hb + Vector2(-9.0, -50.0)])
	k.draw_colored_polygon(bell, c("gold") if not flash else c("cream"))
	k.draw_polyline(PackedVector2Array([bell[0], bell[1], bell[2], bell[3], bell[0]]), c("apricot"), 1.0)
	k.draw_rect(Rect2(hb + Vector2(-7.0, -51.0), Vector2(14.0, 2.0)), c("void"))
	if k.phase >= 2:
		k.draw_rect(Rect2(hb + Vector2(1.0, -62.0), Vector2(1.0, 10.0)), c("wine"))
	var pole_top: Vector2 = b + Vector2(13.0 * sx, -60.0)
	var pole_end: Vector2 = b + Vector2(15.0 * sx, 6.0)
	if k.state == LxEnemyBrain.State.TELL or k.state == LxEnemyBrain.State.COMMIT:
		pole_top = b + point("body_centre", k.facing) + f * 40.0 + Vector2(0.0, -10.0)
	k.draw_line(pole_top.round(), pole_end.round(), c("void"), 2.0)
	var cone := PackedVector2Array([pole_top + Vector2(-5.0, 0.0), pole_top + Vector2(5.0, 0.0), pole_top + Vector2(0.0, -8.0)])
	k.draw_colored_polygon(cone, c("gold"))
	k.draw_rect(Rect2((pole_top + Vector2(-3.0, -1.0)).round(), Vector2(6.0, 1.0)), c("void"))
	_draw_eye(k, air + Vector2(tilt, 0.0), fred, false)


## Facing away (up the screen) it is drawn before the body on a wider arc, so only its ends show past the coat
## instead of a coral patch on the Keeper's back.
## D7 (blind round 5, K #2: "guarded, vulnerable and hit are too easy to confuse"; DEMO_STANDARDS: gold is Wick's and
## "open now" alone): the ward is a closed guard, a solid 2 px ice shield arc with its ends turned in toward him (stone
## and narrow in a recovery: only his front still guards), never gold; a blocked blow flashes it cream and kicks it out
## 3 px (the grey ricochet flies off it, LxDeflectFx). Drawing only: the ward's angles are the brain's.
static func _draw_ward(k: LxCurfewKeeperBrain, air: Vector2, fred: bool, behind: bool) -> void:
	var wh: float = k.ward_half()
	if wh <= 0.0 or is_flat(k) or (LxKeepRead.enabled() and k.ward_flash_t <= 0.0): # D11: the ground wall is the guard; this arc only shows a blow turned
		return
	var ctr: Vector2 = air + point("body_centre", k.facing)
	var flash: bool = k.ward_flash_t > 0.0
	var pop: float = roundf(3.0 * clampf(k.ward_flash_t / 0.16, 0.0, 1.0)) if flash else 0.0
	var r: float = (30.0 if behind else 20.0) + pop
	var col: Color = c("cream") if (flash and not fred) else (c("ice") if wh > 1.0 else c("stone"))
	LxBossTelegraphFx._draw_pixel_rune_arc(k, ctr, r, k.facing - wh, k.facing + wh, col, c("void"), 2.0, false)
	for sd: float in [-1.0, 1.0]: # the shield's ends turned in: a closed guard, not a swing
		var dir: Vector2 = Vector2.from_angle(k.facing + wh * sd)
		var e0: Vector2 = (ctr + dir * r).round()
		var e1: Vector2 = (ctr + dir * (r - 5.0)).round()
		k.draw_line(e0, e1, c("void"), 4.0)
		k.draw_line(e0, e1, col, 2.0)


## D7: "open now" (DEMO_STANDARDS: a gold dotted ellipse at the feet) for the whole of his punish window: every
## recovery (his narrow ward still turns the front) and a posture break; never a phase roar, never mid-attack.
static func _draw_open(k: LxCurfewKeeperBrain, fred: bool) -> void:
	if LxKeepRead.enabled(): return # D11: read_guard.gd draws "open now" on the side the ward leaves free
	var a: float = 0.0
	if k.state == LxEnemyBrain.State.RECOVER:
		a = 0.8
	elif k.state == LxEnemyBrain.State.STAGGER and k.mode == "break":
		a = 0.95 if fred else 0.8 + 0.2 * sin(k.anim_t * 5.0)
	if a > 0.01:
		LxTellFx.open_mark(k, Vector2(0.0, 1.0), 20.0, a)


static func _draw_crown(k: LxCurfewKeeperBrain, air: Vector2, fred: bool) -> void:
	if (k.state == LxEnemyBrain.State.ROUTINE and k.lamps <= 0) or is_flat(k):
		return
	var top: Vector2 = air + point("head_top", k.facing)
	for i: int in range(LxCurfewKeeperBrain.LAMPS_MAX):
		var a: float = lerpf(-2.6, -0.54, float(i) / 5.0)
		var p: Vector2 = (top + Vector2(-1.0, 11.0) + Vector2.from_angle(a) * 18.0).round()
		var lit: bool = i < k.lamps
		var col: Color = c("dusk")
		if lit:
			col = c("cream") if (k.lamps >= LxCurfewKeeperBrain.LAMPS_MAX and not fred and int(k.anim_t * 8.0) % 2 == 0) else c("gold")
		k.draw_rect(Rect2(p - Vector2.ONE, Vector2(5.0, 5.0)), c("void"))
		k.draw_rect(Rect2(p, Vector2(3.0, 3.0)), col)


## Wick's feet are within the body's footprint and above the Keeper's feet: y-sort draws him under it.
static func _wick_behind(k: LxCurfewKeeperBrain, air: Vector2, _o: Vector2) -> bool:
	if not k._has_player():
		return false
	var wp: Vector2 = k._get_real_wick_pos()
	var dy: float = k.pos.y - wp.y
	return dy > 1.0 and dy < BODY_H - air.y and absf(wp.x - k.pos.x) < BODY_HALF_W


## Cream corner brackets (void-backed) round Wick's body box, so he is never lost behind the Keeper.
static func _draw_wick_marker(k: LxCurfewKeeperBrain, o: Vector2) -> void:
	var b: Vector2 = (k._get_real_wick_pos() + o).round()
	var r := Rect2(b + Vector2(-7.0, -17.0), Vector2(14.0, 18.0))
	for pass_i: int in range(2):
		var col: Color = c("void") if pass_i == 0 else c("cream")
		var d: Vector2 = Vector2.ONE if pass_i == 0 else Vector2.ZERO
		for cx: float in [r.position.x, r.end.x - 1.0]:
			for cy: float in [r.position.y, r.end.y - 1.0]:
				var sx: float = 1.0 if cx == r.position.x else -1.0
				var sy: float = 1.0 if cy == r.position.y else -1.0
				k.draw_rect(Rect2(Vector2(cx, cy) + d, Vector2(1.0, 1.0)), col)
				k.draw_rect(Rect2(Vector2(cx + sx, cy) + d, Vector2(1.0, 1.0)), col)
				k.draw_rect(Rect2(Vector2(cx + sx * 2.0, cy) + d, Vector2(1.0, 1.0)), col)
				k.draw_rect(Rect2(Vector2(cx, cy + sy) + d, Vector2(1.0, 1.0)), col)
				k.draw_rect(Rect2(Vector2(cx, cy + sy * 2.0) + d, Vector2(1.0, 1.0)), col)


## Telegraph rims again after the body, so the coat and pole never hide the edge of a danger zone.
static func _draw_telegraph_edges(k: LxCurfewKeeperBrain, _o: Vector2, clk: float) -> void:
	var mv: RefCounted = k.moves
	var st: int = k.state
	if mv == null or (st != LxEnemyBrain.State.TELL and st != LxEnemyBrain.State.COMMIT):
		return
	var fred: bool = LxHudFx.flash_reduced()
	var hi: bool = true # no strobe (D3_CLEAN)
	var u: float = float(mv.call("progress", k)) if st == LxEnemyBrain.State.TELL else 1.0
	var rim: Color = c("cream") if (u > 0.72 and hi) else c("rose") # Round 2 (D4L): danger is rose, never gold
	var dv: Color = Color(c("void"), 0.85)
	var ph: float = clk * (0.18 if fred else 0.35)
	if str(mv.get("atk")) == "toll":
		var tr: float = 44.0 if st == LxEnemyBrain.State.TELL else lerpf(12.0, 44.0, float(mv.call("progress", k)))
		LxBossTelegraphFx._draw_pixel_rune_arc(k, Vector2.ZERO, tr, 0.0, TAU, rim, dv, 1.0, true, ph)


