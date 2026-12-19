class_name LxHudPrompt
extends RefCounted
## The world interact prompt ("E: LABEL" on the old boxed panel, D4B_E1), split out of hud.gd (D11 UXBUGS). It names
## exactly what E would act on (one reach rule, LxWickGrab.prompt_target) and stays out of the way of play:
## - D11 item 6 (blind round 7: E: HANG LANTERN flashed on every pass in the Valet fight): while a boss that gives answers
##   (`pip_hint(wick)`, the Valet and the Chandelier) is in its fight, a plate shows only for the thing its answer names
##   right now; E still acts on everything else, unlabelled (as the D6 TAKE LANTERN rule did).
## - D11 item 5 (r9: E: EXAMINE over the verdict plaques): a world text that asks the HUD to keep clear
##   (`hud_keep_clear() -> Rect2` on an interactable, r9's evidence cards) never has a plate, or the minimap, on it.
## - D11 item 7 (a SHIFT keycap over E: REST AND UPGRADE): `covers_world` tells a world teaching keycap that this frame's
##   plate is where it would draw, so it steps aside (the plate is what E does here).

const CueFx := preload("res://luxel/ui/cue_fx.gd")
const ANSWER_R: float = 24.0 # px between a boss's answer point and the thing it names

static var last_rect: Rect2 = Rect2() # the plate drawn last (HUD space), for world keycaps to step around
static var _last_frame: int = -100
static var reach_frame: int = -100 # a hidden HUD or a ceremony can skip the reach check
static var _kc_frame: int = -100
static var _kc: Array[Rect2] = []


## Draws the plate (if any) and returns its rect in HUD space (empty when none). Sets hud.touch_prompt.
static func draw(hud: LxHud, notice_rect: Rect2, prompt_a: float, boss_active: bool, boss_yard: bool) -> Rect2:
	hud.touch_prompt = false
	var r: Rect2 = _draw(hud, notice_rect, prompt_a, boss_active, boss_yard)
	last_rect = r; _last_frame = Engine.get_process_frames()
	return r


## True while this frame's plate covers the world rect `world_rect` (a teaching keycap over Wick asks before drawing).
static func covers_world(world_rect: Rect2) -> bool:
	if not last_rect.has_area() or Engine.get_process_frames() - _last_frame > 2 or Lx.camera == null: return false
	return LxView.world_rect_to_ui(_ci(), world_rect).intersects(last_rect.grow(1.0))


## The world texts on screen the HUD keeps clear of (HUD space; refreshed once a frame).
static func keep_clear() -> Array[Rect2]:
	var f: int = Engine.get_process_frames()
	if f == _kc_frame: return _kc
	_kc_frame = f; _kc = []
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("get_interactables") or Lx.camera == null: return _kc
	var view := Rect2(-LxView.ui_pad() - 8.0, -8.0 - LxView.ui_pad_y(), LxView.BASE_W + LxView.ui_pad() * 2.0 + 16.0, 196.0 + LxView.ui_pad_y() * 2.0)
	for it: Variant in (Lx.world.call("get_interactables") as Array):
		if not (it is Object) or not is_instance_valid(it) or not (it as Object).has_method("hud_keep_clear"): continue
		var wr: Variant = (it as Object).call("hud_keep_clear")
		if not (wr is Rect2) or not (wr as Rect2).has_area(): continue
		var sr: Rect2 = LxView.world_rect_to_ui(_ci(), wr as Rect2)
		if sr.intersects(view): _kc.append(sr)
	return _kc


## True when nothing the HUD keeps clear of lies under `rect` (HUD space).
static func clear_of(rect: Rect2) -> bool:
	for k: Rect2 in keep_clear():
		if k.intersects(rect): return false
	return true


static func _draw(hud: LxHud, notice_rect: Rect2, prompt_a: float, boss_active: bool, boss_yard: bool) -> Rect2:
	if Lx.player == null or not is_instance_valid(Lx.player) or not (Lx.player is Node2D): return Rect2()
	var sf_v: Variant = Lx.player.get("move_sunflare")
	if is_instance_valid(sf_v) and sf_v is Object and float((sf_v as Object).get("flare_vis_t")) > 0.0: return Rect2()
	if LxHudFx.is_ceremony_active() or (boss_active and boss_yard): return Rect2()
	if Lx.player.has_method("is_grabbing") and bool(Lx.player.call("is_grabbing")):
		var gblk: Variant = Lx.player.get("grabbed_block")
		var gpos: Vector2 = (Lx.player as Node2D).global_position
		if is_instance_valid(gblk) and gblk is Object:
			var bpv: Variant = (gblk as Object).get("pos")
			if bpv is Vector2: gpos = bpv as Vector2
		var gtxt: String = LxStrings.text("HUD_PUSH_PULL")
		var gw: float = CueFx.prompt_width("", gtxt) # the old grab prompt: the label alone on a deep panel (D4B_E1)
		var grect: Rect2 = place_rect(gpos, gw, 11.0, notice_rect)
		CueFx.prompt(hud, grect, "", gtxt, LxPalette.PAL["ice"] as Color, prompt_a)
		return grect
	if Lx.world == null or not Lx.world.has_method("get_interactables"): return Rect2()
	var ppos: Vector2 = (Lx.player as Node2D).global_position
	var best_pid: String = ""
	var best_pos: Vector2 = Vector2.ZERO
	# D6 INTEGRATE: the prompt names exactly what E would act on (one reach rule, LxWickGrab.prompt_target).
	reach_frame = Engine.get_process_frames()
	var obj: Object = LxWickGrab.prompt_target(Lx.player as LxWick, Lx.world) if Lx.player is LxWick else null
	if obj != null:
		best_pid = str(obj.call("get_interact_prompt"))
		var it_pos_v: Variant = obj.get("pos")
		best_pos = (it_pos_v as Vector2) if it_pos_v is Vector2 else ((obj as Node2D).global_position if obj is Node2D else ppos)
	if best_pid.is_empty() and Lx.world.has_method("get_firefly_prompt_near"):
		var fp: Dictionary = Lx.world.call("get_firefly_prompt_near", ppos, 24.0) as Dictionary
		if not fp.is_empty():
			best_pid = str(fp.get("prompt", ""))
			best_pos = fp.get("pos", ppos) as Vector2
	if best_pid.is_empty(): return Rect2()
	hud.touch_prompt = true # boss guidance may hide the label, but USE still works
	if boss_active and best_pid == "PROMPT_TRANSFORMER": best_pid = "PROMPT_TURN_MIRROR"
	# D6 POLISH (Codex on the Valet: "the TAKE LANTERN prompt competes with his key"): while a boss stands at the hook
	# (attending the light, back and key turned to Wick) its TAKE LANTERN label is not drawn (E still takes it).
	if boss_active and best_pid == "PROMPT_TAKE_LANTERN" and _boss_near(best_pos, 72.0): return Rect2()
	if boss_active and not _boss_answer(best_pos): return Rect2() # D11 item 6: only the answer right now
	var label: String = LxStrings.text(best_pid) if LxStrings.has_id(best_pid) else LxStrings.sanitize(best_pid)
	if label.is_empty(): return Rect2()
	var glyph: String = "-"
	if Lx.input != null:
		var raw_g: String = LxStrings.sanitize(Lx.input.get_glyph("lx_interact"), 6)
		if not raw_g.is_empty(): glyph = raw_g
	var w: float = CueFx.prompt_width(glyph, label)
	var rect: Rect2 = place_rect(best_pos, w, 11.0, notice_rect)
	if boss_active and _over_boss(rect): return Rect2() # D10 INTEGRATE (VALET3): a plate never sits on a boss's body (E still acts)
	CueFx.prompt(hud, rect, glyph, label, Color(0, 0, 0, 0), prompt_a) # the old panel, "E: LABEL" (D4B_E1.md)
	return rect


## While a boss that gives answers is awake: true only when its answer right now is at `at` (no answering boss: true).
static func _boss_answer(at: Vector2) -> bool:
	if Lx.world == null or not (Lx.player is LxWick): return true
	var asked: bool = false
	for b: LxEnemyBrain in LxBossHud.get_live_bosses(Lx.world, 2):
		if not b.has_method("pip_hint") or b.has_meta(&"lx_boss_dormant"): continue
		asked = true
		var h: Variant = b.call("pip_hint", Lx.player)
		if h is Dictionary and (h as Dictionary).get("pos") is Vector2 and ((h as Dictionary)["pos"] as Vector2).distance_to(at) <= ANSWER_R:
			return true
	return not asked


static func _boss_near(at: Vector2, r: float) -> bool:
	if Lx.world == null or not Lx.world.has_method("get_enemies"): return false
	for e: Variant in (Lx.world.call("get_enemies") as Array):
		if e is LxBossBase and is_instance_valid(e) and (e as Node2D).global_position.distance_to(at) <= r: return true
	return false


static func _over_boss(rect: Rect2) -> bool:
	for e: Variant in (Lx.world.call("get_enemies") as Array if Lx.world != null and Lx.world.has_method("get_enemies") else []):
		if e is LxBossBase and is_instance_valid(e) and (e as LxBossBase).is_alive():
			for b: Rect2 in LxHurtShape.boxes(e):
				if LxView.world_rect_to_ui(_ci(), b).grow(2.0).intersects(rect): return true
	return false


static func _to_screen(world_pos: Vector2) -> Vector2:
	return LxView.world_to_ui(_ci(), world_pos) # classic: world - camera + (160, 90); the UI scale: the real screen point


## The HUD node the plates draw in (its layer decides the UI scale; null: the classic mapping).
static func _ci() -> CanvasItem:
	return Lx.ui.hud if (Lx.ui != null and is_instance_valid(Lx.ui) and Lx.ui.hud != null and is_instance_valid(Lx.ui.hud)) else null


## Above the thing E acts on; below it (and below Wick) when that is too high or covers the notice or Wick; and never on
## a world text the HUD keeps clear of (then just under that text).
static func place_rect(world_pos: Vector2, w: float, h: float, notice_rect: Rect2) -> Rect2:
	var anchor_sp: Vector2 = _to_screen(world_pos)
	var player_sp: Vector2 = _to_screen((Lx.player as Node2D).global_position) if (Lx.player != null and is_instance_valid(Lx.player) and Lx.player is Node2D) else anchor_sp
	var sp: Vector2 = anchor_sp + Vector2(0.0, -24.0)
	var half_w: float = w * 0.5
	var cx: float = clampf(sp.x, 8.0 + half_w - LxView.ui_pad(), 312.0 - half_w + LxView.ui_pad())
	var raw_y: float = sp.y - h * 0.5
	var t0: float = LxView.hud_top(); var b0: float = LxView.hud_bottom() # the wide look's taller view (0 otherwise)
	var py: float = clampf(raw_y, 18.0 + t0, 146.0 + b0 - h)
	var rect := Rect2(roundf(cx - half_w), roundf(py), w, h)
	var hits_notice: bool = notice_rect.has_area() and rect.intersects(notice_rect.grow(2.0))
	var hits_player: bool = rect.intersects(Rect2(player_sp - Vector2(10.0, 16.0), Vector2(20.0, 20.0)))
	if raw_y < 32.0 + t0 or anchor_sp.y < 54.0 + t0 or hits_notice or hits_player or not clear_of(rect.grow(1.0)):
		py = clampf(maxf(anchor_sp.y + 18.0, player_sp.y + 12.0), 18.0 + t0, 146.0 + b0 - h)
		rect = Rect2(roundf(cx - half_w), roundf(py), w, h)
		if notice_rect.has_area() and rect.position.x < notice_rect.end.x + 2.0 and rect.end.x > notice_rect.position.x - 2.0:
			py = clampf(maxf(py, notice_rect.end.y + 3.0), 18.0 + t0, 146.0 + b0 - h)
			rect = Rect2(roundf(cx - half_w), roundf(py), w, h)
		for k: Rect2 in keep_clear(): # D11 item 5: step down past the text it would cover
			if k.intersects(rect.grow(1.0)):
				rect.position.y = roundf(clampf(k.end.y + 3.0, 18.0, 146.0 - h))
	return rect
