class_name Catalogue
extends RefCounted
## Everything you can carry or make, and what it costs. Change the numbers here to make the game kinder or harder.

const CARRY := 20 ## the most of one thing in one slot. How many slots you have is in pockets.gd
const LOCKER := 400 ## the most of one thing in one locker, if there is nothing else in it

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
	&"egg": "Gull egg",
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
	&"head_torch": "Head torch",
	# to use up
	&"lift_bag": "Lift bag",
	# found in the sand
	&"old_coin": "Old coin",
	&"shark_tooth": "Shark tooth",
	&"medal": "Medal",
	&"gold_ring": "Gold ring",
	# paid for a job
	&"bait": "Nan's bait",
}

## What eating one of these does. Both are out of 100. "sick" is the chance that it was a mistake.
const FOOD: Dictionary[StringName, Dictionary] = {
	&"coconut": {"food": 8, "water": 22},
	&"egg": {"food": 11, "water": 3, "sick": 0.10},
	&"raw_fish": {"food": 9, "water": 2, "sick": 0.25},
	&"grilled_fish": {"food": 28, "water": 0},
	&"smoked_fish": {"food": 34, "water": -4},
	&"dried_fish": {"food": 22, "water": -5},
	&"crab_meat": {"food": 6, "water": 0, "sick": 0.35},
	&"grilled_crab": {"food": 22, "water": 0},
	&"seaweed": {"food": 4, "water": 2},
	&"dried_seaweed": {"food": 9, "water": -3},
	&"stew": {"food": 50, "water": 20}, # a pot feeds two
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
	&"head_torch": &"light",
}

## What you can make, in the order it is shown.
## goes: "beside" is on the water next to the raft, "on" stands on a floor piece, "round" hangs on the outside of one,
## "hand" is a tool, "bag" is something that goes in your pockets ("gives" says how many, if it is more than one),
## "arms" is something big that you carry, from scenes/loose. You are holding it once it is made.
## at: the bench you have to stand beside to make it. needs: a blueprint that has to be found first.
## ready: false hides it until it works.
## The parts of a house go on an "edge", a "corner", "above" your head, as a "roof", as "stairs", "lean" on something or go down
## as "steps". They are picked in build mode and not from the list. group: which group they are in there. short: their name in
## the middle of a line. ashore or aboard: false for what can't be used on land, or on the raft.
const RECIPES: Dictionary[StringName, Dictionary] = {
	&"floor": {"name": "Floor piece", "goes": &"beside", "cost": {&"timber": 3, &"plastic": 2}, "says": "Makes the raft bigger"},
	&"still": {"name": "Water still", "goes": &"on", "cost": {&"timber": 4, &"plastic": 6, &"rope": 2}, "says": "Turns sea water into drinking water"},
	&"spear": {"name": "Spear", "goes": &"hand", "cost": {&"timber": 4, &"rope": 3}, "says": "Three good hits send a shark away"},
	&"net": {"name": "Catch net", "goes": &"beside", "ashore": false, "cost": {&"timber": 4, &"rope": 8}, "says": "Catches whatever drifts into it"},
	&"guard": {"name": "Edge guard", "goes": &"round", "ashore": false, "cost": {&"rope": 3, &"scrap": 1}, "says": "The shark can't bite the floor piece it hangs on"},
	&"locker": {"name": "Locker", "goes": &"on", "cost": {&"timber": 8, &"scrap": 2}, "says": "Room for more. Building takes from it by itself"},
	&"bunk": {"name": "Bunk", "goes": &"on", "cost": {&"timber": 8, &"plastic": 2, &"rope": 5}, "says": "Rest here, and wake here if you pass out"},
	# clothes and first aid
	&"bandage": {"name": "Bandage", "goes": &"bag", "cost": {&"cloth": 1, &"twine": 1}, "says": "Gives back 35 health over 5 seconds"},
	&"palm_hat": {"name": "Palm leaf hat", "goes": &"bag", "cost": {&"palm_leaf": 4, &"twine": 1}, "says": "Shade. You get thirsty much slower in the sun"},
	&"cap": {"name": "Cap", "goes": &"bag", "at": &"loom", "cost": {&"cloth": 1, &"twine": 1}, "says": "A bit of shade, and never in the way"},
	&"welding_helmet": {"name": "Welding helmet", "goes": &"bag", "at": &"workbench", "cost": {&"metal": 2, &"glass": 1}, "says": "Knocks hardly hurt. You see less to the sides"},
	&"dive_mask": {"name": "Dive mask", "goes": &"bag", "at": &"workbench", "cost": {&"glass": 1, &"rubber": 2}, "says": "See clearly under water"},
	&"work_shirt": {"name": "Work shirt", "goes": &"bag", "at": &"loom", "cost": {&"cloth": 2, &"twine": 1}, "says": "Keeps the sun off your back"},
	&"wetsuit": {"name": "Wetsuit", "goes": &"bag", "at": &"loom", "cost": {&"rubber": 5, &"cloth": 2, &"twine": 2}, "says": "Half the sting and a longer breath. Hot on deck"},
	&"life_jacket": {"name": "Life jacket", "goes": &"bag", "at": &"loom", "cost": {&"plastic": 6, &"cloth": 2, &"rope": 1}, "says": "Floats high and swims fast. No diving in it"},
	&"tyre_vest": {"name": "Tyre vest", "goes": &"bag", "at": &"workbench", "cost": {&"rubber": 6, &"rope": 3}, "says": "Bites do a third less. Slow in the water"},
	&"shark_suit": {"name": "Steel mesh suit", "goes": &"bag", "at": &"workbench", "cost": {&"metal": 10, &"twine": 4}, "says": "Teeth hardly get through. Heavy, so you sink"},
	&"shorts": {"name": "Shorts", "goes": &"bag", "at": &"loom", "cost": {&"cloth": 1, &"twine": 1}, "says": "Cool and light"},
	&"work_trousers": {"name": "Work trousers", "goes": &"bag", "at": &"loom", "cost": {&"cloth": 3, &"twine": 2}, "says": "Rock and coral cut you less"},
	&"tyre_guards": {"name": "Tyre shin guards", "goes": &"bag", "at": &"workbench", "cost": {&"rubber": 4, &"rope": 2}, "says": "Teeth and stings hardly reach your legs. Slower on foot"},
	&"boots": {"name": "Boots", "goes": &"bag", "at": &"workbench", "cost": {&"rubber": 3, &"cloth": 2}, "says": "No spine or coral gets through. Slow in the water"},
	&"flippers": {"name": "Flippers", "goes": &"bag", "at": &"workbench", "cost": {&"rubber": 4, &"plastic": 2}, "says": "Much faster in the water, clumsy on deck"},
	&"work_gloves": {"name": "Work gloves", "goes": &"bag", "at": &"loom", "cost": {&"cloth": 1, &"twine": 1}, "says": "Good for rope and timber"},
	&"mesh_gloves": {"name": "Steel mesh gloves", "goes": &"bag", "at": &"workbench", "cost": {&"metal": 4, &"twine": 1}, "says": "Pick up crabs and spiny fish without harm"},
	&"backpack": {"name": "Backpack", "goes": &"bag", "at": &"loom", "cost": {&"cloth": 4, &"rope": 2, &"twine": 2}, "says": "Room for 8 more piles"},
	# trees and gathering
	&"axe": {"name": "Axe", "goes": &"hand", "cost": {&"timber": 2, &"scrap": 2, &"rope": 1}, "says": "Fells trees. Mind which way they fall"},
	&"saw_bench": {"name": "Saw bench", "goes": &"on", "cost": {&"timber": 6, &"scrap": 3}, "says": "Saws a log into timber"},
	# fishing
	&"rod": {"name": "Fishing rod", "goes": &"hand", "cost": {&"timber": 2, &"rope": 2, &"scrap": 1}, "says": "Cast, wait for the bite, then fight it in"},
	&"fish_bucket": {"name": "Fish bucket", "goes": &"arms", "cost": {&"plastic": 3, &"rope": 1}, "says": "Carries a small fish home alive"},
	&"live_well": {"name": "Live well", "goes": &"on", "cost": {&"timber": 5, &"plastic": 4}, "says": "Keeps a big fish alive on the way home"},
	# spearfishing
	&"spear_gun": {"name": "Spear gun", "goes": &"hand", "cost": {&"timber": 3, &"metal": 2, &"rubber": 2, &"rope": 2}, "at": &"workbench", "says": "Shoots a spear on a line under water, a long way"},
	# diving
	&"head_torch": {"name": "Head torch", "goes": &"bag", "cost": {&"wires": 1, &"glass": 1, &"plastic": 1}, "at": &"workbench", "says": "Light where you look, wet or dry", "needs": &"head_torch"},
	&"pump": {"name": "Air pump", "goes": &"on", "cost": {&"timber": 4, &"rubber": 2, &"scrap": 3, &"rope": 4}, "at": &"workbench", "says": "Air down a hose for as long as someone pumps"},
	&"lift_bag": {"name": "Lift bag", "goes": &"bag", "cost": {&"cloth": 2, &"rope": 1}, "says": "Fill it with your breath and it lifts heavy things off the bottom"},
	# sailing
	&"paddle": {"name": "Paddle", "goes": &"hand", "cost": {&"timber": 3}, "says": "Moves the raft, a stroke at a time"},
	&"sail": {"name": "Sail", "goes": &"on", "cost": {&"cloth": 6, &"timber": 4, &"rope": 4}, "says": "Turn it to the wind and go", "needs": &"sail"},
	&"tiller": {"name": "Tiller", "goes": &"on", "cost": {&"timber": 5, &"scrap": 2, &"rope": 2}, "says": "The raft goes where you point it", "needs": &"tiller"},
	# treasure
	&"spade": {"name": "Spade", "goes": &"hand", "cost": {&"timber": 2, &"scrap": 3}, "says": "For digging where the map says"},
	# benches
	&"workbench": {"name": "Workbench", "goes": &"on", "cost": {&"timber": 8, &"stone": 2, &"scrap": 2}, "says": "For finer work than bare hands can do"},
	&"grill": {"name": "Grill", "goes": &"on", "cost": {&"stone": 4, &"scrap": 2}, "says": "Cooks what you catch"},
	&"furnace": {"name": "Furnace", "goes": &"on", "cost": {&"stone": 8, &"sand": 4}, "says": "Melts scrap into metal and sand into glass"},
	&"drying_rack": {"name": "Drying rack", "goes": &"on", "cost": {&"timber": 4, &"twine": 4}, "says": "The sun does the work, for free"},
	&"loom": {"name": "Loom", "goes": &"on", "cost": {&"timber": 6, &"twine": 6}, "says": "Weaves twine into cloth, and twists rope"},
	&"grindstone": {"name": "Grindstone", "goes": &"on", "cost": {&"stone": 3, &"timber": 2}, "says": "A sharp axe or spear bites a third harder"},
	&"rain_barrel": {"name": "Rain barrel", "goes": &"on", "cost": {&"timber": 4, &"metal": 1}, "says": "Fills when it rains, and anyone can drink"},
	&"rubber": {"name": "Rubber", "goes": &"bag", "at": &"workbench", "cost": {&"scrap": 3}, "says": "Old seals and hoses out of scrap. A tyre gives more"},
	&"rope": {"name": "Rope", "goes": &"bag", "cost": {&"twine": 3}, "says": "Twisted by hand. A loom makes more of the same twine"},
	# houses, on the raft and on land. Where they go is worked out in builder.gd, and what they are in frame.gd
	&"foundation": {"name": "Floor on posts", "short": "floor", "goes": &"beside", "cost": {&"timber": 3}, "says": "Starts a house, or makes one bigger", "ready": false},
	&"steps": {"name": "Steps", "goes": &"steps", "group": &"floors", "aboard": false, "cost": {&"timber": 2}, "says": "From the edge of a floor down to the ground"},
	&"stairs": {"name": "Stairs", "goes": &"stairs", "group": &"floors", "cost": {&"timber": 6}, "says": "Up to the next floor. Two floor pieces long"},
	&"ladder": {"name": "Ladder", "goes": &"lean", "group": &"floors", "cost": {&"timber": 2, &"rope": 1}, "says": "Up to the next floor, in no room at all"},
	&"upper": {"name": "Upper floor", "goes": &"above", "group": &"floors", "cost": {&"timber": 3}, "says": "A floor over your head. It rests on walls and pillars"},
	&"wall": {"name": "Wall", "goes": &"edge", "group": &"walls", "cost": {&"timber": 3}, "says": "Keeps the wind out and holds up a roof"},
	&"window": {"name": "Wall with a window", "short": "window", "goes": &"edge", "group": &"walls", "cost": {&"timber": 4}, "says": "Look out over the sea"},
	&"doorway": {"name": "Wall with a door", "short": "door", "goes": &"edge", "group": &"walls", "cost": {&"timber": 5, &"rope": 1}, "says": "Opens away from you, whichever side you are on"},
	&"half_wall": {"name": "Half wall", "goes": &"edge", "group": &"walls", "cost": {&"timber": 2}, "says": "Low enough to look over"},
	&"fence": {"name": "Fence", "goes": &"edge", "group": &"walls", "cost": {&"timber": 2}, "says": "So that nobody walks off the edge in the dark"},
	&"pillar": {"name": "Pillar", "goes": &"corner", "group": &"walls", "cost": {&"timber": 2, &"rope": 1}, "says": "Holds up a roof where there is no wall"},
	&"wall_tin": {"name": "Sheet metal wall", "short": "wall", "goes": &"edge", "group": &"walls", "sound": &"metal_step", "cost": {&"scrap": 2, &"timber": 1}, "says": "Rusty, dented and strong"},
	&"window_tin": {"name": "Sheet metal window", "short": "window", "goes": &"edge", "group": &"walls", "sound": &"metal_step", "cost": {&"scrap": 2, &"timber": 1, &"glass": 1}, "says": "A window with glass in it"},
	&"doorway_tin": {"name": "Sheet metal door", "short": "door", "goes": &"edge", "group": &"walls", "sound": &"metal_step", "cost": {&"scrap": 3, &"timber": 2}, "says": "It bangs when it shuts"},
	&"half_wall_tin": {"name": "Low sheet metal", "short": "half wall", "goes": &"edge", "group": &"walls", "sound": &"metal_step", "cost": {&"scrap": 1, &"timber": 1}, "says": "Low enough to look over"},
	&"roof_palm": {"name": "Thatched roof", "short": "roof", "goes": &"roof", "group": &"roofs", "sound": &"thatch", "cost": {&"palm_leaf": 3, &"timber": 1}, "says": "Shapes itself to the house. Keeps the rain off"},
	&"roof_tin": {"name": "Sheet metal roof", "short": "roof", "goes": &"roof", "group": &"roofs", "sound": &"metal_step", "cost": {&"scrap": 2, &"timber": 1}, "says": "Shapes itself to the house. Loud in the rain"},
	# home
	&"cabinet": {"name": "Trophy cabinet", "goes": &"on", "group": &"home", "cost": {&"timber": 6, &"glass": 2}, "says": "Shows off your treasure and your best fish"},
	&"tank": {"name": "Fish tank", "goes": &"on", "group": &"home", "cost": {&"glass": 3, &"scrap": 1}, "says": "Small fish live here. Put tanks side by side and they join up"},
	&"table": {"name": "Table", "goes": &"on", "group": &"home", "cost": {&"timber": 5}, "says": "Room on top for four small things, such as a torch"},
	&"stool": {"name": "Stool", "goes": &"small", "group": &"home", "cost": {&"timber": 2}, "says": "Three legs, so it never wobbles"},
	&"seat": {"name": "Bench seat", "goes": &"on", "group": &"home", "cost": {&"timber": 4}, "says": "Half a log with room for two"},
	&"shelf": {"name": "Shelf", "goes": &"on", "group": &"home", "cost": {&"timber": 6, &"cloth": 1}, "says": "Books, blankets and a tin mug. Somebody lives here"},
	&"rug": {"name": "Rag rug", "goes": &"flat", "group": &"home", "cost": {&"cloth": 2, &"twine": 2}, "says": "Lies under everything else"},
	&"sign": {"name": "Painted sign", "goes": &"small", "group": &"home", "cost": {&"timber": 2}, "says": "A fish, an arrow, the sun or an anchor. Use it to paint another"},
	&"torch": {"name": "Torch", "goes": &"small", "group": &"home", "cost": {&"timber": 2, &"cloth": 1}, "says": "Light for a path, a beach or a dark corner"},
	&"flagpole": {"name": "Flagpole", "goes": &"small", "group": &"home", "cost": {&"timber": 3, &"cloth": 1, &"rope": 1}, "says": "So everyone knows whose island this is"},
}


## Can this be made now, by this crew?
static func is_open(kind: StringName, crew: Crew) -> bool:
	var r: Dictionary = RECIPES.get(kind, {})
	return not r.is_empty() and r.get("ready", true) and (not r.has("needs") or (crew != null and crew.knows(r.needs)))


## Is it a part of a house? Those are picked in build mode, so the list of things to make leaves them out.
static func is_house_part(kind: StringName) -> bool:
	return RECIPES[kind].goes in [&"edge", &"corner", &"above", &"roof", &"stairs", &"lean", &"steps"]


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
