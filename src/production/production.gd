class_name Production
extends Node
## The business beyond the counter: owns the workplaces and the staff, pays wages and upkeep, moves time forward.
## What each trade does lives in WorkDuties, haulage in Haulage. Bodies and routes belong to Townsfolk,
## which asks post_of() where a hired person should stand.

signal changed

const STAFF_MAX: Array[int] = [2, 4, 7, 10, 15]
const STEP := 5.0

var game: Gameplay
var works: Dictionary[String, Workplace] = {}
var people: Dictionary[int, Worker] = {}     ## Everybody who works here or asks for work today, by number.
var applicants: Array[int] = []
var duties := WorkDuties.new()
var haulage := Haulage.new()
var _met := 0                                ## Numbers given out so far.


func setup(g: Gameplay) -> void:
	game = g
	for k: String in WorksData.works():
		works[k] = Workplace.create(g, k)
	duties.setup(self)
	haulage.setup(self)


func staff() -> Array[Worker]:
	var out: Array[Worker] = []
	for w: Worker in people.values():
		if w.hired():
			out.append(w)
	return out


func crew_of(place: String) -> Array[Worker]:
	return staff().filter(func(w: Worker) -> bool: return w.place == place)


## Nobody stays without a bed, and an unknown shop does not draw many.
func staff_limit() -> int:
	return mini(STAFF_MAX[game.book.rank()], game.property.beds())


## Somebody who heard of the place and asks for work.
func meet(job := "") -> Worker:
	var w := Worker.create(game.world.data.world_seed, _met, job if job != "" else Townsfolk.JOBS[hash([game.world.data.world_seed, _met]) % Townsfolk.JOBS.size()])
	people[_met] = w
	applicants.append(_met)
	_met += 1
	return w


func _new_applicants() -> void:
	for id in applicants:
		if people.has(id) and not people[id].hired():
			if people[id].resident:
				people[id].resident.plan = ""
				if people[id].resident.body == null:
					game.world.townsfolk.residents.erase(people[id].resident)
				else:
					continue   # Still on their way out.
			people.erase(id)
	applicants = applicants.filter(func(i: int) -> bool: return people.has(i) and not people[i].hired())
	var room := staff_limit() - staff().size()
	for i in mini(room, 1 + game.book.rank() / 2) - applicants.size():
		meet()
	if not applicants.is_empty():
		game.world.hud.toast("Somebody is on the way to ask you for work. They will wait by the notice board.")


func wages() -> int:
	return staff().reduce(func(a: int, w: Worker) -> int: return a + w.wage(), 0)


func upkeep() -> int:
	return works.values().reduce(func(a: int, p: Workplace) -> int: return a + p.upkeep(), 0)


static func place_of(trade: String) -> String:
	for k: String in WorksData.works():
		if WorksData.works()[k].trade == trade:
			return k
	return ""


## Empty text when this person can start in that trade today.
func hire_problem(w: Worker, trade: String) -> String:
	var place := place_of(trade)
	if staff().size() >= staff_limit():
		return "No free bed. Build a cottage" if game.property.beds() <= staff().size() else "Your name draws %d people at most" % staff_limit()
	if place != "" and not works[place].owned:
		return "Needs the %s" % String(works[place].def.title).to_lower()
	if place != "" and crew_of(place).size() >= works[place].crew_size():
		return "The %s is fully staffed" % String(works[place].def.title).to_lower()
	if game.book.money < w.wage(trade):
		return "Not enough coins for the first day"
	return ""


func hire(w: Worker, trade: String) -> bool:
	if w.hired() or hire_problem(w, trade) != "":
		return false
	w.trade = trade
	w.place = place_of(trade)
	w.hired_on = game.world.env.day
	w.owed = 0
	w.act = {}
	applicants.erase(w.id)
	game.count("hired")
	game.book.spend(w.wage())
	game.book.note("%s works for you now as a %s." % [w.name, String(WorksData.trades()[trade].title).to_lower()])
	_reroute(w)
	changed.emit()
	return true


func dismiss(w: Worker) -> void:
	w.act = _finish_first(w)
	for s: ItemStack in w.goods.stacks.duplicate():   # Goods on the way are not lost.
		game.shop.delivery.add(s)
	w.goods.stacks.clear()
	w.trade = ""
	w.place = ""
	w.act = {}
	applicants.append(w.id)   # They leave in the evening unless you change your mind.
	_reroute(w)
	changed.emit()


## Nobody walks away from a half-made piece: it is finished before they go.
func _finish_first(w: Worker) -> Dictionary:
	if w.act.has("craft"):
		w.act.t = 1.0
		duties.work(w, 0.0, 12.0, true)
	return {}


func _reroute(w: Worker) -> void:
	if w.resident:
		w.resident.plan = ""


# ---------------------------------------------------------------- time

## `dh` is the in-game time that passed, also after sleeping.
func advance(dh: float) -> void:
	var now := game.world.env.day * 24.0 + game.world.env.hour
	game.alchemy.flask.steady = 0.0 if works.alchemy.level < 2 else 1.0
	var left := minf(dh, 48.0) * 60.0
	var skipped := dh > 0.5
	while left > 0.0:
		var step := minf(left, STEP)
		var hour := fposmod(now - left / 60.0, 24.0)
		_step(step, hour, skipped)
		left -= step


func _step(dt: float, hour: float, skipped: bool) -> void:
	game.alchemy.flask.advance(dt)
	var rain: bool = game.world.env.state.rain > 0.3
	for p: Workplace in works.values():
		for i in p.open_beds():
			var b := p.beds[i]
			var c := WorksData.craft(p.id, b.crop) if b.crop != &"" else null
			b.advance(dt / WorksData.DAY_SECONDS, c.work / p.speed() if c else 1.0, rain and p.id == "field")
	for w in staff():
		if w.plan_at(hour) == "work":
			duties.work(w, dt, hour, skipped)


func morning(day: int) -> void:
	var paid := 0
	for p: Workplace in works.values():
		p.paid = game.book.money >= p.upkeep()
		if p.paid and p.upkeep() > 0:
			game.book.spend(p.upkeep())
			paid += p.upkeep()
		elif not p.paid:
			game.book.note("No coins for the upkeep of the %s. It stays closed today." % String(p.def.title).to_lower())
	for w in staff():
		if w.hired_on >= day:
			continue
		if game.book.money >= w.wage():
			game.book.spend(w.wage())
			paid += w.wage()
			w.owed = 0
			continue
		w.owed += 1
		if w.owed >= 2:
			game.book.note("%s waited two days for wages and left." % w.name)
			game.world.hud.toast("%s has left your service. No wages for two days." % w.name)
			dismiss(w)
		else:
			game.book.note("%s got no wages today." % w.name)
	if paid > 0:
		game.book.note("Wages and upkeep: %d coins." % paid)
	_new_applicants()
	changed.emit()


# ---------------------------------------------------------------- places and bodies

## Somebody watches: the work waits until the person has really walked there.
func at_post(w: Worker, key: String, skipped := false) -> bool:
	if skipped or w.body() == null:
		return true
	var r := w.resident
	return r.plan == "work" and r.arrived and r.spot.get("key", "") == key


## Where a hired person belongs now: {key, pos, yaw, pose, tool, carry, hidden}
func post_of(w: Worker) -> Dictionary:
	return duties.post_of(w)


## The shop door opens for staff as it does for customers.
func staff_at(p: Vector3, reach := 1.7) -> bool:
	for w in staff():
		if w.body() and w.body().walking and w.body().global_position.distance_to(p) < reach:
			return true
	return false


func to_dict() -> Dictionary:
	var d := {works = {}, staff = [], asking = [], met = _met}
	for k: String in works:
		d.works[k] = works[k].to_dict()
	for w: Worker in people.values():
		if w.hired():
			var e := w.to_dict()
			e.job = w.job
			d.staff.append(e)
		elif w.id in applicants:
			d.asking.append({id = w.id, job = w.job, skills = w.skills.duplicate()})
	d.shelves = duties.shelves_to_dict()
	return d


func from_dict(d: Dictionary) -> void:
	for k: String in d.get("works", {}):
		if works.has(k):
			works[k].from_dict(d.works[k])
	_met = int(d.get("met", 0))
	for list: String in ["staff", "asking"]:
		for e: Dictionary in d.get(list, []):
			var w := Worker.create(game.world.data.world_seed, int(e.id), e.get("job", "idler"))
			w.from_dict(e)
			people[w.id] = w
			if list == "asking":
				applicants.append(w.id)
	duties.shelves_from_dict(d.get("shelves", {}))
	changed.emit()
