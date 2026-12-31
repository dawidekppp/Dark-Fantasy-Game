class_name PlaceInfo
extends RefCounted
## What the map, the journal and the villagers know about each kind of place. Danger 0 = quiet, 3 = come armed.

const KINDS := {
	settlement = ["Your land", "home", 0, "Home. Everything here is what you built."],
	arrival = ["Camp", "home", 0, "The wagon waits here to take you home."],
	lode = ["Rich spot", "crystal", 0, "More of it in one place than you will find in a day of walking."],
	hamlet = ["Fishing hamlet", "house", 0, "A few families who live off the sea. They buy what they cannot make."],
	merchant_camp = ["Merchant camp", "tent", 0, "Traders rest here between journeys. They pay well for rare things."],
	temple = ["Ancient temple", "temple", 2, "Columns around a black pool. Offerings were left here for centuries."],
	giant_bones = ["Giant remains", "bones", 1, "Something enormous lay down here and never got up."],
	cave_rock = ["Cave", "cave", 1, "Dry, dark, and used by somebody not long ago."],
	cave_ice = ["Ice cave", "cave", 1, "Blue light comes from the walls. It is colder inside than outside."],
	cave_sea = ["Sea cave", "cave", 1, "Smugglers kept a boat here once."],
	farmstead = ["Abandoned farm", "house", 1, "The fields went wild and the mill stopped turning."],
	watchtower = ["Watchtower", "tower", 0, "Climb it to see the land around."],
	ruin_tower = ["Ruined tower", "tower", 1, "The stair still holds. Mostly."],
	ruin_arch = ["Ruined gate", "ruin", 1, "A gate without walls. Whatever it kept out is long inside."],
	stone_circle = ["Stone circle", "stones", 1, "The candles are fresh. Nobody admits to lighting them."],
	graveyard = ["Graveyard", "grave", 1, "Rows of stones, some leaning, some moved."],
	battlefield = ["Battlefield", "swords", 1, "Nobody came back to bury them."],
	swamp_hut = ["Swamp hut", "house", 1, "A crooked house on stilts, still warm."],
	ruin_cabin = ["Cabin", "house", 1, "A trapper's cabin. The trapper is elsewhere."],
	ruin_house = ["Ruined house", "ruin", 1, "Burned or emptied. Look around the walls."],
	shrine = ["Shrine", "shrine", 0, "A small roof over a small god."],
	camp = ["Deserted camp", "tent", 1, "The ashes are cold and the packs were left behind."],
	shipwreck = ["Shipwreck", "wreck", 1, "The tide has not finished with her."],
	castle = ["Ruined castle", "castle", 3, "Walls, towers and a keep whose stair still climbs to the old wall walk. Something keeps the court at night."],
	lost_village = ["Lost village", "ruin", 2, "A whole village, left in one night. The well rope is cut."],
	lighthouse = ["Lighthouse", "light", 0, "A lamp for ships that rarely come. The gallery shows half the coast."],
	mine = ["Old mine", "mine", 2, "Rails, a cart full of ore, and veins that were never worked out."],
	lab_ruin = ["Abandoned laboratory", "flask", 3, "The great still is lit, though nobody tends it. Formula pages lie among the glass."],
	great_tree = ["Hollow giant", "tree", 1, "A dead tree as wide as a house, with a shrine inside. Rare flowers grow on its roots."],
	nest = ["Monster nest", "nest", 3, "Eggs the size of barrels. The mother is never far."],
	crystals = ["Crystal field", "crystal", 1, "Stones that glow after dark. Good ones can be carried away."],
	aqueduct = ["Broken aqueduct", "ruin", 0, "It carried water to a city nobody can name."],
	sunken_ship = ["Sunken ship", "wreck", 2, "She went down whole and broke on the bottom. The captain's cabin is still shut tight. Something long lives in the hull."],
	drowned_ruin = ["Drowned ruin", "ruin", 1, "Streets and an altar, under water since before anybody counted."],
	sea_grotto = ["Sea grotto", "cave", 1, "A low way in, then a hall with air in it. Somebody dry once hid something here."],
	pearl_bed = ["Pearl bed", "crystal", 0, "Giant clams, each with its mouth open. Be quick with your hands."],
	sea_vein = ["Drowned vein", "crystal", 1, "Ore lies open on the sea floor, washed clean. It only wants breath."],
	sea_gate = ["Sea gate", "stones", 1, "An arch of living rock. A box lies under it, where a rope once held it."],
	vent_field = ["Smoking floor", "flask", 1, "Chimneys of hot stone in the dark. Black glass grows around them."],
	whale_fall = ["Whale fall", "bones", 1, "A whale came down here and fed the deep for a hundred years."],
	landing = ["Boat landing", "boat", 0, "A jetty with a boat that anybody may use."],
	barrow = ["Burial mound", "grave", 2, "A green hill with a stone door. The passage is low, and it goes a long way in."],
	cavern = ["Great cavern", "cave", 2, "Halls under the hill, joined by passages. Light falls in through a hole in the roof."],
	old_fort = ["Ruined fort", "castle", 2, "The walls were broken from the inside. The graves behind them are neat."],
	broken_bridge = ["Broken bridge", "ruin", 1, "Two banks, two ramps and nothing in between. Somebody left a chest where the road ends."],
	lost_expedition = ["Lost expedition", "tent", 1, "Tents, instruments and an open journal. They meant to be back before dark."],
	hidden_glen = ["Hidden glen", "tree", 0, "A ring of birches and more flowers than the season allows. Nothing here runs from you at first."],
	overgrown_shrine = ["Overgrown shrine", "shrine", 1, "A stone face as high as a house. The forest is halfway through swallowing it."],
	ziggurat = ["Stepped temple", "temple", 3, "Black steps to a roof of gold. The door is not at the top."],
	cloister = ["Ruined abbey", "temple", 2, "A covered walk round a garden gone wild, and the west front of a church without a church."],
	sunken_ruin = ["Sunken ruin", "ruin", 2, "Columns up to their knees in mud. It is still going down."],
	crater = ["Fallen star", "crystal", 1, "Trees lie flat, all pointing away. The thing in the middle is still warm."],
	cache = ["Hidden cache", "mine", 0, "Fresh earth, a cairn, a forgotten spade."],
	moonwell = ["Moonwell", "stones", 0, "The water shows the moon, even at noon. Those who drink are mended."],
	bloom = ["Great bloom", "flask", 0, "Everything flowers at once here, once in a lifetime. The rare ones too."],
	motherlode = ["Mother lode", "mine", 0, "A vein so rich that whoever found it did not dare to go home for tools."],
	steam_vents = ["Steam vents", "flask", 1, "The ground breathes out. Sulphur, black glass, and warmth in the worst weather."],
}
const DANGER: Array[String] = ["Quiet", "Keep your eyes open", "Dangerous", "Do not go unarmed"]


static func title(type: String) -> String:
	return KINDS[type][0] if KINDS.has(type) else type.capitalize()


static func icon(type: String) -> String:
	return KINDS[type][1] if KINDS.has(type) else "ruin"


static func danger(type: String) -> int:
	return KINDS[type][2] if KINDS.has(type) else 1


static func text(type: String) -> String:
	return KINDS[type][3] if KINDS.has(type) else ""


## "north-east" and so on. North is -Z.
static func bearing(from: Vector2, to: Vector2) -> String:
	const NAMES: Array[String] = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	var a := atan2(to.x - from.x, -(to.y - from.y))
	return NAMES[posmod(roundi(a / (TAU / 8.0)), 8)]


static func distance_text(m: float) -> String:
	return "%d m" % (roundi(m / 10.0) * 10) if m < 1000.0 else "%.1f km" % (m / 1000.0)


## Small ink drawing for the map, about r pixels in each direction.
static func draw(c: CanvasItem, what: String, p: Vector2, r: float, ink: Color) -> void:
	var poly := func(pts: Array) -> void:
		var out := PackedVector2Array()
		for q: Vector2 in pts:
			out.append(p + q * r)
		c.draw_colored_polygon(out, ink)
	var line := func(a: Vector2, b: Vector2, w := 0.2) -> void:
		c.draw_line(p + a * r, p + b * r, ink, maxf(w * r, 1.2), true)
	match what:
		"home":
			poly.call([Vector2(-1, 0), Vector2(0, -1.05), Vector2(1, 0)])
			poly.call([Vector2(-0.75, 0), Vector2(0.75, 0), Vector2(0.75, 0.9), Vector2(-0.75, 0.9)])
		"house":
			poly.call([Vector2(-0.9, -0.1), Vector2(0, -0.8), Vector2(0.9, -0.1), Vector2(0.65, -0.1), Vector2(0.65, 0.7), Vector2(-0.65, 0.7), Vector2(-0.65, -0.1)])
		"tent":
			poly.call([Vector2(-1, 0.7), Vector2(0, -0.8), Vector2(1, 0.7), Vector2(0.3, 0.7), Vector2(0, 0.1), Vector2(-0.3, 0.7)])
		"temple":
			poly.call([Vector2(-1, -0.3), Vector2(0, -0.95), Vector2(1, -0.3)])
			for x: float in [-0.7, 0.0, 0.7]:
				line.call(Vector2(x, -0.25), Vector2(x, 0.65), 0.26)
			line.call(Vector2(-1, 0.75), Vector2(1, 0.75), 0.24)
		"tower", "light":
			poly.call([Vector2(-0.45, -0.5), Vector2(0.45, -0.5), Vector2(0.6, 0.9), Vector2(-0.6, 0.9)])
			poly.call([Vector2(-0.65, -0.95), Vector2(0.65, -0.95), Vector2(0.65, -0.45), Vector2(-0.65, -0.45)])
			if what == "light":
				for s: float in [-1.0, 1.0]:
					line.call(Vector2(s * 0.8, -0.7), Vector2(s * 1.35, -0.95), 0.16)
					line.call(Vector2(s * 0.8, -0.6), Vector2(s * 1.35, -0.4), 0.16)
		"castle":
			for x: float in [-0.75, 0.75]:
				poly.call([Vector2(x - 0.32, -0.8), Vector2(x + 0.32, -0.8), Vector2(x + 0.32, 0.8), Vector2(x - 0.32, 0.8)])
			poly.call([Vector2(-0.5, -0.2), Vector2(0.5, -0.2), Vector2(0.5, 0.8), Vector2(-0.5, 0.8)])
			line.call(Vector2(0, -1.2), Vector2(0, -0.2), 0.14)
		"cave", "mine":
			c.draw_arc(p + Vector2(0, 0.5) * r, r * 0.8, PI, TAU, 14, ink, maxf(r * 0.4, 1.5), true)
			if what == "mine":
				line.call(Vector2(-0.45, 0.6), Vector2(0.45, -0.1), 0.16)
				line.call(Vector2(0.45, 0.6), Vector2(-0.45, -0.1), 0.16)
		"bones":
			for i in 4:
				c.draw_arc(p + Vector2(-0.75 + i * 0.5, 0.2) * r, r * 0.5, PI * 1.05, PI * 1.75, 8, ink, maxf(r * 0.16, 1.2), true)
			line.call(Vector2(-1, -0.3), Vector2(0.9, -0.3), 0.18)
		"stones":
			for x: float in [-0.75, 0.0, 0.75]:
				line.call(Vector2(x, 0.7), Vector2(x * 0.9, -0.7 if x == 0.0 else -0.3), 0.36)
		"grave", "shrine":
			line.call(Vector2(0, -0.9), Vector2(0, 0.8), 0.26)
			line.call(Vector2(-0.5, -0.35), Vector2(0.5, -0.35), 0.24)
			if what == "shrine":
				line.call(Vector2(-0.8, -0.6), Vector2(0, -1.15), 0.18)
				line.call(Vector2(0.8, -0.6), Vector2(0, -1.15), 0.18)
		"swords":
			line.call(Vector2(-0.8, 0.8), Vector2(0.8, -0.8), 0.2)
			line.call(Vector2(0.8, 0.8), Vector2(-0.8, -0.8), 0.2)
			line.call(Vector2(-0.75, 0.3), Vector2(-0.3, 0.75), 0.16)
			line.call(Vector2(0.75, 0.3), Vector2(0.3, 0.75), 0.16)
		"wreck", "boat":
			poly.call([Vector2(-1, 0.1), Vector2(1, 0.1), Vector2(0.55, 0.7), Vector2(-0.55, 0.7)])
			line.call(Vector2(0, 0.1), Vector2(0.45 if what == "wreck" else 0.0, -0.95), 0.16)
			if what == "boat":
				poly.call([Vector2(0.12, -0.85), Vector2(0.8, -0.1), Vector2(0.12, -0.1)])
		"flask":
			poly.call([Vector2(-0.18, -0.9), Vector2(0.18, -0.9), Vector2(0.18, -0.25), Vector2(0.75, 0.75), Vector2(-0.75, 0.75), Vector2(-0.18, -0.25)])
		"tree":
			c.draw_circle(p + Vector2(0, -0.35) * r, r * 0.68, ink)
			line.call(Vector2(0, 0), Vector2(0, 0.95), 0.34)
		"nest":
			c.draw_arc(p, r * 0.85, 0.1, PI - 0.1, 14, ink, maxf(r * 0.34, 1.5), true)
			for x: float in [-0.35, 0.35]:
				c.draw_circle(p + Vector2(x, 0.05) * r, r * 0.33, ink)
		"crystal":
			poly.call([Vector2(0, -1.05), Vector2(0.4, -0.3), Vector2(0.2, 0.8), Vector2(-0.2, 0.8), Vector2(-0.4, -0.3)])
			line.call(Vector2(0.45, 0.8), Vector2(0.85, -0.2), 0.24)
			line.call(Vector2(-0.45, 0.8), Vector2(-0.8, 0.0), 0.2)
		_:
			poly.call([Vector2(-0.9, 0.75), Vector2(-0.9, -0.2), Vector2(-0.5, -0.6), Vector2(-0.35, 0.2), Vector2(0.2, 0.1), Vector2(0.35, -0.9), Vector2(0.85, -0.5), Vector2(0.85, 0.75)])
