class_name PouchPage
extends BagPage
## What you carry: your goods in their slots, your tools, and the string of fish at your belt.

@onready var goods: SlotGrid = $Goods
@onready var tools: SlotGrid = $Tools
@onready var fish: SlotGrid = $Fish
@onready var fingers: Control = $Fingers ## draws what you are moving

var _from := -1 # the slot it came out of
var _held := 0 # how many of them. They stay in their slot until you put them down, so nothing can get lost
var _low := false


func _ready() -> void:
	card = $Card
	grids = [goods, tools, fish]
	fingers.draw.connect(_draw_fingers)


func leave() -> void:
	_let_go()


func lay_out(space: Vector2, low: bool) -> void:
	_low = low
	if low:
		goods.fit(_shown(), Vector2(452, 370), 84.0, 5)
		card.position = Vector2(480, -8)
		card.size = Vector2(430, 384)
		tools.position = Vector2(944, 34)
		tools.fit(12, Vector2(452, 144), 68.0, 6)
		fish.position = Vector2(944, 222)
	else:
		goods.fit(_shown(), Vector2(360, 452), 84.0, 4)
		card.position = Vector2(374, -6)
		card.size = Vector2(space.x - 368.0, 466)
		tools.position = Vector2(0, 492)
		tools.fit(9, Vector2(space.x, 68), 68.0, 9)
		fish.position = Vector2(0, 596)
	fish.fit(Pockets.STRING, Vector2(452, 68), 68.0, Pockets.STRING)
	queue_redraw()


## How many slots to draw: all you could ever have, and more if an old save holds more.
func _shown() -> int:
	return maxi(player.pockets.piles().piles.size(), Pockets.SLOTS + Pockets.BACKPACK) if player else 20


func _draw() -> void:
	caption("Tools", tools)
	caption("String of fish", fish, "%d of %d" % [player.pockets.fish.size(), Pockets.STRING])


func refresh() -> void:
	var piles := player.pockets.piles()
	var cells := SlotGrid.cells_of(piles, Pockets.SLOTS + Pockets.BACKPACK)
	if cells.size() != goods.cells.size():
		goods.cells = cells
		lay_out(size, _low)
	if _held > 0 and (_from >= piles.piles.size() or piles.piles[_from].get("n", 0) < _held):
		_let_go()
	if _held > 0:
		cells[_from] = {"kind": piles.piles[_from].kind, "n": piles.piles[_from].n - _held, "faint": piles.piles[_from].n == _held}
	goods.cells = cells
	var hands := player.hands
	var out: Array[Dictionary] = []
	for t in hands.tools:
		out.append({"kind": t, "mark": t == hands.holding})
	tools.cells = out
	out = []
	for i in Pockets.STRING:
		if i < player.pockets.fish.size():
			var f := player.pockets.fish[i]
			out.append({"kind": f.kind, "words": kilos(f.kilos)})
		else:
			out.append({})
	fish.cells = out
	card.about = _tell()
	fingers.position = on.position + on.rect_of(on.at).position if on else Vector2.ZERO
	fingers.queue_redraw()
	queue_redraw()


static func kilos(n: float) -> String:
	return "%.1f kg" % n if n < 10.0 else "%d kg" % roundi(n)


func words() -> String:
	if _held > 0:
		return "Put it down in any slot. [%s] puts it back" % player.controls.button_name(&"crouch")
	return "%d of %d slots used      [%s]  close" % [player.pockets.piles().used(), player.pockets.slots(), player.controls.button_name(&"bag")]


# ---------------------------------------------------------------- the card

func _tell() -> Dictionary:
	if on == tools and on.at < tools.cells.size():
		var tool: StringName = tools.cells[on.at].kind
		var recipe: Dictionary = Catalogue.RECIPES.get(tool, {})
		var mine := player.hands.holding == tool
		return {"kind": tool, "title": recipe.get("name", "Hook" if tool == &"hook" else String(tool).capitalize()), "note": "In your hands" if mine else "One of your tools",
			"says": recipe.get("says", "Throw it at anything that floats, then haul it in.") as String,
			"acts": [] if mine else [[&"main", screen.button(&"main"), "Hold it"]]}
	if on == fish and on.at < player.pockets.fish.size():
		var f := player.pockets.fish[on.at]
		var n := Pockets.portions(f.kilos)
		return {"kind": f.kind, "title": Species.ALL.get(f.kind, {}).get("name", "Fish"), "note": kilos(f.kilos),
			"says": "Whole, and no way to eat it. Cut it up and it makes %d %s for the pan." % [n, "piece" if n == 1 else "pieces"],
			"facts": [[&"raw_fish", "%d raw fish" % n]],
			"acts": [[&"main", screen.button(&"main"), "Cut it up"], [&"third", screen.button(&"third"), "Put it down"]]}
	var p := _pile(on.at) if on == goods else {}
	if p.is_empty():
		var room := player.pockets.slots() - player.pockets.piles().used()
		if on == goods and on.cells[on.at].get("shut", false):
			return {"title": "No slot here", "says": "A backpack gives you %d more." % Pockets.BACKPACK}
		return {"title": "Empty", "says": "Nothing here. " + ("Your bag is full." if room <= 0 else "There is room for %d more %s." % [room, "pile" if room == 1 else "piles"])}
	var kind: StringName = p.kind
	var n: int = _held if _held > 0 else p.n
	var all := player.pockets.have(kind)
	var out := {"kind": kind, "title": Catalogue.GOODS[kind], "says": About.says(kind), "facts": About.facts(kind),
		"note": "%d here, %d in all" % [p.n, all] if all > int(p.n) else ("%d here" % p.n if int(p.n) > 1 else "One of them")}
	if _held > 0:
		out.note = "%d in your fingers" % _held
		out.acts = [[&"main", screen.button(&"main"), "Put %s here" % ("it" if n == 1 else "them")], [&"second", screen.button(&"second"), "All of them" if on.at == _from else "Just one here"], [&"third", screen.button(&"third"), "Drop %s" % ("it" if n == 1 else "them")]]
	else:
		out.acts = [[&"main", screen.button(&"main"), _use_words(kind)]]
		if int(p.n) > 1:
			out.acts.append([&"second", screen.button(&"second"), "Take half"])
		elif _use_words(kind) != "Move it":
			out.acts.append([&"second", screen.button(&"second"), "Move it"])
		out.acts.append([&"third", screen.button(&"third"), "Drop %s" % ("it" if n == 1 else "them")])
	return out


static func _use_words(kind: StringName) -> String:
	if Catalogue.FOOD.has(kind):
		return "Drink it" if Catalogue.FOOD[kind].get("water", 0) > 15 and Catalogue.FOOD[kind].get("food", 0) < 20 else "Eat it"
	if Catalogue.WEAR.has(kind):
		return "Put it on"
	return "Use it" if kind == &"bandage" else "Move it"


## The pile in this slot. While you carry something over the slots, that is what the card tells about.
func _pile(i: int) -> Dictionary:
	var piles := player.pockets.piles().piles
	var which := _from if _held > 0 else i
	return piles[which] if which >= 0 and which < piles.size() else {}


# ---------------------------------------------------------------- what the buttons do

func press(which: StringName) -> void:
	if _held > 0:
		_put(which)
	elif on == tools:
		_press_tool(which)
	elif on == fish:
		_press_fish(which)
	elif _pile(on.at).is_empty():
		return
	else:
		match which:
			&"main": _use(on.at)
			&"second": _take(on.at, ceili(_pile(on.at).n / 2.0))
			&"third": _drop(on.at, _pile(on.at).n)
	refresh()


func back() -> bool:
	if _held <= 0:
		return false
	_let_go()
	screen.sound("item_put", -18.0, "tick")
	refresh()
	return true


func _use(i: int) -> void:
	var kind: StringName = _pile(i).kind
	if Catalogue.FOOD.has(kind):
		player.pockets.piles().next_from(i)
		player.needs.eat(kind)
		goods.nudge(i)
	elif Catalogue.WEAR.has(kind):
		var why := player.outfit.put_on(kind)
		if why != "":
			goods.refuse(i)
			screen.refuse(why)
		else:
			screen.say("You put on the %s" % Catalogue.GOODS[kind].to_lower())
	elif kind == &"bandage":
		var why := player.first_aid.bind_up()
		if why == "":
			screen.close()
		else:
			screen.refuse(why)
	else:
		_take(i, _pile(i).n)


func _take(i: int, n: int) -> void:
	_from = i
	_held = n
	screen.sound("item_move", -17.0, "tick")


func _let_go() -> void:
	_from = -1
	_held = 0


## What the buttons do while you have something in your fingers.
func _put(which: StringName) -> void:
	if which == &"third":
		_drop(_from, _held)
		_let_go()
		return
	if on != goods:
		screen.refuse("That does not go there")
		return
	var piles := player.pockets.piles()
	if on.at == _from:
		if which == &"second" and _held < int(piles.piles[_from].n):
			_held = piles.piles[_from].n
		else:
			_let_go()
		screen.sound("item_put", -17.0, "tick")
		return
	var n := 1 if which == &"second" else _held
	var before: int = piles.piles[on.at].get("n", 0)
	var same: bool = piles.piles[on.at].get("kind", &"") == piles.piles[_from].kind
	if not piles.shift(_from, on.at, n):
		goods.refuse(on.at)
		screen.refuse("That slot is full" if same else "Something else is in that slot")
		return
	goods.nudge(on.at)
	screen.sound("item_put", -16.0, "tick")
	_held -= n if not same else int(piles.piles[on.at].n) - before
	if _held <= 0 or piles.piles[_from].is_empty() or (not same and before > 0):
		_let_go()


func _drop(i: int, n: int) -> void:
	player.pockets.drop(i, n)
	screen.sound("item_put", -14.0, "stow")


func _press_tool(which: StringName) -> void:
	if which == &"main" and on.at < tools.cells.size():
		player.hands.hold(tools.cells[on.at].kind)
		tools.nudge(on.at)
		screen.sound("item_move", -17.0, "tick")


func _press_fish(which: StringName) -> void:
	if on.at >= player.pockets.fish.size():
		return
	if which == &"main":
		var n := Pockets.portions(player.pockets.fish[on.at].kilos)
		if player.pockets.cut_up(on.at):
			player.sounds.play("chop", -20.0)
			screen.say("%d raw fish for the pan" % n)
		else:
			fish.refuse(on.at)
			screen.refuse("You have no room for %d raw fish" % n)
	elif which == &"third":
		Sack.drop_from(player, {}, [player.pockets.take_fish(on.at)])


func _draw_fingers() -> void:
	if _held <= 0 or on == null:
		return
	var side := on.side
	var spot := Rect2(Vector2(side * 0.30, -side * 0.34), Vector2(side, side) * 0.92)
	fingers.draw_texture_rect(Letters.picture(_pile(_from).kind), spot, false)
	if _held > 1:
		Letters.write(fingers, str(_held), spot.end - Vector2(4, 30), 27, Letters.GOLD, 10, Letters.RIGHT)
