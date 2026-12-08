class_name LxShardCounter
extends RefCounted
## The HUD shard counter's motion (S1, 2026-12-03). Shows Lx.state.shards minus the pieces still in the air
## (LxShardDrops.pending()), so the number climbs one pickup at a time; any other gain rolls up over ~0.5 s.
## Each rise pops the number; a "+N" tally collects a run of pickups under the counter; a jackpot's last piece
## plays a flourish (gold frame, orbiting glints; steady, no blink, with flash reduction). Spending rolls down with a
## "-N" tally and soft falling ticks on the scale (D4B_E1: money rolling down).

const P: Dictionary = LxPalette.PAL
const GAIN_HOLD_S: float = 1.3
const JACK_S: float = 1.1

var shown: float = -1.0
var pop_t: float = 0.0
var idle_t: float = 5.0
var gain: int = 0
var gain_t: float = 0.0
var jack_t: float = 0.0
var _jack_seen: int = -1
var _clock: float = 0.0
var spend: int = 0
var spend_t: float = 0.0
var _spend_note_t: float = 0.0
var _spend_step: int = 0
const UiJuice := preload("res://luxel/ui/ui_juice.gd")


func target() -> int:
	if Lx.state == null: return 0
	return maxi(0, Lx.state.shards - LxShardDrops.pending())


func tick(delta: float) -> void:
	_clock += delta
	pop_t = maxf(0.0, pop_t - delta); jack_t = maxf(0.0, jack_t - delta)
	gain_t = maxf(0.0, gain_t - delta)
	if gain_t <= 0.0: gain = 0
	spend_t = maxf(0.0, spend_t - delta); _spend_note_t = maxf(0.0, _spend_note_t - delta)
	if spend_t <= 0.0: spend = 0; _spend_step = 0
	if _jack_seen < 0: _jack_seen = LxShardDrops.jackpot_seq
	if LxShardDrops.jackpot_seq != _jack_seen:
		_jack_seen = LxShardDrops.jackpot_seq; jack_t = JACK_S; idle_t = 0.0
	var tgt: int = target()
	if shown < 0.0: shown = float(tgt); return
	if float(tgt) < shown:
		var b0: int = int(shown)
		shown = maxf(float(tgt), shown - maxf(1.0, (shown - float(tgt)) * 9.0 * delta))
		var fell: int = b0 - int(shown)
		if fell > 0:
			spend += fell; spend_t = GAIN_HOLD_S; pop_t = 0.16; gain = 0
			if _spend_note_t <= 0.0 and _spend_step < 8: # at most 8 soft ticks a spend, each a step lower
				UiJuice.note("shard_tick", 7 - _spend_step, 0.0, -6.0); _spend_step += 1; _spend_note_t = 0.06
		idle_t = 0.0; return
	if float(tgt) > shown:
		var before: int = int(shown)
		var step: float = maxf(1.0, (float(tgt) - shown) * 10.0 * delta)
		shown = minf(float(tgt), shown + step)
		var rose: int = int(shown) - before
		if rose > 0:
			pop_t = 0.22 if rose < 8 else 0.32
			gain += rose; gain_t = GAIN_HOLD_S
		idle_t = 0.0
	else:
		idle_t += delta


## D7 BUGS4 (blind round 5: the HUD replayed the shop's spending as a -N roll after the shop closed): while the HUD is
## hidden (the shop, the map, a menu), money spent there jumps the count down at once; the screen that spent it showed
## the roll. Gains still roll up when the HUD comes back.
func sync_hidden() -> void:
	var tgt: int = target()
	if shown >= 0.0 and float(tgt) < shown:
		shown = float(tgt); spend = 0; spend_t = 0.0; _spend_step = 0; pop_t = 0.0


func value() -> int:
	return maxi(0, int(shown)) if shown >= 0.0 else target()


## Draws the flourish round the counter box and the +N tally just left of it (same row).
func draw_extras(ci: CanvasItem, box: Rect2) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	if jack_t > 0.0:
		var a: float = clampf(jack_t / 0.3, 0.0, 1.0)
		var c: Vector2 = box.get_center()
		for k: int in 3: # three glints circle the count (no strobing outline: D3_UI.md)
			var ang: float = _clock * (2.0 if fred else 4.0) + float(k) * TAU / 3.0
			var g: Vector2 = (c + Vector2(cos(ang) * (box.size.x * 0.5 + 3.0), sin(ang) * (box.size.y * 0.5 + 2.0))).round()
			ci.draw_rect(Rect2(g.x, g.y, 1.0, 1.0), Color(P["cream"] as Color, a))
			if not fred:
				ci.draw_rect(Rect2(g.x - 1.0, g.y, 3.0, 1.0), Color(P["gold"] as Color, a * 0.6))
	if spend > 0 and gain <= 0: # "-N" sinks under the count as it rolls down
		var ss: String = "-%d" % spend
		var sa: float = clampf(spend_t / 0.35, 0.0, 1.0)
		var sy: float = box.position.y + 2.0 + roundf((1.0 - clampf(spend_t / GAIN_HOLD_S, 0.0, 1.0)) * 3.0)
		var stw: float = float(LxPixelFont.width(ss, 1))
		ci.draw_rect(Rect2(box.position.x - 5.0 - stw, sy - 2.0, stw + 3.0, 9.0), Color(P["void"] as Color, 0.6 * sa))
		LxPixelFont.draw_right(ci, ss, box.position.x - 3.0, sy, Color(P["apricot"] as Color, sa), 1)
	if gain > 0:
		var s: String = "+%d" % gain
		var a2: float = clampf(gain_t / 0.35, 0.0, 1.0)
		var col: Color = P["cream"] as Color if jack_t > 0.0 else P["gold"] as Color
		var y: float = box.position.y + 2.0 - (1.0 if pop_t > 0.0 else 0.0)
		var tw: float = float(LxPixelFont.width(s, 1))
		var rx: float = box.position.x - 3.0
		ci.draw_rect(Rect2(rx - tw - 2.0, y - 2.0, tw + 3.0, 9.0), Color(P["void"] as Color, 0.6 * a2))
		LxPixelFont.draw_right(ci, s, rx, y, Color(col, a2), 1)
