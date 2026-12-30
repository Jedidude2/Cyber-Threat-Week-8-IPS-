class_name TradePage
extends BagPage
## Trading, on one person's own screen: what you have that they want on the left, what they have on the right, and a card
## about whatever you are on. It opens in the bag screen, see trader.gd. Money belongs to the crew, so both players' screens agree.
##
## One press buys or sells one, the second button does more. Fish count whether they are on your string, alive in a tub in
## your arms or in a live well on the raft. A treasure is sold straight out of your hands, and it asks you twice.

const LEAST := 12 ## slots on each side, empty ones too
const FEW := 5 ## how many the second button buys

var trader: Trader

var _have: Array[Dictionary] = [] # what is in each slot on the left: {"sort", "kind", "n", "price", ...}
var _get: Array[Dictionary] = []
var _sure := &"" # a treasure that has been asked about once
var _money := 0.0 # what the counter shows. It runs after the real one
var _change := 0
var _change_time := 0.0
var _quiet := 0.0 # seconds before they remark on anything again

@onready var mine: SlotGrid = $Mine
@onready var theirs: SlotGrid = $Theirs
@onready var tags: Control = $Tags


func _ready() -> void:
	card = $Card
	grids = [mine, theirs]
	tags.draw.connect(_draw_tags)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE


func enter() -> void:
	_money = Crew.of(self).money
	Crew.of(self).money_changed.connect(_on_money)
	_fill()
	if on == null:
		on = mine if not _have.is_empty() else theirs
	super()


func leave() -> void:
	if Crew.of(self).money_changed.is_connected(_on_money):
		Crew.of(self).money_changed.disconnect(_on_money)


func _on_money(_now: int, by: int) -> void:
	_change = by if _change_time <= 0.0 or signi(by) != signi(_change) else _change + by
	_change_time = 2.0


func _process(delta: float) -> void:
	if screen == null or not screen.open or screen.page() != self:
		return
	if not is_instance_valid(trader) or not trader.is_open() or not trader.hears(player):
		screen.close() # they have gone, or the sea took you away
		return
	_quiet -= delta
	var real := float(Crew.of(self).money)
	if _money != real or _change_time > 0.0:
		_money = move_toward(_money, real, maxf(absf(real - _money) * 7.0, 12.0) * delta)
		_change_time -= delta
		tags.queue_redraw()


# ---------------------------------------------------------------- what there is

func _fill() -> void:
	_have = _what_you_have()
	_get = _what_they_have()


func _what_you_have() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kind := trader.kind
	var trust := trader.trust()
	var held := player.carrying
	if is_instance_valid(held) and held.get(&"what") != null and Treasures.ALL.has(held.get(&"what")):
		var pays := trader.fair(Market.gives_treasure(kind, held.get(&"what"), trust))
		if pays > 0:
			out.append({"sort": &"treasure", "kind": held.get(&"what"), "n": 1, "price": pays, "from": held})
	for f in trader.visits.fish_of(player, trader.counts_the_raft(player)):
		var pays := trader.fair(Market.gives_fish(kind, f.kind, f.kilos, f.alive, trust))
		if pays > 0:
			out.append({"sort": &"live" if f.alive else &"dead", "kind": f.kind, "n": 1, "price": pays, "kilos": f.kilos, "take": f.take})
	for one: StringName in Catalogue.GOODS:
		var pays := trader.fair(Market.gives(kind, one, trust))
		var n := player.pockets.have(one) if pays > 0 else 0
		if n > 0:
			out.append({"sort": &"goods", "kind": one, "n": n, "price": pays})
	return out


func _what_they_have() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var o := trader.order()
	if not o.is_empty():
		out.append({"sort": &"order", "kind": StringName(o.get("fish", o.get("goods", &""))), "n": int(o.n), "price": int(o.pays), "order": o})
	for kind in trader.stock:
		if trader.stock[kind].n > 0:
			out.append({"sort": &"special" if Market.SPECIALS.has(kind) else &"goods", "kind": kind, "n": int(trader.stock[kind].n), "price": trader.price_of(kind), "scarce": trader.stock[kind].scarce})
	return out


static func _picture(kind: StringName) -> Texture2D:
	return Letters.picture(Market.SPECIALS[kind].picture if Market.SPECIALS.has(kind) and not ResourceLoader.exists("res://assets/icons/%s.png" % kind) else kind)


func _cells(some: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for one in some:
		var cell := {"kind": one.kind, "n": one.n if one.sort != &"order" else 1}
		if one.sort in [&"special", &"order", &"treasure"]:
			cell["picture"] = _picture(one.kind) if one.sort != &"treasure" or Letters.has_picture(one.kind) else Letters.picture(&"locker")
		if one.sort == &"live":
			cell["dot"] = true
		if one.sort == &"order" and one.order.taken:
			cell["mark"] = trader.visits.can_fill(trader.kind, player)
		if some == _get and one.sort != &"order" and one.price > Crew.of(self).money:
			cell["faint"] = true
		out.append(cell)
	while out.size() < LEAST:
		out.append({})
	return out


# ---------------------------------------------------------------- how it looks

func lay_out(space: Vector2, low: bool) -> void:
	var yours := maxi(mine.cells.size(), LEAST)
	var other := maxi(theirs.cells.size(), LEAST)
	if low:
		mine.position = Vector2(0, 30)
		mine.fit(yours, Vector2(420, 340), 78.0, 4)
		theirs.position = Vector2(mine.takes().x + 34.0, 30)
		theirs.fit(other, Vector2(420, 340), 78.0, 4)
		card.position = Vector2(theirs.position.x + theirs.takes().x + 26.0, -8)
		card.size = Vector2(space.x - card.position.x + 6.0, 384)
	else:
		mine.position = Vector2(0, 32)
		mine.fit(yours, Vector2(348, 436), 81.0, 4)
		theirs.fit(other, Vector2(348, 436), 81.0, 4)
		theirs.position = Vector2(space.x - theirs.takes().x, 32)
		card.position = Vector2(-6, 482)
		card.size = Vector2(space.x + 12.0, space.y - 478.0)
	tags.position = Vector2.ZERO
	tags.size = space
	tags.queue_redraw()
	queue_redraw()


func _draw() -> void:
	caption("You have", mine)
	caption("%s has" % trader.title() if is_instance_valid(trader) else "", theirs)


## The prices, which hang over the slots, and the money.
func _draw_tags() -> void:
	if not is_instance_valid(trader):
		return
	for side: Array in [[mine, _have], [theirs, _get]]:
		var grid: SlotGrid = side[0]
		var some: Array[Dictionary] = side[1]
		for i in mini(some.size(), grid.cells.size()):
			var box := grid.rect_of(i)
			var one := some[i]
			var words := "$%d" % one.price
			var tall := clampf(grid.side * 0.27, 15.0, 22.0)
			var long := Letters.wide(words, int(tall)) + 12.0
			var at := grid.position + box.position + Vector2(box.size.x - long + 5.0, -6.0)
			var dear: bool = grid == theirs and one.get("scarce", false)
			var paper := Color(0.62, 0.86, 0.72) if one.sort == &"order" else (Color(0.98, 0.70, 0.50) if dear else Color(0.95, 0.88, 0.70))
			tags.draw_colored_polygon(PackedVector2Array([at + Vector2(-8, tall * 0.62), at + Vector2(1, 0), at + Vector2(long, 0), at + Vector2(long, tall + 6), at + Vector2(1, tall + 6)]), Letters.INK)
			tags.draw_colored_polygon(PackedVector2Array([at + Vector2(-4, tall * 0.62), at + Vector2(3, 2.5), at + Vector2(long - 2.5, 2.5), at + Vector2(long - 2.5, tall + 3.5), at + Vector2(3, tall + 3.5)]), paper)
			Letters.write(tags, words, at + Vector2(4.0, 1.0), int(tall), Letters.INK, 0)
	var y := -52.0
	# on a low screen the top right has the help in it, so the money sits over their things instead
	var right := theirs.position.x + theirs.takes().x if screen.low else tags.size.x
	if screen.low:
		y = -46.0
	right -= Letters.write(tags, "$%d" % roundi(_money), Vector2(right, y), 42, Letters.GOLD, 12, Letters.RIGHT, true)
	if _change_time > 0.0:
		var fade := clampf(_change_time, 0.0, 1.0)
		Letters.write(tags, "%s$%d" % ["+" if _change > 0 else "-", absi(_change)], Vector2(right - 18.0, y + 6.0 - (1.0 - fade) * 14.0), 32, Color(Color(0.62, 0.92, 0.62) if _change > 0 else Letters.WARN, fade), 9, Letters.RIGHT, true)


func refresh() -> void:
	if not is_instance_valid(trader):
		return
	var many := mine.cells.size() + theirs.cells.size()
	_fill()
	mine.cells = _cells(_have)
	theirs.cells = _cells(_get)
	if many != mine.cells.size() + theirs.cells.size():
		lay_out(size, screen.low)
	card.about = _tell()
	tags.queue_redraw()


func moved() -> void:
	_sure = &""
	super()


func words() -> String:
	var c := player.controls
	if not is_instance_valid(trader):
		return ""
	var long := trader.how_long()
	return "%s      [%s]  close" % [long, c.button_name(&"bag")] if long != "" else "[%s]  back      [%s]  close" % [c.button_name(&"crouch"), c.button_name(&"bag")]


func back() -> bool:
	return is_instance_valid(trader) and trader.go_back(player)


static func time_in_words(seconds: float) -> String:
	return "a moment" if seconds < 20.0 else ("%d seconds" % (int(seconds / 10.0) * 10) if seconds < 100.0 else "%d minutes" % roundi(seconds / 60.0))


## What you are on.
func _slot() -> Dictionary:
	var some := _have if on == mine else _get
	return some[on.at] if on and on.at < some.size() else {}


func _tell() -> Dictionary:
	var one := _slot()
	if one.is_empty():
		return {"title": trader.about()[0], "says": trader.about()[1], "small": 25}
	var selling := on == mine
	var sell_words := "Sell it for $%d" % one.price
	match one.sort:
		&"treasure":
			var asked: bool = _sure == one.kind
			return {"picture": _picture_of_treasure(one.kind), "title": Market.name_of(one.kind), "warn" if asked else "note": "Are you sure? There is only one" if asked else "Treasure, in your hands",
				"says": "It would look good in a cabinet at home, too.", "acts": [[&"main", screen.button(&"main"), "Yes, sell it for $%d" % one.price if asked else sell_words]], "small": 25}
		&"live", &"dead":
			var worth := _on_the_note(one)
			if worth > 0:
				var asked: bool = _sure == one.kind
				return {"kind": one.kind, "title": Market.name_of(one.kind), "warn": "Are you sure? Your note pays $%d for this" % worth, "says": "%s, alive. It is the one on your note." % Species.in_words(one.kilos),
					"acts": [[&"main", screen.button(&"main"), "Yes, sell it for $%d" % one.price if asked else sell_words]], "small": 25}
			return {"kind": one.kind, "title": Market.name_of(one.kind), "note": "%s, %s" % [Species.in_words(one.kilos), "alive" if one.sort == &"live" else "on your string"],
				"says": "Worth half as much again because it is alive." if one.sort == &"live" else "Alive it would be worth half as much again.", "acts": [[&"main", screen.button(&"main"), sell_words]], "small": 25}
		&"order":
			return _tell_order(one)
	var acts := []
	var about := {"kind": one.kind, "title": Market.name_of(one.kind), "small": 25}
	if selling:
		about["note"] = "You have %d. $%d each" % [one.n, one.price]
		about["says"] = About.says(one.kind)
		acts.append([&"main", screen.button(&"main"), "Sell one for $%d" % one.price])
		if one.n > 1:
			acts.append([&"second", screen.button(&"second"), "Sell all %d for $%d" % [one.n, one.n * one.price]])
	else:
		var few := _how_many(one)
		about["note"] = "%d left. $%d each%s" % [one.n, one.price, ". Hard to get this trip" if one.scarce else ""]
		if one.sort == &"special":
			about.erase("kind")
			about["picture"] = _picture(one.kind)
			about["says"] = Market.SPECIALS[one.kind].says
		else:
			about["says"] = About.says(one.kind)
		if one.price > Crew.of(self).money:
			about["warn"] = "You are $%d short" % (one.price - Crew.of(self).money)
		acts.append([&"main", screen.button(&"main"), "Buy one for $%d" % one.price])
		if few > 1 and one.sort == &"goods":
			acts.append([&"second", screen.button(&"second"), "Buy %d for $%d" % [few, few * one.price]])
	about["acts"] = acts
	return about


func _picture_of_treasure(what: StringName) -> Texture2D:
	return Letters.picture(what)


func _tell_order(one: Dictionary) -> Dictionary:
	var o: Dictionary = one.order
	var about := {"picture": Letters.picture(one.kind), "title": "For next time", "note": "Pays $%d" % one.price, "says": str(o.words) + ".", "small": 25}
	if not o.taken:
		about["acts"] = [[&"main", screen.button(&"main"), "Take the note"]]
	elif trader.visits.can_fill(trader.kind, player):
		about["acts"] = [[&"main", screen.button(&"main"), "Hand it over for $%d" % one.price]]
	else:
		var have := player.pockets.have(StringName(o.goods)) if o.has("goods") else trader.visits.fish_for(o, player).size()
		about["warn"] = "You have %d of %d. Pays $%d" % [have, o.n, one.price]
	return about


# ---------------------------------------------------------------- buying and selling

## How many the second button would buy: five, or as many as there are, as you can pay and as fit.
func _how_many(one: Dictionary) -> int:
	if one.sort != &"goods":
		return 1
	var n := mini(mini(FEW, one.n), Crew.of(self).money / maxi(one.price, 1))
	return player.pockets.spare().put(one.kind, n) if n > 0 else 0


func press(which: StringName) -> void:
	if not is_instance_valid(trader) or not trader.is_open() or which == &"third":
		return
	_fill() # the other player may have bought the last one a moment ago
	var one := _slot()
	if one.is_empty():
		return
	if on == mine:
		_sell(one, one.n if which == &"second" else 1)
	elif one.sort == &"order":
		_order(one)
	else:
		_buy(one, maxi(_how_many(one), 1) if which == &"second" else 1)
	refresh()


## What the job you are on pays for this very fish. 0 if nobody asked for it.
func _on_the_note(one: Dictionary) -> int:
	var jobs := Jobs.of(self)
	if jobs == null or jobs.current == null or one.sort != &"live":
		return 0
	var note := jobs.current.offer
	return int(note.pays) if str(note.get("kind", "")) == "catch" and str(note.get("what", "")) == String(one.kind) else 0


func _sell(one: Dictionary, n: int) -> void:
	var crew := Crew.of(self)
	var pay: int = one.price * n
	match one.sort:
		&"treasure":
			if _sure != one.kind:
				_sure = one.kind
				screen.sound("page", -18.0, "page")
				_remark(&"treasure", true)
				return
			_sure = &""
			var thing := player.hand_over()
			if thing:
				thing.queue_free()
		&"live", &"dead":
			if _on_the_note(one) > 0 and _sure != one.kind:
				_sure = one.kind
				screen.sound("page", -18.0, "page")
				return
			_sure = &""
			var got: Dictionary = one.take.call()
			if got.is_empty(): # somebody else was quicker
				return
			var usual := (Species.ALL[one.kind].kilos as Vector3).y
			if one.sort == &"live":
				_remark(&"live_fish")
			else:
				_remark(&"small_fish" if one.kilos < usual * 0.75 else (&"big_fish" if one.kilos > usual * 1.4 or one.price >= 60 else &"fish"))
		_:
			if not player.pockets.pay({one.kind: n}):
				return
			_remark(&"bought")
	crew.earn(pay)
	Goals.tell(player, &"traded")
	_deal(pay)


func _buy(one: Dictionary, n: int) -> void:
	var crew := Crew.of(self)
	var cost: int = one.price * n
	if crew.money < cost:
		on.refuse(on.at)
		screen.refuse("You are $%d short" % (cost - crew.money))
		_remark(&"no_money")
		return
	if one.sort == &"goods" and player.pockets.spare().put(one.kind, n) < n:
		on.refuse(on.at)
		screen.refuse("Your bag is full")
		return
	if one.sort == &"special" and Market.SPECIALS[one.kind].get("tool", false) and player.hands.has(one.kind):
		screen.refuse("You already have one")
		return
	if one.kind == &"cold_drink" and player.needs.water > 96.0:
		screen.refuse("You are not thirsty")
		return
	if not crew.spend(cost):
		return
	Goals.tell(player, &"traded")
	trader.stock[one.kind].n -= n
	match one.kind:
		&"cold_drink":
			player.needs.drink(35.0)
			player.sounds.play("drink", -14.0)
			screen.say("Cold. Very cold. Lovely")
		&"head_torch_plan":
			crew.learn(&"head_torch", player)
			trader.stock[one.kind].n = 0
			screen.say("Now you know how to make a head torch", 4.0)
		&"idea":
			_give_idea()
		&"whisper":
			_give_whisper()
		&"odd_box":
			_open_box()
		&"spear_gun", &"axe", &"spade", &"rod":
			player.hands.give(one.kind)
			screen.say("It is with your tools now" if player.hands.sheathed else "It is in your hands", 3.0)
		_:
			player.pockets.add(one.kind, n)
			_remark(&"sold")
	_deal(cost)


func _order(one: Dictionary) -> void:
	var o: Dictionary = one.order
	if not o.taken:
		trader.visits.take_order(trader.kind)
		screen.sound("page", -14.0, "page")
		screen.say("The note is in your log book. Bring them next time", 4.0)
		theirs.nudge(on.at)
		return
	var paid := trader.visits.fill_order(trader.kind, player)
	if paid <= 0:
		on.refuse(on.at)
		screen.refuse("You don't have all of it on you yet")
		return
	screen.sound("coins", -9.0, "stow")
	player.controls.rumble(0.3, 0.6, 0.25)
	_remark(&"paid", true)


## Something they know and you don't: about a fish you never caught, or a treasure nobody has found.
func _give_idea() -> void:
	var crew := Crew.of(self)
	var some: Array[String] = []
	for kind in Species.ALL:
		if crew.best(kind).is_empty():
			some.append("%s? %s." % [Species.ALL[kind].name, Species.ALL[kind].hint])
	for what in Treasures.ALL:
		if not crew.treasure.has(what):
			some.append("There is an old treasure about. %s." % Treasures.ALL[what].hint)
	var idea: String = some.pick_random() if not some.is_empty() else "You know more than I do by now."
	screen.close() # so that you can read it
	trader.tell(player, idea, 11.0)


## Where an old treasure lies that nobody has brought up yet.
func _give_whisper() -> void:
	var some := Gossip.all(self, trader.kind).filter(func(one: Dictionary) -> bool: return (one.id as String).begins_with("treasure "))
	var words_now: String = some.pick_random().words if not some.is_empty() else "There's nothing left out there that I know of. That one's on me. Well, it's on you."
	if some.is_empty():
		trader.stock[&"whisper"].n = 0
	screen.close()
	trader.tell(player, words_now, 11.0)


## Nobody knows what is in it. That is the whole point.
func _open_box() -> void:
	var inside := Market.what_is_in_the_box()
	player.pockets.add_or_drop(inside.goods)
	player.sounds.play("chest", -12.0)
	screen.say(inside.words, 5.0)


func _deal(money: int) -> void:
	screen.sound("coins", -11.0, "stow", randf_range(0.95, 1.08))
	player.controls.rumble(0.12, 0.25, 0.07)
	on.nudge(on.at)
	trader.like_you(clampf(money / 2600.0, 0.003, 0.05))


func _remark(sort: StringName, now := false) -> void:
	if _quiet > 0.0 and not now:
		return
	_quiet = 6.0
	trader.say_to(player, sort)
