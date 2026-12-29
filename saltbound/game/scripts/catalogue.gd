class_name Catalogue
extends RefCounted
## Everything you can carry or make, and what it costs. Change the numbers here to make the game kinder or harder.

const CARRY := 20 ## the most of any one thing that fits in your pockets
const LOCKER := 60 ## and the most that fits in one locker

## Everything that is counted, in the order it is shown. Pockets, lockers, costs and saves all go by this list.
const GOODS: Dictionary[StringName, String] = {
	# to build with
	&"timber": "Timber",
	&"plastic": "Plastic",
	&"rope": "Rope",
	&"scrap": "Scrap metal",
	&"cloth": "Cloth",
	&"glass": "Glass",
	&"wires": "Wires",
	&"stone": "Stone",
	&"twine": "Twine",
	&"palm_leaf": "Palm leaf",
	&"sand": "Sand",
	&"charcoal": "Charcoal",
	&"metal": "Metal bar",
	&"rubber": "Rubber",
	# to eat and drink
	&"coconut": "Coconut",
	&"raw_fish": "Raw fish",
	&"grilled_fish": "Grilled fish",
	&"smoked_fish": "Smoked fish",
	&"dried_fish": "Dried fish",
	&"crab_meat": "Crab",
	&"grilled_crab": "Grilled crab",
	&"seaweed": "Seaweed",
	&"dried_seaweed": "Dried seaweed",
	&"stew": "Fish stew",
	&"bandage": "Bandage",
	# to wear
	&"palm_hat": "Palm leaf hat",
	&"cap": "Cap",
	&"welding_helmet": "Welding helmet",
	&"dive_mask": "Dive mask",
	&"work_shirt": "Work shirt",
	&"wetsuit": "Wetsuit",
	&"life_jacket": "Life jacket",
	&"tyre_vest": "Tyre vest",
	&"shark_suit": "Steel mesh suit",
	&"shorts": "Shorts",
	&"work_trousers": "Work trousers",
	&"tyre_guards": "Tyre shin guards",
	&"boots": "Boots",
	&"flippers": "Flippers",
	&"work_gloves": "Work gloves",
	&"mesh_gloves": "Steel mesh gloves",
	&"backpack": "Backpack",
	# to use up
	&"lift_bag": "Lift bag",
}

## What eating one of these does. Both are out of 100. "sick" is the chance that it was a mistake.
const FOOD: Dictionary[StringName, Dictionary] = {
	&"coconut": {"food": 8, "water": 22},
	&"raw_fish": {"food": 9, "water": 2, "sick": 0.25},
	&"grilled_fish": {"food": 28, "water": 0},
	&"smoked_fish": {"food": 34, "water": -4},
	&"dried_fish": {"food": 22, "water": -5},
	&"crab_meat": {"food": 6, "water": 0, "sick": 0.35},
	&"grilled_crab": {"food": 22, "water": 0},
	&"seaweed": {"food": 4, "water": 2},
	&"dried_seaweed": {"food": 9, "water": -3},
	&"stew": {"food": 60, "water": 20},
}

## Where each thing you can wear goes. What wearing it does is in outfit.gd.
const WEAR: Dictionary[StringName, StringName] = {
	&"palm_hat": &"head", &"cap": &"head", &"welding_helmet": &"head",
	&"dive_mask": &"face",
	&"work_shirt": &"body", &"wetsuit": &"body", &"life_jacket": &"body", &"tyre_vest": &"body", &"shark_suit": &"body",
	&"shorts": &"legs", &"work_trousers": &"legs", &"tyre_guards": &"legs",
	&"boots": &"feet", &"flippers": &"feet",
	&"work_gloves": &"hands", &"mesh_gloves": &"hands",
	&"backpack": &"back",
}

## What you can make, in the order it is shown.
## goes: "beside" is on the water next to the raft, "on" stands on a floor piece, "round" hangs on the outside of one,
## "hand" is a tool, "bag" is something that goes in your pockets ("gives" says how many, if it is more than one),
## "arms" is something big that you carry, from scenes/loose. You are holding it once it is made.
## at: the bench you have to stand beside to make it. needs: a blueprint that has to be found first.
## ready: false hides it until it works.
const RECIPES: Dictionary[StringName, Dictionary] = {
	&"floor": {"name": "Floor piece", "goes": &"beside", "cost": {&"timber": 3, &"plastic": 2}, "says": "Makes the raft bigger"},
	&"still": {"name": "Water still", "goes": &"on", "cost": {&"timber": 4, &"plastic": 6, &"rope": 2}, "says": "Turns sea water into drinking water"},
	&"spear": {"name": "Spear", "goes": &"hand", "cost": {&"timber": 4, &"rope": 3}, "says": "Three good hits send a shark away"},
	&"net": {"name": "Catch net", "goes": &"beside", "cost": {&"timber": 4, &"rope": 8}, "says": "Catches whatever drifts into it"},
	&"guard": {"name": "Edge guard", "goes": &"round", "cost": {&"rope": 3, &"scrap": 1}, "says": "The shark can't bite the floor piece it hangs on"},
	&"locker": {"name": "Locker", "goes": &"on", "cost": {&"timber": 8, &"scrap": 2}, "says": "Room for more. Building takes from it by itself"},
	&"bunk": {"name": "Bunk", "goes": &"on", "cost": {&"timber": 8, &"plastic": 2, &"rope": 5}, "says": "Rest here, and wake here if you pass out"},
	# trees and gathering
	&"axe": {"name": "Axe", "goes": &"hand", "cost": {&"timber": 2, &"scrap": 2, &"rope": 1}, "says": "Fells trees. Mind which way they fall", "ready": false},
	&"saw_bench": {"name": "Saw bench", "goes": &"on", "cost": {&"timber": 6, &"scrap": 3}, "says": "Saws a log into timber", "ready": false},
	# fishing
	&"rod": {"name": "Fishing rod", "goes": &"hand", "cost": {&"timber": 2, &"rope": 2, &"scrap": 1}, "says": "Cast, wait for the bite, then fight it in", "ready": false},
	&"fish_bucket": {"name": "Fish bucket", "goes": &"arms", "cost": {&"plastic": 3, &"rope": 1}, "says": "Carries a small fish home alive", "ready": false},
	&"live_well": {"name": "Live well", "goes": &"on", "cost": {&"timber": 5, &"plastic": 4}, "says": "Keeps a big fish alive on the way home", "ready": false},
	# spearfishing
	&"spear_gun": {"name": "Spear gun", "goes": &"hand", "cost": {&"timber": 3, &"metal": 2, &"rubber": 2, &"rope": 2}, "says": "Shoots a spear on a line under water", "ready": false},
	# diving
	&"head_torch": {"name": "Head torch", "goes": &"bag", "cost": {&"wires": 1, &"glass": 1, &"plastic": 1}, "says": "Light where you look, wet or dry", "needs": &"head_torch", "ready": false},
	&"pump": {"name": "Air pump", "goes": &"on", "cost": {&"timber": 4, &"rubber": 2, &"scrap": 3, &"rope": 4}, "says": "Air down a hose for as long as someone pumps", "ready": false},
	&"lift_bag": {"name": "Lift bag", "goes": &"bag", "cost": {&"cloth": 2, &"rope": 1}, "says": "Fill it with your breath and it lifts heavy things off the bottom", "ready": false},
	# sailing
	&"paddle": {"name": "Paddle", "goes": &"hand", "cost": {&"timber": 3}, "says": "Moves the raft, a stroke at a time", "ready": false},
	&"sail": {"name": "Sail", "goes": &"on", "cost": {&"cloth": 6, &"timber": 4, &"rope": 4}, "says": "Turn it to the wind and go", "needs": &"sail", "ready": false},
	&"tiller": {"name": "Tiller", "goes": &"on", "cost": {&"timber": 5, &"scrap": 2, &"rope": 2}, "says": "The raft goes where you point it", "needs": &"tiller", "ready": false},
	# treasure
	&"spade": {"name": "Spade", "goes": &"hand", "cost": {&"timber": 2, &"scrap": 3}, "says": "For digging where the map says", "ready": false},
	# benches
	&"workbench": {"name": "Workbench", "goes": &"on", "cost": {&"timber": 8, &"stone": 2, &"scrap": 2}, "says": "For finer work than bare hands can do", "ready": false},
	&"grill": {"name": "Grill", "goes": &"on", "cost": {&"stone": 4, &"scrap": 2}, "says": "Cooks what you catch", "ready": false},
	&"furnace": {"name": "Furnace", "goes": &"on", "cost": {&"stone": 10, &"sand": 4}, "says": "Melts scrap into metal and sand into glass", "ready": false},
	&"drying_rack": {"name": "Drying rack", "goes": &"on", "cost": {&"timber": 4, &"twine": 4}, "says": "The sun does the work, for free", "ready": false},
	&"loom": {"name": "Loom", "goes": &"on", "cost": {&"timber": 6, &"twine": 6}, "says": "Weaves twine into cloth", "ready": false},
	# home
	&"cabinet": {"name": "Trophy cabinet", "goes": &"on", "cost": {&"timber": 6, &"glass": 2}, "says": "Shows off your treasure", "ready": false},
	&"tank": {"name": "Fish tank", "goes": &"on", "cost": {&"glass": 3, &"scrap": 1}, "says": "Small fish live here. Put tanks side by side and they join up", "ready": false},
}


## Can this be made now, by this crew?
static func is_open(kind: StringName, crew: Crew) -> bool:
	var r: Dictionary = RECIPES.get(kind, {})
	return not r.is_empty() and r.get("ready", true) and (not r.has("needs") or (crew != null and crew.knows(r.needs)))


## stuff, food or wear.
static func sort_of(kind: StringName) -> StringName:
	return &"food" if FOOD.has(kind) else (&"wear" if WEAR.has(kind) else &"stuff")


## The picture for something, or a plain box if nobody has drawn it yet.
static func icon(kind: StringName) -> Texture2D:
	var path := "res://assets/icons/%s.png" % kind
	return load(path if ResourceLoader.exists(path) else "res://assets/icons/locker.png")


## "2 timber, 1 rope"
static func in_words(goods: Dictionary) -> String:
	var parts: Array[String] = []
	for kind: StringName in GOODS:
		if goods.get(kind, 0) > 0:
			parts.append("%d %s" % [goods[kind], GOODS[kind].to_lower()])
	return ", ".join(parts)
