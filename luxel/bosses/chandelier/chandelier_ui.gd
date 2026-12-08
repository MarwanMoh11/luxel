extends RefCounted
## D8 CHANDUI (Marwan after playing D7: "The Chandelier UI is very, very confusing. I feel like it can be done way better").
## D7 put four shackle icons with corner maps on her bar, the same icons again by every chain, and three pips by every
## cracked link. Codex, shown five designs over real frames, ranked the game's own grammar first; then nine blind rounds
## on 1x clips (docs/fullgame/compete/work/D8_CHANDUI.md) shaped the rest. Each question has one answer:
##   what do I hit now          a plate left of her bar (her heart, the glowing chains, a bell in its colour, a parted
##                              link while she is about to tear a braked chain) and one line under the bar naming it
##                              (Marwan's OK to the label, 2026-12-07); in the room, War's gold and the bell rings as before
##   how far along this chain   a small bar above that chain (the foe grammar: up 2 s after a crack or a wax seal,
##                              steady while War's window runs on it, kept while it hangs loose): three groups, one a
##                              link as they hang left to right, three cells each, one a bolt
##   how far along the fight    her bar: the life her chains still hold plum, the part a torn chain freed coral, one dark
##                              tick a chain; a torn chain's link flies into the stretch it held; "BROKEN n/4" by her name
## `-- chandui=0` restores D7 (bar icons, the icons by the chains, the link pips) for A/B. Drawing only: no rule reads it.

const PAL: Dictionary = LxPalette.PAL
const Ordeal := preload("res://luxel/bosses/chandelier/chandelier_ordeal.gd")
const SHOW_S: float = 2.0 ## as a foe's bar after a hit (LxTellFx.HP_SHOW)
const FADE_S: float = 0.35
const LOSS_S: float = 0.33 ## the cream chunk a crack takes off (the boss bar's own cream beat)
const HEAL_S: float = 0.5 ## the apricot chunk her wax puts back
const CELL_W: float = 3.0 ## round 7: a cell a bolt (3 a link), 1 px apart; links 2 px apart (round 8: 2 -> 3 px, "hard to read at speed")
const GROUP_GAP: float = 2.0
const BAR_H: float = 3.0
const LIFT: float = 9.0 ## off the chain, on its upper side
const FLY_S: float = 0.75 ## a torn chain's link flying into her bar

static var _on: int = -1


static func on() -> bool:
	if _on < 0: _on = 0 if OS.get_cmdline_user_args().has("chandui=0") else 1
	return _on == 1


static func set_on(v: bool) -> void: _on = 1 if v else 0 ## checks and captures


## Her bar's ticks: the share of her life each chain holds her above (her HP floor with 0 .. start-1 chains left).
static func floor_notches(b: LxChandelierBoss) -> Array[float]:
	var out: Array[float] = []
	if b.corners_start <= 0: return out
	var mh: float = maxf(1.0, b.max_hp)
	for k: int in range(b.corners_start):
		out.append(clampf((b.HP_FLOOR_BASE + b.HP_FLOOR_SPAN * float(k) / float(b.corners_start)) / mh, 0.02, 0.98))
	return out


## How visible chain c's bar is now (0..1): 2 s after a bolt touched it (a crack, or a clink off cold iron) or her wax
## sealed a link, then a short fade; steady while War's window runs on it once it has a crack. Never while her heart is
## open, in the dark, on the king chain, grounded or before she engages.
static func bar_alpha(b: LxChandelierBoss, c: Dictionary) -> float:
	if bool(c.get("cut", false)) or not b.engaged or b.grounded or b.king_ready() or b.heart_open() or not b.room_lit():
		return 0.0
	if b.boss_state == LxBossBase.BossState.DEATH or b.veil_amt > 0.3 or b.ordeal == null:
		return 0.0
	var now: float = b.ordeal.clock
	var last: float = maxf(float(c.get("hit_at", -99.0)), float(c.get("seal_at", -99.0))) # not a clink off cold iron (round 2: a full bar there read as "shoot this")
	var a: float = 1.0 - clampf((now - last - SHOW_S) / FADE_S, 0.0, 1.0)
	var window: bool = b.brittle_t > 0.0 and b.can_crack()
	if window and Ordeal.damage(c) > 0.0 and not Ordeal.through(c): a = 1.0
	if Ordeal.through(c): a = 1.0 # round 7: a loose chain keeps its emptied bar until she tears it (the blue bell is next)
	return a


## Where c's bar sits: over its middle link, LIFT px off the line on the side away from the floor.
static func bar_centre(b: LxChandelierBoss, c: Dictionary) -> Vector2:
	var p: Vector2 = Ordeal.link_pos(b, c, 1)
	var d: Vector2 = ((c["anchor"] as Vector2) - b.hook_point()).normalized()
	var n: Vector2 = d.orthogonal()
	if n.y > 0.0: n = -n
	return (p + n * LIFT).round()


static func draw_chain_bars(ci: CanvasItem, b: LxChandelierBoss) -> void:
	for c: Dictionary in b.chains:
		var a: float = bar_alpha(b, c)
		if a > 0.0: _bar(ci, b, c, bar_centre(b, c), a)


## Three groups, one a link, in the order they hang left to right; each group three cells, one a bolt (round 7, Codex:
## "a countdown attached to that link ... that's the information I had to stop and look for"), so the bolts left can be
## counted: coral = still holds, the bolt that just landed flashes cream as it goes, her wax's cells flash apricot back.
static func _bar(ci: CanvasItem, b: LxChandelierBoss, c: Dictionary, at: Vector2, a: float) -> void:
	var links: Array = c.get("links", []) as Array
	if links.size() < 3: return
	var order: Array[int] = [0, 1, 2]
	order.sort_custom(func(i: int, j: int) -> bool: return Ordeal.link_pos(b, c, i).x < Ordeal.link_pos(b, c, j).x)
	var now: float = b.ordeal.clock
	var loss_k: float = clampf(1.0 - (now - float(c.get("hit_at", -99.0))) / LOSS_S, 0.0, 1.0)
	var heal_k: float = clampf(1.0 - (now - float(c.get("seal_at", -99.0))) / HEAL_S, 0.0, 1.0)
	var n: int = int(Ordeal.LINK_HP)
	var gw: float = CELL_W * float(n) + float(n - 1)
	var w: float = gw * 3.0 + GROUP_GAP * 2.0
	var x0: float = at.x - floorf(w * 0.5)
	var loose: bool = Ordeal.through(c)
	var rim: Color = (PAL["sky"] if (loose and b.ordeal.is_braked()) else PAL["void"]) as Color # braked: the Dusk clamps' colour
	ci.draw_rect(Rect2(x0 - 1.0, at.y - 1.0, w + 2.0, BAR_H + 2.0), Color(rim, (0.9 if loose and b.ordeal.is_braked() else 0.75) * a))
	for k: int in range(3):
		var li: int = order[k]
		var taken: int = clampi(int(roundf(float(links[li]))), 0, n)
		var gx: float = x0 + float(k) * (gw + GROUP_GAP)
		for j: int in range(n): # cell j holds while j < n - taken
			var cr := Rect2(gx + float(j) * (CELL_W + 1.0), at.y, CELL_W, BAR_H)
			var holds: bool = j < n - taken
			var col: Color = PAL["night"] as Color
			if holds: col = PAL["coral"] as Color
			if holds and heal_k > 0.0 and int(c.get("seal_li", -1)) == li and j >= n - taken - int(Ordeal.BEAD_HEAL):
				col = (PAL["coral"] as Color).lerp(PAL["apricot"] as Color, heal_k)
			if not holds and loss_k > 0.0 and int(c.get("hit_li", -1)) == li and j == n - taken:
				col = Color(PAL["cream"] as Color, loss_k)
			ci.draw_rect(cr, Color(col, col.a * a))
			if holds: ci.draw_rect(Rect2(cr.position, Vector2(CELL_W, 1.0)), Color(PAL["rose"] as Color, a))


## What to hit now (D8 round 2, Codex blind on the clip: "the hardest part is knowing when to shoot a bell, a chain, or
## the chandelier"): one wordless pictogram left of her bar, in the look of the off-screen badges. Her open heart; a
## parted link in rose while a braked chain waits for her move to tear it; the chains while War's window runs on one
## that can still crack; else the bell(s) that are the answer (draw.answer_tones).
## [{k: "heart" | "tear" | "chain" | "bell", col: palette name, say: string id}]; empty during her intro, a phase shift
## or death. `say` is the line under her bar (Marwan's OK, 2026-12-07, after four blind rounds stalled at 7/10 asking
## for it): what to shoot, naming what the player sees (the bell's colour, the glowing chains, her heart).
static func now_targets(b: LxChandelierBoss) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not b.engaged or b.boss_state in [LxBossBase.BossState.INTRO, LxBossBase.BossState.DEATH, LxBossBase.BossState.PHASE_SHIFT]:
		return out
	if b.heart_open():
		out.append({"k": "heart", "col": "gold", "say": "CHAND_DO_HEART"}); return out
	if b.ordeal != null and not b.ordeal.tearable(b).is_empty(): # round 5 (Codex: the plate "disappears during the
		out.append({"k": "tear", "col": "rose", "say": "CHAND_DO_TEAR"}); return out # blackout"): braked, her next big move tears it
	if b.brittle_t > 0.0 and b.can_crack() and b.room_lit() and not b.king_ready():
		for c: Dictionary in b.chains:
			if not bool(c.get("cut", false)) and not Ordeal.through(c):
				out.append({"k": "chain", "col": "gold", "say": "CHAND_DO_CHAIN"}); return out
	var say: String = "CHAND_DO_KING" if b.king_ready() else ""
	for tone: String in preload("res://luxel/bosses/chandelier/draw.gd").answer_tones(b):
		out.append({"k": "bell", "col": Ordeal.col_of(tone), "tone": tone,
			"say": say if not say.is_empty() else ("CHAND_DO_WAR" if tone == "war" else ("CHAND_DO_DUSK" if tone == "dusk" else "CHAND_DO_DAWN"))})
	return out


## A chain tears (D8 round 3, Codex blind: "I can't tell how many more bell-and-chain cycles it will take"): one of its
## links flies from the chain into the stretch of her bar that chain held (her HP floor's step), which then flashes
## (boss_hud_chains.gd draw_now, payload `seg_flash`): each tick on her bar is a chain. Above the night (a tear comes in
## her dark). The bar's place: boss_hud.gd _bar_xy for one boss, at the bottom.
static func draw_tear_fly(ci: CanvasItem, b: LxChandelierBoss, view: Rect2) -> void:
	var tf: Dictionary = b.ordeal.tear_fly
	if tf.is_empty() or not view.has_area(): return
	var u: float = (b.ordeal.clock - float(tf["at"])) / FLY_S
	if u < 0.0 or u >= 1.0: return
	var bx: float = view.size.x * 0.5 - 80.0 + 2.0 + 156.0 * (float(tf["lo"]) + float(tf["hi"])) * 0.5
	var to: Vector2 = view.position + Vector2(bx, 152.0)
	var from: Vector2 = tf["from"] as Vector2
	var k: float = u * u * (3.0 - 2.0 * u)
	var p: Vector2 = from.lerp(to, k) + Vector2(0.0, -18.0 * sin(PI * k))
	for i: int in range(1, 4): # its trail
		var kt: float = maxf(0.0, k - 0.06 * float(i))
		var q: Vector2 = (from.lerp(to, kt) + Vector2(0.0, -18.0 * sin(PI * kt))).round()
		ci.draw_rect(Rect2(q, Vector2.ONE), Color(PAL["gold"] as Color, 0.8 - 0.22 * float(i)))
	var c: Vector2 = p.round()
	ci.draw_rect(Rect2(c - Vector2(3.0, 2.0), Vector2(7.0, 5.0)), PAL["void"] as Color)
	ci.draw_rect(Rect2(c - Vector2(2.0, 1.0), Vector2(5.0, 3.0)), PAL["gold"] as Color, false, 1.0)
	ci.draw_rect(Rect2(c - Vector2(1.0, 1.0), Vector2.ONE), PAL["cream"] as Color)
