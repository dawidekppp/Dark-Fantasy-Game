class_name Flask
extends RefCounted
## The flask over the furnace: base, reagents, fire, heat and how the brew came along. Numbers only.

signal turned                      ## The mixture has become something.

const SPACE := 9                   ## Pieces that fit in.

var base: StringName = &""
var base_quality := 0.4
var solids: Dictionary[StringName, int] = {}
var essence := Vector3.ZERO
var quality := 0.0                 ## Average of the reagents.
var ground := 0.0                  ## Average grinding, 0 = whole pieces.
var fire := 0.0                    ## What the coals give, 0..1.
var heat := 0.05                   ## What the flask feels.
var fuel := 0.0                    ## Seconds of fire left.
var t := 0.0                       ## 1 = done.
var good := 0.0                    ## Seconds at the right heat.
var bad := 0.0
var steady := 0.0                  ## 0 plain furnace, 1 best glass.
var _told := false
var _wobble := 0.0


func count() -> int:
	return solids.values().reduce(func(a: int, b: int) -> int: return a + b, 0)


func is_empty() -> bool:
	return base == &"" and solids.is_empty()


func pour_base(s: ItemStack) -> void:
	base = s.id
	base_quality = s.quality


func add(s: ItemStack) -> void:
	var n := count()
	var k := s.count
	essence += Alchemy.reagents().get(s.id, Vector3.ZERO) * Alchemy.strength(s) * k
	quality = (quality * n + s.quality * s.freshness_factor() * k) / (n + k)
	ground = (ground * n + (s.prep_quality if s.prep == &"grind" else 0.0) * k) / (n + k)
	solids[s.id] = solids.get(s.id, 0) + k
	t *= 0.6   # Something new disturbs what was forming.
	_told = false


func potion() -> PotionDef:
	return Alchemy.find(base, essence, solids) if base != &"" else null


func bellows(delta: float) -> void:
	if fuel > 0.0:
		fire = minf(fire + delta * 0.42, 1.0)


func damper(delta: float) -> void:
	fire = maxf(fire - delta * 0.5, 0.0)


func advance(delta: float) -> void:
	fuel = maxf(fuel - delta, 0.0)
	fire = maxf(fire - delta * (0.035 * (1.0 - 0.5 * steady) if fuel > 0.0 else 0.12), 0.0)
	_wobble += delta
	var draught := 0.035 * (1.0 - 0.6 * steady) * sin(_wobble * 0.9) * sin(_wobble * 0.37 + 1.0) if fire > 0.02 else 0.0
	heat = lerpf(heat, clampf(0.03 + fire * 0.97 + draught, 0.0, 1.0), 1.0 - exp(-delta * 0.42))
	if is_empty() or base == &"" or solids.is_empty():
		return
	var p := potion()
	if p == null:
		t = minf(t + delta * maxf(heat - 0.1, 0.0) / 40.0, 0.95)   # It simmers, but nothing forms.
		return
	if heat >= p.band.x and heat <= p.band.y:
		t += delta / p.time
		good += delta
	elif heat > p.band.y:
		t += delta / p.time * 0.6
		bad += delta * (1.0 + (heat - p.band.y) * 8.0)
	else:
		t += delta / p.time * 0.12
		bad += delta * (0.35 if t > 0.03 else 0.0)
	if t >= 1.0 and not _told:
		_told = true
		turned.emit()


## Empties the flask. {stack, potion, notes, score}
func pour_off(level: int) -> Dictionary:
	var p := potion()
	var notes := PackedStringArray()
	var out := {stack = null, potion = null, notes = notes}
	if solids.is_empty():
		notes.append("There is nothing in the flask but its base.")
		return out
	if p == null or t < 0.85 or t > 2.6:
		notes.append("The parts pull in different directions, or are too weak. Nothing formed." if p == null else ("Too early. It had only begun to turn." if t < 1.0 else "Boiled down to tar."))
		out.stack = ItemStack.make(&"murky_mixture", 1, 0.1)
		clear()
		return out
	var purity := 1.0 if not p.mash.is_empty() else clampf((essence.normalized().dot(p.aim) - Alchemy.MATCH) / (0.995 - Alchemy.MATCH), 0.0, 1.0)
	var care := good / maxf(good + bad, 0.1)
	var timing := clampf(1.0 - maxf(t - 1.35, 0.0) * 1.3 - maxf(1.0 - t, 0.0) * 4.0, 0.0, 1.0)
	var score := 0.03 + purity * 0.2 + quality * 0.2 + base_quality * 0.05 + care * 0.28 + timing * 0.1 + (ground if p.mash.is_empty() else 1.0) * 0.14
	var n := p.makes + (1 if level >= 3 else 0)
	if p.power > 0.0 and essence.length() > p.power * 1.9:
		n += 1
		notes.append("Strong enough to fill one more bottle.")
	if purity < 0.5:
		notes.append("Something in it pulls away from the rest.")
	if care < 0.6:
		notes.append("The heat ran away with it." if heat > p.band.y else "Keep the heat inside the mark for longer.")
	if ground < 0.4 and p.mash.is_empty():
		notes.append("Finer powder would give up more.")
	if timing < 0.6:
		notes.append("It stood too long after it had turned." if t > 1.0 else "Taken off a little early.")
	out.stack = ItemStack.make(p.id, n, clampf(score, 0.03, 1.0))
	out.potion = p
	clear()
	return out


func clear() -> void:
	base = &""
	solids.clear()
	essence = Vector3.ZERO
	quality = 0.0
	ground = 0.0
	t = 0.0
	good = 0.0
	bad = 0.0
	_told = false


func state_text() -> String:
	if is_empty():
		return "The flask is empty"
	if base == &"":
		return "Dry powder. It needs a base"
	if solids.is_empty():
		return "Clear %s" % Items.of(base).title.to_lower()
	if potion() == null:
		return "Cloudy. Nothing is forming"
	return "It begins to turn" if t < 0.5 else ("Turning" if t < 1.0 else ("Clear and bright. Pour it off" if t < 1.4 else ("Losing its strength" if t < 2.0 else "Thick and dark")))


func to_dict() -> Dictionary:
	return {base = String(base), bq = base_quality, solids = solids.duplicate(), e = [essence.x, essence.y, essence.z], q = quality, ground = ground, fire = fire, heat = heat, fuel = fuel, t = t, good = good, bad = bad}


func from_dict(d: Dictionary) -> void:
	base = StringName(d.get("base", ""))
	base_quality = d.get("bq", 0.4)
	solids.clear()
	for k: String in d.get("solids", {}):
		solids[StringName(k)] = int(d.solids[k])
	var e: Array = d.get("e", [0, 0, 0])
	essence = Vector3(e[0], e[1], e[2])
	quality = d.get("q", 0.0)
	ground = d.get("ground", 0.0)
	fire = d.get("fire", 0.0)
	heat = d.get("heat", 0.05)
	fuel = d.get("fuel", 0.0)
	t = d.get("t", 0.0)
	good = d.get("good", 0.0)
	bad = d.get("bad", 0.0)
	_told = t >= 1.0
