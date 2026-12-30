class_name Resident
extends RefCounted
## Somebody who lives and works on the player's land, or waits there for a day because they look for work.
## Townsfolk turns the plan of the hour into walking and working.

var id := 0
var role := &"villager"
var job := ""                       ## What they did before: smith, farmer, porter, ...
var home := {}                      ## door, inside, yaw. Empty for people who only ask for work.
var body: Villager
var plan := ""                      ## sleep, work, meal, social, seek, leave
var spot := {}                      ## pos, yaw, pose, hidden
var arrived := false
var line := 0
var worker: Worker


func wanted_plan(hour: float) -> String:
	if worker.hired():
		return worker.plan_at(hour)
	return "seek" if hour > 7.5 and hour < 17.5 else "leave"
