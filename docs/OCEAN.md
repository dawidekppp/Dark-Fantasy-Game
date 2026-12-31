# The ocean

Everything lives in `src/ocean/`. `Ocean` is a child of `World` in expedition lands and rests while the player is far from the water.

| File | Task |
|---|---|
| `sea_floor.gd` | Shape of the sea floor, search for spots of a certain depth |
| `underwater_view.gd`, `shaders/underwater.gdshader` | What changes when the camera goes under; `wave_at()` is the height of the drawn waves |
| `sea_air.gd` | Pockets of air under water (cave) |
| `sea_garden.gd` | Plants, corals, stones and small finds in patches around the player (MultiMesh) |
| `shoals.gd` | Schools of fish, one MultiMesh each |
| `sea_places.gd` | Places on the sea floor. They are ordinary entries of `data.pois`, so chart, journal, loot and saves know them |
| `sea_life.gd`, `data/ocean/life.json` | Which animals live where. Decided by the seed |
| `sea_creature.gd`, `sea_brain.gd` | An animal that swims in three dimensions, and the behaviour by role |
| `ocean.gd` | At most one legend per sea: chance, clues, call, result, save |
| `megalodon.gd` | Roam, pass, stalk, bump, line up, charge, overshoot, leave |
| `kraken.gd`, `tentacle.gd` | Omen, rise, look, fight, leave. An arm is 17 points on a curve, followed by 16 bones |

## Extending

- **A place:** a row in `SeaPlaces.KINDS` and `LOOT`, a branch in `build()`, a line in `src/exploration/place_info.gd`. Bump `ExpeditionGenerator.VERSION`.
- **An animal:** model in `tools/blender/sea_beings.py`, `data/creatures/<id>.tres`, a row in `data/ocean/life.json` with one of the roles.
- **Goods:** a line in `tools/data/sea_items.txt`, then `python3 tools/data/make_items.py`; a model in `tools/blender/sea_items.py`; the icon with `tests/bake_icons.tscn only=<id>`. Things that work by being carried belong in `src/gameplay/gear.gd`.
- **Sounds:** `python3 tools/audio/gen_sea.py assets/audio`.

## The legends

The seed of a place decides whether one lives there, so trying again changes nothing. Chance in per cent for the three depths: coast 0, 3, 6; open deep 4, 9, 14.
Clues: a far call, planks in wrecks and bite marks on bones that name the direction, then silence (no fish), changing weather and a tremor.

- **Megalodon:** cannot follow into water shallower than 7.5 m. It cannot turn during a charge. It leaves at 45 % health and drops a tooth.
- **Kraken:** whoever holds still for eleven seconds is let go and finds a black pearl. An arm leans back before it strikes and lies still for 2.6 seconds after. Three lost arms end the fight.

## Tests and pictures

`godot --headless --fixed-fps 60 res://tests/test_ocean.tscn -- part=dive|sites|life|megalodon|kraken|save|odds|goods|cost [still=1] [kind=deep]`

`tests/capture.tscn` knows `region=coast:3:kraken`, `at=sea:<depth>`, `dive=<metres above the floor>`, `level=<y>`, `boat=<angle>`, `legend=<seconds>`, `shoal=redfin+sprat`.
