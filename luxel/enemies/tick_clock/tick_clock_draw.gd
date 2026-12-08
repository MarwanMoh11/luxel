class_name LxTickClockDraw
extends RefCounted
## The Mantel Valet's drawing (kind `tick_clock`, D4E 2026-12-04; split out of tick_clock/brain.gd). Drawing only:
## nothing here moves pos, a dart, a timer or a hitbox.
##   - Which of its own anims the base draw shows (the `anim_override` meta, like the Valet's art): `walk` while it
##     keeps its distance (POSITION / WAIT_TOKEN / RETURN; the routine is its idle and its tic) and `notice` as it
##     starts. Never while a light-bell stun holds its pose.
##   - The aim line (LxTellFx, unchanged grammar) and the thrown hands, both drawn out of its face, not its ankles.
## The alarm ticks that blinked either side of the old bell at 8 Hz are gone (DEMO_STANDARDS 6: nothing blinks faster
## than ~1 Hz, one marker per threat): the wind-up is in the frames (the key spins and heats, the eyes flood, the
## hands whirl and come out long and gold).

const OWN: Array[String] = ["walk", "notice"]
const FACE_Y: float = -9.0 # where the hands leave from: the bottom of its dial (the sheet's dial centre is ~16 px up)


static func pick(b: LxTickClockBrain) -> void:
	if b._sprite_sheet == null or b.has_meta(&"lx_pose_hold"):
		return
	var want: String = ""
	match b.state:
		LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN, LxEnemyBrain.State.RETURN:
			want = "walk"
		LxEnemyBrain.State.NOTICE:
			want = "notice"
	if want != "" and not b._sprite_sheet.animations.has(want):
		want = ""
	var cur: String = str(b.get_meta(&"anim_override")) if b.has_meta(&"anim_override") else ""
	if want != "":
		if cur != want and (cur == "" or OWN.has(cur)):
			b.set_meta(&"anim_override", want)
	elif OWN.has(cur):
		b.remove_meta(&"anim_override")


static func draw_extra(b: LxTickClockBrain, _off: Vector2) -> void:
	if b.state == LxEnemyBrain.State.TELL:
		aim_line(b, b.aim_locked)
	darts(b)


## The darts' lane on the ground out of its feet (D4H, LxTellFx's bold zone; DART_HIT_R each side, AIM_LEN long, then
## the darts fly on): its fill growing as it aims, coral while it aims, cream-edged once locked.
static func aim_line(b: LxTickClockBrain, locked: bool) -> void:
	LxTellFx.zone_lane(b, Vector2.ZERO, b.aim_dir * LxTickClockBrain.AIM_LEN, LxTickClockBrain.DART_HIT_R, LxPalette.PAL["coral"] as Color,
			LxTellFx.tell_alpha(b), LxTellFx.tell_prog(b), locked, b.body_radius + 4.0)


## The thrown clock hands: a rose shaft with a spade tip (a cream point, two rose barbs), on a dark drop (Round 2, D4L:
## an enemy shot is rose, never Wick's gold).
static func darts(b: LxTickClockBrain) -> void:
	var gold: Color = LxPalette.PAL["rose"] as Color
	var shade := Color(LxPalette.PAL["void"] as Color, 0.6)
	for dd: Dictionary in b.darts:
		var dir: Vector2 = dd["d"] as Vector2
		var tip: Vector2 = ((dd["p"] as Vector2) - b.position + Vector2(0.0, FACE_Y)).round()
		var tail: Vector2 = (tip - dir * LxTickClockBrain.DART_LEN).round()
		var side := Vector2(-dir.y, dir.x)
		var barb: Vector2 = tip - dir * 1.5
		b.draw_line(tail + Vector2(0.0, 1.0), tip + Vector2(0.0, 1.0), shade, 1.0)
		b.draw_line(tail, tip, gold, 1.0)
		b.draw_rect(Rect2((barb + side).round(), Vector2.ONE), gold)
		b.draw_rect(Rect2((barb - side).round(), Vector2.ONE), gold)
		b.draw_rect(Rect2(tip, Vector2.ONE), LxPalette.PAL["cream"] as Color)
