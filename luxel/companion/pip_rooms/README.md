# Pip, room by room (Bell Isle demo)

One file per demo room: `<island>_<region>.json` (`1_manor_r4.json` = region `1:manor_r4`). Engine:
`luxel/companion/pip_hints.gd` (steps, conditions, targets), `pip_guide.gd` (showing a step), `pip_life.gd` (the
companion: warnings, openings, cheers, comfort, leading, moments). Check: `tests/luxel/pip_guide_check` (`-- demo
rooms=<region> part=data|play`) and `tests/luxel/pip_life_check` (`-- demo`).

Everything Pip does is wordless: flight, rings, sparks, chirps. Pip never rings, pulls, opens or fights anything.
HARD MODE (Options, per slot): no steps, no `lead`, no help moments (`notice`, `look`); Pip's company stays.

```json
{
  "pace": 1.0,
  "steps": [ ... ],
  "moments": [ ... ]
}
```

## steps: what to do next

Checked in order; the first whose `when` holds and whose `done` doesn't is the current step. Pip glances at it after
8 s x pace without progress, shows it at 16 s x pace, again every 18 s (longer, with a chirp, once plainly stuck). A
death in the room jumps to the first showing.

| field | meaning |
|---|---|
| `id` | unique in the room |
| `when`, `done` | conditions (below) |
| `act` | `go` `ring` `shoot` `hang` `throw` `push` `stand` `wait` `line` `recall` (`flee` is boss-only) |
| `target` | interactable id, `foe:ENEMY_ID`, `exit:EXIT_ID`, `next_exit`, `code:NAME`, or `[x, y]` |
| `from` | where to stand first (the shot or throw works from there) |
| `via` | points the object goes through (`push`, `line`) |
| `cue` | `wait` only: the moment Pip flares (the eye shut, the back open) |
| `pace` | scales this step's patience (rooms default 1) |
| `intro` | `true`: shown once on its own, 1.2 s after the step first comes up. The room's teaching beat: use it for the first time a mechanic appears, not for the room's aha. |
| `lead` | `true`: while this step is current, Pip flies 34 px ahead of Wick along the way to the target (transit, the overworld) |
| `bolt` | `true` (opt-in; a room may leave the lantern hung on purpose): the step needs bolts (a shot, a bell rung by shot). While the lantern lies thrown or hung, Pip first shows calling it back (`recall`: flying from the lantern to Wick). Boss beats can set it too. |
| `latch` | `true`: once done this game, it stays done |
| `for` | check only: the solution object a clue-step points toward |

A room may name a `setback` counter, `"setback": "OBJECT_ID.member"` (e.g. `"mg_relay.whistles"`): when it rises
(caught, shown out), the current step is shown as soon as after a death.

## moments: Pip living in the room

Checked every 0.4 s (`hide` and `fear` every frame) while no hint is being shown; with a foe within 118 px of Wick (a fight, or a dormant Keeper)
only `fear` and `hide` moments fire. A moment fires when `when` holds (with
`edge: true`: only as it turns true, and the first check in a room counts as turning true; `edge: "live"`: only as it
turns true while Wick is in the room), once per session unless `once: false` (then at most every `cooldown` s).

| `do` | what Pip does | help? |
|---|---|---|
| `notice` | flies to `target`, circles it with cream rings and gold motes (a moth, a chest, a clue, a hidden way) | yes |
| `look` | a short glance toward `target` from Wick | yes |
| `dance` | loops round `target` trailing `col` motes (a bell that just rang, a lamp that just lit) | no |
| `perch` | sits on `target` glowing for `hold` s (a lamp, a hook, a bench: cosy) | no |
| `hide` | tucks behind Wick, away from `target` (a lamp butler's sweep) | no |
| `fear` | trembles behind Wick away from `target` (something it dreads) | no |
| `cheer` | spins round Wick with gold motes | no |

Fields: `id`, `do`, `when`, `target`, `near` (only within this many px of Wick), `edge`, `once` (default true),
`cooldown` (default 20), `hold` (seconds at the target), `col` (palette name for `dance`), `fight` (`true`: may fire
with a foe close too, e.g. a cheer when a boss's chain snaps).

Notice what a player could miss; don't notice what the room wants found by looking. Keep moments rare: a room with
more than five is noisy.

## conditions

Joined with `&&` and `||`, `!` negates: `flag:X`, `move:X`, `obj:ISL1_OBJ_*`, `demo`, `clear` (no live foe in the
room), `lantern` (in hand), `has_lantern`, `foe:ENEMY_ID` (alive), `foe:ENEMY_ID.member[=v|>n|<n]` (a live foe's property or method, e.g.
`foe:butler_r8_hall._is_lured`, `foe:butler_r8_hall.state=6`), `it:ID.prop`, `it:ID.prop=val`, `it:ID.prop>n`,
`it:ID.prop<n`, `it:ID.method(arg)`, `near:ID:x:y:r` (the object near a point), `wnear:ID:r` or `wnear:foe:ID:r` (Wick within r px of it), `wx<n` `wx>n` `wy<n` `wy>n`; anything else goes to
`Lx.vars.eval`. No brackets for grouping: `&&` binds tighter than `||`. A method with no argument may be written with or
without brackets (`it:belt_a.is_stopped`, `it:belt_a.is_stopped()`).

## Already automatic (no data needed)

Coral ring and a dart toward any foe near Wick starting its tell; gold ring round a foe near Wick in its recovery or
stagger, and on a lamp butler's back when he turns to a thrown lantern or is frozen by Dusk (never the Curfew Keeper;
a foe with `pip_open()` decides its own opening, the Valet uses `is_key_exposed()`). Only a foe that is doing something
(not on its round, asleep or walking home) counts as a fight that pauses moments and cheers; Pip hugs Wick when he is hurt and on his last heart in a fight; comforts him after a
respawn; cheers a step done, a beacon, a boss, a new move, an ember piece; flies at a lantern thief; glows brighter
while the lantern is out of Wick's hand; rests over his head after 22 s standing still. Bosses answer their own beats
through `pip_hint(wick)` on the brain (`luxel/companion/pip_boss_hints.gd`).
