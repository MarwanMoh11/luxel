class_name LxOwlMotion
extends RefCounted
## The owl's drawing between its sheet frames (motion pass M1, 2026-12-01; the Watcher, D4E 2026-12-04). Drawing only:
## never moves pos, altitude or a hitbox, never changes a timing. Only the plain owl (kind "owl"); the phantom owl
## keeps its own look. The Watcher's frames carry its holds and snaps (the head's quarter turn, the wingbeat, the
## lock's spread, the dive, the crash), so the body is no longer squashed or stretched by code:
##   perch   it looks round its lawn in held turns that snap (the facing jumps between front and either side)
##   cruise  the "cruise" frames (a view of the sheet whose routine is the flight: sync_sheet)
##   lock    the tell: it rears back away from its line and lifts, a flutter in the last instant
##   stagger a shaken wobble

const LOOK_TURN: float = 0.95 # radians off its perch facing: enough to swing the sheet from front to side
const GAZE := {"front": Vector2(0.0, -16.0), "back": Vector2(0.0, -16.0), "side": Vector2(2.0, -18.0)} # owl.json "gaze"
const BODY := {"front": Vector2(0.0, -11.0), "back": Vector2(0.0, -11.0), "side": Vector2(0.0, -9.0)}


static func step_perch_look(b: LxOwlBrain, dt: float) -> void:
	if b.kind != "owl":
		return
	b._look_t += dt
	# Held looks that snap: its lawn, a while; one side; back; the other side (a 7 s round).
	var ph: float = fmod(b._look_t, 7.0)
	var turn: float = 0.0
	if ph >= 2.6 and ph < 4.3:
		turn = LOOK_TURN
	elif ph >= 5.1 and ph < 6.6:
		turn = -LOOK_TURN
	b.facing = b._perch_facing + turn


## Which view of its sheet to draw: in the air outside the lock and the dive it flies ("cruise" frames under the
## brain's own "routine" name, so the anim clock, a Dusk pose hold and the hurt shapes need no change).
static func sync_sheet(b: LxOwlBrain) -> void:
	if b.kind != "owl":
		return
	if b._sprite_sheet != null and b._sprite_sheet != b._perch_sheet and b._sprite_sheet != b._fly_sheet:
		b._perch_sheet = b._sprite_sheet
		b._fly_sheet = null
		if b._perch_sheet.animations.has("cruise"):
			var anims: Dictionary = (b._perch_sheet.animations as Dictionary).duplicate()
			anims["routine"] = anims["cruise"]
			var v := LxSpriteSheet.new()
			v.tex = b._perch_sheet.tex
			v.default_anchor = b._perch_sheet.default_anchor
			v.props = b._perch_sheet.props
			v.animations = anims
			b._fly_sheet = v
	if b._perch_sheet == null:
		return
	var airborne: bool = b.state == LxEnemyBrain.State.POSITION or b.state == LxEnemyBrain.State.WAIT_TOKEN \
			or b.state == LxEnemyBrain.State.NOTICE or b.state == LxEnemyBrain.State.RETURN
	b._sprite_sheet = b._fly_sheet if (b._fly_sheet != null and airborne and b.altitude > 3.0) else b._perch_sheet


static func _view(b: LxOwlBrain) -> String:
	var fwd: Vector2 = Vector2.from_angle(b.facing)
	if absf(fwd.y) > absf(fwd.x) * 1.15:
		return "front" if fwd.y >= 0.0 else "back"
	return "side"


## Where its eyes are in the lock frame, from the drawn feet (the lock's dotted line starts there).
static func gaze_offset(b: LxOwlBrain) -> Vector2:
	if b.kind != "owl":
		return Vector2.ZERO
	var v: String = _view(b)
	var g: Vector2 = GAZE[v] as Vector2
	if v == "side" and Vector2.from_angle(b.facing).x < 0.0:
		g.x = -g.x
	return g


## Its body's middle in the dive frames, from the drawn feet (the dive's wake streams from there).
static func body_offset(b: LxOwlBrain) -> Vector2:
	if b.kind != "owl":
		return Vector2.ZERO
	return BODY[_view(b)] as Vector2


static func motion(b: LxOwlBrain) -> Array:
	var fred: bool = LxHudFx.flash_reduced()
	var off := Vector2.ZERO
	var sc := Vector2.ONE
	if b.kind != "owl":
		return [off, sc]
	var fwd: Vector2 = Vector2.from_angle(b.facing)
	match b.state:
		LxEnemyBrain.State.TELL:
			var prog: float = 1.0 - clampf(b.state_timer / maxf(b.last_tell_duration, 0.05), 0.0, 1.0)
			off = -fwd * roundf(4.0 * prog) + Vector2(0.0, -roundf(2.0 * prog))
			if b.state_timer <= LxOwlBrain.LOCK_AIM_CUTOFF * b._assist_tell_scale() and not fred:
				off.y += 1.0 if int(b.anim_t * 30.0) % 2 == 0 else 0.0
		LxEnemyBrain.State.STAGGER:
			var wob: float = 0.0 if fred else sin(b.anim_t * 24.0) * 1.5
			off = Vector2(roundf(wob), 0.0)
	return [off, sc]
