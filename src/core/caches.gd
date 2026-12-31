class_name Caches
extends RefCounted
## Meshes, materials and textures kept in static variables. They have to go before the engine stops its worker threads:
## freed later, a shader can wait forever for a finished thread and the game never closes.
## Add every new static cache of graphics resources here.


static func release() -> void:
	FoodLook._chunk = null
	FoodLook._mat = null
	MaterialLibrary._cache.clear()
	VegetationLibrary._meshes.clear()
	VegetationLibrary._shapes.clear()
	ModelSpawner._shapes.clear()
	ModelSpawner._dead.clear()
	SeaGarden._meshes.clear()
	Items._icons.clear()
	UiKit._theme = null
	Effects._flame_mat = null
	Effects._soft = null
	Effects._smoke_process = null
	Effects._smoke_mesh = null
	Effects._spark_process = null
	Effects._spark_mesh = null
