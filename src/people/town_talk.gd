class_name TownTalk
extends RefCounted
## What people say when the player speaks to them. Lines depend on job, hour, weather and nearby danger.

const JOB := {
	smith = ["Iron's dear this season. Bring me ore and we both eat.", "A blade is honest. It's the hand you have to watch.", "Mind the sparks."],
	farmer = ["Boar got into the turnips again. Somebody ought to thin them out.", "The soil's black here. Good for roots, bad for sleep.", "If you want venison, go quiet and stay downwind."],
	porter = ["Sacks don't carry themselves.", "My back tells me when it will rain. It's never wrong.", "Need something heavy moved? Everyone does."],
	carpenter = ["Good straight timber comes from the old forest. So do the stories.", "I heard a trunk creak behind me out there. There was no wind.", "Measure twice. The wood remembers."],
	innkeeper = ["Sit, if you're staying. The stew is mostly stew.", "Travellers pay well for a hot meal.", "Someone left without paying. Tall fellow. Very tall."],
	trader = ["Wolf pelts sell in the cold months. Antler sells always.", "I'd stock your shelves before I stocked my own cellar.", "The road north is slow now. Snow, and something under it."],
	water = ["The well's deep. Don't lean.", "Water's sweet today.", "I come early, before the others are awake."],
	idler = ["I have walked half the country. Nobody ever offered me a bed before.", "In my day we burned the hollow trees. All of them.", "When I came here there was one hut. Look at it now."],
}
const ROAD: Array[String] = ["Is there a shop here? I was told there was a shop.", "I saw deer by the road, a whole herd. They ran from something, not from me.", "I'll be over the pass before dark. You should bolt your door.", "Quiet place. Too quiet for me.", "Two days to the next roof. A bowl of something hot would have been worth gold.",
	"You live here alone? Brave, or something else.", "Put up a sign by the road, or people will walk straight past."]
const NIGHT: Array[String] = ["It's late. Bolt the door behind you.", "Did you hear howling, or was that me hoping it wasn't?", "The marsh croaks loudest when something is standing in it."]
const RAIN: Array[String] = ["This rain gets into everything.", "Good weather for staying in."]
const DANGER: Array[String] = ["Get inside!", "There's a beast in the yard!"]


static func traveller(env: EnvironmentController, danger: bool) -> String:
	if danger:
		return "Run!"
	if env.is_night():
		return NIGHT[randi() % NIGHT.size()]
	return RAIN[randi() % RAIN.size()] if env.state.rain > 0.3 and randf() < 0.5 else ROAD[randi() % ROAD.size()]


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
