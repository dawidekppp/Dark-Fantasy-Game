class_name SpeciesDef
extends Resource
## One kind of creature. Files live in data/creatures.

enum Temper { TIMID, TERRITORIAL, PREDATOR, AMBUSHER, BIRD }
enum Hours { ANY, DAY, NIGHT }
## TINY insects and mice, SMALL up to a fox, MEDIUM up to a bear, LARGE up to 6 m, HUGE taller than trees, LEGENDARY one of a kind.
## HUGE and LEGENDARY never come out of the ordinary spawning: Giants (land) or their own system places them.
enum Size { TINY, SMALL, MEDIUM, LARGE, HUGE, LEGENDARY }

const SIZE_NAMES: Array[String] = ["Tiny", "Small", "Medium", "Large", "Huge", "Legendary"]

@export var id := &""
@export var title := ""
@export var models: Array[StringName] = []            ## Picked in turn for the members of a group.
@export var temper := Temper.TIMID
@export var size_class := Size.MEDIUM
@export_multiline var note := ""                      ## What the journal says about it. Empty = made up from the numbers.

@export_group("Where and when")
@export var biomes: Dictionary[int, float] = {}       ## WorldData.Biome -> relative frequency.
@export var hours := Hours.ANY
@export var group := Vector2i(1, 1)
@export var chance := 1.0                             ## Below 1 makes a species rare even where it belongs.
@export var settlement_distance := 180.0
@export var near_water := false
@export var altitude := Vector2(-100, 1000)

@export_group("Senses")
@export var sight := 40.0
@export var alarm := 20.0                             ## Timid animals run and territorial ones attack inside this distance.
@export var prey: Array[StringName] = []
@export var fears: Array[StringName] = []

@export_group("Body")
@export var radius := 0.4
@export var height := 1.0
@export var health := 40.0
@export var model_scale := 1.0                        ## Giants are modelled small and drawn this many times larger. All other numbers are real metres.
@export var turn_rate := 5.0
@export var walk_factor := 1.0
@export var run_factor := 1.0
@export var swims := false
@export var footfall := 0.0                           ## Above 0 the ground shakes: 1 is a very heavy step.

@export_group("Fighting")
@export var damage := 0.0
@export var reach := 1.4                              ## Measured from the edge of the body.
@export var strike_time := 0.5                        ## Moment of the attack clip when it lands, 0..1.
@export var cooldown := 1.6
@export var flee_below := 0.25                        ## Share of health at which it gives up.
@export var chase_time := 14.0
@export var venom := 0.0                              ## Damage per second after a bite, for half a minute.

@export_group("Yield")
@export var drops: Dictionary[StringName, Vector3] = {}   ## Item id -> least, most, chance.
@export var voice := &""                              ## Prefix of the sound files.
@export var voice_pitch := 1.0


func is_giant() -> bool:
	return size_class >= Size.HUGE
