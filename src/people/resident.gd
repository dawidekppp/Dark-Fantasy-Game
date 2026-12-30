class_name Resident
extends RefCounted
## Who a person in town is and what they do at which hour. Townsfolk turns this into walking and working.

var id := 0
var role := &"villager"
var job := ""                       ## smith, farmer, porter, carpenter, innkeeper, trader, guard, water, idler, visitor
var home := {}
var work := {}
var shift := 0.0                    ## Personal offset in hours, so nobody moves in lockstep.
var body: Villager
var plan := ""                      ## sleep, work, meal, social, leave
var spot := {}                      ## pos, yaw, pose, hidden
var arrived := false
var errand := 0.0                   ## Seconds until the next break from standing still.
var carrying_back := false
var greeted := -100.0
var line := 0
var leaves_at := INF                ## Visitors only, in game seconds.
var foe: Creature
var strike := 0.0
var worker: Worker                  ## Set when the player has hired this person.


func wanted_plan(hour: float, wet: bool) -> String:
	if worker and worker.hired():
		return worker.plan_at(hour)
	if job == "visitor":
		return "leave" if leaves_at <= 0.0 else "visit"
	var h := fposmod(hour + shift, 24.0)
	if job == "guard":   # Two watches, so the gate is manned day and night.
		var day_watch := id % 2 == 0
		if (h > 6.0 and h < 18.5) == day_watch:
			return "work"
		return "social" if h > 18.5 and h < 21.0 else "sleep"
	if h < 6.3 or h > 21.7:
		return "sleep"
	if h < 7.2:
		return "social" if job in ["water", "idler"] else "sleep"
	if h > 12.0 and h < 13.1:
		return "meal"
	if h < 18.2:
		return "shelter" if wet and job in ["farmer", "idler", "water"] else ("social" if job == "idler" else "work")
	return "shelter" if wet else ("meal" if id % 3 == 0 else "social")
