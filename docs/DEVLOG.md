# Development log

Newest session first.

## Session 9, 2026-12-31: phase 5 in one version (0.8.0)

Lands, giants and ocean come together here. This branch contains pull requests 7 to 10.

### Changed in the merge

- **One rule for blades and shields:** `Arms` with `data/items/arms.json`. The best blade, shield and coat in the pack count once. The star blade, leviathan blade and ironwood shield moved there from `Gear`, which keeps boots, lanterns, compass and diving things.
- Giants plan their rounds clear of scenery (`WorldData.scenery`) and bridges. Places that live events add keep 45 m away from a round.
- A sword reaches a giant's leg from a boat or while swimming, and a sea animal from the shore.
- **Help for an expedition** (`ExpeditionBook.PROVISIONS`): guide, second wagon, tracker, healer. The price grows with the square of the danger.
- **Large buildings** (`data/home/buildings.grand.json`): coaching stable, travellers' gatehouse, windmill, founder in stone, high lantern. The first two have levels that carry more, shorten the way and mark hidden places.
- Lamp oil from whale oil gives 4 instead of 3, it lost money before.

### Tested

| Check | Result |
|---|---|
| `test_phase5 part=together`: coast with Fenstrider and kraken, coast with Cragback and megalodon | 0 failures: live events, a blow on the giant, diving, saving, loading, home, selling |
| `test_phase5 part=rounds`: all six giants in seven regions | all reach every stop. One early run on a busy machine hit its time limit without a result; four later runs of the same land passed |
| `test_newgoods`: every dish, potion and workplace craft made with the real pots, furnace and hands | 0 failures |
| Saves written by 0.7.0, at home and on the coast | money, goods and buildings kept, travel and return work |
| All tests of giants, ocean and lands, and of shop, home, works, loop, explore, play and expeditions | 0 failures in the last run. Tests that had become outdated were corrected: places of the giants' tests, waves, sea goods as a source |
| `sim_economy`, 60 days, two seeds | 5,200 to 8,300 coins left on day 60 with goals still open. Without the new things to buy it was 15,000 to 44,000 |

### Open

- Never played by a person. Frame rate on a real graphics card and the sounds by ear are unknown.
- The simulated shopkeeper brings home far more than the shop can sell: goods worth about 90,000 coins lie in store on day 60.
- The body of the player does not move at work stations or at the oars.

## Session 8, 2026-12-31: the ocean and its legends

How it is built: [OCEAN.md](OCEAN.md).

### Implemented

| Area | What is there |
|---|---|
| Swimming | Dive and rise, breath, cold, drowning; boats and swimmers ride the waves; the sword thrusts under water and from a boat |
| Under water | Own view with shafts of light, light patterns on the floor, haze, bubbles and light that fades with depth |
| Sea floor | Kelp forests, seagrass, corals, reefs, spires; eight kinds of places (sunken ship, drowned ruin, cave with air, pearl bed, ore, rock gate, hot vents, whale skeleton) |
| Life | Four kinds of shoals, jellies, seal, shark, ray, eel, whale, each with its own behaviour |
| Megalodon, kraken | One legend in 3 to 14 of 100 deeper sea expeditions. Clues first, then an encounter with a way out |
| Goods | 41: ingredients, 5 dishes, 3 brews, gear for divers, jewellery, trophies, artifacts, and a harbour beacon to build |
| Region | "The Open Deep", opens after six safe returns |
| Sound | Two beds for under water, voices for seven animals |

### Tested

| Check | Result |
|---|---|
| `test_ocean`, parts dive, sites, life, megalodon, kraken, save, odds, goods, cost | 0 failures in the last run of each |
| `test_ocean part=old`: an expedition saved by the code of 0.7.0 | opens, gets its sea, and the way home works |
| `test_expedition part=trip` at the coast and in the open deep | 0 failures |
| Game logic per frame, without drawing | 0.8 to 1.2 ms at sea, 0.8 ms on land |

### Not done, not tested

- Nobody has played it. Difficulty, the length of a breath and prices are guesses.
- Frame rate on a real graphics card, the sounds by ear, a Windows build with the sea.
- The body of the kraken is seen only by a diver. Its arms bend by code, they do not collide with each other.
- Cooking and brewing the new recipes by hand was not tried in a test; the tables were checked.
- The rower does not pull the oars with a body animation.

## Session 8, 2026-12-31: the living expedition lands (phase 5, land part)

Runs next to the giant creatures and the ocean, which are built on their own branches. The version number is raised when the three come together.

### Implemented

| Area | What is there |
|---|---|
| Terrain | Larger maps, mountain ranges, gorges, a high natural boundary, coastlines, islands, a sea floor with shelf and deep |
| Regions | Three new ones: open downs with burial mounds, a jungle, high peaks. Eleven in all |
| Biomes | Own ground, plants, light, weather and sound for the new regions; drizzle, mist and dust storms; kapok, jungle tree, palm, tree fern, bigleaf |
| Places | 16 new kinds: cavern with side halls, barrow, step temple, cloister, old fort, broken bridge, lost expedition, sunken ruin, overgrown shrine, hidden glen, steam vents, hidden caches, and the rare moonwell, crater, motherlode and glowing meadow. The hidden ones stay off the map until found |
| Stories | 57 notes. Some teach a recipe or formula, some mark a hidden place |
| Live events | Migrating herd, guiding lights, white hart, falling star, tremor, aurora, red moon, ember rain, stillness. Star and tremor leave a new place that is saved |
| Finds | 34 new items. Raw finds go into 5 dishes, 3 potions, 10 crafts and 3 buildings; six pieces of equipment change blows, protection, light, walking, the compass or what an animal yields |
| Sound | 8 beds and 15 sounds with a direction; river and shore sound from where they are, echo underground |

### Tested

| Check | Result |
|---|---|
| `test_expedition` trip, fall, loop, lands (jungle, plains, peaks, coast, swamp, mountain, wasteland) | 0 failures |
| `test_lands` places, finds, walk (into the cavern and barrow, up the temple stair) | 0 failures |
| `test_lands part=events` in jungle, dark forest, swamp (two maps), wasteland, coast, peaks, frozen north, downs | 0 failures; the lights and the hart are followed to their goal |
| `test_lands part=old`: two saves written by the code of 0.7.0, one at home and one out in a land | pack, wagon, buildings and stores are what they were; a trip to a new region and back works. The one out in a land wakes at the camp, because the land has a new shape |
| `test_lands part=gear`: moonwell at home, obsidian knife | both do what their text says |
| Older systems: `test_shop`, `test_home` (5 parts), `test_works` (4 parts), `test_loop4` (6 parts), `test_beings` wild, fight and save, `test_explore` (4 parts), `test_play` | 0 failures; every craft can be reached and earns money |
| `check_lands`, one land of every region | 1 of 64 bridges has a bank that is too low (ancient forest) |
| `bench_frame`, game logic only | 1.0 to 1.4 ms a frame. The deepest dark wood went from 0.7 to 1.4 ms, with 22 animals near the player instead of 4. New regions load in 8 to 9 s here; the ancient forest of 0.7.0 took 9 s |

### Bugs found and fixed

- Castles and lost villages had become rare: the rougher ground had no room for them at the far end, and the land took something small instead. In 18 dark forests a castle now stands in 6 and a village in 6 (before the fix 1 and 2, in 0.7.0 3 and 7).
- The guiding lights almost never came, because the nearest hidden place is often 1 to 3 km away. Lights and hart now lead at most 700 m, to a new hidden place where none is near.
- In a swamp the lights and the hart found no spot for their goal: the search wanted a known place nearby and ground above 1.5 m. It now also looks across open ground that can be walked.
- Trail boots sold for one coin less than their materials cost; star blade and star lantern earned far more than any other craft.
- The stair of the step temple stopped the player at every terrace.
- Cavern walls were as bright as the open sky from medium quality up.

### For the merge with the giants

- `Arms` there takes the best blade and cover in the pack, `Gear` here multiplies on top. Move `star_blade` (strike 1.75) and `ironwood_shield` (cover 0.75, held) into `arms.json`, then drop `edge` and the shield line in `tonics.gd`.

### Not tested

- Frame rate on a real graphics card, sound by ear, a Windows build of this branch.
- Prices of the new finds over a long game (`sim_economy` was not run again).

## 0.8.0-giants, giant land creatures (2026-12-31)

Six giants, the Thornhide, insect swarms, size categories, warning signs, 20 new goods and gear that counts in a fight. See `docs/GIANTS.md`.
Built on 0.7.0, to be merged with the new expedition lands and the ocean. Untested: a real graphics card, sound by ear, balance over many expeditions, play by a person.

## Session 7, 2026-12-31: the complete gameplay loop (version 0.7.0)

### Implemented

| Area | What is there |
|---|---|
| Inventory | Drag and drop between pack, stores, shelves and the ground; category filters, search, split, sort, put away. Small chest, ingredient cabinet, pantry and cold chest with rules for what goes in |
| Shop | Price advice from the real customers, refill from the stores, glass showcase, sales history, customer page, regulars who return |
| Customers | Seven personalities on top of ten trades (`data/shop/tempers.json`), wishes that were not met are written down |
| Cooking | Preparation table, fire grate, iron stove, strength of the fire counts, tasting for clues, 9 new recipes |
| Crafting | Workbench in the shop and 19 new crafts; every recipe can be reached (test) |
| Property | Three levels for stores and homes with visible additions |
| Economy | `tests/sim_economy` plays 60 days over the real shelves and customers. Loot, reputation, demand and prices tuned with it |
| Expeditions | Five shapes of land, seven conditions, 16 kinds of scenery spots, stands of trees and carpets of undergrowth, traders in more regions, homecoming window |
| Creatures | Red fox, barrow rat, gloomspinner (venom) |

### Tested

| Check | Result |
|---|---|
| `test_loop4`, `test_shop`, `test_home`, `test_works`, `test_beings`, `test_places`, `test_explore`, `test_play`, `test_expedition`, `test_world` (seed 1), all parts except `test_beings part=town` | 0 failures in the last run of each |
| `test_oldsave`: a save written by the code of 0.6.0 | opens, plays, saves and opens again |
| `sim_economy`, 3 seeds, 60 days | house on day 10 to 12, upper floor on day 18 to 26, highest rank on day 36, day 44 or not at all |
| `check_lands`, two lands of every region | 2 of 96 bridges have one bank that is too low |
| `bench_frame` | game logic 1.1 ms a frame at home with five customers, 0.5 ms in the deepest forest |
| Windows `.exe` | Wine 10 without graphics: `SMOKE TEST PASSED` |

### Bugs found and fixed

- Slanted bridges were stretched along the wrong axis and stood beside their crossing (also in 0.6.0). They now span the middle of the river.
- Carriers stood idle without a reason when the storeroom was full. They say so now.

### Not tested

- Frame rate on a real graphics card, mouse feel, sound by ear, a whole game played by a person.

### Known problems

- After about day 25 money has little left to buy. The simulation ends with 40,000 to 58,000 unspent coins on day 60.
- About 2 of 100 bridges end on a low bank.
- Cooking and chopping have no body animation. Only the shop can have extra rooms.

### Next

1. Late game: goals that cost real money, such as staff houses, a second shop floor for guests, rare commissions.
2. Rooms and furniture for the other buildings, body animations at the stations.

## Session 6, 2026-12-30: your own shop floor and rooms (version 0.6.0)

### Implemented

| Area | What is there |
|---|---|
| Furniture | 21 kinds. Pick up, turn by quarters, set down, buy, put away. Counter, shelves, stores and bed can all move. Goods stay on a shelf that moves |
| Rules | Doors stay free, and nobody can be cut off from the counter, a shelf or a store. The planning view says what is wrong |
| Rooms | A back room (hut and house) and a side room (house), 5 x 4 m, raised like other buildings. They stay when the shop grows |
| People | Customers walk, look and queue around the player's layout, also in the added rooms. Storekeepers and cashiers follow the furniture |
| Saving | Layout, rooms and furniture that waits to be set up. Older saves get the standard layout and keep shelves they had bought |

### Tested

| Check | Result |
|---|---|
| `test_home` land, build, inside, people, save | 0 failures |
| `test_expedition` trip, loop (gather, cook, sell on a moved shelf, build a room, save, leave again) | 0 failures |
| `test_shop`, `test_works` rules, hands, staff, save | 0 failures |
| `test_beings` town, wild, fight, save; `test_places` home, lands; `test_explore` boat, trade, contracts, places; `test_play` land, water | 0 failures |
| Windows `.exe` | In Wine 10 without graphics: world, sale, cooking, sawmill raised, shelf moved, back room opened, walk, save: `SMOKE TEST PASSED` |

### Not tested

- Frame rate on a real card, mouse feel of both planning views, sound by ear.
- Balance between hut and house over hours of play.

### Known problems

- Rooms can be added to the shop only, one at the back and one at the left. Other buildings have a fixed size.
- Furniture turns by quarters, and only inside the shop. Workers' houses cannot be furnished.
- Hamlets are rare on the coast: 2 of 12 maps checked had one.

### Next

1. Play the first hours for balance.
2. Rooms for other buildings, and furniture in the houses.

## Session 5, 2026-12-30: the isolated property (version 0.5.0)

### Where the game stands

The village is gone from the start of the game. The player owns a hut on empty land in a closed valley and builds everything else. Expeditions (PR 5) are joined in. The village's models, people, navigation and workplaces are reused.

### Implemented

| Area | What is there |
|---|---|
| Land | Closed valley with road, brook, pond and woods; two land purchases |
| Shop | Hut, house, house with an upper floor. Goods stay when it grows |
| Building | 40 kinds: place, turn, move, tear down for half the price, raise by hand or through a hired builder |
| Timber | Every tree around the land can be felled |
| Kitchen | Pot and board at the campfire, then a cookhouse with pan, oven and bowl |
| People | Travellers who pass, look, ask or buy; applicants once there is a bed; workers at the workplaces that were built |
| Tasks | Five goal chapters and a notice board written for the property |
| Saving | Home, carried goods and expedition apart. Saves up to 0.4.0 keep money, goods and upgrades |

### Tested

| Check | Result |
|---|---|
| `test_home` land, build, people, save | 0 failures |
| `test_expedition`, `test_shop` selling, cooking, save, `test_works` rules, hands, staff, save | 0 failures |
| Windows `.exe` | In Wine 10 without graphics: world, sale, cooking, one sawmill raised, walk, save: `SMOKE TEST PASSED` |
| Screenshots | Start, planning, building site, grown property, upper floor, on a software renderer |

### Not tested

- Frame rate on a real card, mouse feel of the planning view, sound by ear.
- Balance: how long it takes from hut to house has not been played through.
- `test_places` still walks the old village and was not adapted. `test_loop` and the village parts of `test_explore` were removed, `test_beings` part=town is out of date.

### Known problems

- Placed buildings stand on level ground only, and rooms cannot be added to a building one by one. The shop grows in three fixed sizes.
- Workers' houses have beds, but no furniture you can arrange yourself.

### Next

1. Play the first hours for balance.
2. Furniture and shelves placed freely inside the shop.

## Session 4, 2026-12-30: exploration, interface, sound and the whole loop (version 0.4.0, phases E and F)

### Where the game stands

Phase 2 is complete except for what only a person at a real PC can judge. [PHASE2_REPORT.md](PHASE2_REPORT.md) covers all of it.

### Implemented

| Area | What is there |
|---|---|
| Places | Ten new kinds, from the ruined castle to boat landings, with loot, dens and lookouts |
| Travel and map | Rowing boats with a hold, map icons, pins, tracking, rumours, compass marks |
| Tasks | Contracts, six village projects, 20 goals, journal |
| Trade | People and traders in hamlets and merchant camps |
| Interface | Same style everywhere, eight save slots with pictures, settings with key changes and four graphics levels. The orders window became a tab of the board |
| Sound | Four pieces of music, village murmur, own sounds for handwork, boat and buttons |
| Performance | Simpler distant models, automatic render scale |

### Tested

| Check | Result |
|---|---|
| `test_explore`, `test_loop`, `test_world` (seeds 1 and 7), `test_places`, `test_works`, `test_shop`, `test_beings`, `test_play`, `compile_check` | 0 failures |
| Screenshots | New places, map, journal, board, pack, trade, menus, settings and save slots, on a software renderer |
| Windows `.exe` | Exported. In Wine 10, without graphics, it built the world, sold, cooked, set up boats, traders and contracts, opened the journal, board and map, walked, saved and read the save: `SMOKE TEST PASSED` |

### Mistakes found and fixed on the way

- Venom went on hurting the player after death.
- The stairs of the lighthouse and the castle could not be climbed. The test now walks up both.
- The board could offer four contracts of the same kind.

### Not tested

- Frame rate, automatic render scale and the first graphics guess on a real card.
- Sound by ear, a real mouse, balance over many hours.

### Next

1. Dawid plays 0.4.0 and reports F3 numbers, sound and balance.
2. Large creatures and ocean life, building placement, better animation.

## Session 3, 2026-12-30: alchemy, production and hired workers (version 0.3.0, phase D)

### Where the game stands

The shop can grow into a business. The player leases workplaces in the village, works at the benches by hand, brews potions, then hires villagers who take over: they cut, forge, cook, farm, carry and sell. Everything runs through the shop's storeroom.

### Implemented

| Area | What is there |
|---|---|
| Alchemy | A bench in the alchemist's tower with mortar, flask, burner and bottles. 44 reagents, 13 potions, discovery by trying or from formula pages, a journal. Potions heal, warm, harden the skin, cure venom and more. The fenmaw's bite is venomous |
| Workplaces | Kitchen, field, hand mill, sawmill, tannery, weaver, carpenter's workshop, smithy, alchemist's tower, greenhouse. Lease, orders, input and output racks with visible goods, fuel, upkeep, crew, three levels |
| Chains | For example grain, flour, bread; log, planks, furniture; ore, ingot, nails and tools; hide, leather, boots; flax, linen, clothes; herbs, potions. 31 crafts, 13 crops |
| Handwork | Hammering glowing iron, sawing, scraping hides, weaving, turning the mill. Quality follows from the hands |
| Workers | 13 trades. Wage, skill, diligence, hours. They walk to work, carry goods on foot, learn, and leave when unpaid. Hire them by talking (R) |
| Windows | Orders for each workplace, Works and Staff pages in the ledger, hiring talk, alchemy journal |
| Models | Sawmill, greenhouse, tannery, garden beds, crops, tools, alchemy gear, 38 goods with icons, made in Blender |
| Saves | Workplaces, orders, beds, staff, loads under way, flask, journal, potion effects. Saves from before this version load |

### Tested

| Check | Result |
|---|---|
| `test_works`: rules, hands, staff, save | 0 failures. Includes several days with a full staff: logs become planks and stools, ore becomes tools, grain is sown and harvested, goods reach the shelves, wages are paid. Carriers are watched moving goods on foot |
| `test_shop`, `test_beings`, `test_places`, `test_play`, `compile_check` | 0 failures. One world seed |
| Screenshots | Every workplace, bench and new window looked at, on a software renderer |
| Windows `.exe` | Exported. In Wine 10, without graphics, it built the world, sold goods, cooked, walked, saved and read the save: `SMOKE TEST PASSED` |

### Not tested

- Real Windows, a real graphics card and the frame rate with a full staff.
- This Windows build with graphics switched on. The smoke test does not touch alchemy or production, those were tested in the Linux version of the engine.
- Whether prices, wages and working times feel right over many hours of play.
- How the handwork feels with a real mouse. It was driven by script.

### Known problems

- Hired people disappear from view while the player works at their bench, so that they do not stand in front of the camera.
- Handwork and potions reuse existing sounds. There is no saw, loom or grinding sound of its own.
- Gatherers leave by the gate and come back with goods. What happens in the wild is worked out on paper.

### Files

New: `src/alchemy`, `src/production`, `src/ui/{work_view,craft_view,alchemy_view,works_panel,staff_list,hire_panel,journal_panel}.gd`, `data/alchemy`, `data/production`, `tools/blender/works*.py`, `tests/test_works.*`. Changed: shop, customers, ledger, townsfolk, village layout, saves.

### Not finished

From phase D: nothing is missing. Interface polish, sound, performance work and the test of the whole game loop are phase F.

### Next

1. Dawid plays 0.3.0: frame rate, balance, feel of the handwork.
2. Phase E: map, more locations. Phase F: interface, audio, performance, full-loop test.

## Session 2, 2026-12-30: creatures, combat and villagers

### Where the game stands

The land is inhabited. Animals graze, flee and hunt each other, monsters defend their ground or wait in ambush, and 22 people live and work in the village. The player has a new model, a sword and a dodge. What a creature leaves behind can be carried home and sold in the shop.

### Implemented

| Area | What is there |
|---|---|
| Creatures | 13 species on 14 models (stag and doe share one): red deer, rabbit, goat, wild boar, grey wolf, brown bear, hoarback, fenmaw, the Hollow, ashback, shore crab, raven, gull. One Resource each in `data/creatures` |
| Behaviour | Herds share alarms and tire when chased. Boar, bear, hoarback and ashback warn before they charge. Wolves stalk, circle and take turns; lantern light keeps them further out. The fenmaw hides until something is close. The Hollow follows at night and stands still while looked at. Birds take off as a flock |
| Size | Heavy species turn slowly, need room, shake the ground and push the player back |
| Spawning | Groups follow from world seed, biome, hour, height, water and distance to the village. At most 48 are loaded. Killed animals stay gone for four days |
| Combat | Left mouse: two-stroke sword combo, double damage from behind on an unaware animal. Right mouse: dodge with a short safe moment. Both cost stamina |
| Drops | Butcher a carcass with E. All drops are items of the shop's catalogue |
| Villagers | 9 outfits, 7 heads, hair, beards and hats combined by seed. Smith, farmers, porters, traders, innkeeper, carpenters, guards in two watches; they work, eat, meet and go home, open doors, shelter from rain and answer when spoken to |
| Visitors | Travellers and merchants enter by a gate, look around and leave. Guards fight beasts inside the walls, others run home |
| Customers | The shop now uses the villager models |
| Sound | 48 synthesised creature and combat sounds |

### Tested

`test_beings` (parts `town`, `wild`, `fight`, `save`), `test_play`, `test_shop`, `test_places`, `compile_check`: 0 failures, each on one seed. Screenshots of most species, the village and the player were looked at, on a software renderer.

### Not tested

- Frame rate on a real graphics card, real Windows, and a Windows export of this version.
- Sound by ear. How the fighting feels in the hand, and its balance.
- Guards fighting a beast, and people sheltering from rain, have no automated test.

### Known problems

- Everyone in the village shares one skeleton, so builds differ only in height and width.
- Villagers stand in their homes at night. There is no lying animation.
- When someone gets stuck on a corner for 3.5 seconds they are moved to the next point of their route.
- There is no fish, insect swarm or colossal creature. Kraken and Megalodon are left out on purpose until they can be done properly.
- Bear (22,000 triangles) and hoarback (31,000) have no simpler distant models of their own.

### Mistakes found and fixed on the way

- Removed creatures stayed in the lists of the living and broke spawning.
- A villager who fell through a floor kept gaining speed and was thrown out of the map.
- The game did not close when food had been in the pots and people or creatures were near. Cached meshes and materials are now released first (`src/core/caches.gd`).
- Residents placed before the walk mesh was ready appeared at the centre of the world.

## Session 2, 2026-12-30: carrying, shop and cooking (version 0.2.0)

### Where the game stands

This version also contains the new village and landscape. There is now a loop to play: gather in the wild, carry it home, cook it, put it on a shelf, price it, sell it and buy better gear. Production, alchemy and workers do not exist.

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

- Tools are goods to sell. They do not wear and are not needed for gathering.
- The pack on the player's back does not change shape when upgraded.
- When customers are pressed for money, most of them walk past expensive goods. Stock some cheap things.

### Mistakes found and fixed on the way

- The player got stuck on the porch steps and the door sill and could not walk into the shop. The first tests had placed the player inside. A test now walks in, out and into the kitchen.
- The use prompt vanished at random beside walls, because the search for things in reach returned only wall triangles. Some house doors did not open. `test_places` found it.
- Item icons were white squares, because drawing by hand does not keep a texture loaded.
- Lamp and fire light turned every wall orange. The rooms now get daylight from the windows too.
- Customers walked straight to goods they could never pay for.

### Next

1. Merge the creature and villager work and run all tests again. The new village and landscape are already in.
2. Alchemy, production chains and workers on top of the kitchen and shop code.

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
| Interiors | Furniture placed inside the Blender models. Doors open, close and make a sound. Fires, candles, lamps, chimney smoke. Rooms are dark and lit by windows and flames |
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
