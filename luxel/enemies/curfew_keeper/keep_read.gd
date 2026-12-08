class_name LxKeepRead
extends RefCounted
## D11 KEEPREAD (docs/fullgame/compete/work/D11_KEEPREAD.md; blind round 7 cost #3, K1 #1/#3/#5, K2 #1): the Curfew
## Keeper's reads, drawing only (no timer, hitbox, ward angle, damage or AI number is read or changed here):
##   - guard vs open: a low ice shield wall on the ground at his feet covers exactly the arc his ward blocks
##     (ward_half(), 70 deg each side, 35 in a recovery, none mid-whirl); in a punish window the rest of the ring is the
##     gold "open now" dots, so the open side is where to stand (read_guard.gd);
##   - one shape per attack: rush chevrons, the Bell Slam's cracked core and its wave notches, the Leap Smash reticle,
##     the Whirl's turning blades, the toll's sound arcs (draw_shapes.gd);
##   - the pounce's lock stamp, pin countdown and unlit-lantern snuff (draw_snuff.gd);
##   - the finale's steal: every light drains into him (demo_steal_drain.gd).
## `-- keepread=0` draws the D10 look for A/B captures.

const GuardScript := preload("res://luxel/enemies/curfew_keeper/read_guard.gd")

static var on: bool = true
static var _args_read: bool = false


static func enabled() -> bool:
	if not _args_read:
		_args_read = true
		for a: String in OS.get_cmdline_user_args():
			if a == "keepread=0":
				on = false
	return on


## The guard marks live on a node beside him (not his child): the tell overlay ties every shape a Keeper's own
## canvas pushes to "he is telling" (RIMREAD), and his guard shows while he is not.
static func ensure_guard(k: LxCurfewKeeperBrain) -> void:
	if not enabled() or not k.is_inside_tree():
		return
	if k.has_meta(&"lx_kr_guard") and is_instance_valid(k.get_meta(&"lx_kr_guard")):
		return
	var host: Node = k.get_parent()
	if host == null:
		return
	var n: Node2D = GuardScript.new()
	n.name = "KeeperGuardRead"
	n.set("keeper", k)
	k.set_meta(&"lx_kr_guard", n)
	host.call_deferred("add_child", n)
