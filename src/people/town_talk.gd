class_name TownTalk
extends RefCounted
## What people say when the player speaks to them. Lines depend on job, hour, weather and nearby danger.

const JOB := {
	smith = ["Iron's dear this season. Bring me ore and we both eat.", "A blade is honest. It's the hand you have to watch.", "Mind the sparks."],
	farmer = ["Boar got into the turnips again. Somebody ought to thin them out.", "The soil's black here. Good for roots, bad for sleep.", "If you want venison, go quiet and stay downwind."],
	porter = ["Sacks don't carry themselves.", "My back tells me when it will rain. It's never wrong.", "Need something heavy moved? Everyone does."],
	carpenter = ["Good straight timber comes from the old forest. So do the stories.", "I heard a trunk creak behind me out there. There was no wind.", "Measure twice. The wood remembers."],
	innkeeper = ["Sit, if you're staying. The stew is mostly stew.", "Travellers pay well for a hot meal. You could do the same, with a kitchen.", "Someone left without paying. Tall fellow. Very tall."],
	trader = ["Wolf pelts sell in the cold months. Antler sells always.", "I'd stock your shelves before I stocked my own cellar.", "The road north is slow now. Snow, and something under it."],
	guard = ["Keep your lantern lit after dark. Wolves think twice about fire.", "If a boar scrapes the ground, you are already too close.", "Nothing gets past this gate. Nothing small."],
	water = ["The well's deep. Don't lean.", "Water's sweet today.", "I come early, before the queue and the gossip."],
	idler = ["I've walked these lanes for sixty years. They keep moving.", "In my day we burned the hollow trees. All of them.", "You opened the shop! We wondered if anyone would."],
	visitor = ["Is there a shop here? I was told there was a shop.", "I saw deer by the road, a whole herd. They ran from something, not from me.", "I'll be gone before dark. You should want to be, too."],
}
const NIGHT: Array[String] = ["It's late. Bolt the door behind you.", "Did you hear howling, or was that me hoping it wasn't?", "The marsh croaks loudest when something is standing in it."]
const RAIN: Array[String] = ["This rain gets into everything.", "Good weather for staying in."]
const DANGER: Array[String] = ["Get inside!", "There's a beast in the village!"]


static func line_for(r: Resident, env: EnvironmentController, danger: bool) -> String:
	if danger:
		return DANGER[r.id % DANGER.size()]
	r.line += 1
	if env.is_night() and r.line % 2 == 1:
		return NIGHT[(r.id + r.line) % NIGHT.size()]
	if env.state.rain > 0.3 and r.line % 3 == 1:
		return RAIN[(r.id + r.line) % RAIN.size()]
	var lines: Array = JOB.get(r.job, JOB.idler)
	return lines[(r.id + r.line) % lines.size()]
