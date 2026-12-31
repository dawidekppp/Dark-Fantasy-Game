class_name LedgerPanel
extends GamePanel
## The shop's books: today, prices, supplies and improvements.

var page := "Overview"
var trade := ""                    ## Staff page: trade somebody is wanted for.
var _tabs := HBoxContainer.new()
var _page := VBoxContainer.new()
var _scroll: ScrollContainer


func fill() -> void:
	_tabs.add_theme_constant_override("separation", 6)
	body.add_child(_tabs)
	_page.add_theme_constant_override("separation", 10)
	_scroll = GamePanel.scroll(_page, 600, 1100)
	body.add_child(_scroll)
	refresh()


func refresh() -> void:
	var book := game.book
	sub.text = "%s   %d coins" % [ShopBook.RANKS[book.rank()], book.money]
	GamePanel.clear(_tabs)
	for t: String in ["Overview", "Prices", "Sales", "Customers", "Supplies", "Improvements", "Works", "Staff"]:
		var b := GamePanel.small_button(t, func() -> void:
			page = t
			_scroll.scroll_vertical = 0
			refresh(), 118)
		b.disabled = page == t
		_tabs.add_child(b)
	GamePanel.clear(_page)
	call("_show_" + page.to_lower())


func _row(columns: Array, widths: Array, color := UiKit.BONE, size_px := 21) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	for i in columns.size():
		if columns[i] is Control:
			h.add_child(columns[i])
		else:
			var l := UiKit.label(str(columns[i]), size_px, color)
			l.custom_minimum_size.x = widths[i]
			l.clip_text = i > 0
			h.add_child(l)
	return h


func _icon(id: StringName, px := 46.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Items.icon(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(px, px)
	return t


func _show_overview() -> void:
	var book := game.book
	var d := book.today()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 40)
	_page.add_child(h)
	for e: Array in [["Earned today", d.income], ["Pieces sold", d.sold], ["Visitors", d.visits], ["Bought something", "%d%%" % roundi(100.0 * d.buyers / maxf(d.visits, 1))], ["Spent today", d.spent]]:
		var v := VBoxContainer.new()
		v.add_child(UiKit.label(str(e[1]), 40, UiKit.GOLD, true))
		v.add_child(UiKit.label(e[0], 19, UiKit.DIM))
		h.add_child(v)
	var rep := HBoxContainer.new()
	rep.add_theme_constant_override("separation", 14)
	rep.add_child(UiKit.label("Reputation", 21))
	rep.add_child(GamePanel.bar(book.rank_progress(), UiKit.GOLD, 420))
	var next := "The best there is" if book.rank() == ShopBook.RANKS.size() - 1 else "%d of %d to %s" % [book.reputation, ShopBook.RANK_AT[book.rank() + 1], ShopBook.RANKS[book.rank() + 1]]
	rep.add_child(UiKit.label(next, 20, UiKit.DIM))
	_page.add_child(rep)
	_page.add_child(UiKit.label("Everybody asks for %s today." % {dish = "warm meals", herb = "herbs", mushroom = "mushrooms", berry = "berries", medicine = "medicine", material = "raw materials", mineral = "ore and stone", animal = "hides and horn", tool = "tools", trade = "household goods"}.get(String(book.fashion), String(book.fashion)), 21, UiKit.MOSS))
	if book.days.size() > 1:
		var chart := IncomeChart.new()
		chart.days = book.days.slice(-14)
		_page.add_child(UiKit.label("Income of the last days", 21, UiKit.BONE))
		_page.add_child(chart)
	_page.add_child(UiKit.label("Lately", 25, UiKit.GOLD, true))
	for i in mini(book.log_lines.size(), 9):
		_page.add_child(UiKit.label(book.log_lines[-1 - i], 19, UiKit.BONE if i < 3 else UiKit.DIM))
	if book.log_lines.is_empty():
		_page.add_child(UiKit.label("Nobody has come by yet. Stock the shelves and turn the sign at the door.", 20, UiKit.DIM))


func _show_prices() -> void:
	var book := game.book
	var ids := {}
	for f in game.shop.fixtures:
		for s in f.slots:
			if s:
				ids[s.id] = ids.get(s.id, 0) + s.count
	for id in book.sold:
		if not ids.has(id):
			ids[id] = 0
	if ids.is_empty():
		_page.add_child(UiKit.label("Put goods on a shelf first.", 21, UiKit.DIM))
		return
	_page.add_child(_row(["", "Product", "On shelves", "Sold", "Earned", "Price at plain quality"], [46, 250, 110, 80, 90, 300], UiKit.DIM, 19))
	var sorted := ids.keys()
	sorted.sort_custom(func(a: StringName, b: StringName) -> bool: return Items.of(a).title < Items.of(b).title)
	for id: StringName in sorted:
		var e: Dictionary = book.sold.get(id, {n = 0, income = 0})
		_page.add_child(_row([_icon(id), Items.of(id).title, ids[id], e.n, e.income, ShelfPanel.price_row(book, id, refresh)], [46, 250, 110, 80, 90, 300]))


## Every sale of the last days, newest first, and which goods carry the shop.
func _show_sales() -> void:
	var book := game.book
	if book.sales.is_empty():
		_page.add_child(UiKit.label("Nothing sold yet. Every sale is written down here.", 21, UiKit.DIM))
		return
	var by := {}
	var total := 0
	for e in book.sales:
		by[e.id] = by.get(e.id, 0) + int(e.coins)
		total += int(e.coins)
	var ids := by.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return by[a] > by[b])
	_page.add_child(UiKit.label("Best sellers", 25, UiKit.GOLD, true))
	for id: String in ids.slice(0, 5):
		var h := _row([_icon(StringName(id), 40.0), Items.of(StringName(id)).title], [40, 250])
		h.add_child(GamePanel.bar(float(by[id]) / by[ids[0]], UiKit.GOLD, 460))
		h.add_child(UiKit.label("%d coins, %d%% of your trade" % [by[id], roundi(100.0 * by[id] / maxf(total, 1))], 19, UiKit.DIM))
		_page.add_child(h)
	_page.add_child(UiKit.label("Sales", 25, UiKit.GOLD, true))
	_page.add_child(_row(["When", "Customer", "", "Goods", "Quality", "Coins"], [130, 300, 40, 270, 120, 130], UiKit.DIM, 19))
	for i in mini(book.sales.size(), 60):
		var e: Dictionary = book.sales[-1 - i]
		var who: String = e.who if e.who != "" else "At the coin box"
		var kind: String = CustomerTypes.all()[e.type].title.to_lower() if CustomerTypes.all().has(e.type) else "customer"
		_page.add_child(_row(["Day %d, %d:%02d" % [int(e.d), int(e.h), int(fposmod(e.h, 1.0) * 60.0)], "%s, %s" % [who, kind], _icon(StringName(e.id), 34.0), "%d x %s" % [int(e.n), Items.of(StringName(e.id)).title.to_lower()], ItemStack.TIERS[int(e.q)], "%d%s" % [int(e.coins), " and %d tip" % int(e.tip) if int(e.tip) > 0 else ""]], [130, 300, 34, 270, 120, 130], UiKit.BONE if i % 2 == 0 else Color(UiKit.BONE, 0.8), 19))


## Who comes, what they can pay, what they missed, and the faces that came back.
func _show_customers() -> void:
	var book := game.book
	_page.add_child(UiKit.label("Known faces", 25, UiKit.GOLD, true))
	if book.guests.is_empty():
		_page.add_child(UiKit.label("Nobody has come back yet. People return when they leave content: fair prices, good quality, quick service.", 20, UiKit.DIM))
	for g: Dictionary in book.guests.slice(0, 8):
		var h := _row([g.name, CustomerTypes.called(g.type, g.temper)], [230, 230])
		h.add_child(GamePanel.bar(g.mood, UiKit.MOSS if g.mood > 0.55 else UiKit.GOLD, 110))
		h.add_child(UiKit.label("%d visits, spent %d coins%s" % [int(g.visits), int(g.spent), ", likes " + Items.of(StringName(g.likes)).title.to_lower() if g.likes != "" and Items.has(StringName(g.likes)) else ""], 19, UiKit.DIM))
		_page.add_child(h)
	var h2 := HBoxContainer.new()
	h2.add_theme_constant_override("separation", 60)
	_page.add_child(h2)
	for part: Array in [["Asked for and not found", book.asked, func(k: Variant) -> String: return CustomerFlow.word_for(StringName(k)).capitalize()], ["Why goods stayed on the shelf", book.turned, func(k: Variant) -> String: return "\"%s\"" % k]]:
		var v := VBoxContainer.new()
		v.custom_minimum_size.x = 480
		v.add_child(UiKit.label(part[0], 25, UiKit.GOLD, true))
		var d: Dictionary = part[1]
		var keys := d.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return d[a] > d[b])
		for k: Variant in keys.slice(0, 6):
			v.add_child(UiKit.label("%s   %d" % [part[2].call(k), d[k]], 20))
		if keys.is_empty():
			v.add_child(UiKit.label("Nothing noted.", 20, UiKit.DIM))
		h2.add_child(v)
	_page.add_child(UiKit.label("Who walks this road", 25, UiKit.GOLD, true))
	for k: String in CustomerTypes.all():
		var t: Dictionary = CustomerTypes.all()[k]
		var open := int(t.rank) <= game.shop.customers.fame()
		var wants: Dictionary = t.wants
		var keys := wants.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return wants[a] > wants[b])
		_page.add_child(_row([t.title, "%d to %d coins" % [int(t.purse[0]), int(t.purse[1])] if open else "", ("Looks for " + ", ".join(keys.slice(0, 4).map(func(w: String) -> String: return CustomerFlow.word_for(StringName(w.trim_prefix("#")))))) if open else "Comes once you are a %s" % ShopBook.RANKS[int(t.rank)].to_lower()], [150, 190, 700], UiKit.BONE if open else UiKit.DIM, 20))
	_page.add_child(UiKit.label("What kind of people they are", 25, UiKit.GOLD, true))
	for k: String in CustomerTypes.tempers():
		var t := CustomerTypes.temper(k)
		if t.title != "":
			_page.add_child(_row([t.title, t.about], [150, 860], UiKit.BONE, 20))


func _show_supplies() -> void:
	_page.add_child(UiKit.label("The carrier leaves ordered goods in the crate on the porch before dawn. Paid in advance.", 21, UiKit.DIM))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 34)
	g.add_theme_constant_override("v_separation", 6)
	_page.add_child(g)
	for k: String in Shop.SUPPLIES:
		var id := StringName(k)
		var n: int = game.shop.ordered.get(id, 0)
		var h := _row([_icon(id), Items.of(id).title, "%d coins" % game.shop.supply_price(id)], [46, 160, 82])
		for q: int in [1, 5]:
			var b := GamePanel.small_button("+%d" % q, func() -> void:
				if game.shop.buy_supply(id, q):
					game.sound(&"coins")
				else:
					game.world.hud.toast("Not enough coins.")
				refresh(), 50)
			b.disabled = game.book.money < game.shop.supply_price(id) * q
			h.add_child(b)
		h.add_child(UiKit.label("%d coming" % n if n > 0 else "", 20, UiKit.MOSS))
		g.add_child(h)


func _show_works() -> void:
	StaffList.works(_page, game)


func _show_staff() -> void:
	StaffList.staff(_page, game, trade)


func _show_improvements() -> void:
	var book := game.book
	for k: String in ShopBook.UPGRADES:
		var id := StringName(k)
		var u: Dictionary = ShopBook.UPGRADES[k]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		var v := VBoxContainer.new()
		v.custom_minimum_size.x = 780
		v.add_child(UiKit.label(u.title, 24, UiKit.GOLD if not book.has(id) else UiKit.MOSS))
		v.add_child(UiKit.label(u.text, 20, UiKit.DIM))
		h.add_child(v)
		if book.has(id):
			h.add_child(UiKit.label("Yours", 21, UiKit.MOSS))
		else:
			var why := "%d coins" % u.cost
			if book.rank() < u.rank:
				why = "Needs %s" % ShopBook.RANKS[u.rank].to_lower()
			elif book.tier < int(u.get("tier", 0)):
				why = "Needs a larger shop"
			elif u.has("needs") and not book.has(StringName(u.needs)):
				why = "Needs %s" % ShopBook.UPGRADES[u.needs].title.to_lower()
			var b := GamePanel.small_button(why, func() -> void:
				if book.buy_upgrade(id):
					game.sound(&"coins")
				refresh(), 230)
			b.disabled = not book.can_buy(id)
			h.add_child(b)
		_page.add_child(h)


class IncomeChart extends Control:
	var days: Array = []
	var _font := UiKit.body_font()

	func _init() -> void:
		custom_minimum_size = Vector2(1040, 130)

	func _draw() -> void:
		var top := 1.0
		for d: Dictionary in days:
			top = maxf(top, d.income)
		draw_line(Vector2(0, 104), Vector2(size.x, 104), Color(UiKit.DIM, 0.5))
		for i in days.size():
			var h: float = 84.0 * days[i].income / top
			var x := i * 74.0
			draw_rect(Rect2(x, 104 - h, 52, h), Color(UiKit.GOLD, 0.95 if i == days.size() - 1 else 0.55))
			draw_string(_font, Vector2(x, 124), "Day %d" % days[i].day, HORIZONTAL_ALIGNMENT_CENTER, 52, 16, UiKit.DIM)
			draw_string(_font, Vector2(x, 98 - h), str(days[i].income), HORIZONTAL_ALIGNMENT_CENTER, 52, 17, UiKit.BONE)
