# Expeditions

The world beyond the property. Each expedition is its own generated land, loaded behind a transition; the property stays untouched while the player is away.

## The loop

1. The WYRUSZ signpost at home opens `ExpeditionPanel`: eight regions, three depths each, with danger, travel time, known beasts, goods and free cargo space.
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
