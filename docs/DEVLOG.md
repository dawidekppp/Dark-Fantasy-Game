# Development log

Newest session first.

## Session 2, 2026-12-30: world detail, buildings and atmosphere (version 0.2.0, phase A)

### Where the game stands

The land now has a furnished village, caves, ruins, farms, camps and wrecks, linked by roads and bridges. Every village building can be entered. **There is still nothing to do on this branch except explore.** The shop interior, items, customers and cooking, and the creatures and villagers, are built on two other branches and are not merged here.

### Implemented

| Area | What is there |
|---|---|
| Mountains | Ridge lines, rock layers with cliffs and ledges, talus, passes. Cliff, scree and snow materials follow slope and height |
| Roads | Three gates, roads to the larger places, bridges fitted to both banks |
| Vegetation | 51 new models: 12 trees, bushes, ferns, reeds, flowers, mushrooms, fallen trunks, stumps, roots, boulders. Clusters, clearings and undergrowth per biome. All tree crowns redrawn, distant trees re-rendered |
| Village | 21 enterable buildings, 18 of them with doors (the smithy and two sheds are open): cottages, houses, tavern with kitchen corner and upper floor, smithy, workshop, warehouse, apothecary, barn, granary, chapel, sheds. Market stalls, well, palisade, gatehouses, gardens, graves |
| Interiors | Furniture placed inside the Blender models. Doors open and close with E and make a sound (`door_reach.gd`, which removes itself once the shop branch brings its full interaction system). Fires, candles, lamps, chimney smoke. Rooms are dark and lit by windows and flames |
| Places | 76 per world, 20 kinds: rock, ice and sea caves, temple, hamlet, farmsteads, watchtowers, merchant camps, ruined houses and towers, graveyards, battlefield, swamp huts, giant bones, shipwrecks, shrines, camps |
| Small finds | Animal tracks per biome, and things left beside the roads: broken wagons, cold camps, graves, milestones, broken walls. Sea stacks off the coast |
| Light and weather | Longer dusk, readable nights, dawn mist, northern lights, rain splashes, wet ground, leaves, ash, snow and fireflies in the air, surf on the beaches. No rain indoors |
| Camera and sound | The camera moves in close indoors. Rooms and caves have their own sound |

### Tested

| Check | Result |
|---|---|
| `compile_check` | 0 failures |
| `test_world`, seeds 1, 7 and 42 | 0 failures. Same checks as before, on the new terrain and places |
| `test_places`, seed 7 | 0 failures. Presses E at the front doors of all 18 closed village buildings and walks in, walks into the smithy, climbs three stairs, checks one place of each kind, walks into all three kinds of cave, crosses four bridges |
| `test_play` | 0 failures |
| `bench_walk`: 2 minutes along three roads at sprint speed | Game logic takes 0.5 ms per frame (median), 1.4 ms at worst in 95 % of frames. 9 of 7,200 frames were above 8 ms, the longest 17 ms. Drawing is not included |
| Screenshots | About 50, on a software renderer: every biome, village by day, dusk and night, interiors, most places, one bridge |
| Windows `.exe` | Exported (187 MB, one file). In Wine 10 it built a world, drew it, walked, saved and read the save back: `SMOKE TEST PASSED`, both without and with graphics (software rendering) |

### Not tested

- **Real Windows and a real graphics card**, so the frame rate is still unknown. At Medium the village square needs 2,500 to 3,400 draw calls and about 4 million triangles, shadows included. The temple in the dark forest is the heaviest spot for triangles, 6.2 million (7.8 before the trees were simplified). Open country needs 600 to 1,800 draw calls.
- The smithy's store room door, and the doors in hamlets and farmsteads.
- Interiors in every world: doors were tested in seed 7. The village is the same in all worlds, but the ground around it differs.
- Sound by ear.

### Known problems

- Models are made by script. Tree crowns still look a little clumped up close, and stonework repeats.
- Snow lies in saw-tooth edges on some distant ledges.
- Caves are one tunnel with one chamber. All caves of a kind share one shape.
- Hamlets and farmsteads are uninhabited, and only some of their houses have interiors.
- In thick forest at close range the camera can still end up behind a trunk.

### Replaced

- `house_a` and `house_b`, the plain houses of Milestone 1, are gone. The new buildings take their place.
- The generator is now version 2, so the land differs from 0.1.0. **Old saves still load:** the player wakes in the village with the same health, time, weather and explored map. Discovered places other than the village are forgotten, because the places have moved.

### Mistakes found and fixed on the way

- The doors first had no key on this branch. The test opened them by script and hid that. It now presses E.
- Nearly every front door could not be walked through: a lip of 2 cm at the top of the hidden entrance ramp stopped the player. The same lip blocked stairs and bridges. `test_places` found it.
- Caves first stood like domes on open ground. The terrain now rises around them.
- One cave sat on a plateau that nobody could climb to.
- Grass grew through the floors of caves and houses.
- Places on slopes stood on mounds, dusk was black and two forests were too dark at noon.

### Next

1. Merge the shop and the creature branches, then run all tests on the result.
2. Play it on a real PC and note the frame rate (F3).
3. Phase D: alchemy, production and workers in the buildings that are ready for them.

## Session 1, 2026-12-30: design document and Milestone 1 (version 0.1.0)

### Where the game stands

You can create a world from a seed, walk out of a small village and cross an 8 x 8 km land with ten biomes, day and night, weather, rivers, lakes and a sea. You can save and come back. **There is nothing to do in it yet except explore.** No creatures, combat, loot, shop, crafting or people exist.

### Implemented

| Area | What is there |
|---|---|
| World generator | Seeded 8192 x 8192 m world: 8 land biomes plus coast and ocean, blended by weights; mountains with passes, valleys, erosion, lakes, rivers that run downhill to the sea |
| Boundary | Mountain wall on the west, north and east. Open sea to the south with a current that pushes swimmers back |
| Streaming | Terrain in a quadtree of patches, vegetation in chunks, both built on worker threads and removed again behind the player |
| Vegetation | Trees, bushes, ferns, grass, rocks and dead wood per biome. Flat stand-in pictures replace trees in the distance |
| Water | Sea, lakes, rivers, ice, swimming, diving, breath, currents |
| Player | Walk, run, sprint, jump, slide on steep faces, swim, fall damage, stamina, health, death and return to the village, lantern |
| Camera | Third person with zoom and collision |
| Time and weather | Day/night cycle, moon, stars; clear, cloudy, windy, fog, rain, storm, snow and snowstorm, chosen by biome |
| Places | About 35 per world: starting village with the (empty) shop, broken towers, ruined gates, stone circles, abandoned cabins, camps, shipwrecks |
| Map | Paper map that fills in where you have been |
| Saving | Five slots, autosave every 3 minutes, a backup copy if a save is damaged |
| Menus | Title, new world with seed, load, settings (three quality levels, brightness, render scale and more), pause, loading screen |
| Sound | Wind, birds, night, rain, river, shore, swamp loops and one music piece, all synthesised |

### Tested

| Check | Result |
|---|---|
| `compile_check`: every script, scene and shader loads | 0 failures |
| `test_world`, seeds 1, 7 and 42 | 0 failures. Same seed gives the same world, all 10 biomes exist and can be reached, no river flows uphill, every place can be reached, nobody leaves the map |
| `test_play` (simulated input) | 0 failures. Movement speeds, jump, wall, swimming, diving, sea current, unloading after 5 km of travel, save and restore, damaged save |
| Screenshots of the biomes, village, weather and menus | Looked at one by one, on a software renderer. Underwater was not looked at |
| Windows `.exe` | Exported (150 MB, one file). In Wine 10 it built a world, drew it, walked, saved and read the save back: `SMOKE TEST PASSED`, both without and with graphics (software rendering) |

### Not tested

- **Real Windows and a real graphics card.** The build machine has neither. The `.exe` ran in Wine, a Windows emulator.
- **Frame rate.** Unknown until someone plays it. Forest views at Medium are the heaviest: up to 4.5 million triangles and 1300 draw calls per frame, shadows included. If it is slow, choose Low in Settings, or reduce Render scale.
- **Sound by ear.** The sounds load and play, but nobody has listened to them.
- **A long play session.** The longest automated run is a few minutes.

### Known problems

- The player is a simple figure with procedural animation. It reads as a person but is stiff and not realistic.
- Trees, rocks and buildings are made by script. The mood works, close-up detail does not reach the realism in the brief.
- The village is empty and the shop is only a building. Doors do not open.
- The foot of the boundary wall can be climbed in places. In the three tested worlds the highest foothold was 43 % of the way up. The top cannot be reached.
- No caves. A height map cannot hold overhangs, so they need their own meshes (Milestone 2).
- Godot prints a warning about audio loops still in use when the game closes. It is harmless.
- "Hollowmere" is a working title.

### Mistakes found and fixed on the way

- Rivers first came out as straight parallel lines and there were far too many lakes. The water routing was rewritten.
- The player could die by sliding down the boundary wall. Slide speed is now limited.
- Time passed while the world was loading.
- Forests were nearly black at midday. The daylight fill was raised and a Brightness setting added.
- Branches could cover the whole screen when the camera sat inside a tree. They now dissolve between the camera and the player.
- The wall test once failed on seed 42 (two cells). The rule measured distance to the wall line, which the later wall buttresses had made meaningless. The test now measures how high someone can climb compared with the crest.

### Files

Everything is new. `docs/DESIGN.md` has the folder layout.

### Not finished

From the Milestone 1 list: nothing is missing. From the wider brief: Milestones 2 to 8.

### Next

1. Play version 0.1.0 on a real PC and note frame rate, look and feel. Fix what that shows.
2. Milestone 2: physical loot in the world, picking up and carrying with weight, a backpack and containers, caves and ruins worth searching, night danger.
