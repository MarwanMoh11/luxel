"""The Hollow under the Bell: writes the five room JSONs (luxel/islands/1/hollow_r<N>.json) next to their maps.

One clear idea a room (FINALE_HOLLOW.md "Room plan"); every piece is placed here so the rooms change in one place.
Run after hollow_maps.py:  python3 tools/finale/hollow_rooms.py
Then repaint:  uv run --no-project --with pillow --with numpy python tools/epic/repaint.py --region 1:hollow_r1 ...
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "luxel" / "islands" / "1"
DESC = "The finale (FINALE_HOLLOW): under the Bell, where the Curfew Keeper keeps the light he steals."


def room(rid: str, size: tuple[int, int], spawn: list[int], exits: list[dict], interactables: list[dict],
         enemies: list[dict], scenery: list[dict], design: dict) -> dict:
    return {
        "id": rid,
        "island_id": 1,
        "name_key": "FIN_HOLLOW_NAME",
        "tile_size": 16,
        "is_dungeon": True,
        "theme": "hollow",
        "music": "",
        "ambience": ["long_night_drone"],
        "spawn": spawn,
        "zones": [{"id": "fin_hollow", "name_key": "FIN_HOLLOW_NAME", "rect": [0, 0, size[0], size[1]], "dark": True}],
        "exits": exits,
        "interactables": interactables,
        "enemies": enemies,
        "decor": [],
        "scenery": scenery,
        "events": [],
        "triggers": [],
        "layers": [],
        "is_2x2_room": True,
        "design": design,
    }


def ex(eid: str, rect: list[int], to: str, to_spawn: list[int]) -> dict:
    spec = {"id": eid, "rect": rect, "to_region": to, "to_spawn": to_spawn}
    lock = {"exit_hr1_east": "seal_hr1_roots", "exit_hr2_north": "seal_hr2_gullet",
            "exit_hr4_east": "seal_hr4_membrane"}.get(eid)
    if lock:
        spec["locked_door_id"] = lock
    return spec


def jar(jid: str, pos: list[int], hang: int = 26, feeds: str = "", big: bool = False) -> dict:
    p: dict = {"hang": hang}
    if feeds:
        p["feeds"] = feeds
    if big:
        p["big"] = True
    return {"id": jid, "kind": "hollow_jar", "pos": pos, "props": p}


def sc(prop: str, pos: list[int], flip: bool = False, layer: str = "sort") -> dict:
    item = {"sheet": "hollow", "prop": prop, "pos": pos, "layer": layer, "flip_x": flip,
            "shadow": False, "phase": (pos[0] * 19 % 100) / 50}
    foot = {"jar_shelf": [-15, -5, 30, 6], "dead_lamp": [-5, -3, 11, 5], "fallen_bell": [-12, -6, 24, 7]}
    if prop in foot:
        item["solid"] = foot[prop]
    return item


def foe(fid: str, kind: str, pos: list[int], purpose: str, **kw) -> dict:
    d = {"id": fid, "kind": kind, "pos": pos, "zone": "fin_hollow", "purpose": purpose}
    d.update(kw)
    return d


def wave(wid: str, trigger: str, drops: list[list], seal: bool = True, flag: str = "", gap: float = 0.5,
         **kw) -> dict:
    """FINALE2 HOLLOW2: a wave of the brood dropping from the roots (luxel/finale/hollow/hollow_wave.gd)."""
    props = {"trigger": trigger, "drops": drops, "seal": seal, "gap": gap}
    if flag:
        props["flag"] = flag
    props.update(kw)
    return {"id": wid, "kind": "hollow_wave", "pos": [8, 8], "props": props}


ROOMS = [
    room("hollow_r1", (352, 208), [104, 106],
         [ex("exit_hr1_east", [336, 96, 16, 48], "hollow_r2", [30, 152])],
         [
             jar("jar_hr1_low", [168, 90], hang=22),
             {"id": "seal_hr1_roots", "kind": "hollow_seal", "pos": [240, 120],
              "props": {"look": "roots", "opens_on": "hits", "hits": 4, "size": [16, 48], "flag": "fin_hollow_r1"}},
             wave("wave_hr1", "cleared", [["brood_wisp", 312, 98]], flag="fin_hollow_r1_wave", after=["wisp_hr1"]),
         ],
         [foe("wisp_hr1", "brood_wisp", [298, 118], "The first of the brood: alone, in the small chamber past the roots, so "
              "the punch is learnt on one thing that lunges and lands open.")],
         [sc("dead_lamp", [56, 76]), sc("root_hang", [138, 40]), sc("bell_shard", [70, 150]),
          sc("jar_broken", [212, 150]), sc("root_hang", [300, 72], True), sc("tar_drip", [180, 52])],
         {"idea": "Where he fell. Dark but for Pip; a low jar of stolen light (punch it: light), then tar roots across "
                  "the way on (punch them apart), and the first of the brood behind them.",
          "kind": "fight", "beat": "ki", "teaches": "Fists: a punch frees light, breaks roots, and hurts the brood.",
          "decisions": 2, "expert_s": 25}),
    room("hollow_r2", (384, 224), [30, 152],
         [ex("exit_hr2_west", [0, 128, 16, 48], "hollow_r1", [318, 120]),
          ex("exit_hr2_north", [176, 0, 48, 16], "hollow_r3", [216, 176])],
         [
             jar("jar_hr2_west", [104, 124]),
             jar("jar_hr2_east", [286, 148]),
             jar("jar_hr2_gullet", [200, 74], hang=30, feeds="seal_hr2_gullet", big=True),
             {"id": "seal_hr2_gullet", "kind": "hollow_seal", "pos": [200, 44],
              "props": {"look": "gullet", "opens_on": "light", "size": [48, 32], "flag": "fin_hollow_r2"}},
             wave("wave_hr2", "flag", [["brood_husk", 200, 100], ["brood_wisp", 140, 122], ["brood_wisp", 262, 126]],
                  flag="fin_hollow_r2_wave", flag_on="fin_hollow_r2"),
         ],
         [foe("wisp_hr2_a", "brood_wisp", [124, 164], "Waits in the dark under the west jar: the jar's light shows it."),
          foe("wisp_hr2_b", "brood_wisp", [300, 108], "Waits by the east jar; with the first, the two take turns.")],
         [sc("jar_shelf", [56, 84]), sc("jar_shelf", [330, 92], True), sc("root_hang", [150, 60]),
          sc("root_hang", [252, 58], True), sc("dead_lamp", [40, 186]), sc("bell_shard", [344, 180]),
          sc("jar_broken", [160, 196]), sc("tar_drip", [96, 66])],
         {"idea": "The larder. Jars of his stolen light hang in the dark; the way on is a gullet of tar that opens only "
                  "when it tastes light. One jar hangs over its lip.",
          "kind": "puzzle", "beat": "sho", "teaches": "Light opens the Hollow's mouths.", "decisions": 3, "expert_s": 35}),
    room("hollow_r3", (448, 208), [216, 176],
         [ex("exit_hr3_south", [192, 192, 48, 16], "hollow_r2", [200, 84]),
          ex("exit_hr3_east", [432, 80, 16, 48], "hollow_r4", [30, 136])],
         [
             {"id": "eye_hr3", "kind": "hollow_eye", "pos": [224, 42], "props": {"span": [96, 352], "watch": "husk_hr3"}},
             jar("jar_hr3", [120, 98]),
             wave("wave_hr3", "enter", [["brood_wisp", 168, 140], ["brood_wisp", 288, 86]], flag="fin_hollow_r3_wave",
                  zone=[176, 64, 96, 112]),
             wave("wave_hr3_eye", "eye", [["brood_wisp"], ["brood_wisp"]], seal=False, eye="eye_hr3", calls=2),
         ],
         [foe("husk_hr3", "brood_husk", [352, 104], "Holds the bell causeway before the east door with the bell it "
              "carries for a shield: jabs glance off; the heavy blow, or a way round, opens it.")],
         [sc("bell_shard", [80, 140]), sc("dead_lamp", [380, 150]), sc("root_hang", [376, 56]),
          sc("tar_drip", [144, 54]), sc("jar_broken", [272, 166]), sc("bell_shard", [404, 150], True)],
         {"idea": "His eye. Across the far wall it slides after you; on the causeway one of the brood carries a bell "
                  "for a shield.", "kind": "fight", "beat": "ten",
          "teaches": "The heavy blow breaks a guard.", "decisions": 2, "expert_s": 30}),
    room("hollow_r4", (384, 240), [30, 136],
         [ex("exit_hr4_west", [0, 112, 16, 48], "hollow_r3", [414, 104]),
          ex("exit_hr4_east", [368, 96, 16, 48], "hollow_r5", [30, 248])],
         [
             {"id": "bell_hr4", "kind": "hollow_bell", "pos": [282, 92],
              "props": {"membrane": "seal_hr4_membrane", "drop": [[230, 110], [176, 164], [256, 168]],
                        "drop_kinds": ["brood_wisp", "brood_husk", "brood_wisp"]}},
             {"id": "seal_hr4_membrane", "kind": "hollow_seal", "pos": [360, 120],
              "props": {"look": "membrane", "opens_on": "ring", "rings": 2, "size": [16, 48], "flag": "fin_hollow_r4"}},
             jar("jar_hr4", [96, 170]),
             wave("wave_hr4", "cleared", [["brood_maw", 200, 152], ["brood_wisp", 120, 112]], flag="fin_hollow_r4_wave",
                  after=["bell_hr4_drop_0", "bell_hr4_drop_1", "bell_hr4_drop_2"], gap=0.8),
         ],
         [],
         [sc("fallen_bell", [144, 72]), sc("fallen_bell", [116, 114], True), sc("bell_shard", [212, 196]),
          sc("dead_lamp", [312, 190]), sc("root_hang", [200, 44]), sc("tar_drip", [70, 64])],
         {"idea": "The dead bells he swallowed. One belfry bell still rings, wired by inlaid resonance channels to the "
                  "bell-sealed east gate; its toll cracks the gate and shakes open the three sleeping brood pods.",
          "kind": "fight", "beat": "ketsu",
          "teaches": "Ring the belfry bell to shatter the linked gate; the toll wakes the brood pods.",
          "decisions": 3, "expert_s": 40}),
    room("hollow_r5", (480, 320), [30, 248],
         [ex("exit_hr5_west", [0, 224, 16, 48], "hollow_r4", [338, 120])],
         [
             {"id": "lantern_hr5", "kind": "hollow_lantern", "pos": [240, 240], "props": {"guard": "brood"}},
             {"id": "sky_climb", "kind": "hollow_mark", "pos": [240, 180], "props": {}},
             wave("wave_hr5", "cleared", [["brood_husk", 240, 280], ["brood_wisp", 170, 252], ["brood_wisp", 310, 252],
                                          ["brood_wisp", 240, 142]],
                  flag="fin_hollow_r5", after=["maw_hr5", "wisp_hr5_a", "wisp_hr5_b"], gap=0.55),
         ],
         [foe("maw_hr5", "brood_maw", [240, 186], "The last test: it lies over the light he spat up, between the door "
              "and the lantern."),
          foe("wisp_hr5_a", "brood_wisp", [150, 212], "Keeps the west of the hoard: the Maw's turns and its alternate."),
          foe("wisp_hr5_b", "brood_wisp", [330, 216], "Keeps the east of the hoard; when these three fall, the hoard "
              "itself sends the rest down (wave_hr5) and the way out seals.")],
         [sc("jar_shelf", [44, 120]), sc("jar_shelf", [436, 130], True), sc("dead_lamp", [60, 200]),
          sc("dead_lamp", [420, 214], True), sc("root_hang", [120, 44]), sc("root_hang", [360, 44], True),
          sc("fallen_bell", [436, 260], True), sc("bell_shard", [56, 290]), sc("tar_drip", [180, 48]),
          sc("tar_drip", [300, 50])],
         {"idea": "The gullet: his hoard, and the lantern where it fell out of him, faintly lit. The last of the brood "
                  "lies over it. Take the light back.", "kind": "fight", "beat": "ketsu",
          "teaches": "The pickup: the light comes back to Wick's hand.", "decisions": 2, "expert_s": 30,
          "sky": {"climb": [240, 180], "floor": [80, 96, 320, 192]}}),
]


def main() -> None:
    for r in ROOMS:
        r["design"]["desc"] = DESC
        (OUT / f"{r['id']}.json").write_text(json.dumps(r, indent=2) + "\n")
        print("wrote", r["id"])


if __name__ == "__main__":
    main()
