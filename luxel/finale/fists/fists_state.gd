class_name LxFistsState
extends RefCounted
## One Wick's chain kit state (LxFists keeps it on the Wick as meta), plus the short-lived marks the blows leave
## (impact stars, clanks, dust), drawn by LxFistsDraw in world space.

var guard: LxChainParry
var haul_gap := 0.0              # initial separation so short and long hauls share the same poses
var move: int = 0                 # LxFists.Move
var phase: int = 0                # LxFists.Phase
var t: float = 0.0                # time into the phase
var move_t: float = 0.0           # time into the blow
var dir: Vector2 = Vector2.RIGHT  # the blow's line (locked at its start; the heavy's wind-up still turns)
var chain: int = 0                # the last jab of a combo still open
var chain_t: float = 0.0
var buf_light: float = 0.0
var buf_heavy: float = 0.0
var heavy_cool: float = 0.0       # the wrap's cooldown (finale_tray reads it)
var tip_len: float = 0.0          # how far the thrown end has flown (wrap)
var snag: Object = null           # what the wrap caught (a foe or an interactable)
var snag_heavy: bool = false      # a heavy foe: the yank pulls Wick to it instead
var snag_pos: Vector2 = Vector2.ZERO
var last_ang: float = 0.0         # the lash's angle last frame (rays between it and now)
var hand: Vector2 = Vector2.ZERO  # Wick-local hand point last drawn (the chain leaves from it)
var hit_ids: Array[int] = []
var landed: bool = false
var struck_foe: bool = false
var serial: int = 0               # blows started (checks)
var stats: Dictionary = {"parries": 0, "counters": 0, "lash": 0, "lash_c": 0, "wrap": 0, "snag": 0, "yank": 0, "landed": 0, "blocked": 0, "whiff": 0, "kills": 0, "props": 0}
var pose_anim: String = ""
var pose_t: float = 1.0
var pose_len: float = 0.0
## World-space marks: {"k": kind, "p": Vector2, "d": Vector2, "t": age, "life": s, "s": size}
var fx: Array[Dictionary] = []


func clear_move() -> void:
	move = 0
	phase = 0
	t = 0.0
	move_t = 0.0
	hit_ids.clear()
	landed = false
	struck_foe = false
	tip_len = 0.0
	snag = null
	snag_heavy = false


func clear() -> void:
	if is_instance_valid(guard):
		guard.reset()
	clear_move()
	chain = 0
	chain_t = 0.0
	buf_light = 0.0
	buf_heavy = 0.0
	heavy_cool = 0.0
	pose_anim = ""
	pose_t = 0.0
	pose_len = 0.0
	fx.clear()


func add_fx(k: String, p: Vector2, d: Vector2, life: float, size: float = 1.0) -> void:
	if fx.size() > 40:
		fx.remove_at(0)
	fx.append({"k": k, "p": p, "d": d, "t": 0.0, "life": life, "s": size})


func age_fx(dt: float) -> void:
	for i: int in range(fx.size() - 1, -1, -1):
		fx[i]["t"] = float(fx[i]["t"]) + dt
		if float(fx[i]["t"]) >= float(fx[i]["life"]):
			fx.remove_at(i)
