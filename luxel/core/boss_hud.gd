class_name LxBossHud
extends RefCounted
## Boss health bar renderer and pack-driven metadata lookup (supports 1 or 2 simultaneous bosses).

const Chained := preload("res://luxel/core/boss_hud_chains.gd") # D7: the Chandelier's chained bar
const LOSS_WHITE_AFTER: float = 0.33 # the loss hold (hud.gd BOSS_LOSS_HOLD 0.45) shows cream only for its first 0.12 s

const FALLBACK_NAME_KEYS: Dictionary = {
	"bellkeeper": "BOSS_BELLKEEPER", "boss_bellkeeper": "BOSS_BELLKEEPER", "grand_bellkeeper": "BOSS_BELLKEEPER",
	"lighthouse_hermit": "BOSS_HERMIT", "boss_hermit": "BOSS_HERMIT", "hermit": "BOSS_HERMIT",
	"briar_matron": "BOSS_MATRON", "boss_matron": "BOSS_MATRON", "matron": "BOSS_MATRON",
	"heron_abbess": "BOSS_ABBESS", "boss_abbess": "BOSS_ABBESS", "abbess": "BOSS_ABBESS",
	"astronomer": "BOSS_ASTRONOMER", "boss_astronomer": "BOSS_ASTRONOMER", "the_astronomer": "BOSS_ASTRONOMER",
	"kilnmother": "BOSS_KILNMOTHER", "boss_kilnmother": "BOSS_KILNMOTHER", "the_kilnmother": "BOSS_KILNMOTHER",
	"hollow_wick": "BOSS_HOLLOW", "hollow_wick_boss": "BOSS_HOLLOW", "boss_hollow": "BOSS_HOLLOW", "hollow": "BOSS_HOLLOW",
	"the_hush": "BOSS_HUSH", "boss_hush": "BOSS_HUSH", "hush": "BOSS_HUSH",
	"bell_warden": "MINIBOSS_1", "bell_warden_r5": "MINIBOSS_1",
	"tide_captain": "MINIBOSS_2", "boss_tide_captain": "MINIBOSS_2",
	"elder_sporecap": "MINIBOSS_3", "boss_elder_sporecap": "MINIBOSS_3",
	"great_lily_hopper": "MINIBOSS_4", "boss_great_lily_hopper": "MINIBOSS_4",
	"clockwork_warden": "MINIBOSS_5", "boss_clockwork_warden": "MINIBOSS_5",
	"forge_warden": "MINIBOSS_6", "boss_forge_warden": "MINIBOSS_6",
	"moonshade_warden": "MINIBOSS_7", "spire_warden": "MINIBOSS_7", "boss_moonshade_warden": "MINIBOSS_7",
	"night_harbinger": "MINIBOSS_8", "mini_night_harbinger": "MINIBOSS_8", "boss_night_harbinger": "MINIBOSS_8",
}


static func resolve_name_key(boss_id_or_key: String) -> String:
	if LxStrings.has_id(boss_id_or_key):
		return boss_id_or_key
	var low: String = boss_id_or_key.to_lower().strip_edges()
	if Lx.packs != null:
		var meta: Dictionary = Lx.packs.boss_meta(low)
		var mk: String = str(meta.get("name_key", ""))
		if not mk.is_empty():
			return mk
	return str(FALLBACK_NAME_KEYS[low]) if FALLBACK_NAME_KEYS.has(low) else boss_id_or_key


static func resolve_notches(boss_id: String, resolved_key: String) -> Array[float]:
	var out: Array[float] = []
	if Lx.packs != null:
		var meta: Dictionary = Lx.packs.boss_meta(boss_id)
		var ph: Variant = meta.get("phases", [])
		if ph is Array and not (ph as Array).is_empty():
			for v: Variant in (ph as Array):
				var f: float = clampf(float(v), 0.05, 0.95)
				if not out.has(f):
					out.append(f)
			out.sort()
			return out
	if resolved_key == "BOSS_HUSH":
		return [0.25, 0.5, 0.75]
	if resolved_key == "BOSS_BELLKEEPER":
		return [0.2, 0.5]
	if resolved_key in ["BOSS_HERMIT", "BOSS_MATRON", "BOSS_ABBESS", "BOSS_ASTRONOMER", "BOSS_KILNMOTHER", "BOSS_HOLLOW"]:
		return [0.33, 0.66]
	return [0.5]


static func draw_boss_bars(ci: CanvasItem, entries: Array[Dictionary], blink_t: float) -> void:
	var count: int = mini(entries.size(), 2)
	for i: int in range(count):
		if not _draw_one(ci, entries[i], i, count > 1, blink_t):
			continue # (D11: a plate now arrives whole, so this no longer skips)
		_draw_pips(ci, entries[i], i, count > 1)
		_draw_edge_tell(ci, entries[i], blink_t)


## D10 HUDFLOW (GAP_TO_MINA #9; blind round 5 B #9: "the boss title takes up the lower arena during live movement ...
## the health display drops out during the last phase"): no name card at the entrance; a boss's bar comes in at the
## first blow either way: Wick's first hit on it (any result: landed, guarded or swallowed; LxHud._on_enemy_hit sets
## BAR_ON), its first strike (COMMIT / RECOVER), any lost HP or a later phase. Once in, it stays pinned to its edge
## until the death (the bar never fades out; a boss standing under it shows through the plate instead).
const BAR_ON: StringName = &"lx_bar_on"
static func engaged(b: LxEnemyBrain) -> bool:
	if b.has_meta(BAR_ON): return true
	var on: bool = b.hp < b.max_hp - 0.001 or b.phase >= 2 or b.state == LxEnemyBrain.State.COMMIT or b.state == LxEnemyBrain.State.RECOVER
	if not on and b is LxBossBase:
		var bs: int = (b as LxBossBase).boss_state
		on = bs == LxBossBase.BossState.COMMIT or bs == LxBossBase.BossState.RECOVER
	if on: b.set_meta(BAR_ON, true)
	return on


## D6 (blind round 4: the Keeper "winds up under the HUD"): true while the boss's drawn body (about 32 x 60 px over its
## feet) overlaps its bar's band; the bar then fades to a thin ghost instead of moving (a moving bar read as a bug).
static func under_bar(b: LxEnemyBrain, sp: Vector2) -> bool:
	return under_band(sp, b.get("bar_top") == true or b.get("yard_guard") == true)


## D11 UXBUGS item 4: the same test for a given band (top or bottom); LxHud moves a single bar to the other band when its
## boss has stood under it a moment (and isn't under the other one).
static func under_band(sp: Vector2, top: bool) -> bool:
	var band := Rect2(72.0, 14.0 + LxView.hud_top(), 176.0, 24.0) if top else Rect2(72.0, 136.0 + LxView.hud_bottom(), 176.0, 24.0)
	return band.intersects(Rect2(sp.x - 16.0, sp.y - 60.0, 32.0, 62.0))


## The bar's row: `bar_y` while it slides between bands (LxHud), else its band's.
static func bar_y(b: Dictionary) -> float:
	return float(b.get("bar_y", (26.0 + LxView.hud_top()) if bool(b.get("top", false)) else (148.0 + LxView.hud_bottom())))


static func _bar_xy(b: Dictionary, idx: int, dual: bool) -> Vector2:
	var bar_w: float = 134.0 if dual else 160.0
	var cx: float = (86.0 if idx == 0 else 234.0) if dual else 160.0
	return Vector2(roundf(cx - bar_w * 0.5), roundf(bar_y(b)))


## D6: progress pips under the bar (`pips`: one 0..1 value each, 1 = done), from a boss's `lx_bar_pips` meta: the
## Chandelier's four guy chains, so the shots that only crack a link still visibly count. Each pip is a chain link:
## its inside fills gold left to right with the cracks; a torn chain's link shows cream and broken.
## D7 CHANDCLAR (blind round 5, C #1): a Dictionary payload (chandelier_ordeal.bar_pips) draws the chained bar instead.
static func _draw_pips(ci: CanvasItem, b: Dictionary, idx: int, dual: bool) -> void:
	var pv: Variant = b.get("pips", [])
	if pv is Dictionary:
		if bool((pv as Dictionary).get("v2", false)): # D8 CHANDUI: a plain bar (ticks in _draw_one) and what to hit now
			Chained.draw_now(ci, pv as Dictionary, _bar_xy(b, idx, dual), 7.0 if dual else 8.0)
			return
		Chained.draw(ci, b, pv as Dictionary, _bar_xy(b, idx, dual), 134.0 if dual else 160.0, 7.0 if dual else 8.0)
		return
	if not (pv is Array) or (pv as Array).is_empty():
		return
	var pips: Array = pv as Array
	var bar_w: float = 134.0 if dual else 160.0
	var xy: Vector2 = _bar_xy(b, idx, dual)
	var n: int = mini(pips.size(), 6)
	var step: float = 14.0
	var x0: float = roundf(xy.x + bar_w * 0.5 - (float(n) * step - 4.0) * 0.5)
	var y: float = xy.y + 11.0
	var pal: Dictionary = LxPalette.PAL
	for i: int in range(n):
		var v: float = clampf(float(pips[i]), 0.0, 1.0)
		var r := Rect2(x0 + float(i) * step, y, 10.0, 6.0)
		ci.draw_rect(r.grow(1.0), pal["void"] as Color)
		var done: bool = v >= 0.999
		ci.draw_rect(r, (pal["cream"] if done else pal["mauve"]) as Color)
		ci.draw_rect(Rect2(r.position + Vector2(1.0, 1.0), Vector2(8.0, 4.0)), pal["night"] as Color)
		var fw: float = 8.0 if done else floorf(8.0 * v / 0.9)
		if fw > 0.0:
			ci.draw_rect(Rect2(r.position + Vector2(1.0, 1.0), Vector2(fw, 4.0)), (pal["gold"] if not done else pal["apricot"]) as Color)
		ci.draw_rect(Rect2(r.position + Vector2(3.0, 2.0), Vector2(4.0, 2.0)), pal["void"] as Color) # the link's hole
		if done: # broken: a gap cut through the link's right side
			ci.draw_rect(Rect2(r.position + Vector2(7.0, -1.0), Vector2(2.0, 8.0)), pal["void"] as Color)


## D6 (blind round 4: the Keeper "winds up off screen"): while a yard guard's tell runs out of view, a wine chevron at
## the screen edge points at it, a rose front growing with the tell. Never on screen bosses; no blink.
static func _draw_edge_tell(ci: CanvasItem, b: Dictionary, blink_t: float) -> void:
	if not bool(b.get("yard", false)) or not bool(b.get("telling", false)) or not b.has("sx"):
		return
	var w: float = LxView.width()
	var sp := Vector2(float(b["sx"]), float(b["sy"]) - 20.0)
	var inner := Rect2(8.0, 14.0, w - 16.0, 152.0)
	var outer := Rect2(-6.0, -10.0, w + 12.0, 194.0)
	var c := Vector2(w * 0.5, 90.0)
	if LxUiScale.on(): # the UI scale: the UI layer's own screen, its 320x180 layout centred (round 2 UI.md)
		var sr := Rect2(-LxView.ui_pad(), -LxView.ui_pad_y(), LxView.ui_width(), LxView.ui_height())
		inner = Rect2(sr.position + Vector2(8.0, 14.0), sr.size - Vector2(16.0, 28.0))
		outer = sr.grow_individual(6.0, 10.0, 6.0, 4.0)
		c = sr.get_center()
	if outer.has_point(sp):
		return
	var d: Vector2 = (sp - c).normalized()
	var tx: float = INF if absf(d.x) < 0.001 else ((inner.end.x - c.x) if d.x > 0.0 else (inner.position.x - c.x)) / d.x
	var ty: float = INF if absf(d.y) < 0.001 else ((inner.end.y - c.y) if d.y > 0.0 else (inner.position.y - c.y)) / d.y
	var p: Vector2 = (c + d * minf(tx, ty)).round()
	var n := Vector2(-d.y, d.x)
	var pal: Dictionary = LxPalette.PAL
	var grow: float = 1.0 + 0.5 * (0.5 + 0.5 * sin(blink_t * TAU * 0.9))
	var tri := PackedVector2Array([p + d * 6.0 * grow, p - d * 3.0 + n * 6.0 * grow, p - d * 3.0 - n * 6.0 * grow])
	var sh := PackedVector2Array([tri[0] + Vector2(1, 1), tri[1] + Vector2(1, 1), tri[2] + Vector2(1, 1)])
	ci.draw_colored_polygon(sh, pal["void"] as Color)
	ci.draw_colored_polygon(tri, pal["wine"] as Color)
	ci.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), pal["rose"] as Color, 1.0)


static func _draw_one(ci: CanvasItem, b: Dictionary, idx: int, dual: bool, blink_t: float) -> bool:
	var bar_w: float = 134.0 if dual else 160.0
	var bar_h: float = 7.0 if dual else 8.0
	var max_hp: float = maxf(1.0, float(b.get("max_hp", 1.0)))
	var hp: float = clampf(float(b.get("hp", 0.0)), 0.0, max_hp)
	var trail_hp: float = clampf(float(b.get("trail_hp", hp)), hp, max_hp)
	var phase: int = maxi(1, int(b.get("phase", 1)))
	var bid: String = str(b.get("id", ""))
	var raw_key: String = str(b.get("name_key", bid))
	var resolved_key: String = resolve_name_key(raw_key)
	var name_txt: String = LxStrings.text(resolved_key) if LxStrings.has_id(resolved_key) else LxStrings.sanitize(resolved_key)
	var hit_jolt: float = (1.0 if fmod(blink_t, 0.08) < 0.04 else -1.0) if (LxHudFx.shake_enabled() and not LxHudFx.flash_reduced() and (trail_hp - hp) > (max_hp * 0.015)) else 0.0
	var cx: float = (86.0 if idx == 0 else 234.0) if dual else 160.0
	var x: float = roundf(cx - bar_w * 0.5) + hit_jolt
	var y: float = roundf(bar_y(b)) # top band (under the zone banner) or bottom; D11: it moves off a boss standing under it
	var stagger_ratio: float = clampf(float(b.get("stagger_ratio", 0.0)), 0.0, 1.0)
	var is_staggered: bool = bool(b.get("staggered", false))
	var fred_hud: bool = LxHudFx.flash_reduced()
	var frame_col: String = "cream" if (is_staggered and (fred_hud or fmod(blink_t, 0.24) < 0.12)) else ("gold" if (is_staggered or phase >= 2) else "mauve")
	# D10 HUDFLOW: one plate holds the name and the bar, and a boss standing under it shows through its face (the bar
	# never drops out). D11 UXBUGS item 2 (blind round 7: "an empty dialogue box" for a few frames as it opened about its
	# middle): it arrives whole, name and bar in its first frame, its rim cream for a moment instead.
	var plate := Rect2(roundf(x - hit_jolt) - 2.0, y - 11.0, bar_w + 4.0, bar_h + 13.0)
	var see: float = clampf(float(b.get("ghost", 0.0)), 0.0, 1.0)
	var fresh: bool = not fred_hud and float(b.get("in_t", 1.0)) < 0.12
	ci.draw_rect(plate, LxPalette.PAL["void"] as Color)
	ci.draw_rect(plate.grow(-1.0), LxPalette.color("cream" if fresh else frame_col))
	ci.draw_rect(plate.grow(-2.0), Color(LxPalette.PAL["night"] as Color, lerpf(1.0, 0.35, see)))
	LxPixelFont.draw_left(ci, name_txt, Vector2(plate.position.x + 3.0, y - 8.0), LxPalette.PAL["gold"], 1)
	var pd: Dictionary = b.get("pips") as Dictionary if b.get("pips") is Dictionary else {}
	var cr: float = roundf(plate.end.x - 3.0)
	if bool(pd.get("v2", false)) and int(pd.get("total", 0)) > 0: # D8 CHANDUI (Codex blind: "Chains severed X/Y"): her chains, not a phase; by her name (his call)
		LxPixelFont.draw_right(ci, LxStrings.text("CHAND_BROKEN_FMT") % [int(pd.get("torn", 0)), int(pd.get("total", 0))], cr, y - 8.0, LxPalette.PAL["stone"], 1)
	elif phase >= 2:
		LxPixelFont.draw_right(ci, LxStrings.text("HUD_BOSS_P4" if phase >= 4 else ("HUD_BOSS_P3" if phase == 3 else "HUD_BOSS_P2")), cr, y - 8.0, LxPalette.PAL["coral"], 1)
	LxPixelFont.draw_panel(ci, Rect2(x, y, bar_w, bar_h), "night", frame_col, "void")
	ci.draw_rect(Rect2(x - 1.0, y + 2.0, 2.0, 4.0), LxPalette.PAL["cream"] if is_staggered else LxPalette.PAL["gold"])
	ci.draw_rect(Rect2(x + bar_w - 1.0, y + 2.0, 2.0, 4.0), LxPalette.PAL["cream"] if is_staggered else LxPalette.PAL["gold"])
	var cur_frac: float = clampf(hp / max_hp, 0.0, 1.0)
	var trail_w: float = floorf((bar_w - 4.0) * clampf(trail_hp / max_hp, 0.0, 1.0))
	var cur_w: float = floorf((bar_w - 4.0) * cur_frac)
	if hp > 0.0: cur_w = maxf(cur_w, 3.0) # D10 (round 6 K/B #6): a live boss always shows a visible segment; empty only at its death
	var hold: float = float(b.get("hold", 0.0))
	if trail_w > 0.0:
		ci.draw_rect(Rect2(x + 2.0, y + 2.0, trail_w, bar_h - 4.0), LxPalette.PAL["apricot"])
		if trail_w > cur_w and hold > LOSS_WHITE_AFTER:
			# The chunk just lost: a brief cream blink on its top row (D4_W2: shorter and smaller), then it holds
			# apricot and drains as before.
			ci.draw_rect(Rect2(x + 2.0 + cur_w, y + 2.0, trail_w - cur_w, 1.0), LxPalette.PAL["cream"])
	if cur_w > 0.0:
		ci.draw_rect(Rect2(x + 2.0, y + 2.0, cur_w, bar_h - 4.0), LxPalette.PAL["coral"])
		ci.draw_rect(Rect2(x + 2.0, y + 2.0, cur_w, 1.0), LxPalette.PAL["rose"])
		_draw_held(ci, b, x, y, bar_w, bar_h, cur_frac) # D8 CHANDUI: the part her chains still hold, plum
	var v2: bool = b.get("pips") is Dictionary and bool((b.get("pips") as Dictionary).get("v2", false)) # D8 CHANDUI
	for frac: float in _notches_of(b, bid, resolved_key): # D7: a chained bar draws its own lock edge; D8: one tick a chain
		ci.draw_rect(Rect2(roundf(x + 2.0 + (bar_w - 4.0) * frac), y + 1.0, 1.0, bar_h - 2.0), LxPalette.PAL["night"] if v2 else (LxPalette.PAL["gold"] if cur_frac > frac else LxPalette.PAL["dusk"])) # D8: one colour, a gap between chains
	if (is_staggered or stagger_ratio > 0.02) and not v2: # D8: her open heart is the plate's (Codex: "a thin underline I can't parse")
		var sw: float = floorf((bar_w - 4.0) * (1.0 if is_staggered else stagger_ratio))
		var sy: float = y + bar_h
		ci.draw_rect(Rect2(x + 1.0, sy, bar_w - 2.0, 2.0), LxPalette.PAL["void"])
		if sw > 0.0:
			var sc: Color = LxPalette.PAL["cream"] if (is_staggered or stagger_ratio >= 0.78) else LxPalette.PAL["gold"]
			ci.draw_rect(Rect2(x + 2.0, sy, sw, 1.0), sc)
	return true


## D8 CHANDUI round 4 (Codex blind: "I had to piece together how much of the fight remained"): the Chandelier's life
## her chains still hold (her HP floor) is drawn plum with a mauve top, the freed part coral; one tick a chain.
static func _draw_held(ci: CanvasItem, b: Dictionary, x: float, y: float, bar_w: float, bar_h: float, cur_frac: float) -> void:
	var pv: Variant = b.get("pips")
	if not (pv is Dictionary) or not bool((pv as Dictionary).get("v2", false)): return
	var hw: float = floorf((bar_w - 4.0) * minf(cur_frac, clampf(float((pv as Dictionary).get("held", 0.0)), 0.0, 1.0)))
	if hw <= 0.0: return
	ci.draw_rect(Rect2(x + 2.0, y + 2.0, hw, bar_h - 4.0), LxPalette.PAL["plum"])
	ci.draw_rect(Rect2(x + 2.0, y + 2.0, hw, 1.0), LxPalette.PAL["mauve"])


## The ticks on a bar: the pack's phases; the Chandelier's payload names her chain floors (D8 CHANDUI) or, with
## `-- chandui=0`, none (D7's chained bar draws its own lock edge).
static func _notches_of(b: Dictionary, bid: String, resolved_key: String) -> Array[float]:
	var pv: Variant = b.get("pips")
	if pv is Dictionary:
		var out: Array[float] = []
		if bool((pv as Dictionary).get("v2", false)):
			for v: Variant in ((pv as Dictionary).get("notches", []) as Array): out.append(float(v))
		return out
	return resolve_notches(bid, resolved_key)


# ---- Runtime boss HUD, pack music crossfade & boss-rush lifecycle helpers (extracted from LxMain) ----

static func get_live_bosses(region_loader: Node, limit: int = 2) -> Array[LxEnemyBrain]:
	var live: Array[LxEnemyBrain] = []
	if region_loader != null and is_instance_valid(region_loader) and region_loader.has_method("get_enemies"):
		var raw_enemies: Variant = region_loader.call("get_enemies")
		if raw_enemies is Array:
			for e_v: Variant in (raw_enemies as Array):
				if is_instance_valid(e_v) and e_v is LxEnemyBrain:
					var e: LxEnemyBrain = e_v as LxEnemyBrain
					if e.is_alive() and e.visible and (e.is_boss or not e.boss_id.is_empty()):
						live.append(e)
						if live.size() >= limit:
							break
	return live


static func region_has_live_boss(region_loader: Node) -> bool:
	return not get_live_bosses(region_loader, 1).is_empty()


static func sync_live_bosses(region_loader: Node, tracked_bosses: Array[Object], hud: Node) -> void:
	var live: Array[LxEnemyBrain] = get_live_bosses(region_loader, 2)
	for i: int in range(live.size() - 1, -1, -1): # a boss waiting for the blow that starts its fight (the Valet's back,
		if live[i].has_meta(&"lx_boss_dormant"): live.remove_at(i) # valet_opening.gd): no bar, card, music or wake yet
	if not live.is_empty() and hud != null:
		for b: LxEnemyBrain in live:
			if not tracked_bosses.has(b):
				LxDamageFx.trigger_boss_awaken(b)
				_crossfade_boss_music(b)
		tracked_bosses.clear()
		for b: LxEnemyBrain in live:
			tracked_bosses.append(b)
		var shown: Array = live.filter(func(b: LxEnemyBrain) -> bool: return not LxDemoHunt.bar_hidden(b) and engaged(b)) # the demo hunt's Keeper: once on screen; D10: at the first blow
		if shown.is_empty():
			hud.call("hide_boss")
		elif hud.has_method("sync_bosses"):
			hud.call("sync_bosses", shown)
		else:
			var b0: LxEnemyBrain = live[0]
			hud.call("show_boss", b0.boss_id if not b0.boss_id.is_empty() else b0.kind, b0.hp, b0.max_hp, b0.phase)
	elif live.is_empty() and not tracked_bosses.is_empty():
		tracked_bosses.clear()
		if hud != null:
			hud.call("hide_boss")


static func _crossfade_boss_music(b: LxEnemyBrain) -> void:
	if Lx.packs == null or Lx.audio == null or b == null:
		return
	var bid: String = b.boss_id if not b.boss_id.is_empty() else b.kind
	var bm: Dictionary = Lx.packs.boss_meta(bid)
	var bm1: String = str(bm.get("music", "")).strip_edges()
	var bm2: String = str(bm.get("music_p2", "")).strip_edges()
	if bm1.is_empty():
		return
	var want: String = bm2 if (b.phase >= 2 and not bm2.is_empty()) else bm1
	if Lx.audio.current_track_group != want and (want != bm1 or Lx.audio.current_track_group != bm2):
		Lx.audio.play_cue(want)


static func handle_boss_phase_changed(boss_id: String, phase: int) -> void:
	if phase < 2 or Lx.packs == null or Lx.audio == null:
		return
	var bm: Dictionary = Lx.packs.boss_meta(boss_id)
	var m2: String = str(bm.get("music_p2", "")).strip_edges()
	if not m2.is_empty() and Lx.audio.current_track_group != m2:
		Lx.audio.play_cue(m2)


static func handle_boss_defeated(boss_id: String, isl: int, region_loader: Node) -> void:
	var bmeta: Dictionary = Lx.packs.boss_meta(boss_id) if Lx.packs != null else {}
	var canon: String = str(bmeta.get("id", boss_id))
	var bm_reg: String = str(bmeta.get("region", "")).strip_edges()
	var cur_reg: String = str(region_loader.get("current_region_id")) if region_loader != null else ""
	var is_earlier_gauntlet_room: bool = (
		not bm_reg.is_empty()
		and not cur_reg.is_empty()
		and cur_reg != bm_reg
		and cur_reg.begins_with(bm_reg.get_slice("_", 0) + "_")
	)
	if is_earlier_gauntlet_room:
		return
	if not Lx.state.defeated_bosses.has(canon):
		Lx.state.defeated_bosses.append(canon)
	var bflag: String = str(bmeta.get("flag", ""))
	if not bflag.is_empty():
		Lx.state.story_flags[bflag] = true
	var dng: String = str(bmeta.get("dungeon", ""))
	if not dng.is_empty() and not bool(bmeta.get("mini", false)):
		Lx.state.story_flags["dungeon_done:" + dng] = true
		var dm: Dictionary = Lx.packs.dungeon(dng) if Lx.packs != null else {}
		var df: String = str(dm.get("done_flag", ""))
		if not df.is_empty():
			Lx.state.story_flags[df] = true
	var heart_kind: String = str(bmeta.get("heart", ""))
	if heart_kind.is_empty():
		var is_major_fb: bool = str(Lx.get_island_data(isl).get("boss", "")) == boss_id or boss_id == "hollow_wick_boss"
		heart_kind = "full" if is_major_fb else "none"
	var already_paid: bool = bool(Lx.state.story_flags.get("boss_heart_" + canon, false))
	if heart_kind == "half":
		already_paid = already_paid or bool(Lx.state.story_flags.get("boss_reward_" + boss_id, false)) or bool(Lx.state.story_flags.get("boss_reward_" + canon, false))
	if heart_kind != "none" and not already_paid:
		Lx.state.story_flags["boss_heart_" + canon] = true
		if heart_kind == "half":
			Lx.state.add_half_lantern()
		else:
			Lx.state.add_boss_heart()
	elif heart_kind == "half" and already_paid:
		Lx.state.story_flags["boss_heart_" + canon] = true
	var is_major: bool = not bool(bmeta.get("mini", false)) if not bmeta.is_empty() else (heart_kind != "none")
	var still_fighting: bool = region_has_live_boss(region_loader)
	if is_major and not still_fighting and Lx.audio != null and Lx.audio._is_boss_cue(Lx.audio.current_track_group):
		Lx.audio.silence_music(0.85)
	if is_major and not still_fighting and Lx.audio != null:
		Lx.audio.play_stinger("stinger_lamp")
