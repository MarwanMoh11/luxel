"""Theme registry & public lookup API for Luxel Epic themes."""
from __future__ import annotations

from .base import ThemePainter, ThemeSpec
from .caves import build_cave_painters
from .island_1_2 import SPECS_1_2
from .island_3_4 import SPECS_3_4
from .island_5_6 import SPECS_5_6
from .island_7_8 import SPECS_7_8, build_archive_painters
from .bell_isle import SPECS_BELL_ISLE
from .foundry import SPECS_FOUNDRY
from .gardens import SPECS_GARDENS; SPECS_FOUNDRY = SPECS_FOUNDRY + SPECS_GARDENS  # noqa: E702 (1:manor_gardens, one line)
from .kitchen import SPECS_KITCHEN; SPECS_FOUNDRY = SPECS_FOUNDRY + SPECS_KITCHEN  # noqa: E702 (1:manor_r4, one line)
from .forecourt import SPECS_FORECOURT; SPECS_FOUNDRY = SPECS_FOUNDRY + SPECS_FORECOURT  # noqa: E702 (1:belfry_forecourt, one line)
from .manor_banquet import SPECS_MANOR_BANQUET; SPECS_FOUNDRY = SPECS_FOUNDRY + SPECS_MANOR_BANQUET  # noqa: E702 (1:manor_r2, one line)
from .valet_workshop import SPECS_WORKSHOP; SPECS_FOUNDRY = SPECS_FOUNDRY + SPECS_WORKSHOP  # noqa: E702 (1:manor_r5, one line)
from .verdict import SPECS_VERDICT; SPECS_FOUNDRY = SPECS_FOUNDRY + SPECS_VERDICT  # noqa: E702 (1:manor_r9, one line)
from .manor_r10 import SPECS_MANOR_R10; SPECS_FOUNDRY = SPECS_FOUNDRY + SPECS_MANOR_R10  # noqa: E702 (1:manor_r10a/b, one line)
from .ballroom import SPECS_BALLROOM; SPECS_FOUNDRY = SPECS_FOUNDRY + SPECS_BALLROOM  # noqa: E702 (1:manor_r11, one line)
from .pantry import SPECS_MANOR_PANTRY; SPECS_FOUNDRY = SPECS_FOUNDRY + SPECS_MANOR_PANTRY  # noqa: E702 (1:manor_r3, one line)
from .hollow import SPECS_HOLLOW; SPECS_FOUNDRY = SPECS_FOUNDRY + SPECS_HOLLOW  # noqa: E702 (1:hollow_r1..r5, the finale, one line)

_PAINTERS: dict[str, ThemePainter] = {}
_SPECS: dict[str, ThemeSpec] = {}

ALIASES: dict[str, str] = {
    "ember_express_interior": "ember_express",
    "inverted_palace": "inverted_palace_silver",
    "wick_house_hub": "wick_house",
    # Island 1 bible aliases
    "undercroft_catacomb": "undercroft",
    "manor_parlor": "manor",
    "bell_estate": "manor",
    "bell_forecourt": "undercroft",
    "bell_foundry": "great_toll_shaft",
    "bell_graveyard": "undercroft",
    "bell_town": "wick_house",
    "silent_sanctum": "undercroft",
    "great_toll": "great_toll_shaft",
    "toll_shaft": "great_toll_shaft",
    # Island 2 bible aliases
    "drowned_galleon": "galleon",
    "smugglers_locks": "locks",
    "tidewater_lighthouse": "lighthouse",
    "camp": "locks",
    "caves": "cave_2",
    "superboss": "leviathan_belly",
    # Island 3 bible aliases
    "isl3_underroot": "under_root",
    "underroot": "under_root",
    "isl3_cave": "cave_3",
    "isl3_camp": "under_root",
    "isl3_shift": "briar_court",
    "isl3_spine": "briar_court",
    "isl3_superboss": "briar_court",
    "isl3_trial": "loom",
    "weavers_loom": "loom",
    # Islands 4-8 shorthand aliases
    "hourglass": "hourglass_maze",
    "mausoleum": "rain_mausoleum",
    "party": "garden_party",
    "fall": "freefall",
    "kiln_deep": "forge_deep",
    "palace": "inverted_palace_silver",
    "theatre": "doppel_theatre",
    "stair": "endless_stair",
}


def _init_registry() -> None:
    if _PAINTERS:
        return
    for spec, cls in SPECS_1_2 + SPECS_3_4 + SPECS_5_6 + SPECS_7_8 + SPECS_BELL_ISLE + SPECS_FOUNDRY:
        _SPECS[spec.id] = spec
        _PAINTERS[spec.id] = cls(spec)
    for spec, painter in build_archive_painters():
        _SPECS[spec.id] = spec
        _PAINTERS[spec.id] = painter
    for spec, painter in build_cave_painters():
        _SPECS[spec.id] = spec
        _PAINTERS[spec.id] = painter
    from .calm_floor import wrap_painter as calm_wrap  # D10 CALMFLOOR: calmer floors in fight zones (before footings)
    for painter in _PAINTERS.values():
        calm_wrap(painter)
    from .footings import wrap_painter  # every object stands in its ground (D5_GROUNDED)
    for painter in _PAINTERS.values():
        wrap_painter(painter)


def resolve_theme_id(theme_id: str) -> str:
    _init_registry()
    key = theme_id.strip().lower()
    return ALIASES.get(key, key)


def has_theme(theme_id: str) -> bool:
    _init_registry()
    return resolve_theme_id(theme_id) in _PAINTERS


def get_theme(theme_id: str) -> ThemePainter:
    _init_registry()
    key = resolve_theme_id(theme_id)
    if key not in _PAINTERS:
        known = ", ".join(sorted(_PAINTERS.keys()))
        raise KeyError(f"Unknown theme '{theme_id}'. Available: {known}")
    return _PAINTERS[key]


def get_spec(theme_id: str) -> ThemeSpec:
    _init_registry()
    return _SPECS[resolve_theme_id(theme_id)]


def list_themes() -> list[str]:
    _init_registry()
    return list(_PAINTERS.keys())
