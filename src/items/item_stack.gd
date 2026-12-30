class_name ItemStack
extends RefCounted
## Some pieces of one item. Quality runs from 0 to 1, freshness falls to 0 as food spoils.

const TIERS: Array[String] = ["Poor", "Plain", "Good", "Fine", "Superb"]
const TIER_COLORS: Array[Color] = [Color(0.55, 0.42, 0.36), Color(0.72, 0.70, 0.64), Color(0.55, 0.70, 0.42), Color(0.42, 0.62, 0.82), Color(0.92, 0.72, 0.32)]
const TIER_VALUE: Array[float] = [0.6, 1.0, 1.25, 1.6, 2.2]

var id: StringName
var count := 1
var quality := 0.4
var fresh := 1.0
var prep: StringName = &""        ## "", chop or grind.
var prep_quality := 0.0


static func make(item: StringName, n := 1, q := 0.4) -> ItemStack:
	var s := ItemStack.new()
	s.id = item
	s.count = n
	s.quality = clampf(q, 0.0, 1.0)
	return s


func def() -> ItemDef:
	return Items.of(id)


func copy(n := -1) -> ItemStack:
	var s := ItemStack.make(id, count if n < 0 else n, quality)
	s.fresh = fresh
	s.prep = prep
	s.prep_quality = prep_quality
	return s


static func tier_of(q: float) -> int:
	return clampi(int(q * 5.0), 0, 4)


func tier() -> int:
	return tier_of(quality)


func title() -> String:
	var t := def().title
	return "Chopped " + t.to_lower() if prep == &"chop" else ("Ground " + t.to_lower() if prep == &"grind" else t)


func weight() -> float:
	return def().weight * count


func bulk() -> float:
	return def().bulk * count


## Fair price of one piece in this condition.
func unit_value() -> float:
	return def().value * TIER_VALUE[tier()] * freshness_factor()


func freshness_factor() -> float:
	return lerpf(0.15, 1.0, smoothstep(0.0, 0.55, fresh))


func fresh_name() -> String:
	if def().spoil_days <= 0.0:
		return ""
	return "Spoiled" if fresh <= 0.0 else ("Stale" if fresh < 0.3 else ("Fading" if fresh < 0.6 else "Fresh"))


func can_merge(o: ItemStack) -> bool:
	return id == o.id and prep == o.prep and tier() == o.tier() and absf(fresh - o.fresh) < 0.25 and (fresh > 0.0) == (o.fresh > 0.0)


## Takes as many pieces from `o` as fit and averages the condition. Returns how many moved.
func absorb(o: ItemStack, limit := 9999) -> int:
	var n := mini(mini(o.count, limit), def().stack - count)
	if n <= 0:
		return 0
	var t := float(n) / (count + n)
	quality = lerpf(quality, o.quality, t)
	fresh = lerpf(fresh, o.fresh, t)
	prep_quality = lerpf(prep_quality, o.prep_quality, t)
	count += n
	o.count -= n
	return n


## Ages food. `rate` is 1 at room temperature and lower in cold storage.
func age(hours: float, rate := 1.0) -> void:
	if def().spoil_days > 0.0:
		fresh = maxf(fresh - hours * rate / (def().spoil_days * 24.0), 0.0)


func to_dict() -> Dictionary:
	var d := {id = String(id), n = count, q = snappedf(quality, 0.001)}
	if fresh < 1.0:
		d.f = snappedf(fresh, 0.0001)
	if prep != &"":
		d.p = String(prep)
		d.pq = snappedf(prep_quality, 0.001)
	return d


## Null when the item no longer exists, so old saves survive removed items.
static func from_dict(d: Dictionary) -> ItemStack:
	if not Items.has(StringName(d.get("id", ""))):
		return null
	var s := make(StringName(d.id), int(d.n), d.q)
	s.fresh = d.get("f", 1.0)
	s.prep = StringName(d.get("p", ""))
	s.prep_quality = d.get("pq", 0.0)
	return s
