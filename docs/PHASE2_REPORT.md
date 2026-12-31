# Hollowmere: Phase 2 final report

Version 0.4.0, 2026-12-30. The complete loop works in the automatic test: gather, survive wolves, carry goods home, brew and cook, sell, upgrade, hire a cook, leave, save and load. **Three things are still unknown: the frame rate on a real graphics card, how it sounds to a person, and whether prices feel right over many hours.** They need Dawid at a real PC.

## 1. Implemented systems

| System | What works |
|---|---|
| World | Streamed terrain with biomes, roads, rivers and sea, weather, day and night, a village with 21 buildings and furnished interiors |
| Exploration | About thirty kinds of places. New in 0.4.0: ruined castle, lost village, lighthouse, old mine, abandoned laboratory, hollow giant tree, monster nest, crystal field, broken aqueduct, boat landing |
| Travel | On foot, swimming, handcart, rowing boats with a hold of 180 litres |
| Map | Explored land, icons by type, own pins, tracked target, rumours, viewpoints that reveal the surroundings |
| Creatures | 13 species with herds, packs, ambush, flight, territory and dens |
| Combat | Sword, dodge, stamina, venom, butchering |
| Village | Residents with daily routines, guards, rumours, six village projects that change the village |
| Shop, cooking, alchemy, production | See sections 4 to 6 |
| Workers | 13 trades with wages, skill, hours and real carrying |
| Trade and tasks | Traders in hamlets and merchant camps, contracts for supply, hunting and surveying, 20 goals in four chapters |
| Interface | One style for pack, cargo, shop, recipe book, cooking, alchemy, production, workers, village, map, journal, contracts, settings and saves |
| Sound | Village murmur, own sounds for handwork, and music for day, village, night and danger |
| Settings | Four graphics levels, automatic render scale, key changes, volume per group |
| Saves | Eight slots with pictures, autosave, backup file, saves from 0.3.0 load |

## 2. Blender models and assets

The project holds 508 models, up from 40 before Phase 2: 161 goods, 137 for the village, 58 for places, 51 plants and rocks, 37 for the shop, 14 creatures, 12 for workplaces, 1 set of people with 40 animations, and 37 others. All are original and built by scripts in `tools/blender`. Phase 2 also added icons, and sounds and music made by `tools/audio`.

## 3. Completed interactions

- Gather, mine, fish, butcher, open chests, pick up and put down, carry heavy things in both arms, pull and load the cart.
- Open doors, sleep, light fires, read formula pages, look out from towers.
- Row, load and leave a boat.
- Stock shelves, set prices, serve customers, open and close the shop.
- Chop, stir, fry, bake, grind, distil, bottle, hammer, saw, scrape, weave, turn the mill, sow, water and harvest.
- Talk, trade, hire, take contracts, pay for village projects.

## 4. Cooking recipes

Twenty: bread dough, pastry, meat stew, mushroom soup, vegetable soup, fish chowder, barley porridge, herbal tea, berry preserves, moonpetal broth, nightbell ragout, grilled fish, roast meat, mushroom eggs, berry venison, ember roast, bread, berry pie, meat pie and honey cake. Quality follows from ingredients, freshness, cuts, timing and care. There are also 13 potions.

## 5. Production chains

Ten workplaces, 31 crafts and 13 crops.

- Grain, flour, bread.
- Logs, planks, furniture and chests.
- Ore, ingots, nails, tools, pots and blades.
- Hides, leather, boots and coats.
- Flax, linen, rope, bandages and clothes.
- Herbs, reagents, potions.

Each can be worked by hand or by hired people who carry the goods on foot.

## 6. Shop mechanics

Shelves show the real goods. Customers have a type, a purse and patience, judge price against quality and demand, queue and pay. Demand falls with each sale and recovers. There are fashions, reputation ranks, orders, deliveries, upgrades, a ledger with statistics, and staff who sell while the player is away.

## 7. Placeholders that remain

- Sounds and music are synthesised, not recorded.
- People and creatures are script-built. They fit the style but are below large-studio quality.
- The pack on the player's back does not change shape when upgraded.
- The name "Hollowmere" is a working title.

## 8. Bugs and limitations

- Colossal creatures (Kraken, Megalodon) and ocean life are left out until they can be done properly. Swarms of fish and insects are missing too.
- Building placement, rent and controller support do not exist.
- Tools do not wear and are not needed for gathering.
- Hired people disappear from view while the player uses their bench.
- Gatherers' trips into the wild are worked out on paper.
- Boats are at landings and hamlets only and cannot be bought.
- The world generator changed. Saves from 0.3.0 keep their goods, shop and staff, but the player wakes in the village.
- Fixed in this version: venom went on hurting the player after death, and the lighthouse and castle stairs could not be climbed.

## 9. Performance observations

Measured without a graphics card, so this is only the cost of the game logic, while other tests ran on the same machine.

| Place | Average per frame | Worst frame |
|---|---|---|
| Village by day | 5.8 ms | 19.2 ms |
| Fishing hamlet | 4.8 ms | 16.0 ms |
| Ruined castle | 3.2 ms | 12.3 ms |
| Crystal field | 2.9 ms | 15.2 ms |
| Hollow giant | 2.9 ms | 11.4 ms |

At 60 pictures a second a frame has 16.7 ms, so the logic leaves room on average and the worst frames may be felt as a short hitch. On Low, a view draws 0.75 to 2.1 million triangles in 675 to 1,446 calls. Models now have simpler versions for distance, and the game lowers its render scale by itself when the graphics card falls behind. That control has not been seen working on a real card.

## 10. Testing instructions

1. Unpack the zip, start `Hollowmere.exe`, choose New world. Windows may warn about an unknown publisher, because the file is not signed.
2. Press F3 in the village and in a forest and note the frame rate and graphics card.
3. Follow the goals in the journal (J). They lead through the whole loop.
4. Try a boat at a landing, the board in the village, the map (M) and a save slot (Esc).
5. Notice sounds that are too loud, prices that feel wrong, and places where you get stuck.

Automatic tests are listed in `README.md`.

## 11. The Godot project

Repository `dawidekppp/dark-fantasy-game`, branch `claude/project-thread-137i09`. Open `project.godot` with Godot 4.7.2. The pull requests go in order: 1, 2, 3, then this one.

## 12. Windows build

`Hollowmere-0.4.0-windows.zip` is in the project's Library under `builds`. It holds one `.exe` with everything inside. In Wine 10, without graphics, it built the world, sold goods, cooked, set up boats, traders and contracts, opened the journal, board and map, walked, saved and read the save: `SMOKE TEST PASSED`. It has not run on real Windows or with graphics switched on.
