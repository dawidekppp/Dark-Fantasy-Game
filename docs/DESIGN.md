# Hollowmere: design and architecture

Godot 4.7 (Forward+), GDScript only, Windows PC. This document answers the 15 questions in Part 24 of the master prompt, then lists risks, estimates and the roadmap. "Hollowmere" is a working title, taken from the starting village.

Sections marked **Built** describe code that exists. Sections marked **Planned** are decisions for later milestones, not claims about the current game.

> **Since version 0.5.0 the game has no village and no connected open world.** Section 0 describes the property and wins over older sections where they differ.

## 0. The property (Built, version 0.5.0)

- **Two uses of one scene.** `World` runs either at home (`HomeGenerator`, a closed valley that is the same for a seed) or on an expedition (`ExpeditionRun`). The save has three parts: what you carry, home, and the running expedition. Home is not touched while you are away.
- **Start.** A hut with a counter and two shelves, a campfire with a pot and a board, a well, a signpost, a notice board and 60 coins.
- **Building.** `Property` holds the land, the building timber and every `Structure`. The catalogue is `data/home/buildings.json`. `BuildView` shows the land from above. A new thing needs an entry there and a model. The steps are: pay, mark out, hammer (or hire a builder), use.
- **Shop tiers.** Hut, house, house with an upper floor. `ShopLayout` knows the solid parts, shelves and queue of each.
- **What a building does.** `works` opens a workplace of `works.json`, `beds` lets people stay, `storage` widens the store, `charm` brings more travellers, `effect` names a rule such as cheaper supplies.
- **People.** `Townsfolk` puts travellers on the road. They pass, look, ask for goods or come in. How many come depends on rank, charm, guests, prices and stock. Workers come only when there is a bed.
- **Ground.** The grass around the hut wears down to earth and gravel as buildings are added (`trodden` in the terrain shader).

## 1. Identity

A shopkeeper's game set in a world that does not care about shopkeepers. The shop gives every trip a purpose, and the land decides what the shop can become. The player is a hooded trader with a pack, not a chosen hero. Most large creatures should be watched, avoided or planned around rather than fought.

Three rules settle design arguments:

1. **Nothing comes from a menu that could come from the world.** Goods are seen, picked up, carried and shelved.
2. **Every new place should change what the shop can sell.** If a biome adds no economic option, it is not finished.
3. **Size is danger.** Scale is readable from far away, and it always means something.

## 2. Gameplay loop

- **Minutes:** walk, notice something, decide whether it is worth the space and the risk, carry it.
- **One day:** leave in the morning, return before dark or camp, stock shelves, set prices, serve customers, start production.
- **Several days:** a shortage or a contract points at a biome. The trip needs preparation (cargo, light, warmth, medicine), and it brings back a material that opens a recipe.
- **Long term:** profit pays for workers and buildings, those remove chores, and the free time goes into longer expeditions.

Exploration feeds production, production feeds the shop, the shop feeds the village, and the village makes longer trips possible.

## 3. World generation (Built)

One continuous 8192 x 8192 m region, generated from a seed in about 3 to 7 seconds. Nothing is random without structure: the sea is always south, a mountain wall closes the other three sides, and a snowbound north sits behind an inner range with three passes. The seed mirrors, shifts and warps everything inside that frame.

| Step | File | What happens |
|---|---|---|
| Layout | `world_generator.gd` | 22 biome anchors are jittered and domain-warped, then blended into weights on a 513 x 513 grid (16 m). Each biome contributes its own height function, weighted. |
| Drainage | `hydrology.gd` | Water is routed downhill over the whole map. Most hollows get an outlet cut through them, up to 16 well-spaced ones stay as lakes. |
| Erosion | `hydrology.gd` | Ground is lowered along flow lines, which produces ridges and branching valleys. |
| Rivers | `hydrology.gd` | Any channel draining more than 1300 cells becomes a river. Water level never rises downstream. Valleys are widened around it. |
| Places | `poi_placer.gd` | The village takes the flattest dry grassland near a river. 76 points of interest of 20 kinds are placed by biome, slope and spacing. High ones must have a walkable way up from the lowlands. The ground under each is levelled a little, and caves get a hill around them. |
| Roads | `road_network.gd` | Roads leave the three village gates, avoid steep ground, cross rivers on bridges and link the larger places. |

Fine detail is not stored. `WorldData.height_at(x, z)` adds noise, river channels and the village plateau on demand, and gives the same answer on any thread.

## 4. Biome transitions (Built)

Every grid cell stores eight weights rather than one biome. Those weights drive:

- **Height**, so a forest hill sinks gradually into fen.
- **Ground textures**, blended per pixel by texture height with a noisy offset, so moss creeps between stones instead of fading.
- **Trees**, where each tree picks a biome from the local weights with some jitter, so woods interlock.
- **Fog, light, weather and sound**, which ease over several seconds.

Coast and ocean come from altitude, not from weights, so beaches always follow the waterline.

## 5. World boundaries (Built)

- **West, north, east:** a rock wall that rises about 225 m within 80 m, with peaks behind it. The controller slides off anything steeper than 46 degrees.
- **South:** open sea. Past 3640 m from the centre a current overpowers the swimmer, and cold water drains stamina until it hurts.

`tests/test_world.gd` floods outwards from the village over the whole map using the player's slope and swimming limits. It fails if any route gets past the wall, and also if any biome or point of interest cannot be reached.

## 6. Chunk streaming (Built)

| Layer | Cell | Range | Contents |
|---|---|---|---|
| Terrain | quadtree, 64 m to 4 km | whole world | 64 x 64 quads per patch, 1 m detail nearby |
| Terrain collision | 64 m | 110 m | Height map shapes |
| Far trees | 256 m | 1900 m | One camera-facing quad per tree, one draw call per tile |
| Chunks | 64 m | 256 m | Tree meshes, bushes, rocks, trunk and rock collision |
| Grass | 32 m | 50 to 88 m | Tufts that part around the player |
| Places | per place | 750 m | Village, caves, ruins, camps, wrecks, bridges; sea stacks from 1500 m |
| Roadside finds | per find | 380 m | Broken wagons, cold campfires, graves, milestones, planned from the seed by `wayside.gd` |

Jobs run on worker threads through `JobQueue`. Finished work is handed to the main thread within a small time budget per frame. A cell is requested at most once. A coarse terrain patch stays visible until all four finer ones are ready, so holes never appear. If the ground under the player is still loading, the controller holds them at the correct height.

Creatures and workers far from the player will be simulated as data, not nodes (sections 7 and 12).

### Buildings and interiors

Blender models carry empties named `S-<what>-<number>`. `sockets.gd` turns them into furniture, doors, candles, fires, chimney smoke and `RoomVolume` nodes, so a building is furnished where it is modelled. `place_builder.gd` spreads the work over many frames (2.5 ms each). `RoomVolume` replaces the light of the sky indoors, and `Rooms.at(point)` tells the camera, weather and sound that somebody is inside. Doors are ordinary interactables with `interact_prompt(player)` and `interact(player)`. NPCs use `open_for(node)`. `SettlementBuilder.places(world)` lists every building with a point in front of its door and one inside.

Caves are separate rock shells with a tunnel and a chamber, set into a hill that the height map leaves open at the mouth.

## 7. Creatures of very different sizes (Standard class built, swarm and colossal planned)

Three classes of implementation, not one scaled model:

- **Swarm** (fish, insects, birds): drawn with MultiMesh, moved by simple flocking, no physics.
- **Standard** (rabbit to bear): `CharacterBody3D`, state machine, senses updated 5 to 10 times a second, less often at distance.
- **Colossal:** a skeleton whose feet are planted one at a time on `height_at()`, so it walks over hills correctly even where no chunk is loaded. Hit volumes are per limb. Footfalls trigger camera shake, sound that arrives late with distance, and tree removal through `WorldChanges`. It stays visible to the horizon as a low-detail mesh.

Each species is a Resource: diet, temperament, active hours, weather, biomes, territory, group size and drops. Predators hunt prey through the same senses they use on the player.

Outside the loaded area a creature is a record with position, goal and hunger, advanced every few seconds. It becomes a node when the player gets close.

## 8. Ocean ecosystem (Planned, milestone 7)

The sea is split into bands: shallows, shelf, deep. Fish schools are swarm-class and belong to a band. Predators patrol territories and surface sometimes. Legendary creatures are not spawned by a timer. Each has a lair chosen by the seed plus conditions (a storm at night over deep water for the kraken), so the player can learn to find or avoid them.

The current water already has waves that grow with storms, depth colouring, foam, swimming, diving, breath and currents. Boats need buoyancy sampled from the same wave function, which is why the waves are simple sums.

## 9. Physical loot and cargo (Built, version 0.2.0)

- `data/items/items.json` holds 160 items (written by `tools/data/make_items.py`), each with its own model and icon. `ItemStack` adds quality, freshness and preparation, `Inventory` adds limits.
- World items are placed by a deterministic rule per chunk, chosen by biome. Taking one records it in `WorldChanges`. Ruins, camps and cabins get chests.
- Cargo uses **weight and bulk**. Bulk limits what fits, weight slows the player. Very heavy things fill both arms.
- Everything usable follows one contract: group `interactable`, `interact_prompt(player)` and `interact(player)`, optional `interact_alt*`, `interact_hold`, `interact_at`, `interact_visual`. `Hotspot` implements it for boxes.

## 10. Shop economy (Built, version 0.2.0)

- `ShopBook` holds money, prices, demand, reputation, orders and statistics without any nodes. `Shop` is the building, `ShelfFixture` a shelf with visible goods, `CustomerFlow` and `Customer` the visits.
- A customer has a type (`data/shop/customers.json`), a purse and patience. They walk to the goods that appeal to them, judge the price against quality and demand, take goods from the shelf, queue and pay. Without service they use the coin box and leave a little less happy.
- Demand per product falls with each sale and recovers daily, so one product cannot carry the shop. One group of goods is in fashion each day.
- Far from the shop, visits are worked out on paper with the same rules.
- **Furniture (0.6.0):** `data/shop/furniture.json` lists what can stand in the shop, `Furnishing` holds where it stands, `FurnishView` moves it. A place is refused if it leaves the room, covers a door, or cuts the counter, a shelf or a store off from the door.
- **Stores (0.7.0):** furniture with `own` litres gets its own inventory in `Shop.stores`; `keeps` limits it to food or ingredients. `Shop.put_away` sorts goods into them.
- **Personalities (0.7.0):** `data/shop/tempers.json` sits on top of `customers.json` and changes purse, tolerance, taste and what somebody loves. `ShopBook.guests` remembers people who liked the shop.
- **Balance (0.7.0):** change numbers, then run `tests/sim_economy.tscn -- days=60 seed=1`. It uses the real price, demand and reputation code.
- **Building levels (0.7.0):** `Structure.grow`, costs in `grow_cost` and `NEEDS`, extra models in `_show_level`.
- **Rooms (0.6.0):** `room_north` and `room_west` in `buildings.json` are raised like buildings and then join the shop. `ShopLayout.rooms_of`, `ways_of` and `annex_place` have to agree with `tools/blender/shop_models.py` (wall panels `*_shut` / `*_open`, model `annex`).
- Paths and the queue come from a small grid that `ShopLayout.build()` makes from the rooms and the furniture. Nothing about the layout is fixed.

## 10b. Cooking (Built, version 0.2.0)

- `data/cooking/recipes.json` holds the dishes. `Recipes.find` picks the most demanding recipe that the contents satisfy, `Recipes.finish` turns ingredients, freshness, cuts, timing and care into a quality. Unknown mixes become pottage or something burnt.
- `KitchenVessel` is the rule side (pot, pan, oven, bowl), `Kitchen` the visible side, `StationView` the hands-on view, `Chopping` the cutting board. A new station for alchemy or crafting can reuse all four with its own recipe file.

## 10c. Alchemy (Built, version 0.3.0)

Cooking asks for a list of ingredients. Alchemy asks for a direction.

- Every reagent (`data/alchemy/reagents.json`, 44) is an arrow on three axes: life or venom, ember or frost, stone or dream. A potion (`potions.json`, 13) forms when the sum in the flask points its way, is strong enough, sits in the right base (water, clear spirit, tallow) and keeps the right heat long enough. Many mixtures lead to the same bottle, and unwanted pulls lower the quality.
- By hand: grind in the mortar (an unground reagent gives away less than half), add, set the flame, watch colour and bubbles, bottle in time. `Alchemy` holds the rules, `Flask` the state, `LabBench` what is visible, `AlchemyView` the hands.
- `AlchemyBook` holds what the player has found out. Potions are discovered by trying, or from formula pages found in chests.
- `Tonics` applies what a potion does to the player, and venom.

## 11. Production and automation (Built, version 0.3.0)

- `data/production/works.json` describes ten workplaces: kitchen, field, hand mill, sawmill, tannery, weaver, workshop, smithy, alchemist's tower, greenhouse. All but the kitchen are leased; each has input and output storage, orders, upkeep, crew size and three levels. `crafts.json` holds what they make, `crops.json` what grows.
- **One queue.** An order can be made by hand (`CraftView` with the rules in `HandWork`) or by a hired person from the same material, so automation means hiring somebody, not another system.
- **Nothing teleports.** Hired carriers (`Haulage`) fetch material from the storeroom and bring finished goods back. Near the player they walk with the load and it changes hands only at the rack. Far away the same trip costs the time the walk would take. Without a carrier the output rack fills up and work stops, or the player carries.
- `Production` owns the places and the staff, moves time forward in steps of five seconds and pays wages and upkeep each morning. `WorkDuties` is what each trade does, `WorkSites` the positions, hotspots, visible goods and plants.
- **To add a product:** an entry in `crafts.json` and an item in `tools/data/make_items.py`. **To add a workplace:** an entry in `works.json` with its positions in building coordinates.

## 12. Residents and workers (Routines and hiring built, rent planned)

- **Near:** a walking character following a daily schedule. **Far:** a record. Both read the same schedule.
- Every villager except the innkeeper and the guards can be asked to work with R. A `Worker` has skill per trade, diligence, a wage and working hours. Skill grows with practice, sets speed and quality, and raises the wage. How many people the shop can employ depends on its reputation: 2, 4, 7, 10, 15.
- Trades (`trades.json`): cook, shopkeeper, carrier, gatherer, farmer, gardener, miller, sawyer, tanner, weaver, carpenter, smith, alchemist. A cook only makes mastered dishes, an alchemist only known potions.
- Unpaid people leave on the second morning. A place without upkeep stays closed.

Rent and prosperity, calculated daily from housing quality, services, supply and safety, are planned.

## 12b. Exploration, trade and tasks (Built, version 0.4.0)

- `PlaceInfo` holds the name, icon, danger and text of every kind of place. `Chart` keeps what the player has heard of, pins and the tracked target. High places reveal the land around them once.
- Models of the large places come from `tools/blender/landmarks.py`. Stairs need invisible ramps that touch the nose of every step (`ramp()` in `kit.py`).
- `Boats` places one boat at each landing and hamlet. A boat stays where it was left, with its cargo.
- `Outposts` puts people and traders into hamlets and merchant camps. Prices follow `Shop.supply_price`.
- `Contracts` offers supply, hunt and survey tasks, at most two of a kind and four in all. `Projects` are six paid village improvements with a lasting effect. `Goals` are 20 steps in four chapters that explain the game in the order it opens up.

## 12c. Interface, sound and performance (Built, version 0.4.0)

- All windows are `GamePanel`s styled by `UiKit`. Open them only through `GameUi`.
- `Ambience` fades between music for day, village, night and danger. Handwork has its own sounds from `tools/audio/gen_craft_audio.py`.
- `FrameKeeper` lowers the render scale when the measured graphics time is too long. The first start guesses a graphics level from the type of card.

## 13. Saving (Built for the current systems)

Goods, shop and kitchen are saved in the `gameplay` section, with `production`, `alchemy` and `tonics` inside it. Older saves without these parts load and start with nothing leased or hired.

A save holds the seed and the differences: player, time, weather, discoveries, explored map and removed objects. Generated data is never saved, so files stay in the kilobyte range. Files are written to a temporary name first, and the previous save is kept as a backup that loads automatically if the main file is damaged. There are eight slots with pictures, an autosave every three minutes, and a save on exit.

**Rule for the future:** any change to generation shifts existing worlds. After the first public build, `WorldGenerator.VERSION` must be stored in saves and old generators kept.

## 14. Hardest technical problems

| Risk | Why it is hard | Approach |
|---|---|---|
| Colossal creatures | Must walk convincingly over unloaded ground | Procedural foot placement on the height function |
| Art quality | One developer cannot model hundreds of realistic assets | Scripted Blender models now. Licensed or commissioned creatures and characters later. |
| Economy balance | Loops and exploits appear only when systems meet | Headless simulation of 100 in-game days as a test |
| GDScript speed | Slow for thousands of agents | Records instead of nodes, staggered updates, worker threads |
| Dense forest rendering | Overdraw from leaves | Impostors, quality presets, measured on real hardware |
| Save compatibility | Generation changes move the world | Versioned generator |
| Scope | The full design is several years of solo work | Every milestone ends in a playable build |

**What can realistically differ from the vision:** the look will be atmospheric and grounded, not on par with large-studio realism. Individual simulated lives for every resident will be simplified. Caves need separate meshes, because a height map cannot contain overhangs.

## 15. First playable version (Milestone 1, Built)

New world from a seed, walk out of the village, cross ten biomes, swim, get lost in weather, find about 35 places, open the map, save, quit and come back.

## Roadmap

Complexity is relative: S is small, XL is the largest.

| Milestone | Size | Main risk |
|---|---|---|
| 1 World foundation | L | Done, see `DEVLOG.md` for limits |
| 2 Exploration and loot | M | Loot, packs and handcart done. Caves open |
| 3 Creatures | L | Animation and models |
| 4 Shop and economy | L | First shop done. Several settlements with own markets open |
| 5 Production | M | Ten workplaces, alchemy and workers done. Balance open |
| 6 Settlement | L | Schedules done. Building placement, rent open |
| 7 Large world content | XL | Boats done. Colossal creatures, ocean life open |
| 8 Polish and release | L | Performance range, balancing |

**Postponed on purpose:** building placement, temperature as a survival mechanic, controller support, translation.

## Architecture

```
src/core     settings, save files, session, materials, ambience
src/data     resource classes and libraries (biomes, vegetation)
src/world    generation, streaming, water, weather, places, the World scene script
src/items    stacks and inventories
src/gameplay interaction, gathering, loot, fishing, handcart, player goods
src/shop     building, shelves, customers, the books
src/cooking  recipes, vessels, kitchen, cutting board
src/alchemy  potions, reagents, the flask, potion effects
src/exploration places, map knowledge, boats, traders, contracts
src/production workplaces, crafts, garden beds, workers, carriers
src/player   controller, camera, procedural animation
src/ui       theme, HUD, map, menus
data/        .tres resources, edited without touching code
assets/      models, textures, sounds, fonts
tools/       scripts that build the assets (Blender, Python)
tests/       headless checks and the screenshot tool
```

- `World` creates the systems and connects their signals. Systems do not look each other up.
- `WorldData` never changes after generation, which is what makes threading safe.
- Only `Settings` and `Session` are autoloads.
- `WorldChanges` is the single place for player-made differences.

## Technical decisions

| Decision | Reason |
|---|---|
| Quadtree height map, not voxels | 8 km view distance in GDScript. Caves are their own meshes inside a hill, not holes in the ground. |
| Analytic rivers on top of a coarse grid | Smooth 5 to 20 m channels without storing a fine grid |
| Own assets built by script | Consistent style, no licence questions, easy to regenerate |
| Impostor trees | Forests to the horizon at one quad per tree |
| Jolt physics | Built into Godot, stable on large height maps |
| JSON saves | Readable and easy to repair. Can move to binary if they grow. |
