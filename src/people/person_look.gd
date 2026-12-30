class_name PersonLook
extends RefCounted
## Puts a person together from the parts in people.glb. The same seed and role always give the same person.

const MODEL := "res://assets/models/people/people.glb"
const SKIN: Array[Color] = [Color("d8b8a2"), Color("cfae96"), Color("dfc3b0"), Color("c2a086"), Color("a98468"), Color("d2b09c"), Color("8c6850")]
const HAIR: Array[Color] = [Color("2a1d14"), Color("4a3220"), Color("6d4a2a"), Color("8a6a3c"), Color("17120f"), Color("7a3a1c"), Color("5a4a3a")]
const GREY: Array[Color] = [Color("a39c92"), Color("c9c4ba"), Color("7d766e")]
const CLOTH: Array[Color] = [Color("6b5a44"), Color("4f5a4a"), Color("5a4238"), Color("7a6a4e"), Color("44505c"), Color("6e4a3a"), Color("585048"), Color("7c7362"), Color("3f4a3c"), Color("5f3a34")]
const FINE: Array[Color] = [Color("5a1f22"), Color("23395a"), Color("2f4a34"), Color("4a2a52"), Color("7a5a20")]
const PALE: Array[Color] = [Color("a89c86"), Color("948a7a"), Color("8a7d66"), Color("b0a898")]
const OUTFITS := {
	villager = [["Outfit_tunic", "Outfit_farmer", "Outfit_worker"], ["Outfit_dress", "Outfit_dress_apron", "Outfit_shawl"]],
	worker = [["Outfit_worker", "Outfit_farmer"], ["Outfit_dress_apron"]],
	merchant = [["Outfit_robe", "Outfit_traveller"], ["Outfit_shawl", "Outfit_dress"]],
	noble = [["Outfit_robe"], ["Outfit_shawl"]],
	traveller = [["Outfit_traveller"], ["Outfit_traveller"]],
	guard = [["Outfit_guard"], ["Outfit_guard"]],
}


## Everything that defines a person's appearance. Can be stored in a save or changed before build().
static func random(look_seed: int, role := &"villager") -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([look_seed, "look"])
	var woman := r.randf() < (0.2 if role == &"guard" else 0.5)
	var old := r.randf() < (0.0 if role == &"guard" else 0.2)
	var set_name := role if OUTFITS.has(role) else &"villager"
	var outfits: Array = OUTFITS[set_name][1 if woman else 0]
	var fine := role in [&"noble", &"merchant"]
	var look := {
		woman = woman, old = old, outfit = outfits[r.randi() % outfits.size()],
		head = ("Head_f3" if old else ["Head_f1", "Head_f2"][r.randi() % 2]) if woman else ("Head_m4" if old else ["Head_m1", "Head_m2", "Head_m3"][r.randi() % 3]),
		hair = ["Hair_bun", "Hair_braid", "Hair_long", "Hair_braid"][r.randi() % 4] if woman else ("Hair_ring" if old and r.randf() < 0.6 else ["Hair_short", "Hair_long", "Hair_wild", "Hair_short"][r.randi() % 4]),
		beard = "", hat = "",
		height = r.randf_range(0.90, 0.97) if woman else r.randf_range(0.95, 1.05), width = r.randf_range(0.94, 1.10),
		skin = SKIN[r.randi() % SKIN.size()], hair_color = (GREY if old else HAIR)[r.randi() % (GREY.size() if old else HAIR.size())],
		cloth_a = (FINE if fine else CLOTH)[r.randi() % (FINE.size() if fine else CLOTH.size())], cloth_b = CLOTH[r.randi() % CLOTH.size()],
		walk = "walk_old" if old else ("walk_f" if woman else "walk"),
	}
	if look.outfit in ["Outfit_farmer", "Outfit_worker"]:
		look.cloth_a = PALE[r.randi() % PALE.size()]
	if look.outfit == "Outfit_dress_apron":
		look.cloth_b = PALE[r.randi() % PALE.size()]
	if role == &"guard":
		look.cloth_a = Color("4a1a1c")
		look.cloth_b = Color("4a4238")
		look.hat = "Hat_helm" if r.randf() < 0.8 else ""
	elif woman:
		look.hat = "Hat_scarf" if r.randf() < 0.35 else ""
	else:
		if r.randf() < 0.65:
			look.beard = ["Beard_short", "Beard_full", "Beard_mous"][r.randi() % 3]
		if r.randf() < 0.4 or (look.outfit == "Outfit_farmer" and r.randf() < 0.6):
			look.hat = "Hat_straw" if look.outfit == "Outfit_farmer" else ("Hat_hood" if role == &"traveller" else "Hat_cap")
	if look.hat in ["Hat_hood", "Hat_helm", "Hat_scarf"] and look.hair != "Hair_braid":
		look.hair = ""
	if look.hat in ["Hat_cap", "Hat_straw"]:
		look.hair = "Hair_ring" if not look.hair.is_empty() else ""
	return look


static func player() -> Dictionary:
	return {outfit = "Outfit_player", head = "Head_m1", hair = "Hair_short", beard = "Beard_short", hat = "Hat_hood", height = 1.0, width = 1.0, skin = SKIN[1], hair_color = HAIR[1],
		cloth_a = Color("6a5844"), cloth_b = Color("5c604e"), walk = "walk"}


## Returns the model with only the wanted parts, tinted and ready to animate.
static func build(look: Dictionary, props: Array[String] = []) -> Node3D:
	var root: Node3D = (load(MODEL) as PackedScene).instantiate()
	var keep: Array[String] = [look.outfit, look.head, look.hair, look.beard, look.hat]
	keep.append_array(props)
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not String(mi.name) in keep:
			mi.free()
			continue
		for t: Array in [["tint_a", look.cloth_a], ["tint_b", look.cloth_b], ["tint_skin", look.skin], ["tint_hair", look.hair_color]]:
			mi.set_instance_shader_parameter(t[0], (t[1] as Color).srgb_to_linear())   # Instance values are not converted by the engine.
		if String(mi.name).begins_with("Prop_"):
			mi.visible = false
	MaterialLibrary.apply(root)
	root.scale = Vector3(look.height * look.width, look.height, look.height * look.width)
	return root

