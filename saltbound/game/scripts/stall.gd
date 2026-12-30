class_name Stall
extends Trader
## Somebody in the town who buys and sells. It is the same page as with the boats (trade_page.gd), so this is a Trader without a
## boat: the prices are in market.gd, the goods are fresh every morning, and everything is dearer while the town is cross with you.

const FRESH_AT := 6.0 ## the hour there are new things
const FROM_RAFT := 85.0 ## metres: a raft that lies nearer than this counts, so its live wells do too

@export var them: Resident

var _day := -1 # the goods are from this day
var _said_by_sort: Dictionary[StringName, String] = {}


func _ready() -> void: # there is no boat to listen to
	pass


func _process(_delta: float) -> void:
	pass


func title() -> String:
	return them.title


func trust() -> float:
	var town := Town.of(self)
	return clampf((town.trust if town else 0) / 8.0, 0.0, 1.0)


func is_open() -> bool:
	return them.is_here() and not Town.of(self).is_banned()


## What the empty places on the card say: their calling, and what they are after.
func about() -> Array[String]:
	return {&"nan": ["Nan Odell, cook", "Buys fish, dead or alive, and pays better than any boat. Sells what is hot."] as Array[String], &"tug": ["Tug, shipwright", "Buys metal, scrap and wires. Sells the same, and tools."] as Array[String],
		&"cutter": ["Cutter", "Buys treasure and small shiny things. Sells what has no other home."] as Array[String]}.get(kind, ["", ""] as Array[String])


func price_of(what: StringName) -> int:
	return maxi(roundi(super(what) * Town.of(self).dearer()), 1)


## What they give for something that is worth this much on a normal day.
func fair(pays: int) -> int:
	return maxi(roundi(pays / Town.of(self).dearer()), 1) if pays > 0 else 0


## How they feel about you is how the town does.
func like_you(_by: float) -> void:
	pass


func order() -> Dictionary:
	return {}


func hears(who: Player) -> bool:
	return them.global_position.distance_to(who.global_position) < TalkPage.FAR


func counts_the_raft(who: Player) -> bool:
	return visits.world.ship.global_position.distance_to(who.global_position) < FROM_RAFT


func how_long() -> String:
	return ""


# ---------------------------------------------------------------- opening it

func open_for(who: Player) -> void:
	visits = Visits.of(self)
	restock()
	var bag := BagScreen.of(who)
	if bag == null or not is_open():
		return
	var page: TradePage = (load("res://scenes/trade_page.tscn") as PackedScene).instantiate()
	page.trader = self
	bag.show_page(page, title())


## Back to talking, when they have had enough of trading. True if that is where they went.
func go_back(who: Player) -> bool:
	if not is_open():
		return false
	them.folk.talk(them, who)
	return true


## Fresh goods once a day.
func restock() -> void:
	var today := Weather.day if Weather.hour >= FRESH_AT else Weather.day - 1
	if today != _day:
		_day = today
		stock = Market.load_up(kind, trust(), Crew.of(self))


# ---------------------------------------------------------------- what they say

func say_to(who: Player, sort: StringName, seconds := 0.0) -> void:
	var line := FolkLines.one(kind, "sold_it" if sort == &"sold" else String(sort), _said_by_sort.get(sort, ""))
	_said_by_sort[sort] = line
	them.say_to(who, line, seconds)


func say(_sort: StringName, _seconds := 0.0) -> void:
	pass


func tell(who: Player, line: String, seconds := 0.0) -> void:
	them.say_to(who, line, seconds)


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var goods := {}
	for what in stock:
		goods[String(what)] = {"n": stock[what].n, "price": stock[what].price, "scarce": stock[what].scarce}
	return {"day": _day, "goods": goods}


func unpack(d: Dictionary) -> void:
	_day = int(Saves.number(d, "day", -1, -1, 1e6))
	stock.clear()
	var goods := Saves.part(d, "goods")
	for what: StringName in Market.BRINGS[kind]:
		var one := Saves.part(goods, String(what))
		var n := int(Saves.number(one, "n", 0, 0, 99))
		if n > 0:
			stock[what] = {"n": n, "price": int(Saves.number(one, "price", Market.asks(what), 1, 2000)), "scarce": Saves.yes(one, "scarce")}
