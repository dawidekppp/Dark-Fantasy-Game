class_name Traveller
extends RefCounted
## Somebody on the road past the player's land. Most walk on. Some stop and look, some ask for goods, some come in.

enum Step { ROAD, LOOK, IN_SHOP, AWAY }

var body: Villager
var aim := "pass"                   ## pass, look, ask, buy
var type := "villager"              ## Kind of customer, see CustomerTypes.
var item: StringName = &""          ## What they ask for.
var side := 1.0                     ## 1 = comes from the east.
var step := Step.ROAD
var way: Array[Vector3] = []
var wait := 0.0
var spoken := false
