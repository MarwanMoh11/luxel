class_name LxWsLiftCall
extends LxSwitchEye
## The Valet's Workshop (1:manor_r5): the dumbwaiter's call eye on the north-west landing. A switch eye that answers only once
## the Clockwork Valet is down (`manor_miniboss_done`); before that a bolt that strays past the arena clanks off it, so
## the shortcut can't open (or narrate) mid-fight.


func on_hit(hit: LxHit) -> bool:
	var st: LxGameState = Lx.state
	if st == null or not bool(st.story_flags.get("manor_miniboss_done", false)):
		return false
	return super.on_hit(hit)
