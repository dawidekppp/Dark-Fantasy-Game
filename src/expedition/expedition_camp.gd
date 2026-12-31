class_name ExpeditionCamp
extends RefCounted
## Models of the arrival camp and of the deposits. PlaceLayouts hands these two kinds over.

const WAGON := Vector2(-4.6, -3.4)      ## Local x, z. Local +Z looks into the country.
const WAGON_YAW := 0.5


static func arrival(b: PlaceBuilder) -> void:
	b.lived_in = true
	b.put(&"wagon", WAGON.x, WAGON.y, WAGON_YAW, {reach = 700.0})
	b.put(&"tent_a", 4.4, -3.6, -0.5, {reach = 700.0})
	b.put(&"campfire", 0.6, -0.6)
	b.put(&"cauldron_tripod", 0.6, -0.6)
	b.put(&"log_b", 0.8, 1.5, PI * 0.5, {size = 0.5})
	b.put(&"stool_a", -1.2, -1.0, 0.4)
	b.put(&"crate_a", -2.0, -4.6, 0.3)
	b.put(&"crate_b", -2.4, -5.6, 1.1)
	b.put(&"barrel_a", 2.2, -5.0, 0.0)
	b.put(&"sack_a", -1.6, -3.7, 0.8)
	b.put(&"lamp_post", 3.4, 2.8, 2.4)
	b.put(&"signpost", -3.6, 3.6, 0.3)


## Rocks, trunks or bushes that show from afar where something can be gathered. The pieces come from Loot.
static func lode(b: PlaceBuilder, p: Dictionary) -> void:
	var models: Array = p.models
	var r := b.rng
	for i in r.randi_range(4, 6):
		var a := i * 1.3 + r.randf()
		var d := r.randf_range(0.0, 1.2) if i == 0 else r.randf_range(2.2, 5.6)
		b.put(StringName(models[0] if i < 2 else models[i % models.size()]), cos(a) * d, sin(a) * d, r.randf() * TAU, {size = r.randf_range(0.7, 1.25), sink = 0.12, reach = 420.0})
