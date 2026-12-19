class_name LxDisplayOpts
extends RefCounted
## GRAPHICS tab of the Options menu (big-screen package F, docs/fullgame/bigscreen/AUDIT.md section 3F):
## VSYNC, FRAME CAP, SMOOTH MOTION (LxInterp), PICTURE and SCALING (LxPresent). LxOptionsMenu lists, labels and
## steps these rows through rows() / label() / value() / adjust(); apply(cfg) puts them into effect and is called
## on every change and (by ui_root, package B) after the window mode is set.
##
## Settings (defaults in LxSaveService.default_settings(); read back through the getters below, which clamp):
##   vsync "on" | "adaptive" | "off"; frame_cap 0 (off) | 60 | 120 | 144 | 165 | 240 | -1 (match display);
##   smooth_motion bool; picture "auto" | "full" | "balanced" | "pixel"; scaling "fill" | "pixel_perfect".
##   AUTO (the default since PERF 2026-12-18, LxQuality): the canvas follows this device's measured frame times. A
##   settings file from before AUTO saved "full" only because it was the default then ("picture_v" < 2): it reads AUTO.
##   look "classic" | "wide" (LxWideLook, docs/fullgame/hdlook/wide/VIEW.md): not on phones; in jam mode only in a
##   WIDE=1 jam build (LxWideLook.jam_row()). ui_scale 0 (AUTO, the largest that fits) .. 3 steps smaller (LxUiScale,
##   docs/fullgame/hdlook/wide/round2/UI.md): shown only while the look is on (it does nothing in the classic look).
##
## LxInterp (luxel/core/frame_interp.gd) and LxPresent (luxel/core/present.gd) are built by other packages, so they
## are never named in code (this file parses without them): _target() finds them as an autoload node or a global
## class, and each switch is a method when the target has it, else its static vars (WP_F.md):
##   LxInterp.set_enabled(on)                   (or static var enabled)
##   LxPresent.set_picture(mode) if it exists, else static var mult (0 full S, 2 balanced, 1 = under 2x: classic)
##     then LxPresent.relayout();  LxPresent.set_scaling(mode) if it exists, else static var fill
##     ("stretch" for FILL, "bars" for PIXEL PERFECT; a "sharp" fill already set is kept) then relayout()
## A command-line flag wins over the saved setting: `interp=` leaves LxInterp alone, `hires=` / `mult=` the picture,
## `fill=` the scaling, `--max-fps` / `--disable-vsync` the pacing.

const ROWS_ALL: Array[String] = ["vsync", "frame_cap", "smooth_motion", "picture", "scaling", "look", "ui_scale"]
const VSYNC_MODES: Array[String] = ["on", "adaptive", "off"]
const CAPS: Array[int] = [0, 60, 120, 144, 165, 240, -1]
const PICTURES: Array[String] = ["auto", "full", "balanced", "pixel"]
const SCALINGS: Array[String] = ["fill", "pixel_perfect"]
const DEFAULTS: Dictionary = {
	"vsync": "on", "frame_cap": -1, "smooth_motion": true, "picture": "auto", "scaling": "fill",
}
const MOBILE_PICTURE: String = "auto" # phones: AUTO starts them at LxPresent.MOBILE_MULT (2), AUDIT 3B
const LABEL_KEYS: Dictionary = {
	"vsync": "OPT_VSYNC", "frame_cap": "OPT_FRAME_CAP", "smooth_motion": "OPT_SMOOTH_MOTION",
	"picture": "OPT_PICTURE", "scaling": "OPT_SCALING", "look": "OPT_LOOK", "ui_scale": "OPT_UI_SCALE",
}
const LOOK_KEYS: Dictionary = {"classic": "OPT_LOOK_CLASSIC", "wide": "OPT_LOOK_WIDE"}
const VSYNC_KEYS: Dictionary = {"on": "OPT_ON", "adaptive": "OPT_VSYNC_ADAPTIVE", "off": "OPT_OFF"}
const PICTURE_KEYS: Dictionary = {"auto": "OPT_PIC_AUTO", "full": "OPT_PIC_FULL", "balanced": "OPT_PIC_BALANCED", "pixel": "OPT_PIC_PIXEL"}
const PICTURE_V: int = 2 # "picture_v": 2 = the player picked PICTURE themself (a "full" from before AUTO reads AUTO)
const SCALING_KEYS: Dictionary = {"fill": "OPT_SCALE_FILL", "pixel_perfect": "OPT_SCALE_PIXEL"}
const BALANCED_MULT: int = 2 # canvas multiplier for "balanced" (AUDIT 3B: m = 2 on phones and web)

## What the last apply() did (tests and the notes read it).
static var last_applied: Dictionary = {}


# ---- Rows ----

static func has(row_id: String) -> bool:
	return ROWS_ALL.has(row_id)


## Rows for this platform. Web and phones: the browser / OS own vsync and the frame rate; phones always fill
## the screen (wide view), so scaling does nothing there.
static func rows() -> Array[String]:
	return rows_for(OS.has_feature("web"), OS.has_feature("mobile"))


static func rows_for(web: bool, mobile: bool) -> Array[String]:
	var out: Array[String] = []
	for rid: String in ROWS_ALL:
		if (web or mobile) and rid in ["vsync", "frame_cap"]:
			continue
		if mobile and rid == "scaling":
			continue
		if rid == "look" and (mobile or OS.has_feature("web_ios") or OS.has_feature("web_android") or (LxDemo.jam() and not LxWideLook.jam_row())): # a classic jam build's Options stay as they are
			continue
		if rid == "ui_scale" and (mobile or not LxWideLook.on()): # the UI scale only does something in the wide look
			continue
		out.append(rid)
	return out


static func label(row_id: String) -> String:
	return LxStrings.text(str(LABEL_KEYS.get(row_id, "OPT_BACK")))


static func value(cfg: Dictionary, row_id: String) -> String:
	match row_id:
		"vsync": return LxStrings.text(str(VSYNC_KEYS[vsync_mode(cfg)]))
		"frame_cap":
			var cap: int = frame_cap(cfg)
			if cap == 0: return LxStrings.text("OPT_OFF")
			if cap < 0: return LxStrings.text("OPT_CAP_DISPLAY")
			return LxStrings.fmt("OPT_FPS_FMT", [cap])
		"smooth_motion": return LxStrings.text("OPT_ON" if smooth_motion(cfg) else "OPT_OFF")
		"picture":
			if picture(cfg) == "pixel" and LxWideLook.on(): return LxStrings.text("OPT_PIC_PIXEL_WIDE")
			return LxStrings.text(str(PICTURE_KEYS[picture(cfg)]))
		"scaling": return LxStrings.text(str(SCALING_KEYS[scaling(cfg)]))
		"look":
			if LxWideLook.arg() >= 0: # the command line set it: the row shows what is on
				return LxStrings.text(str(LOOK_KEYS["wide" if LxWideLook.on() else "classic"]))
			return LxStrings.text(str(LOOK_KEYS[LxWideLook.look_of(cfg)]))
		"ui_scale":
			var n: int = LxUiScale.screen_px()
			if n <= 0: return LxStrings.text("OPT_UI_AUTO")
			return LxStrings.fmt("OPT_UI_AUTO_FMT" if (LxUiScale.step_of(cfg) == 0 and LxUiScale._forced <= 0) else "OPT_UI_FMT", [n])
	return ""


## Steps a GRAPHICS row and applies it at once; returns false for other rows. The caller saves.
static func adjust(cfg: Dictionary, row_id: String, dir: int) -> bool:
	if not has(row_id): return false
	var step: int = 1 if dir >= 0 else -1
	match row_id:
		"vsync": cfg[row_id] = _cycle_s(VSYNC_MODES, vsync_mode(cfg), step)
		"frame_cap":
			var i: int = (CAPS.find(frame_cap(cfg)) + step + CAPS.size()) % CAPS.size()
			cfg[row_id] = CAPS[i]
		"smooth_motion": cfg[row_id] = not smooth_motion(cfg)
		"picture":
			cfg[row_id] = _cycle_s(PICTURES, picture(cfg), step)
			cfg["picture_v"] = PICTURE_V
		"scaling": cfg[row_id] = _cycle_s(SCALINGS, scaling(cfg), step)
		"look": cfg[row_id] = _cycle_s(LxWideLook.LOOKS, LxWideLook.look_of(cfg), step)
		"ui_scale": # right = bigger: steps count down from AUTO (the largest), wrapping
			var nsteps: int = maxi(1, LxUiScale.choices.size()) if LxUiScale.on() else LxUiScale.STEPS
			cfg[row_id] = (mini(LxUiScale.step_of(cfg), nsteps - 1) - step + nsteps) % nsteps
	apply(cfg)
	return true


static func _cycle_s(list: Array[String], cur: String, step: int) -> String:
	var i: int = maxi(0, list.find(cur))
	return list[(i + step + list.size()) % list.size()]


# ---- Values (clamped: an old or hand-edited settings file falls back to the default) ----

static func vsync_mode(cfg: Dictionary) -> String:
	var v: String = str(cfg.get("vsync", DEFAULTS["vsync"]))
	return v if VSYNC_MODES.has(v) else str(DEFAULTS["vsync"])


static func frame_cap(cfg: Dictionary) -> int:
	var raw: Variant = cfg.get("frame_cap", DEFAULTS["frame_cap"])
	var v: int = int(raw) if (raw is int or raw is float) else int(DEFAULTS["frame_cap"])
	return v if CAPS.has(v) else int(DEFAULTS["frame_cap"])


static func smooth_motion(cfg: Dictionary) -> bool:
	var raw: Variant = cfg.get("smooth_motion", DEFAULTS["smooth_motion"])
	return bool(raw) if raw is bool else bool(DEFAULTS["smooth_motion"])


static func picture(cfg: Dictionary) -> String:
	var v: String = str(cfg.get("picture", default_picture()))
	var pv: Variant = cfg.get("picture_v", 0)
	if v == "full" and int(pv if (pv is int or pv is float) else 0) < PICTURE_V:
		return "auto" # saved before AUTO existed: FULL was only the default
	return v if PICTURES.has(v) else default_picture()


## AUTO everywhere (LxQuality picks x4 desktop, x2 web and phones, x1 on a software renderer, then measures).
static func default_picture() -> String:
	return MOBILE_PICTURE if OS.has_feature("mobile") else str(DEFAULTS["picture"])


static func scaling(cfg: Dictionary) -> String:
	var v: String = str(cfg.get("scaling", DEFAULTS["scaling"]))
	return v if SCALINGS.has(v) else str(DEFAULTS["scaling"])


# ---- Apply ----

## Puts the settings into effect. Pacing (vsync, Engine.max_fps) only on a desktop game window: never headless,
## in captures/test scenes, on web or phones, or when the command line set it; `force` skips that guard (tests).
## `targets` may hold {"interp": Object, "present": Object} in place of the real classes (tests).
static func apply(cfg: Dictionary, force: bool = false, targets: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"pacing": false}
	var args: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if force or _pacing_ok():
		out["pacing"] = true
		var vm: String = vsync_mode(cfg)
		if force or not args.has("--disable-vsync"):
			var mode: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED
			if vm == "adaptive": mode = DisplayServer.VSYNC_ADAPTIVE
			elif vm == "off": mode = DisplayServer.VSYNC_DISABLED
			DisplayServer.window_set_vsync_mode(mode)
			out["vsync"] = mode
		if force or not args.has("--max-fps"):
			Engine.max_fps = fps_for(frame_cap(cfg), vm, _display_hz())
			out["max_fps"] = Engine.max_fps
	var interp: Object = targets.get("interp", null) if targets.has("interp") else _target("LxInterp")
	if interp != null and not _arg_set(args, "interp="):
		out["interp"] = _switch(interp, "set_enabled", [smooth_motion(cfg)], {"enabled": smooth_motion(cfg)})
	var present: Object = targets.get("present", null) if targets.has("present") else _target("LxPresent")
	if present != null:
		var pic: String = picture(cfg)
		var relay: bool = false
		if not _arg_set(args, "hires=") and not _arg_set(args, "mult="):
			var mult: int = 0 if pic in ["full", "auto"] else (BALANCED_MULT if pic == "balanced" else 1)
			out["picture"] = _switch(present, "set_picture", [pic], {"mult": mult})
			relay = out["picture"] != "set_picture"
		if not _arg_set(args, "fill="):
			var cur_fill: Variant = present.get("fill")
			var fill_v: Variant = scaling(cfg) == "fill"
			if cur_fill is String: # LxPresent.fill: "stretch" | "sharp" | "bars"
				fill_v = "bars" if scaling(cfg) == "pixel_perfect" else ("stretch" if cur_fill == "bars" else cur_fill)
			out["scaling"] = _switch(present, "set_scaling", [scaling(cfg)], {"fill": fill_v})
			relay = relay or out["scaling"] != "set_scaling"
		if relay and _has_method(present, "relayout"):
			present.call("relayout")
			out["relayout"] = true
	if targets.is_empty() and cfg.has(LxWideLook.SETTING):
		LxWideLook.apply_setting(cfg) # the LOOK row (the command line wins; a no-op when it already matches)
		out["look"] = LxWideLook.on()
	if targets.is_empty():
		LxUiScale.apply_setting(cfg) # the UI SCALE row (a relayout only when it changed)
		out["ui_scale"] = LxUiScale.step
	last_applied = out
	return out


## Engine.max_fps for a FRAME CAP value. MATCH DISPLAY leaves the cap to vsync (a limiter at the refresh rate
## fights the swap and drops frames); with vsync off it caps at the display's rate (60 if unknown).
static func fps_for(cap: int, vsync: String, display_hz: float) -> int:
	if cap > 0: return cap
	if cap == 0 or vsync != "off": return 0
	return roundi(display_hz) if display_hz >= 30.0 else 60


static func _display_hz() -> float:
	if DisplayServer.get_name() == "headless": return -1.0
	return DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())


static func _pacing_ok() -> bool:
	if DisplayServer.get_name() == "headless" or OS.has_feature("web") or OS.has_feature("mobile"):
		return false
	return not LxUiRoot.harness_window()


static func _arg_set(args: PackedStringArray, prefix: String) -> bool:
	for a: String in args:
		if a.begins_with(prefix): return true
	return false


## Finds a package's switchboard: an autoload node named `cls`, else the global class script.
static func _target(cls: String) -> Object:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var n: Node = tree.root.get_node_or_null(cls)
		if n != null: return n
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if str(c.get("class", "")) == cls:
			return load(str(c.get("path", "")))
	return null


## Calls `method` if the target has it, else sets the listed properties it has; returns what it did.
static func _switch(obj: Object, method: String, args: Array, props: Dictionary) -> String:
	if _has_method(obj, method):
		obj.callv(method, args)
		return method
	var did: PackedStringArray = PackedStringArray()
	for p: String in props.keys():
		if obj.get(p) != null:
			obj.set(p, props[p])
			did.append(p)
	return ",".join(did) if not did.is_empty() else "none"


static func _has_method(obj: Object, method: String) -> bool:
	if obj is Script:
		for m: Dictionary in (obj as Script).get_script_method_list():
			if str(m.get("name", "")) == method: return true
		return false
	return obj.has_method(method)
