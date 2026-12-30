class_name Worker
extends RefCounted
## A hired hand: what they can do, what they earn, what they are doing right now.
## Works without a body, so the business also runs while the player is far away.

const OWN_CRAFT := {smith = ["smith"], farmer = ["farmer", "gardener", "miller"], porter = ["carrier", "builder", "sawyer"], trader = ["cashier", "weaver"], carpenter = ["builder", "carpenter", "sawyer", "tanner"], water = ["carrier", "cook"], idler = ["gatherer", "alchemist"]}
const LOAD := 45.0                 ## Litres in one trip.

var id := -1                       ## Same number as the resident of Townsfolk.
var name := ""
var job := ""                      ## What they did before.
var skills: Dictionary[String, float] = {}
var shift := 0.0                   ## Personal offset in hours.
var trade := ""                    ## "" = not hired.
var place := ""                    ## Workplace id for trades that have one.
var task := "timber"               ## Gatherers: what to look for.
var fill := true                   ## Shopkeepers: also use empty places.
var hired_on := 0
var owed := 0                      ## Days without wages.
var act := {}                      ## Current piece of work. Depends on the trade.
var goods := Inventory.new("Load", LOAD)
var pieces := 0
var note := ""
var resident: Resident


static func create(world_seed: int, n: int, was: String) -> Worker:
	var w := Worker.new()
	w.id = n
	w.job = was
	var look_seed := hash([world_seed, n, "person"])
	w.name = PersonNames.pick(look_seed, PersonLook.random(look_seed, Townsfolk.role_of(was)).woman)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, n, "hands"])
	w.shift = rng.randf_range(-0.3, 0.3)
	for t: String in WorksData.trades():
		w.skills[t] = clampf(rng.randf_range(0.05, 0.38) + (0.3 if t in OWN_CRAFT.get(was, []) else 0.0), 0.0, 0.8)
	return w


func hired() -> bool:
	return trade != ""


func skill(t := "") -> float:
	return skills.get(t if t != "" else trade, 0.1)


static func skill_name(s: float) -> String:
	return ["Clumsy", "Beginner", "Able", "Skilled", "Master"][clampi(int(s * 5.0), 0, 4)]


func wage(t := "") -> int:
	var k := t if t != "" else trade
	return roundi(float(WorksData.trades()[k].pay) * (0.7 + skill(k)))


## Pieces of work per second compared with an average hand.
func pace() -> float:
	return 0.6 + 0.65 * skill()


func learn(amount: float) -> void:
	skills[trade] = minf(skills[trade] + amount * (1.0 - skills[trade]), 0.98)


## Where the day has them: work, meal, social or sleep. Gatherers stay out until they are done.
func plan_at(hour: float) -> String:
	if act.get("phase", "") == "out":
		return "work"
	var h := fposmod(hour + shift, 24.0)
	if h < 6.6 or h > 21.7:
		return "sleep"
	if h < 7.4:
		return "social"
	if h > 12.0 and h < 13.0:
		return "meal"
	return "work" if h < 18.4 else ("meal" if id % 3 == 0 else "social")


func body() -> Villager:
	return resident.body if resident else null


func to_dict() -> Dictionary:
	return {id = id, trade = trade, place = place, task = task, fill = fill, hired_on = hired_on, owed = owed, skills = skills.duplicate(), act = act.duplicate(true), goods = goods.to_dict(), pieces = pieces}


func from_dict(d: Dictionary) -> void:
	trade = d.get("trade", "")
	place = d.get("place", "")
	task = d.get("task", "timber")
	fill = d.get("fill", true)
	hired_on = int(d.get("hired_on", 0))
	owed = int(d.get("owed", 0))
	for k: String in d.get("skills", {}):
		if skills.has(k):
			skills[k] = d.skills[k]
	act = d.get("act", {})
	for k: String in ["bed", "slot", "n"]:   # JSON only knows floats.
		if act.has(k):
			act[k] = int(act[k])
	goods.from_dict(d.get("goods", {}))
	pieces = int(d.get("pieces", 0))
