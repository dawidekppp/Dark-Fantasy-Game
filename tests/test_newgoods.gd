extends "res://tests/test_works.gd"
## godot --headless --fixed-fps 60 res://tests/test_newgoods.tscn -- part=cook|brew|craft [from=0] [to=99]
## Makes every dish, every potion and every craft of the game with the real pots, the real furnace and the real hands.

var _from := 0
var _to := 999


func _ready() -> void:
	var part := "cook"
	for a in OS.get_cmdline_user_args():
		match a.get_slice("=", 0):
			"part": part = a.get_slice("=", 1)
			"from": _from = int(a.get_slice("=", 1))
			"to": _to = int(a.get_slice("=", 1))
	Session.slot = 98
	SaveManager.erase(98)
	Session.world_seed = 7
	await _open()
	_bind()
	await _frames(150)
	world.env.hour = 9.0
	world.env.set_weather(&"clear", true)
	g.book.money = 5000
	g.book.reputation = 900.0
	await call("_" + part)
	SaveManager.erase(98)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


## A part as the player lays it down: the right kind, chopped or ground when the recipe wants that.
func _piece(part: Dictionary) -> ItemStack:
	for id: StringName in Items.all():
		if RecipeDef.fits(part, id):
			var s := ItemStack.make(id, int(part.n), 0.7)
			if part.get("prep", "") != "":
				s.prep = StringName(part.prep)
				s.prep_quality = 0.9
			return s
	return null


func _cook() -> void:
	var k := g.shop.kitchen
	for r: RecipeDef in Recipes.all().values().slice(_from, _to):
		var spot := String(r.vessel)
		if not k.vessels.has(spot):
			_expect(false, "%s wants the unknown vessel %s" % [r.id, spot])
			continue
		var v: KitchenVessel = k.vessels[spot]
		v.empty()
		var fits := true
		for part in r.need:
			var s := _piece(part)
			fits = fits and s != null and v.accepts(s)
			if s:
				v.add(s)
		var knew := g.known.has(r.id)
		if v.kind == &"bowl":
			v.stir(6.0)
		for i in 6000:
			if v.kind == &"bowl" or v.t >= 1.08:
				break
			v.advance(0.1, r.heat)
			if r.stir and i % 20 == 0:
				v.stir(0.8)
			if r.turn and v.turned_at < 0.0 and v.t > 0.5:
				v.turn()
		var res := k.serve(spot)
		var made: ItemStack = res.stack
		_expect(fits and made != null and made.id == r.id and made.quality > 0.5 and g.known.has(r.id), "%s from the %s: %s%s" % [r.title, spot, "%d x, quality %.2f" % [made.count, made.quality] if made else "nothing", "" if knew else ", now in the book"])


func _brew() -> void:
	var lab := _own("alchemy", 3)
	for p: PotionDef in Alchemy.potions().values().slice(_from, _to):
		lab.input.stacks.clear()
		lab.output.stacks.clear()
		lab.input.add(ItemStack.make(p.base, 2, 0.6))
		lab.input.add(ItemStack.make(&"firewood", 6, 0.5))
		g.ui.open_lab()
		await _frames(4)
		var a := g.ui.station as AlchemyView
		var f := g.alchemy.flask
		f.clear()
		for id: StringName in p.usual if p.mash.is_empty() else p.mash:
			var n := int(p.usual.get(id, 0)) if p.mash.is_empty() else int(p.mash[id])
			if p.mash.is_empty():   # The mortar takes every reagent.
				a.mortar = ItemStack.make(id, n, 0.7)
				for i in 500:
					a.grind(0.05)
				a.tip()
			else:
				f.add(ItemStack.make(id, n, 0.7))
		a.pour(p.base)
		a.stoke(&"firewood")
		_expect(f.potion() != null and f.potion().id == p.id, "%s: the usual mixture turns towards it" % p.title())
		var waited := 0
		var mid := (p.band.x + p.band.y) * 0.5
		while f.t < 1.05 and waited < 15000:
			if f.fuel < 1.0:
				a.stoke(&"firewood")
			if f.fire < mid - 0.03:
				f.bellows(1.0 / 60.0)
			elif f.fire > mid + 0.03:
				f.damper(1.0 / 60.0)
			waited += 1
			await get_tree().process_frame
		a.bottle()
		var got := lab.output.count(p.id) + g.pack.count(p.id)
		_expect(got >= p.makes, "  %d x %s after %.0f s, quality %.2f" % [got, p.title(), waited / 60.0, lab.output.stacks[0].quality if not lab.output.stacks.is_empty() else -1.0])
		g.pack.remove_id(p.id, 99)
		g.ui.close()
		await _frames(2)


func _craft() -> void:
	var all: Array = WorksData.crafts().values().filter(func(c: CraftDef) -> bool: return not c.works in ["field", "greenhouse", "bench", "kitchen", "alchemy"])
	for c: CraftDef in all.slice(_from, _to):
		if not prod.works.has(c.works):
			_expect(false, "%s is made at the unknown %s" % [c.id, c.works])
			continue
		var p := _own(c.works, 3)
		p.input.stacks.clear()
		p.output.stacks.clear()
		g.pack.stacks.clear()
		p.input.add(ItemStack.make(&"firewood", 4, 0.5))
		for part in c.parts:
			var s := _piece(part)
			p.input.add(s)
		g.ui.open_craft(c.works)
		await _frames(3)
		var v := g.ui.station as CraftView
		if v == null or not v.begin(c):
			_expect(false, "%s: cannot be begun at the %s" % [c.title(), c.works])
			g.ui.close()
			continue
		var t := 0.0
		var h := v.hands
		while h and not h.is_done() and t < 240.0:
			t += 1.0 / 60.0
			match h.mode:
				"drag": h.move(1.5 / 60.0, 1.0 / 60.0)
				"turn": h.move(0.8 / 60.0, 1.0 / 60.0)
				"beat":
					if (h.side > 0.0 and h.marker() > 0.93) or (h.side < 0.0 and h.marker() < 0.07):
						v.strike()
				_:
					if h.mode == "forge" and h.heat < 0.6:
						h.reheat(0.05)
					elif absf(h.marker() - 0.5) < 0.05:
						v.strike()
			await get_tree().process_frame
		await _frames(3)
		var got := p.output.count(c.id) + g.pack.count(c.id)
		_expect(got >= c.makes, "%s at the %s: %d in %.0f s" % [c.title(), c.works, got, t])
		g.ui.close()
		await _frames(2)
