extends RefCounted
## The night's wave table, 0:00-15:00 (ARCADE_VS_SPEC.md 2.6), data only; arcade_director.gd drives it.
## ROWS[m] holds for minute m: `min_alive` (the swarm is topped up to it), `every` s / `per_tick` (the steady trickle
## above it), `mix` (swarm kind -> weight), `specials` (jam brain -> most alive; gloam counts packs).
## EVENTS by time: STREAM, RING, SWARM, CROSS (two streams at right angles), ELITE, CARRIER (the magpie with a chest),
## BOSS, VACUUM. Owned by HORDE.

const NIGHT := 900.0 ## s: the dawn
const ACTS: Array[float] = [180.0, 360.0, 540.0, 720.0] ## director.stage rises past each
const SPECIAL_EVERY := 4.0 ## s between tries to bring a special in under its cap
const GLOAM_PACK := Vector2i(3, 5)

const ROWS: Array[Dictionary] = [
	{"min_alive": 10, "every": 1.5, "per_tick": 2, "mix": {"snuff": 40, "mite": 60}, "specials": {}},
	{"min_alive": 20, "every": 1.3, "per_tick": 2, "mix": {"mite": 50, "snuff": 50}, "specials": {"owl": 1},
		"specials_from": 90.0},
	{"min_alive": 35, "every": 1.2, "per_tick": 3, "mix": {"mite": 30, "snuff": 45, "moth": 25}, "specials": {"owl": 1}},
	{"min_alive": 55, "every": 1.1, "per_tick": 3, "mix": {"snuff": 60, "mite": 20, "moth": 20},
		"specials": {"owl": 1, "toad": 1}},
	{"min_alive": 72, "every": 1.0, "per_tick": 4, "mix": {"snuff": 50, "husk": 10, "mite": 20, "moth": 20},
		"specials": {"owl": 2, "toad": 2}},
	{"min_alive": 95, "every": 0.9, "per_tick": 4, "mix": {"snuff": 45, "husk": 15, "mite": 20, "moth": 20},
		"specials": {"owl": 2, "toad": 2, "sporecap": 2}},
	{"min_alive": 125, "every": 0.8, "per_tick": 5, "mix": {"snuff": 40, "husk": 15, "moth": 25, "mite": 20},
		"specials": {"owl": 2, "toad": 2, "sporecap": 2, "gloam": 2}},
	{"min_alive": 165, "every": 0.75, "per_tick": 5,
		"mix": {"snuff": 35, "husk": 15, "moth": 20, "wisp": 15, "mite": 15},
		"specials": {"owl": 2, "toad": 2, "sporecap": 2, "gloam": 2}},
	{"min_alive": 215, "every": 0.7, "per_tick": 6,
		"mix": {"snuff": 30, "husk": 20, "moth": 15, "wisp": 20, "mite": 15},
		"specials": {"owl": 2, "toad": 2, "sporecap": 2, "gloam": 2, "magpie": 1}},
	{"min_alive": 280, "every": 0.6, "per_tick": 6,
		"mix": {"snuff": 30, "husk": 20, "moth": 15, "wisp": 20, "mite": 15},
		"specials": {"owl": 2, "toad": 2, "sporecap": 2, "gloam": 2, "magpie": 1}},
	{"min_alive": 320, "every": 0.55, "per_tick": 7,
		"mix": {"snuff": 25, "husk": 20, "wisp": 20, "cinder": 15, "moth": 10, "mite": 10},
		"specials": {"owl": 2, "toad": 2, "sporecap": 2, "gloam": 2, "magpie": 1}},
	{"min_alive": 360, "every": 0.5, "per_tick": 7,
		"mix": {"snuff": 25, "husk": 20, "wisp": 20, "cinder": 15, "moth": 10, "mite": 10},
		"specials": {"owl": 2, "toad": 2, "sporecap": 2, "gloam": 2, "magpie": 1}},
	{"min_alive": 400, "every": 0.45, "per_tick": 8, "mix": {"snuff": 20, "husk": 25, "wisp": 20, "cinder": 25, "moth": 10},
		"specials": {"owl": 2, "toad": 2, "sporecap": 2, "gloam": 2, "magpie": 1}},
	{"min_alive": 450, "every": 0.4, "per_tick": 8, "mix": {"snuff": 20, "husk": 25, "wisp": 20, "cinder": 25, "moth": 10},
		"specials": {"owl": 2, "toad": 2, "sporecap": 2, "gloam": 2, "magpie": 1}},
	{"min_alive": 500, "every": 0.35, "per_tick": 9, "mix": {"snuff": 20, "husk": 25, "wisp": 20, "cinder": 25, "moth": 10},
		"specials": {"owl": 2, "toad": 2, "sporecap": 2, "gloam": 2, "magpie": 1}},
]

const EVENTS: Array[Dictionary] = [
	{"at": 20.0, "do": "stream", "kind": "mite", "n": 10},
	{"at": 90.0, "do": "ring", "kind": "snuff", "n": 16},
	{"at": 120.0, "do": "stream", "kind": "moth", "n": 12},
	{"at": 150.0, "do": "elite", "kind": "owl"},
	{"at": 180.0, "do": "boss", "kind": "great_toad"},
	{"at": 270.0, "do": "swarm", "kind": "mite", "n": 40},
	{"at": 280.0, "do": "elite", "kind": "sporecap"},
	{"at": 300.0, "do": "vacuum"},
	{"at": 330.0, "do": "ring", "kind": "snuff", "n": 30},
	{"at": 360.0, "do": "boss", "kind": "spore_mother"},
	{"at": 400.0, "do": "elite", "kind": "toad"},
	{"at": 450.0, "do": "cross", "kind": "moth", "n": 16},
	{"at": 480.0, "do": "elite", "kind": "gloam"},
	{"at": 500.0, "do": "carrier", "kind": "magpie"},
	{"at": 510.0, "do": "ring", "kind": "husk", "n": 36},
	{"at": 540.0, "do": "boss", "kind": "parliament"},
	{"at": 600.0, "do": "vacuum"},
	{"at": 630.0, "do": "swarm", "kind": "cinder", "n": 60},
	{"at": 680.0, "do": "elite", "kind": "toad"},
	{"at": 680.0, "do": "elite", "kind": "sporecap"},
	{"at": 690.0, "do": "swarm", "kind": "wisp", "n": 80},
	{"at": 720.0, "do": "boss", "kind": "magpie_king"},
	{"at": 750.0, "do": "ring", "kind": "husk", "n": 24},
	{"at": 750.0, "do": "ring", "kind": "snuff", "n": 40, "radius": 230.0},
	{"at": 810.0, "do": "elite", "kind": "owl"},
	{"at": 810.0, "do": "elite", "kind": "toad"},
	{"at": 810.0, "do": "elite", "kind": "sporecap"},
	{"at": 840.0, "do": "boss", "kind": "gloam_tide"},
]
