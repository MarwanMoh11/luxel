extends RefCounted
## D4J (Marwan, 2026-12-05: "in the final phase when you ring all three bells we should see addictive feedback both
## visual and sound, like charging up the bells and then bam the chandelier is open for hits!"). The king chain's last
## chord as a build and a payoff. Look and sound only: the rule (all three songs held at once, ordeal.KING_BAND_S each),
## the song windows and her HP are the ordeal's and the brain's.
##   charging   each song that reaches the king chain pours down into its floor lamp on the medallion's south arc
##              (lamp_pos: in Wick's frame while he stands under her) with a note in its bell's place in a D major
##              chord (War D, Dawn F#, Dusk A); lit links join the lamps as songs stack; one song: a low note and a glow up the chain; two: both notes, a jolt,
##              sparks crawling up the chain, the chain vibrating, her body trembling, light gathering at the ceiling
##              rose, the screen's edges warming
##   BAM        the third song: a 4-frame hit-stop, a white-gold flash on the chain, the chain shattering into links
##              that rain down, a shockwave, the bell slam with the three notes rising and resolving into D major, the
##              jackpot's chord (her own chord, shatter and shake are the brain's)
##   open       the heart drawn gold and pulsing, a gold ring round it draining while she lies stunned (the free hits);
##              each hit on it a gold star and a note one step higher up D harmonic minor (a combo climbs the scale)
##   almost     a song that fades before the third lands: its lamp gutters (rising smoke) with a falling tone
## Reduced flashes: a soft flash, no shimmer or vibration, thinner rings.

const PAL: Dictionary = LxPalette.PAL
const Ordeal := preload("res://luxel/bosses/chandelier/chandelier_ordeal.gd")
const Chains := preload("res://luxel/bosses/chandelier/chandelier_chains.gd")
const NOTE: Dictionary = {"war": "d4j_fin_war", "dawn": "d4j_fin_dawn", "dusk": "d4j_fin_dusk"}
const COMBO_RESET_S: float = 1.6
const OPEN_S: float = 2.1 ## the brain's FALL_S + GROUNDED_STUN_S: she lies stunned after the chord

var charge: float = 0.0 ## 0..1 (songs held / 3, eased)
var held: int = 0
var bam_t: float = -1.0 ## seconds since the chord (< 0 before it)
var combo: int = 0
var counts: Dictionary = {} ## QA
var _prev: Dictionary = {"war": 0.0, "dawn": 0.0, "dusk": 0.0}
var _drain: Dictionary = {} ## tone -> seconds into its drain
var _queue: Array[Dictionary] = [] ## {t, id}
var _links: Array[Dictionary] = [] ## {p, v, t}
var _since_hit: float = 99.0
var _hp_prev: float = -1.0
var _chord_prev: bool = false
var _glow_t: float = 0.0
var _star: Array[Dictionary] = [] ## {t}
var _clock: float = 0.0
var _land_t: float = -1.0 ## seconds since she hit the floor after the chord
var _grounded_prev: bool = false
var _arrive_t: Dictionary = {} ## tone -> seconds since its song arrived (its lamp flares)
var _lamp_glow_t: float = 0.0


func reset() -> void:
	charge = 0.0; held = 0; bam_t = -1.0; combo = 0; counts.clear(); _drain.clear(); _queue.clear(); _links.clear()
	_since_hit = 99.0; _hp_prev = -1.0; _chord_prev = false; _glow_t = 0.0; _star.clear(); _clock = 0.0
	_land_t = -1.0; _grounded_prev = false; _arrive_t.clear(); _lamp_glow_t = 0.0
	for k: String in _prev.keys(): _prev[k] = 0.0


func _count(k: String) -> void: counts[k] = int(counts.get(k, 0)) + 1


func _later(b: LxChandelierBoss, delay: float, id: String) -> void:
	_queue.append({"t": delay, "id": id})


func tick(b: LxChandelierBoss, dt: float) -> void:
	_clock += dt
	for i: int in range(_queue.size() - 1, -1, -1):
		_queue[i]["t"] = float(_queue[i]["t"]) - dt
		if float(_queue[i]["t"]) <= 0.0:
			b.stage.play_sfx(str(_queue[i]["id"]), b.hook_point())
			_queue.remove_at(i)
	# the songs on the king chain: arrivals and fades
	var bands: Dictionary = b.ordeal.bands
	var n: int = 0
	for tone: String in Ordeal.TONES:
		var on: float = float(bands.get(tone, 0.0))
		var was: float = float(_prev[tone])
		if on > 0.0: n += 1
		if on > was + 0.5 and b.king_ready(): # a song arrived (or was renewed)
			_count("arrive")
			b.stage.play_sfx(str(NOTE[tone]), b.hook_point())
			_drain.erase(tone)
			_arrive_t[tone] = 0.0
		elif on <= 0.0 and was > 0.0 and not b.chord_done: # it faded before the chord: almost
			_count("drain")
			_drain[tone] = 0.0
			for k: int in range(3): _later(b, 0.11 * float(k), "d4j_fin_down%d" % (k + 1))
		_prev[tone] = on
	if b.king_ready() and n == 2 and held < 2: # two songs: a jolt and the chord of both notes
		_count("two")
		b.stage.shake(0.12)
	held = n if b.king_ready() else 0
	charge = move_toward(charge, float(held) / 3.0 if b.king_ready() else 0.0, dt * 2.5)
	for tone: String in _drain.keys():
		_drain[tone] = float(_drain[tone]) + dt
		if float(_drain[tone]) > 0.6: _drain.erase(tone)
	# light gathering at the ceiling rose while two songs hold
	_glow_t -= dt
	if held >= 2 and _glow_t <= 0.0:
		_glow_t = 0.15
		var dl: LxDarknessLayer = LxDarknessLayer.active_instance
		if dl != null and is_instance_valid(dl):
			dl.add_burst_light(Vector2(b.hook_point().x, Chains.king_top_y(b) + 8.0), 26.0 + 14.0 * charge, (0.6 if LxHudFx.flash_reduced() else 1.0) * charge, 0.2)
	# each held song's floor lamp lights the floor round it (the finale often plays in Dusk's dark)
	_lamp_glow_t -= dt
	if b.king_ready() and _lamp_glow_t <= 0.0:
		_lamp_glow_t = 0.15
		var dl3: LxDarknessLayer = LxDarknessLayer.active_instance
		if dl3 != null and is_instance_valid(dl3):
			for i3: int in range(3):
				if float(bands.get(Ordeal.TONES[i3], 0.0)) > 0.0:
					dl3.add_burst_light(lamp_pos(b, i3) + Vector2(0.0, -8.0), 20.0, 0.5 if LxHudFx.flash_reduced() else 0.8, 0.2)
	# the chord: BAM
	if b.chord_done and not _chord_prev: _bam(b)
	_chord_prev = b.chord_done
	if bam_t >= 0.0: bam_t += dt
	for tone2: String in _arrive_t.keys(): _arrive_t[tone2] = float(_arrive_t[tone2]) + dt
	if b.grounded and not _grounded_prev and b.chord_done: _land_t = 0.0 # she hits the floor: a dust ring
	_grounded_prev = b.grounded
	if _land_t >= 0.0: _land_t += dt
	for i: int in range(_links.size() - 1, -1, -1):
		var l: Dictionary = _links[i]
		l["t"] = float(l["t"]) + dt
		l["v"] = (l["v"] as Vector2) + Vector2(0.0, 300.0 * dt)
		l["p"] = (l["p"] as Vector2) + (l["v"] as Vector2) * dt
		if float(l["t"]) > 1.2: _links.remove_at(i)
	# hits on the open heart: a combo up the scale
	_since_hit += dt
	if _since_hit > COMBO_RESET_S: combo = 0
	if b.chord_done and _hp_prev >= 0.0 and b.hp < _hp_prev - 0.001:
		combo = mini(combo + 1, 8)
		_since_hit = 0.0
		_count("heart_hit")
		b.stage.play_sfx("d4j_heart_%d" % combo, heart_pos(b))
		_star.append({"t": 0.0})
		var dl2: LxDarknessLayer = LxDarknessLayer.active_instance
		if dl2 != null and is_instance_valid(dl2): dl2.add_burst_light(heart_pos(b), 18.0 + 2.0 * float(combo), 1.0, 0.12)
	_hp_prev = b.hp
	for i: int in range(_star.size() - 1, -1, -1):
		_star[i]["t"] = float(_star[i]["t"]) + dt
		if float(_star[i]["t"]) > 0.25: _star.remove_at(i)


## The third song: the payoff (the brain's _chord has just played her chord, the shatter, the shake and the impact).
func _bam(b: LxChandelierBoss) -> void:
	_count("bam")
	bam_t = 0.0
	if Lx.hitstop != null and is_instance_valid(Lx.hitstop): # D6 (blind round 4: "the BAM doesn't hold the eye"): a held
		Lx.hitstop.trigger(10.0 / 60.0) # freeze on the flash (4 -> 10 frames), then a short slow beat while the chain rains
		Lx.hitstop.trigger_slowmo(0.45, 0.5)
	b.stage.play_sfx("bell_slam", b.hook_point())
	b.stage.play_sfx("d4j_fin_war", b.hook_point())
	_later(b, 0.08, "d4j_fin_dawn")
	_later(b, 0.16, "d4j_fin_dusk")
	_later(b, 0.26, "d4j_fin_d2")
	_later(b, 0.30, "d4j_fin_solve")
	_later(b, 0.34, "d4j_fin_arp")
	var crown: Vector2 = b.hook_point()
	var top_y: float = minf(Chains.king_top_y(b), crown.y - 16.0)
	var n: int = 12
	for i: int in range(n): # the king chain breaks into its links, raining down
		var y: float = lerpf(crown.y - 4.0, top_y, float(i) / float(n - 1))
		var side: float = -1.0 if i % 2 == 0 else 1.0
		_links.append({"p": Vector2(crown.x, y), "v": Vector2(side * (20.0 + 6.0 * float(i % 4)), -30.0 - 4.0 * float(i % 3)), "t": 0.0})
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if dl != null and is_instance_valid(dl):
		dl.add_burst_light(crown, 160.0, 0.9 if LxHudFx.flash_reduced() else 1.6, 0.9) # D6: wider and longer: the room lifts with it
	if Lx.events != null: Lx.events.shake_requested.emit(0.25)


static func heart_pos(b: LxChandelierBoss) -> Vector2:
	return (b.pos + b._visual_offset() + Vector2(0.0, -22.0)).round()


## Her body trembles while two songs hold (Motion.offset adds it; drawing only).
func tremble(fred: bool) -> float:
	if fred or held < 2: return 0.0
	return 1.0 if int(_clock * 30.0) % 2 == 0 else -1.0


# ---- drawing (above the night: the king chain's finale often plays in Dusk's dark) ---------------------------------

func draw_over(ci: CanvasItem, b: LxChandelierBoss, view: Rect2) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	var crown: Vector2 = b.hook_point()
	var top_y: float = minf(Chains.king_top_y(b), crown.y - 16.0)
	# the charging chain: glows in the held songs' colours, thicker and shivering as they stack, sparks crawling up
	if b.king_ready() and charge > 0.02:
		var col: Color = _mix_col(b)
		var vib: float = 0.0 if fred else (float(held) * 0.6) * sin(_clock * 55.0)
		var w: float = 1.0 + float(held)
		for k: int in range(10):
			var y0: float = lerpf(crown.y - 2.0, top_y, float(k) / 10.0)
			var y1: float = lerpf(crown.y - 2.0, top_y, float(k + 1) / 10.0)
			var x0: float = crown.x + vib * sin(float(k) * 1.7)
			var x1: float = crown.x + vib * sin(float(k + 1) * 1.7)
			ci.draw_line(Vector2(x0, y0).round(), Vector2(x1, y1).round(), Color(col, (0.35 + 0.5 * charge)), w)
		var si: int = 0
		for tone7: String in Ordeal.TONES: # each held song is its own strand on the chain, in its bell's colour
			if float(b.ordeal.bands.get(tone7, 0.0)) > 0.0:
				var ox7: float = float(si - 1) * 3.0
				var col7: Color = PAL[Ordeal.col_of(tone7)] as Color
				ci.draw_line(Vector2(crown.x + ox7 + 1.0, crown.y - 2.0).round(), Vector2(crown.x + ox7 + 1.0, top_y).round(), Color(PAL["void"] as Color, 0.6), 1.0)
				ci.draw_line(Vector2(crown.x + ox7, crown.y - 2.0).round(), Vector2(crown.x + ox7, top_y).round(), col7, 1.0)
			si += 1
		if held >= 2:
			for s: int in range(5): # sparks crawling up the chain to the rose
				var u: float = fmod(_clock * 0.9 + float(s) * 0.2, 1.0)
				var p: Vector2 = Vector2(crown.x + (sin(_clock * 9.0 + float(s)) * 2.0 if not fred else 0.0), lerpf(crown.y, top_y, u)).round()
				ci.draw_rect(Rect2(p - Vector2.ONE, Vector2(2.0, 2.0)), Color(PAL["cream"] as Color, 1.0 - u * 0.6))
			var rose_p: Vector2 = Vector2(crown.x, top_y + 6.0).round() # light gathering at the ceiling rose
			ci.draw_arc(rose_p, roundf(6.0 + 6.0 * charge + (0.0 if fred else sin(_clock * 8.0))), 0.0, TAU, 16, Color(PAL["cream"] as Color, 0.7 * charge), 1.0)
		_edges(ci, view, col, charge * (0.18 if fred else 0.32))
	# the three songs as floor lamps on the medallion's south arc (War, Dawn, Dusk), where Wick sees them while he
	# stands under her: an iron cup while missing, a flame in the bell's colour while it holds (shrinking as it fades),
	# a pour of light from her crown and a flare as it arrives, lit links between the lamps as the songs stack
	if b.king_ready():
		var full: float = Ordeal.KING_BAND_S * maxf(1.0, b.get_tell_scale())
		var lit: Array[bool] = []
		for i8: int in range(3): lit.append(float(b.ordeal.bands.get(Ordeal.TONES[i8], 0.0)) > 0.0)
		for i9: int in range(2): # the links between neighbours: dotted stone, a solid cream line once both hold
			var a9: Vector2 = lamp_pos(b, i9) + Vector2(0.0, -3.0)
			var c9: Vector2 = lamp_pos(b, i9 + 1) + Vector2(0.0, -3.0)
			if lit[i9] and lit[i9 + 1]:
				ci.draw_line(a9.round(), c9.round(), Color(PAL["void"] as Color, 0.7), 3.0)
				ci.draw_line(a9.round(), c9.round(), Color(PAL["cream"] as Color, 0.6 + 0.3 * charge), 1.0)
			else:
				for k9: int in range(1, 8):
					ci.draw_rect(Rect2(a9.lerp(c9, float(k9) / 8.0).round(), Vector2.ONE), Color(PAL["stone"] as Color, 0.35))
		for i4: int in range(3):
			var tone4: String = Ordeal.TONES[i4]
			var on4: float = float(b.ordeal.bands.get(tone4, 0.0))
			var at4: float = float(_arrive_t.get(tone4, 99.0))
			if at4 < 0.25: # the song pours down from her crown into its lamp
				var u8: float = at4 / 0.25
				ci.draw_line(crown.lerp(lamp_pos(b, i4), maxf(0.0, u8 - 0.35)).round(), crown.lerp(lamp_pos(b, i4), u8).round(), PAL[Ordeal.col_of(tone4)] as Color, 2.0)
			_lamp(ci, lamp_pos(b, i4), PAL[Ordeal.col_of(tone4)] as Color, clampf(on4 / full, 0.0, 1.0) if on4 > 0.0 else 0.0, at4, fred, _clock + float(i4))
	elif b.chord_done and bam_t >= 0.0 and bam_t < 0.45: # the third song lands with the BAM: all three blaze and go
		var k7: float = 1.0 - bam_t / 0.45
		for i7: int in range(2):
			ci.draw_line((lamp_pos(b, i7) + Vector2(0.0, -3.0)).round(), (lamp_pos(b, i7 + 1) + Vector2(0.0, -3.0)).round(), Color(PAL["cream"] as Color, k7), 1.0)
		for i6: int in range(3):
			_lamp(ci, lamp_pos(b, i6), PAL[Ordeal.col_of(Ordeal.TONES[i6])] as Color, k7, bam_t, fred, _clock + float(i6))
	# a song that faded before the chord: its lamp gutters, smoke rising
	var bi: int = 0
	for tone: String in Ordeal.TONES:
		if _drain.has(tone):
			var u2: float = clampf(float(_drain[tone]) / 0.6, 0.0, 1.0)
			var lp: Vector2 = lamp_pos(b, bi) + Vector2(0.0, -7.0)
			for k2: int in range(3):
				var q: Vector2 = (lp + Vector2(float(k2 - 1) * 2.0, -u2 * (8.0 + 4.0 * float(k2)))).round()
				ci.draw_rect(Rect2(q, Vector2.ONE), Color((PAL[Ordeal.col_of(tone)] as Color).lerp(PAL["stone"] as Color, u2), 1.0 - u2))
		bi += 1
	# BAM: the snap, the flash, the shockwave, the chain recoiling up, the links raining; her fall and landing
	if bam_t >= 0.0:
		if bam_t < 0.4: # the chain above the break recoils up out of the room
			var rec: float = 160.0 * minf(1.0, bam_t / 0.4)
			var lo2: float = crown.y - 6.0 - rec
			if lo2 > top_y:
				ci.draw_line(Vector2(crown.x, lo2).round(), Vector2(crown.x, top_y).round(), Color(PAL["stone"] as Color, 1.0 - bam_t / 0.4), 2.0)
		if bam_t < 0.18: # where it parted: a cream star
			var L2: float = (5.0 if fred else 9.0) * (1.0 - bam_t / 0.18 * 0.5)
			for i5: int in range(4):
				var sd5: Vector2 = Vector2.from_angle(float(i5) * PI * 0.5 + PI * 0.25)
				ci.draw_line((crown + Vector2(0.0, -4.0) + sd5).round(), (crown + Vector2(0.0, -4.0) + sd5 * L2).round(), PAL["cream"] as Color, 1.0)
		if b.falling_t > 0.0 and not fred: # she drops: streaks above her
			var hc5: Vector2 = (b.pos + b._visual_offset()).round()
			for k5: int in range(3):
				var x5: float = float(k5 - 1) * 10.0
				ci.draw_line(hc5 + Vector2(x5, -58.0), hc5 + Vector2(x5, -46.0), Color(PAL["cream"] as Color, 0.6), 1.0)
		if bam_t < 0.24: # D6: 0.14 -> 0.24 s, held through the freeze
			var fa: float = (1.0 - bam_t / 0.24) * (0.35 if fred else 1.0)
			ci.draw_line(Vector2(crown.x, crown.y).round(), Vector2(crown.x, top_y).round(), Color(PAL["cream"] as Color, fa), 4.0 if not fred else 2.0)
			ci.draw_rect(view, Color(PAL["cream"] as Color, (0.10 if fred else 0.30) * (1.0 - bam_t / 0.24)))
		if bam_t < 0.6:
			var u3: float = bam_t / 0.6
			ci.draw_arc(crown.round(), roundf(10.0 + 170.0 * u3), 0.0, TAU, 48, Color((PAL["cream"] as Color).lerp(PAL["gold"] as Color, u3), 1.0 - u3), 1.0 if fred else 3.0)
		for l: Dictionary in _links:
			var p2: Vector2 = (l["p"] as Vector2).round()
			var a: float = 1.0 - clampf((float(l["t"]) - 0.8) / 0.4, 0.0, 1.0)
			var flat: bool = int(float(l["t"]) * 12.0) % 2 == 0
			var sz: Vector2 = Vector2(5.0, 4.0) if flat else Vector2(4.0, 5.0)
			ci.draw_rect(Rect2(p2 - Vector2.ONE, sz + Vector2(2.0, 2.0)), Color(PAL["void"] as Color, 0.8 * a))
			ci.draw_rect(Rect2(p2, sz), Color(PAL["gold"] as Color if float(l["t"]) < 0.3 else PAL["stone"] as Color, a))
			ci.draw_rect(Rect2(p2 + Vector2.ONE, sz - Vector2(2.0, 2.0)), Color(PAL["night"] as Color, a))
	if _land_t >= 0.0 and _land_t < 0.5: # she hits the floor: a ring of dust
		var u6: float = _land_t / 0.5
		var fp: Vector2 = b.pos.round()
		for k6: int in range(10):
			var d6: Vector2 = Vector2.from_angle(TAU * float(k6) / 10.0) * Vector2(1.0, 0.5)
			var q6: Vector2 = (fp + d6 * (8.0 + 30.0 * u6)).round()
			ci.draw_rect(Rect2(q6, Vector2(2.0, 1.0)), Color(PAL["stone"] as Color, 1.0 - u6))
	# open for hits: the heart gold and pulsing, a gold ring draining while she lies stunned
	if b.chord_done and b.boss_state != LxBossBase.BossState.DEATH and b.heart_open():
		var hc: Vector2 = heart_pos(b)
		var pulse: float = 1.0 if fred else 0.75 + 0.25 * sin(_clock * 8.0)
		var left: float = clampf(b.state_timer / OPEN_S, 0.0, 1.0) if b.boss_state == LxBossBase.BossState.STAGGER else 0.0
		if left > 0.0: # the stun's time, draining clockwise from the top (2 px on a dark band, its end marked)
			ci.draw_arc(hc, 14.0, 0.0, TAU, 40, Color(PAL["void"] as Color, 0.55), 5.0)
			ci.draw_arc(hc, 14.0, -PI * 0.5, -PI * 0.5 + TAU * left, 40, PAL["gold"] as Color, 2.0)
			var tip6: Vector2 = hc + Vector2.from_angle(-PI * 0.5 + TAU * left) * 14.0
			ci.draw_rect(Rect2(tip6.round() - Vector2.ONE, Vector2(3.0, 3.0)), PAL["cream"] as Color)
			# D7 CHANDCLAR (trailer v15's weakest beat, her phase three: "rings, gold effects and tiny sprites stack"):
			# the breathing outer ring is gone; the draining ring is the one ring round her heart
		else:
			ci.draw_arc(hc, 11.0, 0.0, TAU, 24, Color(PAL["gold"] as Color, 0.7 * pulse), 1.0)
		_heart(ci, hc, pulse)
		for s2: Dictionary in _star: # the hit: a gold star bigger with the combo
			var u4: float = float(s2["t"]) / 0.25
			var L: float = (3.0 + float(mini(combo, 6))) * (1.0 - u4 * 0.4)
			for i3: int in range(4):
				var sd: Vector2 = Vector2.from_angle(float(i3) * PI * 0.5 + PI * 0.25)
				ci.draw_line((hc + sd * 2.0).round(), (hc + sd * L).round(), Color(PAL["gold"] as Color, 1.0 - u4), 1.0)


## Where song lamp i (War, Dawn, Dusk) stands: the south arc of the floor medallion under the ceiling rose, below
## where Wick stands to ring the king chain, so the camera on him always has them.
const LAMP_OFS: Array[Vector2] = [Vector2(-44.0, 36.0), Vector2(0.0, 56.0), Vector2(44.0, 36.0)]
static func lamp_pos(b: LxChandelierBoss, i: int) -> Vector2:
	return (b.rose + LAMP_OFS[clampi(i, 0, 2)]).round()


## One floor lamp at p (its foot): a dark plate, an iron cup rimmed in its bell's colour (dim while empty), a flame
## whose height is the song's time left (k 0..1), a glow ring; a flare ring as the song arrives.
static func _lamp(ci: CanvasItem, p: Vector2, col: Color, k: float, at: float, fred: bool, clock: float) -> void:
	ci.draw_rect(Rect2(p + Vector2(-6.0, -1.0), Vector2(13.0, 3.0)), Color(PAL["void"] as Color, 0.8))
	ci.draw_rect(Rect2(p + Vector2(-4.0, -6.0), Vector2(9.0, 5.0)), PAL["void"] as Color)
	ci.draw_rect(Rect2(p + Vector2(-3.0, -5.0), Vector2(7.0, 3.0)), PAL["dusk"] as Color)
	ci.draw_rect(Rect2(p + Vector2(-4.0, -6.0), Vector2(9.0, 1.0)), Color(col, 1.0 if k > 0.0 else 0.45))
	ci.draw_rect(Rect2(p + Vector2(-1.0, -1.0), Vector2(3.0, 1.0)), PAL["dusk"] as Color) # its foot
	if k > 0.0:
		var h: float = roundf(lerpf(3.0, 10.0, k))
		var top: Vector2 = p + Vector2(-2.0, -6.0 - h)
		ci.draw_rect(Rect2(top - Vector2(1.0, 1.0), Vector2(7.0, h + 1.0)), Color(PAL["void"] as Color, 0.6))
		ci.draw_rect(Rect2(top, Vector2(5.0, h)), col)
		var tip_x: float = 0.0 if fred else (1.0 if int(clock * 10.0) % 2 == 0 else 0.0)
		ci.draw_rect(Rect2(top + Vector2(1.0 + tip_x, -2.0), Vector2(2.0, 2.0)), col)
		ci.draw_rect(Rect2(p + Vector2(-1.0, -6.0 - minf(h, 4.0)), Vector2(3.0, minf(h, 4.0))), PAL["cream"] as Color)
		ci.draw_arc(p + Vector2(0.5, -6.0 - h * 0.5), roundf(6.0 + h * 0.5), 0.0, TAU, 20, Color(col, 0.35), 1.0)
	if at < 0.4:
		ci.draw_arc(p + Vector2(0.5, -6.0), roundf(5.0 + 14.0 * at / 0.4), 0.0, TAU, 24, Color(col, (0.6 if fred else 1.0) * (1.0 - at / 0.4)), 1.0 if fred else 2.0)


func _mix_col(b: LxChandelierBoss) -> Color:
	var c: Color = Color(0, 0, 0, 0)
	var k: float = 0.0
	for tone: String in Ordeal.TONES:
		if float(b.ordeal.bands.get(tone, 0.0)) > 0.0:
			c += PAL[Ordeal.col_of(tone)] as Color; k += 1.0
	if k <= 0.0: return PAL["cream"] as Color
	return Color(c.r / k, c.g / k, c.b / k, 1.0)


## The screen's edges warming as the songs stack (three 2 px bands, fading inward).
static func _edges(ci: CanvasItem, view: Rect2, col: Color, a: float) -> void:
	if a <= 0.01 or not view.has_area(): return
	for i: int in range(3):
		var aa: float = a * (1.0 - float(i) / 3.0)
		var o: float = float(i) * 2.0
		ci.draw_rect(Rect2(view.position + Vector2(o, o), Vector2(view.size.x - o * 2.0, 2.0)), Color(col, aa))
		ci.draw_rect(Rect2(view.position + Vector2(o, view.size.y - o - 2.0), Vector2(view.size.x - o * 2.0, 2.0)), Color(col, aa))
		ci.draw_rect(Rect2(view.position + Vector2(o, o), Vector2(2.0, view.size.y - o * 2.0)), Color(col, aa))
		ci.draw_rect(Rect2(view.position + Vector2(view.size.x - o - 2.0, o), Vector2(2.0, view.size.y - o * 2.0)), Color(col, aa))


## The open heart, at twice the sprite's size (the "hit me now" target): gold rows on a dark drop, a cream glint.
static func _heart(ci: CanvasItem, c: Vector2, pulse: float) -> void:
	var rows: Array[Vector2i] = [Vector2i(-3, 7), Vector2i(-3, 7), Vector2i(-2, 5), Vector2i(-1, 3), Vector2i(0, 1)]
	var gold: Color = Color(PAL["gold"] as Color, pulse)
	var o: Vector2 = c - Vector2(1.0, 1.0)
	for i: int in range(rows.size()):
		ci.draw_rect(Rect2(o + Vector2(float(rows[i].x) * 2.0, float(i) * 2.0 - 4.0), Vector2(float(rows[i].y) * 2.0, 2.0)), PAL["void"] as Color)
	ci.draw_rect(Rect2(o + Vector2(-4.0, -8.0), Vector2(4.0, 2.0)), gold)
	ci.draw_rect(Rect2(o + Vector2(2.0, -8.0), Vector2(4.0, 2.0)), gold)
	for i: int in range(rows.size()):
		ci.draw_rect(Rect2(o + Vector2(float(rows[i].x) * 2.0, float(i) * 2.0 - 6.0), Vector2(float(rows[i].y) * 2.0, 2.0)), gold)
	ci.draw_rect(Rect2(o + Vector2(-4.0, -6.0), Vector2(2.0, 2.0)), PAL["cream"] as Color)
