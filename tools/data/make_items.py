"""Writes data/items/items.json from one compact table. Run from the project root: python3 tools/data/make_items.py"""
import json
# id | title | category | food type | value | kg | litres | rarity | stack | spoil days | prep | description
T='''
morel|Hollow morel|ingredient|mushroom|7|0.05|0.2|0|20|5|chop|Honeycombed cap, tastes of smoke and wet leaves.
chanterelle|Gold chanterelle|ingredient|mushroom|9|0.05|0.2|0|20|5|chop|Bright as a coin under the ferns. Smells faintly of apricot.
greycap|Greycap|ingredient|mushroom|4|0.06|0.25|0|20|4|chop|Plain, filling, and it grows on everything dead.
bogcap|Bogcap|ingredient|mushroom|11|0.08|0.3|1|20|4|chop,grind|Slimy fen mushroom. Harmless once boiled, regrettable before.
nightbell|Nightbell mushroom|ingredient|mushroom|38|0.04|0.2|3|20|6|chop,grind|Glows a cold blue. Found only where the canopy never opens.
sage|Wild sage|ingredient|herb|4|0.02|0.1|0|30|12|chop,grind|Grey-green leaves for fat meat and sore throats.
thyme|Creeping thyme|ingredient|herb|4|0.02|0.1|0|30|14|chop,grind|Grows between stones and asks for nothing.
nettle|Stinging nettle|ingredient|herb|2|0.03|0.2|0|30|4|chop|Stings raw, feeds cooked.
yarrow|Yarrow|plant|herb|6|0.02|0.1|0|30|14|grind|White flower heads. Closes small wounds.
fenroot|Fenroot|plant|herb|16|0.1|0.2|1|20|20|chop,grind|A knotted swamp root used against fever.
moonpetal|Moonpetal|plant|herb|46|0.02|0.1|3|20|8|chop,grind|Pale flower of the old forest. The petals stay cool in the hand.
frostmint|Frostmint|ingredient|herb|14|0.02|0.1|1|30|16|chop,grind|Numbs the tongue. Grows through snow.
emberroot|Emberroot|ingredient|spice|32|0.12|0.2|2|20|40|chop,grind|Red root from cracked ground. Hot enough to make a guard weep.
sea_fennel|Sea fennel|ingredient|herb|6|0.03|0.1|0|30|6|chop|Salty, crisp, grows out of cliff cracks.
blackberry|Blackberries|ingredient|berry|5|0.05|0.15|0|30|3||A handful, minus what the thorns kept.
elderberry|Elderberries|ingredient|berry|6|0.05|0.15|0|30|4||Dark clusters. Cook them first.
cloudberry|Cloudberries|ingredient|berry|15|0.05|0.15|1|30|4||Amber berries of the cold north.
gravecurrant|Gravecurrants|ingredient|berry|21|0.05|0.15|2|30|6||Black berries that favour old burial ground. Sweet, oddly.
wild_garlic|Wild garlic|ingredient|vegetable|4|0.04|0.1|0|30|10|chop|You smell it long before you see it.
wild_onion|Wild onion|ingredient|vegetable|3|0.08|0.15|0|30|20|chop|Small and sharp.
carrot|Carrot|ingredient|vegetable|3|0.1|0.2|0|30|20|chop|Village grown, still wearing its dirt.
turnip|Turnip|ingredient|vegetable|3|0.25|0.4|0|20|25|chop|Nobody's favourite, everybody's dinner.
cabbage|Cabbage|ingredient|vegetable|5|0.9|2.0|0|10|15|chop|Dense winter cabbage.
apple|Russet apple|ingredient|fruit|3|0.12|0.25|0|20|14|chop|Tart and a little scarred.
honeycomb|Wild honeycomb|ingredient|sweetener|18|0.3|0.4|1|10|0||Dripping comb, and only a few stings.
venison|Venison|ingredient|meat|16|0.8|0.9|0|10|2.5|chop|Dark, lean meat from a deer.
boar_meat|Boar meat|ingredient|meat|14|1.0|1.0|0|10|2.5|chop|Fat, strong, worth the risk.
rabbit_meat|Rabbit meat|ingredient|meat|8|0.5|0.5|0|10|2.5|chop|One rabbit, cleaned.
wolf_meat|Wolf meat|ingredient|meat|5|0.8|0.9|0|10|2.5|chop|Tough and gamey. Needs a long pot.
beast_haunch|Beast haunch|ingredient|meat|60|6.0|7.0|2|2|3|chop|A leg from something that should not have grown so large.
trout|River trout|ingredient|fish|9|0.6|0.7|0|10|2|chop|Speckled and firm.
pike|Lake pike|ingredient|fish|13|1.4|1.5|1|5|2|chop|All teeth and bones, good flesh under both.
cod|Coast cod|ingredient|fish|11|1.6|1.8|0|5|2|chop|The reason fishing villages exist.
mussels|Black mussels|ingredient|fish|6|0.4|0.4|0|20|1.5||Tightly shut, as they should be.
grain|Barley grain|ingredient|grain|3|0.5|0.6|0|20|0|grind|A measure of barley.
flour|Flour|ingredient|flour|5|0.5|0.6|0|20|60||Stone-ground, slightly grey.
milk|Milk|ingredient|dairy|5|1.0|1.0|0|5|2||A stoneware jug of milk.
butter|Butter|ingredient|dairy|9|0.25|0.25|0|10|10||Salted, wrapped in a leaf.
egg|Egg|ingredient|egg|2|0.06|0.1|0|30|12||Brown, and probably fresh.
salt|Salt|ingredient|spice|8|0.2|0.2|0|20|0||Coarse grey sea salt.
pepper|Black pepper|ingredient|spice|24|0.05|0.05|1|20|0|grind|From so far away nobody agrees where.
water|Water|ingredient|water|0|1.0|1.0|0|10|0||A bucket's worth, drawn from the well.
dough|Bread dough|ingredient|dough|9|0.7|0.9|0|10|2||Flour, water and patience.
pastry|Pastry|ingredient|dough|14|0.6|0.7|0|10|3||Butter-rich and cold to the touch.
meat_stew|Meat stew|food|dish|44|0.6|0.7|0|10|4||Thick, brown, and the best argument for coming home.
mushroom_soup|Mushroom soup|food|dish|30|0.6|0.7|0|10|4||Earthy and dark, steam and all.
vegetable_soup|Vegetable soup|food|dish|20|0.6|0.7|0|10|4||Honest food for a wet day.
fish_chowder|Fish chowder|food|dish|48|0.6|0.7|1|10|3||Milk, fish and salt from the same coast.
barley_porridge|Barley porridge|food|dish|15|0.5|0.6|0|10|3||It keeps you standing until noon.
herbal_tea|Herbal tea|food|drink|16|0.4|0.4|0|10|8||Bitter leaves, hot water, a clearer head.
berry_preserves|Berry preserves|food|dish|40|0.4|0.3|0|10|60||A jar of summer that lasts the winter.
grilled_fish|Grilled fish|food|dish|28|0.5|0.6|0|10|3||Crisp skin, white flesh.
roast_meat|Roasted meat|food|dish|36|0.6|0.7|0|10|4||Seared hard, rested, sliced thick.
mushroom_eggs|Eggs with mushrooms|food|dish|22|0.4|0.5|0|10|2||A hunter's breakfast.
berry_venison|Venison in dark berries|food|dish|92|0.6|0.7|1|10|4||The kind of plate that gets a shop talked about.
bread|Barley loaf|food|dish|17|0.6|1.2|0|10|6||Heavy crust, still warm in the middle.
berry_pie|Berry pie|food|dish|52|0.7|1.0|0|5|5||Purple at the seams.
meat_pie|Meat pie|food|dish|58|0.8|1.0|0|5|5||Travels well. Rarely gets the chance.
honey_cake|Honey cake|food|dish|56|0.5|0.6|1|5|14||Dense, dark gold, sticky.
ember_roast|Ember roast|food|dish|168|0.8|0.9|2|5|5||Meat rubbed with emberroot. It warms the bones for a day.
moonpetal_broth|Moonpetal broth|food|dish|190|0.5|0.6|3|5|10||Clear as water. People dream well after it.
nightbell_ragout|Nightbell ragout|food|dish|240|0.6|0.7|3|5|5||It still glows a little. Nobles pay not to ask.
pottage|Pottage|food|dish|9|0.6|0.7|0|10|3||Whatever was at hand, boiled until it agreed.
burnt_food|Burnt scraps|food|dish|1|0.3|0.3|0|20|0||Charcoal with ambitions.
branch|Dry branches|material||2|1.5|4.0|0|10|0||Kindling. Every fire starts here.
firewood|Split firewood|material||4|3.0|6.0|0|8|0||Seasoned logs for the hearth.
resin|Pine resin|material||9|0.1|0.1|0|20|0|grind|Sticky amber lumps. Seals, burns and glues.
reed_bundle|Reed bundle|material||4|0.6|3.0|0|10|0||Cut reeds for thatch and baskets.
flax|Flax|material||6|0.3|1.0|0|20|0||Blue-flowered stems, one day linen.
clay|River clay|material||4|2.5|2.0|0|10|0||Clean grey clay.
driftwood|Driftwood|material||3|2.0|5.0|0|8|0||Salt-bleached and oddly shaped.
seashell|Spiral shell|trade||7|0.05|0.1|0|30|0||Inland children pay well for the sea.
iron_ore|Iron ore|mineral||12|3.5|1.5|0|10|0||Rust-veined and heavy.
copper_ore|Copper ore|mineral||15|3.0|1.4|1|10|0||Green bloom over red metal.
silver_ore|Silver ore|mineral||62|2.5|1.0|2|10|0||Dull grey threads in quartz.
coal|Coal|mineral||7|1.2|1.0|0|20|0||Burns hotter than wood and dirtier than sin.
quartz|Quartz cluster|mineral||24|0.8|0.5|1|10|0||Clear points on a grey root.
bloodstone|Bloodstone|mineral||88|0.3|0.2|2|10|0|grind|Dark green, flecked with red.
frost_crystal|Frost crystal|mineral||130|0.4|0.3|3|10|0|grind|Never melts. Never warms, either.
sulphur|Sulphur|mineral||18|0.5|0.4|1|20|0|grind|Yellow crust from the wastes.
hide|Raw hide|animal||18|3.0|5.0|0|5|6||Needs a tanner, soon.
wolf_pelt|Wolf pelt|animal||42|2.0|5.0|1|5|12||Thick grey winter fur.
rabbit_pelt|Rabbit pelt|animal||9|0.2|0.6|0|20|12||Soft and small.
bone|Bones|animal||4|0.8|1.0|0|20|0|grind|Good for glue, handles and broth.
antler|Antler|animal||26|1.2|3.0|1|5|0||Shed or taken.
feather|Feathers|animal||5|0.02|0.2|0|50|0||Grey flight feathers.
tallow|Tallow|animal||7|0.4|0.4|0|20|30||Rendered fat for candles and soap.
sinew|Sinew|animal||8|0.1|0.1|0|20|0||Strong as cord.
fox_pelt|Fox pelt|animal||28|0.8|2.0|0|10|14||Red as a coal, and just as warm.
rat_tail|Barrow rat tail|monster||6|0.05|0.1|0|20|0||Healers grind them. Nobody asks what for.
spider_silk|Gloomspinner silk|monster||34|0.1|0.3|1|20|0||Finer than hair, and it will not break.
claw|Predator claw|monster||30|0.1|0.1|1|20|0||Longer than a finger.
venom_gland|Venom gland|monster||74|0.1|0.1|2|10|8|grind|Handle with gloves. Sell with care.
chitin_plate|Chitin plate|monster||58|1.5|2.0|2|10|0||Light, curved, harder than it looks.
monster_eye|Clouded eye|monster||110|0.3|0.3|3|5|10||It does not blink. You keep checking.
troll_heart|Stoneheart|monster||320|4.0|3.0|4|1|0||A heart gone to rock. It still ticks once a day.
ancient_scale|Ancient scale|monster||260|1.0|1.0|4|5|0||Broad as a plate and older than the village.
bear_meat|Bear meat|ingredient|meat|20|1.4|1.5|1|8|2.5|chop|Heavy, sweet fat. Cook it through.
crab_meat|Crab meat|ingredient|fish|17|0.3|0.4|1|10|1.5||White meat from a shell the size of a shield.
bear_pelt|Bear pelt|animal||85|6.0|12.0|1|2|12||A whole winter's warmth, claws and all.
tusk|Boar tusk|animal||24|0.4|0.5|1|10|0||Yellow, curved, still sharp.
horn|Ram horn|animal||18|0.7|1.2|0|10|0||Ridged and hollow.
crab_shell|Giant crab shell|monster||36|2.2|6.0|1|5|0||A bowl, a helmet or a very odd door.
slime_gland|Slime gland|monster||44|0.3|0.3|1|10|8|grind|Keep it wet and keep it away from the food.
heartwood|Living heartwood|monster||290|3.0|3.0|4|2|0||Wood from the chest of something that walked.
ancient_wool|Ancient wool|monster||180|1.5|6.0|3|5|0||Coarse, grey, and it smells of deep snow.
old_coin|Old coin|artifact||9|0.01|0.01|1|50|0||The face on it was scratched out on purpose.
silver_ring|Tarnished ring|artifact||48|0.01|0.01|1|10|0||Engraved inside, too worn to read.
idol|Weathered idol|artifact||120|1.6|1.0|2|1|0||Someone prayed to this until the features wore away.
rune_tablet|Rune tablet|artifact||210|4.0|2.0|3|1|0||Half of a sentence, cut in stone.
funeral_mask|Funeral mask|artifact||380|1.0|2.0|3|1|0||Beaten bronze, closed eyes.
old_kings_crown|Drowned king's crown|artifact||1400|1.2|2.5|5|1|0||Black silver. No list of kings has room for him.
statue|Stone saint|artifact||520|34.0|40.0|2|1|0||A roadside saint without a head. It takes both arms to carry.
strongbox|Rusted strongbox|artifact||260|26.0|30.0|1|1|0||Locked, heavy, and something shifts inside.
marble_bust|Marble bust|artifact||760|30.0|28.0|3|1|0||A woman who looks disappointed in the finder.
recipe_page|Stained recipe page|artifact||15|0.01|0.05|1|10|0||A cook's handwriting. Read it from your pack to learn a dish.
candle|Tallow candles|trade||12|0.3|0.4|0|20|0||Six hours of light each.
rope|Hemp rope|tool||16|2.0|3.0|0|5|0||Fifteen paces, well laid.
lantern_oil|Lamp oil|tool||14|0.8|0.8|0|10|0||Clear and slow burning.
knife|Belt knife|tool||34|0.3|0.4|0|5|0||A plain blade that holds an edge.
hatchet|Hatchet|tool||48|1.4|2.0|0|3|0||For wood, mostly.
blanket|Wool blanket|trade||30|1.8|6.0|0|5|0||Scratchy and warm.
bandage|Linen bandages|medicine||14|0.1|0.3|0|20|0||Clean strips, boiled twice.
salve|Yarrow salve|medicine||32|0.2|0.2|0|10|40||Stings, then helps.
fever_draught|Fever draught|medicine||54|0.3|0.3|1|10|40||Fenroot and spirit. Tastes the way it smells.
log|Felled log|material||7|9.0|14.0|0|4|0||Green timber, bark and all. Heavy, honest, and it wants a saw.
plank|Sawn planks|material||6|2.0|4.0|0|12|0||Straight enough. Everything in the village starts as this.
iron_ingot|Iron ingot|material||34|2.5|0.6|0|10|0||Grey, dense, still faintly warm if you imagine it.
copper_ingot|Copper ingot|material||44|2.5|0.6|1|10|0||Red metal, poured clean.
silver_ingot|Silver ingot|material||165|2.2|0.5|2|10|0||White metal. Things in the dark dislike it.
nails|Box of nails|material||12|0.6|0.3|0|20|0||Forty square nails, no two alike.
horseshoe|Horseshoes|tool||26|1.6|1.2|0|10|0||A set of four, with the holes punched true.
copper_pot|Copper pot|trade||118|2.2|5.0|1|3|0||Hammered walls and a rolled rim.
candlestick|Silver candlestick|trade||390|1.2|1.6|2|3|0||For tables where nobody counts the candles.
short_sword|Short sword|tool||190|1.3|3.0|1|3|0||Plain guard, good balance. It will be needed.
fang_blade|Fang blade|monster||420|1.1|2.4|3|1|0||Iron toothed with claws. The wound it leaves does not close politely.
wooden_bowl|Turned bowls|trade||9|0.4|0.9|0|10|0||Three to a stack, smooth as river stone.
oak_stool|Oak stool|trade||38|3.0|9.0|0|3|0||Three legs, so it never wobbles.
keepsake_chest|Keepsake chest|trade||96|5.0|14.0|1|2|0||A small chest with a tight lid and an iron clasp.
heartwood_casket|Heartwood casket|monster||760|3.5|6.0|4|1|0||The lid opens by itself on certain nights. Collectors ask which.
reed_basket|Reed basket|trade||15|0.5|4.0|0|5|0||Tightly woven, smells of the fen.
linen|Bolt of linen|material||26|0.7|1.6|0|10|0||Undyed cloth with an even weave.
linen_tunic|Linen tunic|trade||78|0.5|1.4|0|5|0||Double seams at the shoulders.
fur_cloak|Fur-lined cloak|trade||148|2.6|7.0|1|2|0||Wolf fur inside, weather outside.
hoar_cloak|Cloak of ancient wool|monster||520|3.0|8.0|3|1|0||Snow does not settle on it. Nobody has worked out why.
leather|Cured leather|material||30|1.0|1.6|0|10|0||Supple, brown, smells of oak bark.
leather_boots|Leather boots|trade||96|1.4|3.0|0|3|0||Greased seams and a double sole.
silk_shawl|Silk shawl|trade||136|0.2|0.8|2|3|0||Weighs nothing. Shimmers grey in candlelight.
leather_coat|Leather coat|trade||165|3.0|6.0|1|2|0||Stops thorns, rain and small teeth.
chitin_mail|Chitin mail|monster||460|5.0|9.0|3|1|0||Curved plates on leather. Lighter than iron and quieter.
cider|Rough cider|food|drink|14|0.6|0.6|0|10|40||Cloudy, sharp and stronger than it admits.
spirit|Clear spirit|material||20|0.5|0.5|0|10|0||Twice through the still. Dissolves herbs, varnish and judgement.
healing_potion|Healing potion|medicine||92|0.3|0.3|1|10|60||Red and warm. Flesh remembers its shape.
stamina_potion|Runner's draught|medicine||44|0.3|0.3|1|10|50||Your legs forget to complain for a while.
antidote|Antidote|medicine||78|0.3|0.3|1|10|60||Bitter as the thing it cures.
stoneskin_draught|Stoneskin draught|medicine||165|0.4|0.3|2|10|60||Skin goes grey and dull. So do blows.
ember_draught|Ember draught|medicine||120|0.3|0.3|2|10|60||Sits in the belly like a coal. The cold gives up.
sleeping_draught|Sleeping draught|medicine||88|0.3|0.3|1|10|60||Nine drops for sleep. Nobody sells the tenth.
night_drops|Nightsight drops|medicine||260|0.2|0.2|3|10|40||The dark thins out to a cold blue dusk.
grave_perfume|Gravebloom perfume|trade||180|0.2|0.2|2|10|0||Sweet, dark, faintly of rain on stone. The court adores it.
frost_ink|Frost ink|trade||340|0.2|0.2|3|10|0||Writing that shows only when the page is cold.
moon_elixir|Moon elixir|medicine||640|0.3|0.3|4|5|0||Silver light in a bottle. It mends what sleep cannot.
murky_mixture|Murky mixture|medicine||3|0.3|0.3|0|10|0||It separates. Then it looks at you.
fried_fish|Fried fish|food|dish|38|0.5|0.6|0|10|3||Crisp in its flour coat. Eaten with the fingers, burnt fingers and all.
grilled_vegetables|Grilled vegetables|food|dish|18|0.4|0.5|0|10|4||Charred at the edges, sweet in the middle.
meat_skewers|Meat skewers|food|dish|30|0.4|0.5|0|10|3||Meat and onion on a stick, straight off the embers.
crab_boil|Crab boil|food|dish|64|0.7|0.8|1|10|2||Red shells in a salty broth. Messy, loud, worth it.
cloudberry_cream|Cloudberry cream|food|dish|60|0.3|0.3|1|10|2||Marsh gold beaten into cold milk. Gone in four spoonfuls.
grave_compote|Gravecurrant compote|food|dish|132|0.4|0.3|2|10|30||Black, sweet, and warm all the way down. Nobody asks where the berries grew.
haunch_feast|Haunch of the old beast|food|dish|270|1.5|2|3|5|5||A whole table's worth of dark meat under a honey crust.
frost_custard|Frost custard|food|dish|310|0.4|0.4|3|10|12||Cold enough to smoke. It never quite melts.
dried_herbs|Dried herbs|ingredient|herb|7|0.02|0.1|0|40|0|grind|Hung until they rustle. They keep all winter and lose nothing but water.
poultice|Herb poultice|medicine||24|0.1|0.2|0|20|0||Dried herbs in fat, wrapped in cloth. Draws the heat out of a wound.
bone_charm|Bone charm|trade||21|0.1|0.1|0|20|0||A carved knuckle on a cord. People swear by it, quietly.
claw_necklace|Claw necklace|trade||96|0.3|0.2|1|10|0||Three claws and a story. The story adds to the price.
quill|Goose-grey quill|trade||9|0.01|0.05|0|40|0||Cut, hardened in warm sand and split.
horn_cup|Horn cup|trade||42|0.3|0.6|0|10|0||Scraped so thin that ale glows through it.
shell_beads|Shell beads|trade||40|0.1|0.1|0|20|0||The sea, on a string.
quartz_pendant|Quartz pendant|trade||68|0.1|0.1|1|20|0||Clear stone bound in sinew and copper light.
clay_jug|Clay jug|trade||17|1.2|1.8|0|10|0||Turned by hand and dried slowly by the fire. Slightly crooked.
shell_shield|Crab-shell shield|tool||175|3.5|9|1|3|0||Lighter than oak and harder to split.
bear_mantle|Bear mantle|trade||240|5|12|1|2|0||Heavy as a hand on the shoulder.
eye_lantern|Watcher's lantern|monster||360|1.6|3|3|3|0||The eye still turns toward whatever moves in the dark.
scale_amulet|Scale amulet|monster||690|0.5|0.3|4|5|0||An old scale set in silver. It is always a little warm.
heartstone|Heartstone|monster||860|2|1.2|4|3|0||What is left of a troll's heart after three days in salt and silver. It ticks.
formula_page|Alchemist's formula|artifact||30|0.01|0.05|1|10|0||Cramped notes and a burn mark. Read it from your pack to learn a mixture.
elder_moss|Elder moss|plant|herb|58|0.15|0.6|3|20|25|chop,grind|Grew for a century on the back of an Elderhorn. It smells of rain and heals almost anything.
shed_tine|Shed tine|animal||150|8|6|3|3|0||One point of an Elderhorn's antlers, as long as an arm. It rings when struck.
strider_spine|Strider spine|monster||95|2.5|3|3|6|0||A hollow spine from a Fenstrider's back, light as reed and hard as horn.
crag_plate|Crag plate|monster||170|11|7|3|3|0||Half hide, half stone. Moss still grows on the outside.
rime_pelt|Rime pelt|monster||290|5|8|4|3|0||White winter fur as deep as a hand. Snow does not melt on it.
rime_sabre|Rime sabre-tooth|monster||360|3.5|2.5|4|2|0||Longer than a forearm and clear as ice at the tip.
giant_haunch|Titan meat|ingredient|meat|120|7|7|3|3|4|chop|One slab feeds a wedding. The grain of it is as wide as a finger.
wyrm_scale|Wyrm scale|monster||240|1.4|1.2|4|6|0||Black outside, dull red inside, and never quite cold.
wyrm_ember|Wyrm ember|monster||620|0.8|0.6|5|3|0||From the furnace in a Cinderwyrm's throat. It has been burning longer than there have been maps.
pale_tine|Pale tine|monster||900|3|4|5|2|0||The Shepherd leaves one for those who only watch. In the dark it gives its own light.
thorn_quill|Thorn quill|monster||32|0.2|0.3|1|12|0||From the hedge on a Thornhide's back. Barbed all the way down.
tine_candelabrum|Tine candelabrum|trade||420|9|10|3|2|0||Five candles on a single point of an Elderhorn's antlers. Halls are planned around such a thing.
spine_needles|Strider needles|tool||64|0.05|0.1|2|10|0||Six needles that never bend. Leather workers pay for them without asking the price.
crag_buckler|Crag buckler|tool||560|6|9|3|1|0||A plate of Cragback hide on an iron frame. Arrows chip, and so do swords.
rime_mantle|Rime mantle|trade||840|5|11|4|1|0||Worn by people who intend to outlive the winter and be looked at while they do.
rime_blade|Rime blade|monster||1050|1.6|3|4|1|0||A sabre-tooth ground to an edge. Wounds from it are cold.
titan_roast|Titan roast|food|dish|230|1.4|2|3|6|5||Slow-roasted for a night, carved with a saw. People travel to say they ate it.
wyrm_lamp|Everburning lamp|monster||1450|2.2|3|5|1|0||A wyrm's ember behind glass. No oil, no wick, no end.
pale_circlet|Pale circlet|trade||1900|0.6|0.6|5|1|0||Bone-white and faintly bright. Those who wear it say that animals no longer mind them.
thorn_comb|Thorn comb|trade||88|0.1|0.2|1|10|0||Carved from quills, one tooth from each.
'''
T=T.strip()+'\n'+open('tools/data/sea_items.txt').read()   # The sea has its own list.
o={}
for l in T.strip().splitlines():
    p=l.split('|'); assert len(p)==12,l
    e=dict(title=p[1],category=p[2],value=float(p[4]),weight=float(p[5]),bulk=float(p[6]),rarity=int(p[7]),stack=int(p[8]),description=p[11])
    if p[3]: e['food']=p[3]
    if float(p[9]): e['spoil_days']=float(p[9])
    if p[10]: e['prep']=p[10].split(',')
    if e['weight']>=20: e['two_handed']=True
    if p[0] in('burnt_food','water','dough','pastry','murky_mixture'): e['sellable']=False
    o[p[0]]=e
s='{\n'+',\n'.join('\t%s: %s'%(json.dumps(k),json.dumps(v)) for k,v in o.items())+'\n}\n'
open('data/items/items.json','w').write(s); print(len(o))
