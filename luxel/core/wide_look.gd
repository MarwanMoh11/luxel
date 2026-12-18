class_name LxWideLook
extends RefCounted
## WIDE LOOK (docs/fullgame/hdlook/wide/BRIEF.md and its CHANGE section, VIEW.md; research RESOLUTION_RESEARCH.md).
## One switch, default OFF: `-- widelook=1` (alias `-- hd=1`), `-- widelook=0` forces it off, else the Options
## GRAPHICS row LOOK (setting "look": "classic" | "wide", saved). On: the camera shows 384x216 world px (LxView.look;
## 20% more world across than 320x180), the art twins under res://luxel/art_wide/ (drawn at 2x density) replace their
## luxel/art originals (LxHdArt), and LxPresent draws at least 2 canvas px per world px so the twins show every pixel
## (1080p: x5 per world px, art px 2.5 screen px through the sharp fill; 4K: x10, exact; 1440p: x6.67). The HUD and
## menus sit centred in the view at the world's pixel size. Off: today's game.
## Never on phones or a phone's browser (they keep their own 180-tall wide view; the 2x art would not fit their memory)
## or in a capture's tall view (`-- tall=`); in jam mode only
## from the command line (the jam build's Options stay as they are).

const BASE := Vector2i(384, 216)
## Screens wider than 16:9 show more width, taller ones more height, never past these (world px; then thin bars).
const MAX_VIEW := Vector2i(512, 288)
## Canvas px per world px while the look is on, at least (2x twins: one canvas px per art px).
const MIN_CANVAS: int = 2
const SETTING: String = "look"
## The jam build's default (BRIEF2.md "Ready to ship"): false = the jam build ignores the saved LOOK row and stays
## classic (today); `WIDE=1 sh tools/opengame/export_jam.sh` flips it to true in the staged copy only (the source stays
## false), and then the jam build starts in the wide look, the LOOK row shows and its saved choice is kept.
const JAM_DEFAULT: bool = false
const LOOKS: Array[String] = ["classic", "wide"]

static var _arg: int = -2 # -2 unread, -1 none, 0 forced off, 1 forced on
static var _on: bool = false


## The command line's say: 1 on (`widelook=1`, `hd=1`), 0 off (`widelook=0`), -1 none.
static func arg() -> int:
	if _arg == -2:
		_arg = -1
		for a: String in OS.get_cmdline_user_args():
			if a == "widelook=1" or a == "widelook" or a == "hd=1" or a == "hd":
				_arg = 1
			elif a == "widelook=0":
				_arg = 0
	return _arg


## Phones keep their own wide view; a capture's tall view and `-- wide` win.
static func allowed() -> bool:
	if OS.has_feature("web_android") or OS.has_feature("web_ios"): # a phone's browser: ~1 GB of 2x art would not fit (PERF)
		return false
	return not OS.has_feature("mobile") and not OS.get_cmdline_user_args().has("wide") and LxView.tall_arg() == Vector2i.ZERO


## Whether the look should be on for these settings (the command line first; jam mode ignores the saved row).
static func wanted(cfg: Dictionary) -> bool:
	if not allowed():
		return false
	if arg() >= 0:
		return arg() == 1
	if LxDemo.jam():
		return JAM_DEFAULT and str(cfg.get(SETTING, "wide")) != "classic"
	return look_of(cfg) == "wide"


## Whether the Options LOOK row shows in jam mode (only in a WIDE=1 jam build).
static func jam_row() -> bool:
	return JAM_DEFAULT


static func look_of(cfg: Dictionary) -> String:
	var v: String = str(cfg.get(SETTING, "wide" if (JAM_DEFAULT and LxDemo.jam()) else "classic"))
	return v if LOOKS.has(v) else "classic"


## The look is on now.
static func on() -> bool:
	return _on


## UiRoot._ready, before LxPresent: on when this run wants it (nothing at all happens when it doesn't).
static func boot(win: Window) -> void:
	var cfg: Dictionary = Lx.save.settings if (Lx.save != null and Lx.save.get("settings") is Dictionary) else {}
	if wanted(cfg):
		set_on(true, win)


## The Options row (LxDisplayOpts.apply): follows the saved setting unless the command line set it.
static func apply_setting(cfg: Dictionary) -> void:
	if arg() >= 0 or not allowed():
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	set_on(wanted(cfg), tree.root if tree != null else null)


static func set_on(v: bool, win: Window) -> void:
	if v == _on:
		return
	_on = v
	LxHdArt.clear() # the twins: grounds and props loaded from now on (the next room) use them
	_rewrap_sheets(v) # sheets already loaded (Wick at boot, a room's cast) swap in place, from this frame
	LxLookSwap.swap_room_art() # the room on screen: its ground and layer overlays at once (round 2 UI.md, item 9)
	if v:
		LxView.enable_look(win)
		if LxPresent.instance() == null and win != null and win.is_inside_tree():
			LxPresent.install(win, true) # the 2x twins need the big canvas (a run started with `hires=0`, a capture)
	else:
		LxView.disable_look(win)
		var p: LxPresent = LxPresent.instance()
		if p != null and not LxPresent.allowed() and p.get_parent() != null: # a `hires=0` run: back to its classic canvas
			p.get_parent().remove_child(p) # _exit_tree puts the classic canvas and every layer back now
			p.queue_free()
	LxPresent.relayout()


## Every sprite sheet already loaded (LxSpriteSheet's cache, the same objects Wick, foes and props hold) takes its
## twin when the look turns on and its 1x original when it turns off, so nothing loaded before the switch stays 1x.
static func _rewrap_sheets(v: bool) -> void:
	for key: Variant in LxSpriteSheet._cache.keys():
		var sh: Variant = LxSpriteSheet._cache[key]
		if not (sh is LxSpriteSheet) or (sh as LxSpriteSheet).tex == null:
			continue
		var sheet := sh as LxSpriteSheet
		var src: String = LxHdArt.src_path(sheet.tex)
		if LxHdArt.twin_path(src) == "" or not ResourceLoader.exists(src):
			continue
		var orig: Texture2D = load(src) as Texture2D
		if orig != null:
			sheet.tex = LxHdArt.wrap(src, orig) if v else orig


## The view (world px, even numbers) for a window of `ws` screen px. FILL SCREEN: 384x216 on a 16:9 screen; a wider
## screen keeps the 216 rows and shows more width, a taller one keeps the 384 columns and shows more height (within
## MAX_VIEW), so every resolution of one shape shows the same world. PIXEL PERFECT (`fill` false): always 384x216.
static func view_for(ws: Vector2i, fill: bool = true) -> Vector2i:
	if not fill or ws.x <= 0 or ws.y <= 0:
		return BASE
	var a: float = float(ws.x) / float(ws.y)
	if a >= float(BASE.x) / float(BASE.y):
		return Vector2i(mini(roundi(float(BASE.y) * a * 0.5) * 2, MAX_VIEW.x), BASE.y)
	return Vector2i(BASE.x, mini(roundi(float(BASE.x) / a * 0.5) * 2, MAX_VIEW.y))


## How LxPresent draws `view` in a window of `ws`: {"sc": canvas px per world px (even, >= MIN_CANVAS), "stretch":
## a whole number the window stretches the canvas by (0 = none), "k": the sharp fill's magnification (1 = none)}.
## `cap` caps the canvas for its light cost (0 = none), `user_cap` is the PICTURE row's (0 = none); `bars` (PIXEL
## PERFECT) keeps whole art pixels. The sharp fill's canvas is the window whatever the scale, so there only `user_cap`
## holds it back: the largest even scale costs the same and gives finer motion and less blending.
##   the screen is an exact whole multiple S of the view: sc = the largest even divisor of S under the cap, the window
##     stretches the canvas S / sc times (4K: sc 2, stretch 5: an art px is exactly 5 screen px)
##   PIXEL PERFECT: the largest even S that fits, the same way, with dark bars round it
##   else: sc = the largest even scale under the screen and the caps, the sharp fill does the rest (1080p: sc 4, k 1.25:
##     an art px is 2.5 screen px, the same width everywhere, a one-pixel blend at its edges; 1440p: sc 4, k 1.67)
static func plan(ws: Vector2i, view: Vector2i, cap: int, bars: bool, user_cap: int = 0) -> Dictionary:
	var both: int = cap if user_cap <= 0 else (user_cap if cap <= 0 else mini(cap, user_cap))
	var top: int = maxi(MIN_CANVAS, both) if both > 0 else 64
	var s_tot: float = minf(float(ws.x) / float(view.x), float(ws.y) / float(view.y))
	var s_int: int = roundi(s_tot)
	if bars:
		s_int = maxi(MIN_CANVAS, floori(s_tot + 0.0001) / 2 * 2)
	if bars or (absf(s_tot - float(s_int)) < 0.002 and s_int >= MIN_CANVAS):
		for c: int in range(mini(top, s_int), MIN_CANVAS - 1, -1):
			if c % 2 == 0 and s_int % c == 0:
				return {"sc": c, "stretch": s_int / c, "k": 1.0}
	var top_fill: int = maxi(MIN_CANVAS, both) if both > 0 else 64 # PERF 2026-12-18: the light cap holds here too
	var sc: int = maxi(MIN_CANVAS, mini(top_fill, floori(s_tot + 0.0001)) / 2 * 2)
	return {"sc": sc, "stretch": 0, "k": s_tot / float(sc)}
