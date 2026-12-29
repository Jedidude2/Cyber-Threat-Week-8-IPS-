class_name Outfit
extends Node
## What one person has on, and what good it does them. Ask it from anywhere, for example
##   who.outfit.softens(20.0, &"bite")   who.outfit.softens(8.0, &"sting", &"feet")   who.outfit.wears(&"dive_mask")
##
## Everything you can wear is good for something and costs you something else. Change the numbers in DOES.

signal changed

const KEPT_AS := "outfit"
const START: Dictionary[StringName, StringName] = {&"body": &"work_shirt", &"legs": &"shorts", &"hands": &"work_gloves"}
const SLOTS: Array[StringName] = [&"head", &"face", &"body", &"legs", &"feet", &"hands", &"back", &"light"]

## bite, sting, cut, knock, fall: how much of that gets through. 0.3 is less than a third of it
## head, legs, feet, hands: the same for anything that gets you right there, if the game knows where it got you
## swim, walk: how fast you are with it on. 0.9 is a tenth slower. top: the same, but only at the top of the water
## breath: how much longer your air lasts. thirst: how fast you get thirsty in the sun. hot: the same, any time you are out of the water
## sinks: how fast you go down by yourself, in metres a second. Less than nothing holds you up, so you can't dive
## sides: how much of the picture it covers at the sides. heavy: it clanks when you put it on
const DOES: Dictionary[StringName, Dictionary] = {
	&"palm_hat": {"thirst": 0.62, "swim": 0.93, "says": "Shade for your whole face, so you get thirsty much slower in the sun. It drags in the water"},
	&"cap": {"thirst": 0.82, "says": "A bit of shade. Not as good as a wide hat, but it is never in the way"},
	&"welding_helmet": {"head": 0.1, "knock": 0.3, "fall": 0.9, "swim": 0.92, "sides": 0.5, "heavy": true, "says": "Knocks and falling coconuts hardly hurt. You see less to the sides"},
	&"dive_mask": {"walk": 0.98, "says": "Everything under water is clear and sharp instead of a blur"},
	&"work_shirt": {"cut": 0.95, "says": "Keeps the sun off your back, and not much else"},
	&"wetsuit": {"sting": 0.5, "cut": 0.85, "breath": 1.4, "hot": 1.3, "says": "Stings do half the harm and a breath lasts longer. It is hot, so you get thirsty on deck"},
	&"life_jacket": {"knock": 0.85, "top": 1.3, "sinks": -1.4, "says": "You float high and swim fast on top. You can't dive in it"},
	&"tyre_vest": {"bite": 0.67, "knock": 0.5, "swim": 0.84, "heavy": true, "says": "Bites do a third less and knocks do half. Slow in the water"},
	&"shark_suit": {"bite": 0.3, "cut": 0.4, "sting": 0.85, "swim": 0.72, "walk": 0.93, "sinks": 0.35, "heavy": true, "says": "Teeth hardly get through steel mesh. It is heavy, so you swim slower and sink"},
	&"shorts": {"says": "Cool and light. Nothing to stop teeth or thorns"},
	&"work_trousers": {"cut": 0.55, "sting": 0.85, "legs": 0.75, "swim": 0.95, "says": "Rock and coral cut you much less. A little slower in the water"},
	&"tyre_guards": {"bite": 0.8, "sting": 0.75, "legs": 0.25, "walk": 0.88, "heavy": true, "says": "Bites and stings at your legs do far less. You walk slower"},
	&"boots": {"feet": 0.0, "swim": 0.86, "says": "No spine, coral or urchin gets through the soles. Slow in the water"},
	&"flippers": {"swim": 1.35, "walk": 0.66, "says": "Much faster in the water, and clumsy on your feet"},
	&"work_gloves": {"cut": 0.95, "says": "Good for rope and timber"},
	&"mesh_gloves": {"hands": 0.0, "cut": 0.9, "bite": 0.95, "swim": 0.96, "says": "Pick up crabs and spiny fish without harm, and no moray gets your fingers. A little heavy"},
	&"backpack": {"swim": 0.92, "says": "Room for 8 more piles. It drags a little in the water"},
	&"head_torch": {"says": "Light where you look, in the dark and under water. It goes with any hat or mask"},
}

var worn: Dictionary[StringName, StringName] = START.duplicate() ## slot: what is in it

var _sinking := 0.0 # how much of your weight you feel in the water: 0 while you swim, 1 when you hang still

@onready var player: Player = get_parent()


func wears(kind: StringName) -> bool:
	return worn.get(Catalogue.WEAR.get(kind, &""), &"") == kind


# ---------------------------------------------------------------- what it does

## How much of a knock gets through. "from" is bite, sting, cut, knock, fall or nothing. "where" is head, legs, feet or
## hands, if you know it.
func softens(amount: float, from: StringName, where := &"") -> float:
	return amount * share(from, where)


## The same as a part of the whole: 1 is all of it, 0 nothing. Good for making a rumble or a flash smaller as well.
func share(from: StringName, where := &"", clothes := worn) -> float:
	var out := 1.0
	for slot in clothes:
		var d: Dictionary = DOES.get(clothes[slot], {})
		out *= float(d[where]) if where != &"" and d.has(where) else float(d.get(from, 1.0))
	return out


## Which part of you this place is at, so that it counts what you wear there.
func part_at(place: Vector3) -> StringName:
	var up := place.y - player.global_position.y
	return &"legs" if up < 0.8 else (&"head" if up > 1.5 else &"")


## How much faster or slower you are in the water, and on your feet.
func swim_pace() -> float:
	return times("swim") * (1.0 if player.eyes_under else times("top"))


func walk_pace() -> float:
	return times("walk")


## How much longer a breath lasts.
func breath() -> float:
	return times("breath")


## How fast you get thirsty.
func thirst() -> float:
	return (times("thirst") if in_the_sun() else 1.0) * (1.0 if player.mode == Player.Mode.SWIM else times("hot"))


## Do you see clearly under water?
func sees_clearly() -> bool:
	return wears(&"dive_mask")


## How much of the picture is covered at the sides, from 0 to 1.
func covers_sides() -> float:
	return plus("sides")


## Called by the player while swimming, with how fast you are going up and how far below the top you are.
## A heavy suit takes you down when you stop swimming, and a life jacket never lets you go under.
func pulls(up: float, too_deep: float, delta: float) -> float:
	var down := plus("sinks")
	if down < 0.0:
		return maxf(up, minf(too_deep * 4.0, -down)) if too_deep > 0.0 else up + 0.9 * (1.0 - exp(-7.0 * delta))
	var idle := down > 0.0 and not player.controls.held(&"jump") and player.controls.move() == Vector2.ZERO
	_sinking = move_toward(_sinking, float(idle), delta * 1.5)
	return lerpf(up, minf(up, -down), _sinking)


func in_the_sun() -> bool:
	var weather := get_node_or_null(^"/root/Weather")
	return not player.eyes_under and (weather == null or (float(weather.get(&"daylight")) > 0.4 and float(weather.get(&"rain")) < 0.3))


## All the numbers of this name in what you wear, multiplied, or added up.
func times(what: String, clothes := worn) -> float:
	var out := 1.0
	for slot in clothes:
		out *= float(DOES.get(clothes[slot], {}).get(what, 1.0))
	return out


func plus(what: String, clothes := worn) -> float:
	var out := 0.0
	for slot in clothes:
		out += float(DOES.get(clothes[slot], {}).get(what, 0.0))
	return out


## Something got you, and this much of it came through. Armour has a dull sound of its own.
func took(before: float, after: float, from: StringName) -> void:
	if from in [&"bite", &"knock", &"cut", &"sting"] and after < before * 0.85:
		player.sounds.play("wear_heavy", -9.0, 0.08, 0.72)


# ---------------------------------------------------------------- putting on and taking off

## Everything you could put in this slot: what you have on, then what is in your bag and in the lockers aboard.
func choices(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for kind in Catalogue.WEAR:
		if Catalogue.WEAR[kind] == slot and (worn.get(slot, &"") == kind or player.pockets.have(kind) > 0):
			out.append(kind)
	return out


## Puts this on, and what was there goes in your bag. Says why not if it can't be done.
func put_on(kind: StringName) -> String:
	var slot: StringName = Catalogue.WEAR.get(kind, &"")
	if slot == &"" or player.pockets.have(kind) < 1 or wears(kind):
		return "You don't have one"
	var why := _swap(slot, kind)
	if why == "":
		player.sounds.play("wear_heavy" if DOES.get(kind, {}).has("heavy") else "wear", -14.0)
	return why


func take_off(slot: StringName) -> String:
	if not worn.has(slot):
		return "There is nothing there"
	var why := _swap(slot, &"")
	if why == "":
		player.sounds.play("wear", -16.0, 0.07, 0.94)
	return why


func _swap(slot: StringName, kind: StringName) -> String:
	var old: StringName = worn.get(slot, &"")
	var after := worn.duplicate()
	after.erase(slot)
	if kind != &"":
		after[slot] = kind
	# try it out first, because a backpack that comes off takes its room with it
	var trial := player.pockets.spare()
	trial.boxes[0].slots = Pockets.SLOTS + (Pockets.BACKPACK if after.get(&"back", &"") == &"backpack" else 0)
	if kind != &"":
		trial.take(kind, 1)
	if old != &"" and trial.put(old, 1) < 1 or trial.boxes[0].used() > trial.boxes[0].slots:
		return "Your pockets can't hold all that. Empty the backpack first" if old == &"backpack" else "There is no room in your bag for the %s" % Catalogue.GOODS[old].to_lower()
	if kind != &"":
		var mine := player.pockets.piles().take(kind, 1)
		if mine < 1:
			player.pockets.pay({kind: 1}) # it was in a locker
	worn = after
	if old != &"":
		player.pockets.add(old, 1, true)
	changed.emit()
	player.pockets.changed.emit()
	return ""


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var out := {}
	for slot in worn:
		out[slot] = worn[slot]
	return {"worn": out}


func unpack(d: Dictionary) -> void:
	if d.get("worn") is Dictionary:
		worn.clear()
		for slot: Variant in d.worn:
			var kind := StringName(str(d.worn[slot]))
			if slot is String and Catalogue.WEAR.get(kind, &"") == StringName(slot):
				worn[StringName(slot)] = kind
	changed.emit()
	player.pockets.changed.emit()
