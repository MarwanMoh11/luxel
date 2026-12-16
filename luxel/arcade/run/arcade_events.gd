extends RefCounted
## The arcade run's event bus (run.events): the one place the four streams of the VS overhaul meet
## (docs/fullgame/arcade/ARCADE_VS_SPEC.md section 6). The run and each stream emit here; anyone listens. Nothing in
## the run waits on a listener, so an unconnected signal costs nothing.
## Hot signals (foe_hit, pickup) take plain arguments, never a Dictionary: they fire hundreds of times a second.
## Positions are world px (the arena's, world/arena.json). `uid` is a target id (arcade_targets.gd): > 0 swarm, < 0 a brain.

## A new night began (after every module's reset). `loadout` = what META handed the run (character, ranks).
signal run_started(seed_val: int, loadout: Dictionary)
## The night is over (the death hold ended, or the dawn): the run's summary() plus whatever the streams added.
signal run_ended(summary: Dictionary)
## A whole minute of run time went by (1 at 1:00 ... 15 at 15:00).
signal minute(m: int)

## A foe took damage and lives, or died of it (`killed`). `weapon` = the weapon id ("" = contact, a bomb...).
signal foe_hit(pos: Vector2, dmg: int, killed: bool, weapon: String)
## A foe died. info: {"id": kind id, "pos", "swarm": bool, "elite": bool, "boss": bool, "xp": float, "weapon"}.
signal foe_killed(info: Dictionary)
## A brain or swarm foe the director marks as elite or boss arrived. info: {"id", "pos", "boss": bool, "name"}.
signal elite_spawned(info: Dictionary)

## Wick lost a heart (`hp` left); `source` = the foe kind, "hazard" or "swarm".
signal wick_hurt(hp: int, source: String)
## Wick got `n` hearts back (`hp` now).
signal wick_healed(hp: int, n: int)
## A dash began at `feet` toward `dir`.
signal dashed(feet: Vector2, dir: Vector2)

## Light (XP) reached the lantern: `v` after growth.
signal xp_gained(v: float)
## The lantern filled: level `level` reached (the pick opens after LEVELUP_DELAY).
signal level_up(level: int)
## A pick of `cards` is on offer / card `id` was taken / the pick was skipped.
signal pick_opened(cards: Array)
signal pick_taken(id: String)

## Wick picked something up: kind = "gem", "coin", "heart", "vacuum", "bomb", "freeze", "chest"; `value` = its xp,
## gold or 1.
signal pickup(kind: String, value: float, pos: Vector2)
## A chest dropped at `pos` (tier 0 plain, 1 elite, 2 boss).
signal chest_dropped(pos: Vector2, tier: int)
## A chest opened with `items` (arcade_build chest.roll() entries); the CHEST flow shows them.
signal chest_opened(items: Array)
## Weapon `weapon_id` became `into`.
signal evolved(weapon_id: String, into: String)

## Run gold changed by `delta` (now `total`).
signal gold_changed(total: int, delta: int)
## A banner for the HUD: `text` large, `sub` small, `colour` a palette name.
signal banner(text: String, sub: String, colour: String)
## Ask for a screen shake of `secs` (the view clamps it; reduced flashes respected by the view).
signal shake(secs: float)

## Relight the night (world/arena_lamps.gd): lamp `i` was lit by Wick / starts to flicker (the dark will take it) /
## went out (`cause` = "dark" or the foe kind that put it out).
signal lamp_lit(i: int)
signal lamp_dooming(i: int)
signal lamp_out(i: int, cause: String)
