extends RefCounted
## The Chandelier's battle damage and its own hit reactions (2026-12-03, docs/fullgame/compete/work/D3_BOSS_CHANDELIER.md).
## Visual only: no damage, HP, tell, chain or AI number reads anything from here.
## - Damage per phase: the sheet is swapped by the real fight state (tools/epic/creatures/chandelier_damage.py):
##   0 four guy chains, 1 three (a snap, or a right verdict's cut chain), 2 two (the blackout stage), 3 one,
##   4 the king chain alone, 5 fallen. A fresh fight reads its chains again, so it resets with them.
## - Hurt: a landed hit (the heart open: dropped after a snap, or fallen) plays `hurt` / `hurt_stagger` (~0.25 s) through
##   the base draw's `anim_override` meta. Never during a tell or commit, never in the intro, a phase shift or death.
##   A hit the cage turns keeps today's look (the bars flash, Motion's jolt).
## - Impact (hit_react's `hit_impact` hook, brain.gd): on a heavy hit, at its contact point, the impact sheet (a short
##   flash, a broken gold ring, three drops of its stolen wax-light falling and dimming); a light hit gets the standard
##   small glint. No falling prisms since D4C N4 (the night look has none); `shards` stays empty.

const PAL: Dictionary = LxPalette.PAL
const BS := LxBossBase.BossState
const ES := LxEnemyBrain.State
const SHEETS: Array[String] = [
	"res://luxel/art/bosses/chandelier.json", "res://luxel/art/bosses/chandelier_d1.json",
	"res://luxel/art/bosses/chandelier_d2.json", "res://luxel/art/bosses/chandelier_d3.json",
	"res://luxel/art/bosses/chandelier_d4.json", "res://luxel/art/bosses/chandelier_d5.json"]
const IMPACT_PNG: String = "res://luxel/art/bosses/chandelier_impact.png"
const IMPACT_MS: Array[float] = [35.0, 40.0, 45.0, 50.0, 60.0, 70.0] # chandelier_impact.json
const IMPACT_FRAME: float = 40.0
const HURT_S: float = 0.28 # the sheet's hurt frames: 75 + 55 + 65 + 85 ms
const RESTART_AFTER: float = 0.9 # quiet (D4_W2): at most one lurch per ~second, and only for a heavy blow

var level: int = -1
var hurt_t: float = 0.0
var hurt_age: float = 9.0
var impacts: Array[Dictionary] = [] # {p, t, flip}
var shards: Array[Dictionary] = [] # {p, v, floor, t, life, bounced, col}
var _impact_cd: float = 0.0
var _tex: Texture2D = null
var _tex_stamp: int = 0 # LxLookSwap.stamp when _tex was loaded
var _node: Node2D = null


## The damage level its fight has reached.
static func level_for(b: LxChandelierBoss) -> int:
	if b.grounded or b.chord_done:
		return 5
	if b.chains.is_empty():
		return 0
	return clampi(b.chains.size() - b.corners_left(), 0, 4)


func tick(b: LxChandelierBoss, dt: float) -> void:
	var lv: int = level_for(b)
	if lv != level:
		var sh: LxSpriteSheet = LxSpriteSheet.load_sheet(SHEETS[lv])
		if sh != null:
			if level < 0: # the room is loading: its minions' sheets now, not on their first appearance
				LxSheetWarm.now(["res://luxel/art/enemies/chandelet.json", "res://luxel/art/enemies/wax_waltzer.json"])
			b._sprite_sheet = sh
			level = lv
			LxSheetWarm.want(b, SHEETS.slice(lv + 1, mini(lv + 3, SHEETS.size()))) # the next two stages, built ahead
	hurt_age += dt
	_impact_cd = maxf(0.0, _impact_cd - dt)
	if hurt_t > 0.0:
		hurt_t = maxf(0.0, hurt_t - dt)
		if hurt_t <= 0.0 or not _may_hurt(b):
			hurt_t = 0.0
			_clear_override(b)
	for i: int in range(impacts.size() - 1, -1, -1):
		impacts[i]["t"] = float(impacts[i]["t"]) + dt
		if float(impacts[i]["t"]) * 1000.0 >= _impact_len(): impacts.remove_at(i)
	for i: int in range(shards.size() - 1, -1, -1):
		var s: Dictionary = shards[i]
		s["t"] = float(s["t"]) + dt
		if float(s["t"]) >= float(s["life"]):
			shards.remove_at(i)
			continue
		var p: Vector2 = s["p"] as Vector2
		var v: Vector2 = s["v"] as Vector2
		if p.y < float(s["floor"]) or v.y < 0.0:
			v.y += 300.0 * dt
			p += v * dt
			if p.y >= float(s["floor"]) and v.y > 0.0:
				p.y = float(s["floor"])
				if not bool(s["bounced"]):
					v = Vector2(v.x * 0.45, -v.y * 0.35); s["bounced"] = true
				else:
					v = Vector2.ZERO
					s["rest_t"] = float(s["t"])
		s["p"] = p; s["v"] = v
	_ensure_node(b)
	if _node != null: _node.queue_redraw()


func reset(b: LxChandelierBoss) -> void:
	hurt_t = 0.0; hurt_age = 9.0; impacts.clear(); shards.clear()
	_clear_override(b)
	level = -1


## Never over a drawn warning: a tell or commit keeps its frames; nothing while it is untouchable or dying.
static func _may_hurt(b: LxChandelierBoss) -> bool:
	return b.state != ES.TELL and b.state != ES.COMMIT and b.state != ES.DEAD \
		and not (b.boss_state in [BS.INTRO, BS.PHASE_SHIFT, BS.DEATH])


func _clear_override(b: LxChandelierBoss) -> void:
	if b.has_meta(&"anim_override"):
		b.remove_meta(&"anim_override")


## A hit that got through the cage (the heart open): the hurt pose.
func on_landed(b: LxChandelierBoss) -> void:
	var hr: LxHitReact = _hit_react(b)
	if hr != null and not hr.big_hit:
		return # a light hit: the blink and the glint are enough
	if _may_hurt(b) and hurt_age >= RESTART_AFTER:
		b.set_meta(&"anim_override", "hurt_stagger" if b.state == ES.STAGGER else "hurt")
		b._anim_name = "" # restart the pose from its first frame
		hurt_t = HURT_S; hurt_age = 0.0


## The impact at hit_react's contact point (world space; `d` = the blow's direction of travel).
func add_impact(b: LxChandelierBoss, contact: Vector2, d: Vector2) -> void:
	d = d.normalized() if d.length_squared() > 0.001 else Vector2.RIGHT
	contact = contact.round()
	var hr: LxHitReact = _hit_react(b)
	if hr != null and not hr.big_hit: # a light hit: the standard small glint (D4_W2), no crystal burst
		hr.small_mark(hr.get_global_transform().affine_inverse() * contact, false, LxHudFx.flash_reduced())
		return
	if _impact_cd > 0.0 and impacts.size() >= 1:
		return
	_impact_cd = 0.2
	impacts.append({"p": contact, "t": 0.0, "flip": d.x < 0.0})
	if impacts.size() > 2: impacts.pop_front()


static func _hit_react(b: LxChandelierBoss) -> LxHitReact:
	return b.get_node_or_null(NodePath(String(LxHitReact.NODE_NAME))) as LxHitReact


func _impact_len() -> float:
	var s: float = 0.0
	for ms: float in IMPACT_MS: s += ms
	return s


func _ensure_node(b: LxChandelierBoss) -> void:
	if _node != null and is_instance_valid(_node): return
	if not b.is_inside_tree(): return
	_node = Node2D.new()
	_node.name = "ChandelierImpact"
	_node.top_level = true # world space: prisms fall to the real floor, untouched by the body's squash and recoil
	_node.z_index = 2
	b.add_child(_node)
	_node.draw.connect(func() -> void: _draw(_node))


func _draw(ci: Node2D) -> void:
	if _tex != null and LxLookSwap.stale(_tex_stamp): _tex = null # the LOOK changed mid-fight (round 2 UI.md item 9)
	if _tex == null and ResourceLoader.exists(IMPACT_PNG):
		_tex_stamp = LxLookSwap.stamp
		_tex = LxHdArt.wrap(IMPACT_PNG, load(IMPACT_PNG) as Texture2D) # the wide look's twin (hd_art.gd)
	var fred: bool = LxHudFx.flash_reduced()
	for s: Dictionary in shards:
		var p: Vector2 = (s["p"] as Vector2).round()
		var left: float = float(s["life"]) - float(s["t"])
		var a: float = clampf(left / 0.3, 0.0, 1.0)
		var col: Color = Color(PAL[str(s["col"])] as Color, a)
		ci.draw_rect(Rect2(p + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), Color(PAL["void"] as Color, 0.5 * a))
		ci.draw_rect(Rect2(p + Vector2(0.0, -1.0), Vector2(1.0, 2.0)), col)
		ci.draw_rect(Rect2(p + Vector2(1.0, 0.0), Vector2(1.0, 1.0)), Color(PAL["deep"] as Color, a))
		if s.has("rest_t"): # landed: it glints twice where it lies (the tinkle)
			var since: float = float(s["t"]) - float(s["rest_t"])
			if (since < 0.08 or (since > 0.3 and since < 0.36)) and not fred:
				var gp: Vector2 = p + Vector2(0.0, -2.0)
				ci.draw_rect(Rect2(gp + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), Color(PAL["cream"] as Color, a))
				ci.draw_rect(Rect2(gp + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), Color(PAL["cream"] as Color, a))
	if _tex == null: return
	for im: Dictionary in impacts:
		var ms: float = float(im["t"]) * 1000.0
		var fi: int = 0
		var acc: float = 0.0
		for k: int in range(IMPACT_MS.size()):
			acc += IMPACT_MS[k]
			if ms < acc:
				fi = k
				break
			fi = k
		var src := Rect2(float(fi) * IMPACT_FRAME, 0.0, IMPACT_FRAME, IMPACT_FRAME)
		var at: Vector2 = (im["p"] as Vector2).round() - Vector2(IMPACT_FRAME, IMPACT_FRAME) * 0.5
		var flip: bool = bool(im["flip"])
		var mod := Color(1, 1, 1, 0.8 if fred else 1.0)
		if flip:
			ci.draw_set_transform(at + Vector2(IMPACT_FRAME, 0.0), 0.0, Vector2(-1.0, 1.0))
			ci.draw_texture_rect_region(_tex, Rect2(Vector2.ZERO, src.size), src, mod)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			ci.draw_texture_rect_region(_tex, Rect2(at, src.size), src, mod)
