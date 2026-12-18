class_name LxFinalePause
extends RefCounted
## FINALE3 ENDING (Marwan: "this last cutscene doesn't pause when you press on the pause menu"). The finale's cutscene
## nodes run with PROCESS_MODE_ALWAYS (they hold through the letterbox and room loads), and the pause menu never pauses
## the tree: it only sets LxMain.flow to PAUSE (or MAP / REST_SHOP). So every finale cutscene asks this before it
## advances its clock: while it is true the scene holds its frame, and resumes from it when the menu closes.


static func on() -> bool:
	if Lx.root == null or not is_instance_valid(Lx.root):
		return false
	var f: Variant = Lx.root.get("flow")
	if f is int and int(f) in [LxMain.Flow.PAUSE, LxMain.Flow.MAP, LxMain.Flow.REST_SHOP]:
		return true
	var tree := Engine.get_main_loop() as SceneTree
	return tree != null and tree.paused
