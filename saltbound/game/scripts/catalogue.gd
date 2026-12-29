class_name Catalogue
extends RefCounted
## Everything you can carry or make, and what it costs. Change the numbers here to make the game kinder or harder.

const CARRY := 20 ## the most of any one thing that fits in your pockets
const LOCKER := 60 ## and the most that fits in one locker

## What you can carry, in the order it is shown.
const GOODS: Dictionary[StringName, String] = {
	&"timber": "Timber",
	&"plastic": "Plastic",
	&"rope": "Rope",
	&"scrap": "Scrap metal",
}

## What you can make, in the order it is shown.
## goes: "beside" is on the water next to the raft, "on" stands on a floor piece, "round" hangs on the outside of one, "hand" is a tool.
const RECIPES: Dictionary[StringName, Dictionary] = {
	&"floor": {"name": "Floor piece", "goes": &"beside", "cost": {&"timber": 3, &"plastic": 2}, "says": "Makes the raft bigger"},
	&"still": {"name": "Water still", "goes": &"on", "cost": {&"timber": 4, &"plastic": 6, &"rope": 2}, "says": "Turns sea water into drinking water"},
	&"spear": {"name": "Spear", "goes": &"hand", "cost": {&"timber": 4, &"rope": 3}, "says": "Three good hits send a shark away"},
	&"net": {"name": "Catch net", "goes": &"beside", "cost": {&"timber": 4, &"rope": 8}, "says": "Catches whatever drifts into it"},
	&"guard": {"name": "Edge guard", "goes": &"round", "cost": {&"rope": 3, &"scrap": 1}, "says": "The shark can't bite the floor piece it hangs on"},
	&"locker": {"name": "Locker", "goes": &"on", "cost": {&"timber": 8, &"scrap": 2}, "says": "Room for more. Building takes from it by itself"},
	&"bunk": {"name": "Bunk", "goes": &"on", "cost": {&"timber": 8, &"plastic": 2, &"rope": 5}, "says": "Rest here, and wake here if you pass out"},
}


## "2 timber, 1 rope"
static func in_words(goods: Dictionary) -> String:
	var parts: Array[String] = []
	for kind: StringName in GOODS:
		if goods.get(kind, 0) > 0:
			parts.append("%d %s" % [goods[kind], GOODS[kind].to_lower()])
	return ", ".join(parts)
