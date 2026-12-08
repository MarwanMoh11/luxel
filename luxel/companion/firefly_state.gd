class_name LxFireflyState
extends RefCounted
## Persistent state and cosmetic wing tints for Pip the Firefly Companion.
## Pip is first met on Island 2 (Tidewater); old saves that already met Pip keep Pip.
## Zero nectar economy, zero gameplay perks, and Starfall Radiance stays dormant.

const SPECIAL_COOLDOWN_BASE: float = 45.0
const SPECIAL_RADIUS_BASE: float = 72.0

const TINT_KEYS: Dictionary = {
	"meadow": {"core": "cream", "glow": "lime", "wing": "ice", "rim": "jade"},
	"dawn": {"core": "cream", "glow": "gold", "wing": "apricot", "rim": "coral"},
	"tide": {"core": "cream", "glow": "sky", "wing": "ice", "rim": "blue"},
	"rose": {"core": "cream", "glow": "rose", "wing": "ice", "rim": "wine"},
	"star": {"core": "cream", "glow": "gold", "wing": "ice", "rim": "sky"},
	"aurora": {"core": "cream", "glow": "ice", "wing": "sky", "rim": "lime"},
	"solar": {"core": "cream", "glow": "gold", "wing": "coral", "rim": "apricot"},
	"thorn": {"core": "cream", "glow": "lime", "wing": "jade", "rim": "wine"},
	"dusk": {"core": "cream", "glow": "mauve", "wing": "stone", "rim": "plum"},
}
const TINT_LABELS: Dictionary = {
	"meadow": "PIP_TINT_MEADOW",
	"dawn": "PIP_TINT_DAWN",
	"tide": "PIP_TINT_TIDE",
	"rose": "PIP_TINT_ROSE",
	"star": "PIP_TINT_STAR",
	"aurora": "PIP_TINT_AURORA",
	"solar": "PIP_TINT_SOLAR",
	"thorn": "PIP_TINT_THORN",
	"dusk": "PIP_TINT_DUSK",
}

## Hidden firefly spots, one per island, in the side caves where the old Pip shrines stood.
## No puzzle, no power: Pip dances there once and its wings take the island's colour.
const SECRET_SPOTS: Dictionary = {
	"1:cave_echo_well": {"island": 1, "pos": Vector2(88.0, 72.0), "tint": "dawn"},
	"2:cave_bell_cistern": {"island": 2, "pos": Vector2(72.0, 248.0), "tint": "tide"},
	"3:cave_amber_well": {"island": 3, "pos": Vector2(248.0, 216.0), "tint": "thorn"},
	"4:cave_heron_roost": {"island": 4, "pos": Vector2(104.0, 200.0), "tint": "rose"},
	"5:cave_gravity_well": {"island": 5, "pos": Vector2(40.0, 216.0), "tint": "star"},
	"6:cave_bellows_trial": {"island": 6, "pos": Vector2(456.0, 56.0), "tint": "solar"},
	"7:cave_glass_crypt": {"island": 7, "pos": Vector2(40.0, 40.0), "tint": "aurora"},
	"8:cave_glass_grotto": {"island": 8, "pos": Vector2(232.0, 56.0), "tint": "dusk"},
}


static func is_joined() -> bool:
	if Lx.state == null:
		return false
	if bool(Lx.state.story_flags.get("firefly_joined", false)):
		return true
	# Preserve Pip on older saves that met Pip before the Island 2 move.
	if int(Lx.state.story_flags.get("pip_nectar", 0)) > 0 or bool(Lx.state.story_flags.get("pip_sent_once", false)):
		return true
	if Lx.state.island_id >= 3 or Lx.state.relit_islands.has(2) or Lx.state.get_highest_island() >= 3:
		return true
	return false


static func mark_joined() -> void:
	if Lx.state != null:
		Lx.state.story_flags["firefly_joined"] = true


static func is_special_unlocked() -> bool:
	# Starfall Radiance stays dormant and unreachable until a future narrative beat.
	return false


# ---- Cosmetic Wing Tints (zero gameplay perks) ----

static func is_secret_found(region_key: String) -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get("pip_secret:" + region_key, false))


## Marks a hidden spot found (once) and wears its tint. Returns true only the first time.
static func mark_secret_found(region_key: String) -> bool:
	if Lx.state == null or not SECRET_SPOTS.has(region_key):
		return false
	Lx.state.story_flags["pip_tint"] = str((SECRET_SPOTS[region_key] as Dictionary)["tint"])
	if is_secret_found(region_key):
		return false
	Lx.state.story_flags["pip_secret:" + region_key] = true
	return true


static func get_secret_count() -> int:
	var n: int = 0
	for k: String in SECRET_SPOTS.keys():
		if is_secret_found(k):
			n += 1
	return n


static func get_unlocked_tints() -> Array[String]:
	var out: Array[String] = ["meadow"]
	for k: String in SECRET_SPOTS.keys():
		var tid: String = str((SECRET_SPOTS[k] as Dictionary)["tint"])
		if is_secret_found(k) and not out.has(tid):
			out.append(tid)
	if Lx.state != null:
		var saved: String = str(Lx.state.story_flags.get("pip_tint", "meadow")).strip_edges().to_lower()
		if TINT_KEYS.has(saved) and not out.has(saved):
			out.append(saved)
	return out


static func get_tint_id() -> String:
	var raw: String = str(Lx.state.story_flags.get("pip_tint", "meadow")).strip_edges().to_lower() if Lx.state != null else "meadow"
	return raw if TINT_KEYS.has(raw) else "meadow"


static func cycle_tint() -> String:
	var unlocked: Array[String] = get_unlocked_tints()
	var idx: int = unlocked.find(get_tint_id())
	var next_id: String = unlocked[(idx + 1) % unlocked.size()] if idx >= 0 else unlocked[0]
	if Lx.state != null:
		Lx.state.story_flags["pip_tint"] = next_id
	return next_id


static func get_tint_colors() -> Dictionary:
	var spec: Dictionary = TINT_KEYS.get(get_tint_id(), TINT_KEYS["meadow"]) as Dictionary
	return {
		"core": LxPalette.color(str(spec["core"]), "cream"),
		"glow": LxPalette.color(str(spec["glow"]), "lime"),
		"wing": LxPalette.color(str(spec["wing"]), "ice"),
		"rim": LxPalette.color(str(spec["rim"]), "jade"),
	}


static func get_tint_label_key(tint_id: String) -> String:
	return str(TINT_LABELS.get(tint_id.strip_edges().to_lower(), "PIP_TINT_MEADOW"))


# ---- Neutral compatibility stubs (no nectar economy, no gameplay perks) ----

static func get_nectar_count() -> int: return 0
static func get_bond_rank() -> int: return 1
static func get_charm_count() -> int: return 0
static func has_charm(_charm_id: String) -> bool: return false
static func get_light_radius() -> float: return 26.0
static func get_send_speed_mult() -> float: return 1.0
static func get_sanctuary_speed_mult() -> float: return 1.0
static func get_sense_range_mult() -> float: return 1.0
static func get_special_cooldown() -> float: return SPECIAL_COOLDOWN_BASE
static func get_special_radius() -> float: return SPECIAL_RADIUS_BASE
