# Expeditions

The world beyond the property. Each expedition is its own generated land, loaded behind a transition; the property stays untouched while the player is away.

## The loop

1. The WYRUSZ signpost at home opens `ExpeditionPanel`: eleven regions, three depths each, with danger, travel time, known beasts, goods and free cargo space.
2. `ExpeditionRun.depart` takes the fare, moves the clock by the travel time and calls `Session.leave_home(place)`. `place` is `{kind, tier, seed, hours, name}`.
3. `ExpeditionGenerator` builds the land from the seed. The player appears at the camp with the wagon.
4. Gather, fight, open chests. Space is limited: pack, handcart if owned, 120 litres in the wagon.
5. The wagon shows what comes home (`ReturnPanel`). Going home unloads the wagon into the delivery crate.
6. A fall costs half of what is carried. Goods in the wagon, and in a handcart parked at the camp, are safe.

Regions open with the number of safe returns. Depth 2 and 3 open after coming back from the depth before. Every visit to a region leads to a new map; reopening the window does not reroll it.

## Files

| File | Job |
|---|---|
| `data/expeditions/regions.json` | All numbers per region. Add an entry to add a region |
| `src/expedition/regions.gd` | Reads them |
| `src/expedition/expedition_generator.gd` | Ground: growth patches, cliffs, valleys, lake beds, shore, boundary wall; then `Hydrology` for erosion, rivers and lakes |
| `src/expedition/expedition_placer.gd` | Camp, the great place, other places, deposits. A flood fill from the camp guarantees that all of them can be reached on foot |
| `src/expedition/trails.gd` | Paths and bridges |
| `src/expedition/expedition_run.gd` | One stay: camp, wagon, edge of the map, defeat, what comes home |
| `src/expedition/expedition_book.gd` | Trips, open regions, next map. Saved with the player |
| `src/expedition/{expedition,return}_panel.gd` | Windows |
| `src/expedition/expedition_camp.gd` | Models of the camp and the deposits |

Depth raises the size of the map, the number of dangerous animals (`Ecosystem.boldness`), the chance of rare finds and the quality of deposits (`Loot.luck`), and the guards and chests of the great place.

## Checks

- `godot --headless -s tests/region_dump.gd -- <folder> [kind|all] [tier] [seed]` draws the maps and reports missing places.
- `tests/test_expedition.tscn` with `part=trip`, `part=fall`, `part=lands [kind=] [tier=]`, headless with `--fixed-fps 60`.
- `tests/capture.tscn` with `region=swamp:2` takes pictures of an expedition (`at=arrival`, `at=heart`, `toward=heart`).

Changing what the generator produces moves things in a saved expedition: bump `ExpeditionGenerator.VERSION`.

## What makes two trips different (0.7.0)

- `data/expeditions/conditions.json`: `lands` change relief, cliffs, valleys and lakes of a region, `events` change weather, animals, rich spots and finds. `Conditions` picks both from the seed, the expedition window shows them before leaving.
- `Wayside.WILD` lists the scenery spots of each region, `Wayside.build` puts them together from existing models.
- `Loot.wealth_of(danger)` decides how often rare things turn up.
- `HomecomingPanel` reads the report that `ExpeditionRun.go_home` and `on_died` write.
- `tests/check_lands.tscn -- seeds=3` generates many lands without drawing and measures bridges and places.

## Living land (phase 5)

| To change or add | Where |
|---|---|
| A region | `data/expeditions/more_regions.json` (merged with `regions.json`). `"variant": "jungle"` picks a shape of its own in the generator |
| A region's own version of a biome | `data/biomes/variants/<region>_<biome id>.tres`: ground, plants, light, weather, sound. `Biomes.use(kind)` picks it before the land is generated |
| A kind of place | Chance, names, clearing and pad in `wild_places.gd`, the building of it in `wild_layouts.gd` (`_<type>`), chests and finds in `place_loot.json`, notes in `stories.json`, map entry in `place_info.gd`. Large models come from `tools/blender/wilds.py` |
| A place that stays off the map until found | `WildPlaces.SECRET` |
| A live event | `EVENTS` in `happenings.gd` plus its start function. New places it makes go through `_add_place`, which also saves them |
| A strange sky | `EnvironmentController.omen` |
| An item, recipe, potion, craft or building | A file beside the main one, such as `items.lands.json`. `DataFiles.read` merges `x.*.json` into `x.json` |
| What carried equipment does | `Gear.DOES` and `Gear.apply` |
| Plants and finds of one region | `Forage.LANDS` |
| Sound of a biome | Beds in `Ambience`, single sounds with a direction in `Soundscape` (`CALLS`, `PLACES`), both made by `tools/audio/gen_wild_audio.py` |
| A tree | `VegetationLibrary.TREES` and the end of `TREE_IDS`, then `tools/bake_impostors.gd -- only=<id>` |

`tests/test_lands.tscn` checks this: `part=places`, `part=events`, `part=finds`, `part=old slot=71` (a save of an older version). `tests/capture.tscn` can take `new=barrow` to put a place where a rich spot is and `omen=red` for a sky.

## Help for an expedition

`ExpeditionBook.PROVISIONS` lists what can be paid for before leaving. The choice travels in `Session.place` (`provisions`, `hold`, `guided`) and is remembered for the next journey. A new kind needs an entry there and its effect in `expedition_run.gd`. Buildings with the effects `stable` and `maps` add to it, see `wagon_room()`, `haste()` and `depart()`.
