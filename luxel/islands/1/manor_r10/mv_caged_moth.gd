class_name LxMvCagedMoth
extends LxMoth
## Lost Moth #7 in the Velvet Vault (1:manor_r10a). The Coral Steward kept it in a lamp-cage hung from the Chandelier's
## chain (drawn by mv_chain.gd). It can't be caught while the cage hangs; when the chain is cut the cage breaks on the
## floor and the moth flutters free at this spot, where the lantern's light catches it like any Lost Moth.
## Props as moth, plus `free_flag` (default chandelier_chain_cut).

var _free_flag: String = "chandelier_chain_cut"


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	_free_flag = str(props.get("free_flag", "chandelier_chain_cut"))
	if not caught and not _is_free():
		active = false
		visible = false


func _is_free() -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(_free_flag, false))


func tick(dt: float) -> void:
	if not caught and not active and _is_free():
		active = true
		visible = true
	super.tick(dt)
