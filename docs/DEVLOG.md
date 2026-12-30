# Development log

Newest session first.

## Session 2, 2026-12-30: carrying, shop and cooking (version 0.2.0)

### Where the game stands

This version also contains the new village and landscape. There is now a loop to play: gather in the wild, carry it home, cook it, put it on a shelf, price it, sell it and buy better gear. The village still has no residents of its own, there are no creatures yet, and production, alchemy and workers do not exist.

### Implemented

| Area | What is there |
|---|---|
| Items | 122 items with own model, icon, value, weight, bulk, rarity, quality and spoiling |
| Gathering | Herbs, mushrooms, berries, wood, ore and more by biome, fishing, chests at ruins, camps and cabins |
| Carrying | Pack with litres and kilograms, load slows the player, heavy things in both arms, putting things down in the world, larger packs and a handcart |
| Shop | Walk-in house with sales room, kitchen and back room, shelves and table with visible goods, storeroom, pantry, cold chest, delivery crate, bed, sign to open and close |
| Trade | Prices per product, demand that falls and recovers, a daily fashion, 10 customer types with purse and patience, queue, serving or coin box, reputation in 5 ranks, order board, 9 improvements, daily figures |
| Cooking | Cutting board, bowl, pot, pan and oven worked by hand; fire that needs fuel; stirring, sticking, turning, burning; quality from ingredients, freshness, cuts, timing and care |
| Recipes | 20, of which 12 are known at the start. The rest are found by trying or on recipe pages |
| Windows | Pack, storage, shelf, ledger, order board, recipe book, cooking views, all in one style |
| Saving | Everything above. Version 0.1.0 saves load and get the starting goods |

Models: 122 items and 37 shop and kitchen pieces, all made by `tools/blender/item_models.py` and `shop_models.py`. Eleven new sounds from `tools/audio/gen_shop_audio.py`.

### Tested

| Check | Result |
|---|---|
| `compile_check` | 0 failures |
| `test_play` (older checks) | 0 failures |
| `test_shop` selling | 0 failures. Six customers walked in, chose, queued, paid and left; none crossed furniture or walls |
| `test_shop` cooking | 0 failures. All 20 recipes come out right, cutting board and all four vessels open and close |
| `test_shop` save | 0 failures. Shelves, prices, pot and pack come back, old saves load |
| Screenshots | Shop outside by day and night, sales room, kitchen, most windows |
| Windows `.exe` in Wine 10 | Built a world, sold goods, cooked a stew, walked, saved. Without graphics this time |

### Not tested

- Real Windows, a real graphics card, frame rate.
- Mouse feel of chopping and stirring. The tests call the same functions without a hand on the mouse.
- Fishing, handcart, sleeping and chests have no automated test yet and were not looked at.
- Balance of prices, demand and reputation over many days.
- Sound by ear.

### Placeholders and known problems

- Customers use a simple hooded figure. They switch to the villager models by themselves once those are merged.
- Tools are goods to sell. They do not wear and are not needed for gathering.
- The pack on the player's back does not change shape when upgraded.
- When customers are pressed for money, most of them walk past expensive goods. Stock some cheap things.

### Mistakes found and fixed on the way

- The player got stuck on the porch steps and the door sill and could not walk into the shop. The first tests had placed the player inside. A test now walks in, out and into the kitchen.
- Item icons were white squares, because drawing by hand does not keep a texture loaded.
- Lamp and fire light turned every wall orange. The rooms now get daylight from the windows too.
- Customers walked straight to goods they could never pay for.

### Next

1. Merge the creature and villager work and run all tests again. The new village and landscape are already in.
2. Alchemy, production chains and workers on top of the kitchen and shop code.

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
