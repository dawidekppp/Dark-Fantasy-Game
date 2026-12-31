# Giants of the land

Six creatures taller than trees, one large territorial lizard and swarms of insects. Giants live only in expedition lands, never at home.

## Size categories
`SpeciesDef.Size`: TINY, SMALL, MEDIUM, LARGE, HUGE, LEGENDARY. HUGE and LEGENDARY (`is_giant()`) never come out of the ordinary spawning.

| Creature | Size | Lands | Temper |
|---|---|---|---|
| Elderhorn | Huge, 27 m with antlers | temperate, ancient, plains, jungle, dark | Browses, watches, stamps only when crowded or hurt |
| Fenstrider | Huge, 19 m | swamp, coast, ancient, jungle | Shy: walks away. Stabs when cornered |
| Cragback | Huge, 17 m | mountain, peaks, wasteland, coast | Territorial: watches, roars, charges. Slower than a sprint, gives up |
| Rimefang | Huge, 12.5 m | frozen, peaks, mountain, dark | Hunts deer, goats, boars and wolves; stalks people, roars before it runs, shies from lanterns at night |
| The Pale Shepherd | Legendary, 28 m | dark, ancient, temperate, frozen, jungle | A dead tree by day. Walks at night with deer behind it. Rewards quiet watching |
| The Cinderwyrm | Legendary, 19 m above ground | wasteland, plains, mountain, ancient | Blind. Follows running feet under the ground; the earth shakes 1.9 s before it comes up |
| Thornhide | Large, 8 m long | wasteland, grassland | Ordinary territorial animal |

## How it works
- `src/creatures/giants.gd` decides from the expedition's seed whether something lives there, picks a home and checks that the whole round can be walked. Chances and texts: `data/expeditions/giants.json`. A key `giant` in `Session.place` forces one.
- `giant.gd` is the body: moves over averaged ground, plants its feet (sound, shake, dust, print, broken tree), has solid legs near the player, strikes a place after a long wind-up, leaves a carcass cut at five places.
- `giant_brain.gd` is the daily round and the temper.
- `giant_signs.gd` breaks trees along the round before the forest grows, lays old and fresh footprints (44 decals, the nearest ones), shed goods, burned rings and kill sites.
- `creature_lod.gd` sets how often a body moves, thinks and animates by size and distance. Models carry a second mesh called `Far`.
- `swarms.gd`: insects gather over herbs worth picking. One draw call each, all movement in the shader.
- `src/items/gear.gd` and `data/items/gear.json`: the best blade, shield and coat in the pack count in a fight.
- State, wounds, carcass, broken trees and collected goods are saved with the expedition.

## Making more
Model in `tools/blender/giants.py` (sources in `assets/source/creatures`), sounds in `tools/audio/gen_giants.py`, a `.tres` in `data/creatures`, an entry in `giants.json`, behaviour per id in `giant_brain.gd`.

## Tests
`tests/test_giants.tscn -- part=plans|life|fight|save kind=<id> [land=<region>]`. Pictures: `tests/capture.tscn -- region=frozen:2 giant=rimefang "shot=x;at=giant:30:auto;pose=roar:0.5"`.
