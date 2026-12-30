class_name BiomeDef
extends Resource
## Data for one biome. Files live in data/biomes and are indexed by WorldData.Biome.

@export var id := 0
@export var title := ""
@export_multiline var description := ""

@export_group("Ground")
@export var ground_primary := 0           ## Index into the ground texture array.
@export var ground_secondary := 0
@export_range(0.0, 1.0) var secondary_amount := 0.35
@export var ground_accent := 0            ## Third layer, used in patches.
@export var ground_tint := Color.WHITE

@export_group("Vegetation")
@export_range(0.0, 1.0) var tree_density := 0.0     ## Chance that a tree slot is used at full forest density.
@export_range(0.0, 1.0) var tree_clumping := 0.5    ## 0 = even, 1 = strongly grouped with clearings.
@export var trees: Dictionary[StringName, float] = {}
@export var edge_trees: Dictionary[StringName, float] = {}     ## Young growth where the forest thins out.
@export var tree_scale := Vector2(0.8, 1.2)
@export var undergrowth: Dictionary[StringName, float] = {}   ## Expected count per 64 m chunk.
@export var grass: Dictionary[StringName, float] = {}
@export_range(0.0, 1.0) var grass_density := 0.0
@export var grass_tint := Color.WHITE

@export_group("Atmosphere")
@export var fog_color := Color(0.5, 0.55, 0.6)
@export var fog_density := 0.0009
@export var height_fog := 0.0
@export var light_tint := Color.WHITE
@export var light_energy := 1.0
@export var ambience: StringName = &"wind"

@export_group("Gameplay")
@export var temperature := 12.0           ## Degrees Celsius at noon.
@export var move_factor := 1.0            ## Ground speed multiplier.
@export var weather: Dictionary[StringName, float] = {}
