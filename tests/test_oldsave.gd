extends "res://tests/test_play.gd"
## godot --headless --fixed-fps 60 res://tests/test_oldsave.tscn -- slot=91
## Opens a save that an earlier version wrote, plays on, saves it again and opens that.


func _ready() -> void:
	Session.slot = 91
	var data := SaveManager.read(91)
	if data.is_empty():
		print("no old save in slot 91\nRESULT 1 failures")
		get_tree().quit(1)
		return
	print("written by ", data.get("game", data.get("version", "?")))
	for turn in 2:
		Session.save_data = SaveManager.read(91)
		Session.world_seed = int(Session.save_data.get("seed", 7))
		await _open()
		await _frames(120)
		var g := world.gameplay
		_expect(g.book.tier == 1 and g.shop.furnishing.rooms.has("north"), "the house and its room stand")
		_expect(g.shop.fixtures.size() == 4, "four selling places (%d)" % g.shop.fixtures.size())
		_expect(g.shop.storage.count(&"iron_ore") >= 12 and g.shop.pantry.count(&"venison") == 4, "stores keep their goods")
		_expect(g.shop.pantry.count(&"iron_ore") + g.shop.storage.count(&"iron_ore") + g.shop.delivery.count(&"iron_ore") == 15, "nothing is lost from the pantry that now takes only food")
		_expect(g.pack.count(&"morel") == 5, "the pack")
		_expect(g.shop.fixtures[0].slots[1] != null and g.shop.fixtures[0].slots[1].id == &"idol" or g.book.sold.has(&"idol"), "goods on the shelf")
		_expect(g.book.price(&"bread") == 21 and g.book.reputation > 150.0 and g.journeys.trips == 3, "prices, reputation, journeys")
		_expect(g.property.built_count() == 4 and g.property.find("shed").level == 1, "buildings, all at the first level")
		if turn == 0:
			g.shop.customers.quick_visit()
			g.ui.open_ledger("Sales")
			await _frames(2)
			g.ui.open_ledger("Customers")
			await _frames(2)
			g.ui.close()
			world.save_game(false)
			world.queue_free()
			await _frames(3)
	SaveManager.erase(91)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)
