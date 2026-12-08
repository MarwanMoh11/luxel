class_name LxRewardDropSeat
extends RefCounted
## The seated drop's moments for LxRewardDrop (D4B_E2, 2026-12-04; Marwan: "the item that drops from the Clockwork
## should have a cool animation where it goes on the pedestal"): light gathering into the item as it rises and hangs,
## the clasp locking it onto its pedestal with a light pillar, and the arpeggio's notes. Kept out of reward_drop.gd
## (600-line cap). Everything draws on the drop's overlay (layer 6, above the dark), palette colours only.

const PAL: Dictionary = LxPalette.PAL


## The clasp closes on the pedestal: a click and a clock tick, the arpeggio's top as a crystal chord, a light pillar.
static func seat_lock(d: LxRewardDrop) -> void:
	d._pillar = 1.0
	d._sfx("key_drop")
	d._sfx("clockwork_chime")
	d._sfx("great_lamp_bloom")
	note(d, "shard_crystal", 7, -3.0)
	d._burst(d.seat + Vector2(0, -8), 110.0, 1.6, 1.0)
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.07 if LxHudFx.flash_reduced() else 0.14)


## One note of the gather arpeggio: a shard sample pitched `step` degrees up D harmonic minor (LxShardAudio's scale),
## on the drop's own three voices (the same samples and near the same levels as a shard pickup run).
static func note(d: LxRewardDrop, sample: String, step: int, db: float) -> void:
	var path: String = "res://luxel/audio/sfx/%s.ogg" % sample
	if not ResourceLoader.exists(path):
		return
	if d._voices.is_empty():
		for i: int in 3:
			var pl := AudioStreamPlayer.new()
			pl.bus = LxAudioService.BUS_SFX if AudioServer.get_bus_index(LxAudioService.BUS_SFX) >= 0 else &"Master"
			d.add_child(pl)
			d._voices.append(pl)
	var v: AudioStreamPlayer = d._voices[step % d._voices.size()]
	v.stream = load(path) as AudioStream
	v.pitch_scale = LxShardAudio.ratio_for(step)
	v.volume_db = db
	v.play()


## RISE and HANG: motes spiral in from the dark, rings close on it, its halo grows as it gathers the light.
static func draw_gather(d: LxRewardDrop, acc: Color) -> void:
	var ov: Node2D = d._ov
	var red: bool = LxHudFx.flash_reduced()
	var am: float = 0.6 if red else 1.0
	var g: float = clampf(d.t / LxRewardDrop.RISE_SECS, 0.0, 1.0) * 0.5 if d.state == LxRewardDrop.St.RISE \
		else 0.5 + 0.5 * clampf(d.t / LxRewardDrop.HANG_SECS, 0.0, 1.0)
	var c: Vector2 = d.item_pos.round() + Vector2(0, -8)
	var cream: Color = PAL["cream"] as Color
	ov.draw_circle(c, roundf(6.0 + 8.0 * g), Color(acc, (0.18 + 0.24 * g) * am))
	var u: float = fmod(d._clock, 0.35) / 0.35
	ov.draw_arc(c, roundf(lerpf(34.0, 8.0, u)), 0.0, TAU, 24, Color(cream, 0.75 * u * am), 1.0)
	for i: int in 12:
		var ph: float = fmod(d._clock * 1.6 + float(i) / 12.0, 1.0)
		var a: float = float(i) * TAU / 12.0 + ph * 2.4
		var p: Vector2 = (c + Vector2.from_angle(a) * lerpf(44.0, 3.0, ph)).round()
		var col: Color = cream if i % 3 == 0 else (acc if i % 3 == 1 else PAL["gold"] as Color)
		ov.draw_rect(Rect2(p, Vector2(2, 2) if i % 3 == 0 else Vector2.ONE), Color(col, ph * am))


## SEAT (and the first second of REST): a pillar of light through the pedestal that thins away, a ring running out
## along the floor, the clasp's flash and eight sparks thrown off it.
static func draw_pillar(d: LxRewardDrop, acc: Color) -> void:
	var ov: Node2D = d._ov
	var p: float = d._pillar
	if p <= 0.0:
		return
	var am: float = 0.6 if LxHudFx.flash_reduced() else 1.0
	var base: Vector2 = d.seat.round()
	var cream: Color = PAL["cream"] as Color
	var w: float = roundf(3.0 + 10.0 * p)
	# the whole room's height: the camera stays on Wick, so the beam reaches down to wherever he stands
	ov.draw_rect(Rect2(base + Vector2(-floorf(w * 0.5), -190.0), Vector2(w, 420.0)), Color(acc, 0.38 * p * am))
	var cw: float = maxf(1.0, roundf(3.0 * p))
	ov.draw_rect(Rect2(base + Vector2(-floorf(cw * 0.5), -190.0), Vector2(cw, 420.0)), Color(cream, 0.75 * p * am))
	ov.draw_set_transform(base + Vector2(0, 8), 0.0, Vector2(1.0, 0.45))
	ov.draw_arc(Vector2.ZERO, roundf(lerpf(8.0, 40.0, 1.0 - p)), 0.0, TAU, 28, Color(cream, 0.9 * p * am), 1.0)
	ov.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var clasp: Vector2 = base + Vector2(0, -10)
	for i: int in 8:
		var sp: Vector2 = (clasp + Vector2.from_angle(float(i) * TAU / 8.0 + 0.4) * lerpf(3.0, 24.0, 1.0 - p)).round()
		ov.draw_rect(Rect2(sp, Vector2.ONE), Color(cream if i % 2 == 0 else PAL["gold"] as Color, p * am))
	if p > 0.55: # the clasp snaps shut: a gold star at the throat
		ov.draw_rect(Rect2(clasp + Vector2(-3, 0), Vector2(7, 1)), Color(cream, am))
		ov.draw_rect(Rect2(clasp + Vector2(0, -3), Vector2(1, 7)), Color(cream, am))
		ov.draw_rect(Rect2(clasp + Vector2(-1, -1), Vector2(3, 3)), PAL["gold"] as Color)
