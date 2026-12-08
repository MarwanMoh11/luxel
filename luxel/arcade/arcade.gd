class_name LxArcade
extends RefCounted
## LUXEL ARCADE, the hidden easter egg: the jam's survivor night as an endless arcade (luxel/arcade/*). Unlocked by
## the old switch on Bell Isle's lost islet (arcade_switch.gd); once unlocked it stays unlocked for every slot and
## new game (its own file, not a slot save), and the title menu shows ARCADE.
## The record (best score, time, combo, runs) lives in the same file: user://luxel1/arcade.cfg, debug runs
## user://luxel1/debug_arcade.cfg (as LxSaveService keeps debug slots apart), checks may point `path_override`
## anywhere.

const DIR := "user://luxel1"
const SECTION := "arcade"
const HOST_PATH := "res://luxel/arcade/arcade_host.gd" ## loaded only when the arcade opens: the title and the
## switch never depend on the arcade's code compiling

static var host: Node = null ## the open arcade (arcade_host.gd), if any
static var path_override := ""
static var _cfg: ConfigFile = null
static var _cfg_path := ""
static var _available := -1 # available() asked once: -1 = not yet


static func path() -> String:
	if path_override != "":
		return path_override
	var debug: bool = Lx.save != null and bool(Lx.save.get("debug_mode"))
	return "%s/%s" % [DIR, "debug_arcade.cfg" if debug else "arcade.cfg"]


static func _load() -> ConfigFile:
	var p := path()
	if _cfg != null and _cfg_path == p:
		return _cfg
	_cfg = ConfigFile.new()
	_cfg_path = p
	if FileAccess.file_exists(p):
		_cfg.load(p)
	return _cfg


static func _save() -> void:
	var cfg := _load()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path().get_base_dir()))
	cfg.save(path())


## Drops the cached file (checks that switch path_override or delete the file).
static func forget() -> void:
	_cfg = null
	_cfg_path = ""


static func unlocked() -> bool:
	return bool(_load().get_value(SECTION, "unlocked", false))


## Unlocks the arcade for good; true if it was locked before.
static func unlock() -> bool:
	if unlocked():
		return false
	_load().set_value(SECTION, "unlocked", true)
	_save()
	return true


## The best record: best_score, best_time, best_combo, best_level, runs.
static func record() -> Dictionary:
	var cfg := _load()
	var out := {}
	for k: String in ["best_score", "best_time", "best_combo", "best_level", "runs"]:
		out[k] = cfg.get_value(SECTION, k, 0)
	return out


static func note_run_started() -> void:
	var cfg := _load()
	cfg.set_value(SECTION, "runs", int(cfg.get_value(SECTION, "runs", 0)) + 1)
	_save()


## Keeps the run's numbers that beat the record; true if the score is a new best.
static func submit(summary: Dictionary) -> bool:
	var cfg := _load()
	var score := int(summary.get("score", 0))
	var new_best := score > int(cfg.get_value(SECTION, "best_score", 0))
	if new_best:
		cfg.set_value(SECTION, "best_score", score)
	cfg.set_value(SECTION, "best_time", maxf(float(cfg.get_value(SECTION, "best_time", 0.0)), float(summary.get("time", 0.0))))
	cfg.set_value(SECTION, "best_combo", maxi(int(cfg.get_value(SECTION, "best_combo", 0)), int(summary.get("combo", 0))))
	cfg.set_value(SECTION, "best_level", maxi(int(cfg.get_value(SECTION, "best_level", 0)), int(summary.get("level", 0))))
	_save()
	return new_best


## True if this build can run the arcade: it needs the jam's island and cast (left out of the phone exports, and it
## has no touch controls).
static func available() -> bool:
	if _available < 0:
		_available = int(not OS.has_feature("mobile") and ResourceLoader.exists("res://scenes/world/island.tscn"))
	return _available == 1


## Unlocked and playable here (the title's ARCADE, the switch's PLAY).
static func offered() -> bool:
	return unlocked() and available()


## True while the arcade is open over the game.
static func running() -> bool:
	return host != null and is_instance_valid(host)


## Opens the arcade over the game; `from` = "title" or "island" (where leaving returns to). Deferred, so a caller
## mid-step (the switch in Wick's interact) finishes first.
static func launch(from: String) -> void:
	if running() or Lx.root == null or not available():
		return
	var script := load(HOST_PATH) as GDScript
	if script == null or not script.can_instantiate():
		push_warning("LxArcade: the arcade failed to load")
		return
	Callable(script, "open").call_deferred(Lx.root, from)
