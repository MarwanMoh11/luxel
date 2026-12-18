class_name LxArcade
extends RefCounted
## LUXEL ARCADE: a survivor night as an endless arcade (luxel/arcade/*). Open to everyone from the start: ARCADE is on
## the title menu, and the Arcade booth stands on Bell Isle beside the river road east of the Sundial Plaza
## (arcade_booth.gd). Its own file, not a slot save, so the record carries across every slot and new game.
## The record (best score, time, combo, runs) lives in the same file: user://luxel1/arcade.cfg, debug runs
## user://luxel1/debug_arcade.cfg (as LxSaveService keeps debug slots apart), checks may point `path_override`
## anywhere.
## Save format v2 (ARCADE_VS_SPEC.md 4.5, owned by META): [arcade] unlocked + the bests + runs + version, [meta] gold,
## [ranks] the stall, [ach] achievements, [life] lifetime counts, [opts] the start card's choices. A file without
## `version` is v1 and migrates on load (_migrate): it never touches `unlocked` or the bests. The META code
## (meta/arcade_meta.gd) reads and writes the other sections through value() / put() / flush().

const DIR := "user://luxel1"
const SECTION := "arcade"
const FOUND_KEY := "found" ## set the first time the arcade is opened in game: the title shows ARCADE from then on
const VERSION := 2
const OLD_LIGHT_PER_RUN := 10 # v1 -> v2: the OLD LIGHT gift, gold per night already played
const OLD_LIGHT_MAX := 300
const HOST_PATH := "res://luxel/arcade/arcade_host.gd" ## loaded only when the arcade opens: the title and the
## booth never depend on the arcade's code compiling

static var host: Node = null ## the open arcade (arcade_host.gd), if any
## The way in (ARCWALK): set by the booth just before launch("booth") and read once by the host. "uv": the booth's
## little screen on the real screen (0..1 of the visible rect, Rect2); "snap": the frame it was on (ImageTexture, null
## headless). Empty = no booth screen to dive into (the title, the jam end card): a plain power-on.
static var entry: Dictionary = {}
static var last_from := "" ## where the last night was opened from: "title", "booth" (Bell Isle's booth) or "island"
static var touch_move := Vector2.ZERO ## the touch stick (arcade_touch.gd), -1..1 each way; zero = none
static var path_override := ""
static var backup_overrides := false ## checks: also keep a .bak of a path_override file (off: no litter)
static var _cfg: ConfigFile = null
static var _cfg_path := ""
static var _available := -1 # available() asked once: -1 = not yet


static func path() -> String:
	if path_override != "":
		return path_override
	var debug: bool = Lx.save != null and bool(Lx.save.get("debug_mode"))
	return "%s/%s" % [DIR, "debug_arcade.cfg" if debug else "arcade.cfg"]


## In the Arcade's own viewport, there is no root fill margin or separate menu magnification.
static func screen_rect(ci: CanvasItem) -> Rect2:
	if LxView.look:
		return Rect2(-Vector2(LxView.pad(), LxView.pad_y()), LxView.size())
	return LxView.screen_rect(ci)


static func _load() -> ConfigFile:
	var p := path()
	if _cfg != null and _cfg_path == p:
		return _cfg
	_cfg = ConfigFile.new()
	_cfg_path = p
	var existed := FileAccess.file_exists(p)
	var read_ok := not existed or _cfg.load(p) == OK
	if not read_ok:
		# A file we can't read (cut short by a full disk, or damaged) is never written over: it is kept as .bad, and
		# the last good copy (.bak, written by every save) stands in, so the unlock and the bests survive.
		push_warning("LxArcade: %s unreadable, kept as .bad" % p)
		DirAccess.copy_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path(p + ".bad"))
		_cfg = ConfigFile.new()
		if FileAccess.file_exists(p + ".bak"):
			read_ok = _cfg.load(p + ".bak") == OK
			if not read_ok:
				_cfg = ConfigFile.new()
	if not _cfg.has_section_key(SECTION, "version"):
		_migrate(_cfg)
		if existed and read_ok:
			_save()
	return _cfg


## v1 (no `version`) -> v2. Keeps [arcade] as it is (unlocked, the bests, runs) and adds what v2 needs: the OLD LIGHT
## gift (10 gold a night played, at most 300) and the achievements the old bests already earned. A fresh file only
## gets the version.
static func _migrate(cfg: ConfigFile) -> void:
	cfg.set_value(SECTION, "version", VERSION)
	var runs := int(cfg.get_value(SECTION, "runs", 0))
	if not cfg.has_section_key("meta", "gold"):
		cfg.set_value("meta", "gold", mini(OLD_LIGHT_PER_RUN * runs, OLD_LIGHT_MAX))
		cfg.set_value("meta", "spent", 0)
		cfg.set_value("meta", "gold_earned", 0)
	var best_time := float(cfg.get_value(SECTION, "best_time", 0.0))
	var earned := {"a_survive_5": best_time >= 300.0, "a_survive_10": best_time >= 600.0,
		"a_level_20": int(cfg.get_value(SECTION, "best_level", 0)) >= 20,
		"a_combo_500": int(cfg.get_value(SECTION, "best_combo", 0)) >= 500}
	for id: String in earned:
		if earned[id]:
			cfg.set_value("ach", id, true)


## A value of the save (META's sections: meta, ranks, ach, life, opts).
static func value(section: String, key: String, default: Variant = null) -> Variant:
	var cfg := _load()
	return cfg.get_value(section, key) if cfg.has_section_key(section, key) else default


## Sets a value in memory; flush() writes the file.
static func put(section: String, key: String, v: Variant) -> void:
	_load().set_value(section, key, v)


## The keys of a section (empty if it has none).
static func keys(section: String) -> PackedStringArray:
	var cfg := _load()
	return cfg.get_section_keys(section) if cfg.has_section(section) else PackedStringArray()


## Drops a whole section (the stall's refund).
static func clear(section: String) -> void:
	var cfg := _load()
	if cfg.has_section(section):
		cfg.erase_section(section)


static func flush() -> void:
	_save()


## Writes the file safely: to a .tmp first (a full disk leaves the old file whole), the old file is copied to .bak,
## then the .tmp takes its place.
static func _save() -> void:
	var cfg := _load()
	var p := path()
	var abs_p := ProjectSettings.globalize_path(p)
	DirAccess.make_dir_recursive_absolute(abs_p.get_base_dir())
	if cfg.save(p + ".tmp") != OK:
		DirAccess.remove_absolute(abs_p + ".tmp")
		push_warning("LxArcade: couldn't write %s (disk full?): the old file is kept" % p)
		return
	if (path_override == "" or backup_overrides) and FileAccess.file_exists(p) and ConfigFile.new().load(p) == OK:
		DirAccess.copy_absolute(abs_p, abs_p + ".bak")
	if DirAccess.rename_absolute(abs_p + ".tmp", abs_p) != OK:
		cfg.save(p) # a platform that can't rename over a file
		DirAccess.remove_absolute(abs_p + ".tmp")


## Drops the cached file (checks that switch path_override or delete the file).
static func forget() -> void:
	_cfg = null
	_cfg_path = ""


## A flag older save files may still carry; nothing gates on it any more (the title reads `found`: on_title).
static func unlocked() -> bool:
	return bool(_load().get_value(SECTION, "unlocked", false))


## Sets that flag; true if it wasn't set before.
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


## True if this build can run the arcade: it needs its arena (phones play it with arcade_touch.gd).
static func available() -> bool:
	if _available < 0:
		_available = int(ResourceLoader.exists("res://luxel/arcade/world/arena_ground.png")
			and FileAccess.file_exists("res://luxel/arcade/world/arena.json"))
	return _available == 1


## The OpenGame jam build (feature tag `jam`, or `-- jam` on the command line; LxDemo.jam): the arcade is open from
## the start.
static func jam() -> bool:
	return LxDemo.jam()


## Playable here: the booth's PLAY THE ARCADE (and the jam end card), in every mode from the start.
static func offered() -> bool:
	return available()


## The title's ARCADE: only once the player has found the arcade in the game (opened it from the booth or the end
## card at least once), so a first visit's title is PLAY / OPTIONS and nobody lands in the arcade by a misclick
## (Marwan, 2026-12-17). Its own key `found`: the older `unlocked` flag came from a switch that no longer exists.
static func on_title() -> bool:
	return available() and bool(_load().get_value(SECTION, FOUND_KEY, false))


## Records that the player has opened the arcade (launch calls it); true if it wasn't recorded before.
static func note_found() -> bool:
	if bool(_load().get_value(SECTION, FOUND_KEY, false)):
		return false
	_load().set_value(SECTION, FOUND_KEY, true)
	_save()
	return true


## The way in and out has played once (arcade.cfg `door_seen`): from then on a press skips it.
static func door_seen() -> bool:
	return bool(_load().get_value(SECTION, "door_seen", false))


static func note_door() -> void:
	if door_seen():
		return
	_load().set_value(SECTION, "door_seen", true)
	_save()


## True while the arcade is open over the game.
static func running() -> bool:
	return host != null and is_instance_valid(host)


## Opens the arcade over the game; `from` = "title", "booth" or "island" (where leaving returns to; kept in last_from
## for the night's payout). Deferred, so a caller mid-step (the booth in Wick's interact) finishes first.
static func launch(from: String) -> void:
	if running() or Lx.root == null or not available():
		return
	last_from = from
	if from != "booth":
		entry = {} # only the booth has a screen to dive into
	note_found()
	var script := load(HOST_PATH) as GDScript
	if script == null or not script.can_instantiate():
		push_warning("LxArcade: the arcade failed to load")
		return
	Callable(script, "open").call_deferred(Lx.root, from)
