class_name Gear
extends RefCounted
## Special equipment. It works while it is carried in the pack; carrying two of a kind does not help twice.

const DOES := {
	&"star_blade": "Carry it: your blows cut three quarters deeper.",
	&"ironwood_shield": "Carry it: blows hurt a quarter less.",
	&"trail_boots": "Carry them: you walk and run a tenth faster.",
	&"star_lantern": "Carry it: your lantern shines almost twice as far.",
	&"surveyors_compass": "Carry it: undiscovered places within 350 m show on the compass.",
	&"obsidian_knife": "Carry it: one more hide or cut of meat from every animal.",
	&"leviathan_blade": "Carry it: every blow does double damage.",
	&"fang_blade": "Carry it: your blows cut a fifth deeper.",
	&"divers_hood": "Carry it: breath lasts twice as long under water.",
	&"swim_fins": "Carry them: you swim a third faster.",
	&"tide_lamp": "Carry it: your lantern burns under water.",
	&"brass_astrolabe": "Use it at sea: every place on the sea floor goes onto your chart.",
}


static func carried(game: Gameplay, id: StringName) -> bool:
	return game != null and game.pack.count(id) > 0


## Called now and then by Gameplay.
static func apply(game: Gameplay) -> void:
	var p := game.world.player
	p.combat.edge = 2.0 if carried(game, &"leviathan_blade") else (1.75 if carried(game, &"star_blade") else (1.2 if carried(game, &"fang_blade") else 1.0))
	p.lungs = 0.0 if game.tonics.has(&"gills") else (0.5 if carried(game, &"divers_hood") else 1.0)
	p.fins = 1.33 if carried(game, &"swim_fins") else 1.0
	p.sea_lamp = carried(game, &"tide_lamp")
	p.tread = 1.1 if carried(game, &"trail_boots") else 1.0
	p.lamp = 1.9 if carried(game, &"star_lantern") else 1.0
	p.presence = 0.3 if game.tonics.has(&"veil") else 1.0
