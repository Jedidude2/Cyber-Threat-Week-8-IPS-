class_name Market
extends RefCounted
## What things are worth, what each trader brings along and what they want.
##
## PRICES is what a trader asks for one. They give about a third of that for the same thing, and more if they really want it.
## Fish are worth what Species says for an ordinary one, and treasure what Treasures says.

const PRICES: Dictionary[StringName, int] = {
	&"timber": 4, &"plastic": 3, &"rope": 6, &"scrap": 6, &"cloth": 9, &"glass": 10, &"wires": 12, &"stone": 2, &"twine": 3, &"palm_leaf": 2,
	&"sand": 1, &"charcoal": 3, &"metal": 16, &"rubber": 10,
	&"coconut": 5, &"raw_fish": 5, &"grilled_fish": 9, &"smoked_fish": 14, &"dried_fish": 11, &"crab_meat": 8, &"grilled_crab": 14, &"seaweed": 3,
	&"dried_seaweed": 5, &"stew": 20, &"bandage": 14,
	&"palm_hat": 14, &"cap": 18, &"welding_helmet": 60, &"dive_mask": 55, &"work_shirt": 26, &"wetsuit": 170, &"life_jacket": 75, &"tyre_vest": 90,
	&"shark_suit": 420, &"shorts": 20, &"work_trousers": 34, &"tyre_guards": 45, &"boots": 58, &"flippers": 70, &"work_gloves": 24, &"mesh_gloves": 95,
	&"backpack": 120, &"lift_bag": 65, &"head_torch": 110,
	&"old_coin": 27, &"shark_tooth": 18, &"medal": 60, &"gold_ring": 130,
}

## Things that are not goods: a drink you have on the spot, a plan, a good idea, a tool.
const SPECIALS: Dictionary[StringName, Dictionary] = {
	&"cold_drink": {"name": "Ice cold drink", "price": 4, "says": "Straight out of the ice, down in one go. Gives you 35 water", "picture": &"water"},
	&"idea": {"name": "An idea", "price": 12, "says": "Something true about the sea that you didn't know yet", "picture": &"seaweed"},
	&"head_torch_plan": {"name": "Head torch blueprint", "price": 85, "says": "How to make a light for your head out of wires, glass and plastic", "picture": &"wires"},
	&"spear_gun": {"name": "Spear gun", "price": 240, "says": "Shoots a spear on a line under water", "picture": &"spear", "tool": true},
	&"axe": {"name": "Axe", "price": 42, "says": "Fells trees. Tug put the edge on it himself", "picture": &"axe", "tool": true},
	&"spade": {"name": "Spade", "price": 34, "says": "Digs up what somebody buried", "picture": &"spade", "tool": true},
	&"rod": {"name": "Fishing rod", "price": 38, "says": "Cast, wait for the bite, then fight it in", "picture": &"rod", "tool": true},
	&"whisper": {"name": "A whisper", "price": 40, "says": "Where something old is lying that nobody has brought up yet", "picture": &"map"},
	&"odd_box": {"name": "Box, unopened", "price": 45, "says": "Nobody knows what is in it. Cutter has asked it nicely", "picture": &"locker"},
}

## What each of them has aboard: how few and how many, and how likely it is that they have any at all.
const BRINGS: Dictionary[StringName, Dictionary] = {
	&"nola": {&"cold_drink": [4, 8, 1.0], &"rope": [8, 20, 1.0], &"twine": [8, 20, 1.0], &"scrap": [4, 12, 0.9], &"crab_meat": [2, 5, 0.6], &"smoked_fish": [2, 4, 0.7],
		&"coconut": [2, 5, 0.6], &"bandage": [1, 3, 0.7], &"dive_mask": [1, 1, 0.75], &"flippers": [1, 1, 0.7]},
	&"jasper": {&"cloth": [6, 16, 1.0], &"twine": [6, 14, 0.7], &"cap": [1, 2, 0.6], &"work_shirt": [1, 1, 0.7], &"shorts": [1, 2, 0.6], &"work_trousers": [1, 1, 0.6],
		&"work_gloves": [1, 2, 0.6], &"backpack": [1, 1, 0.8], &"boots": [1, 1, 0.75], &"wetsuit": [1, 1, 0.5], &"life_jacket": [1, 1, 0.6], &"head_torch_plan": [1, 1, 1.0], &"idea": [2, 3, 1.0]},
	&"boof": {&"metal": [4, 12, 1.0], &"glass": [4, 10, 1.0], &"wires": [4, 10, 1.0], &"rubber": [4, 12, 1.0], &"scrap": [8, 20, 0.8], &"plastic": [8, 20, 0.8],
		&"welding_helmet": [1, 1, 0.5], &"mesh_gloves": [1, 1, 0.5], &"lift_bag": [1, 2, 0.6], &"head_torch": [1, 1, 0.4], &"spear_gun": [1, 1, 0.7], &"shark_suit": [1, 1, 0.55]},
	# and the stalls in Container Town, see stall.gd
	&"nan": {&"cold_drink": [6, 10, 1.0], &"stew": [2, 4, 1.0], &"grilled_fish": [3, 6, 1.0], &"grilled_crab": [1, 3, 0.7], &"smoked_fish": [2, 5, 0.8], &"coconut": [3, 6, 1.0], &"bait": [4, 8, 1.0],
		&"dried_seaweed": [2, 6, 0.6], &"bandage": [2, 4, 0.9], &"twine": [6, 14, 0.7]},
	&"tug": {&"metal": [6, 14, 1.0], &"scrap": [10, 24, 1.0], &"wires": [4, 10, 1.0], &"glass": [3, 8, 0.9], &"rubber": [4, 12, 0.9], &"timber": [10, 24, 1.0], &"rope": [8, 20, 1.0],
		&"axe": [1, 1, 1.0], &"spade": [1, 1, 1.0], &"rod": [1, 1, 0.8], &"work_gloves": [1, 2, 0.8], &"welding_helmet": [1, 1, 0.5], &"lift_bag": [1, 2, 0.7]},
	&"cutter": {&"whisper": [1, 2, 1.0], &"odd_box": [1, 2, 1.0], &"spear_gun": [1, 1, 0.45], &"wetsuit": [1, 1, 0.5], &"flippers": [1, 1, 0.5], &"dive_mask": [1, 1, 0.5], &"mesh_gloves": [1, 1, 0.5],
		&"shark_suit": [1, 1, 0.3], &"head_torch": [1, 1, 0.5], &"medal": [1, 1, 0.35], &"gold_ring": [1, 1, 0.25], &"backpack": [1, 1, 0.4]},
}

## What they buy, and how keen they are. 1 is the usual third of the price.
const WANTS: Dictionary[StringName, Dictionary] = {
	&"nola": {&"raw_fish": 1.2, &"grilled_fish": 1.2, &"smoked_fish": 1.2, &"dried_fish": 1.1, &"crab_meat": 1.3, &"grilled_crab": 1.2, &"seaweed": 1.0, &"dried_seaweed": 1.0, &"coconut": 1.0, &"stew": 1.4},
	&"jasper": {&"cloth": 1.2, &"twine": 1.0, &"palm_leaf": 1.0, &"palm_hat": 1.4, &"cap": 1.0, &"work_shirt": 1.0, &"shorts": 1.0, &"work_trousers": 1.0, &"work_gloves": 1.0, &"coconut": 0.8,
		&"old_coin": 1.0, &"shark_tooth": 1.1, &"medal": 1.0, &"gold_ring": 1.0},
	&"boof": {&"scrap": 1.4, &"metal": 1.3, &"wires": 1.3, &"rubber": 1.2, &"plastic": 1.0, &"glass": 1.2, &"stone": 0.6, &"timber": 0.8, &"tyre_vest": 1.0, &"tyre_guards": 1.0, &"welding_helmet": 1.1,
		&"old_coin": 1.0, &"medal": 1.2, &"gold_ring": 1.1, &"lift_bag": 1.0},
	&"nan": {&"raw_fish": 2.0, &"grilled_fish": 1.7, &"smoked_fish": 1.7, &"dried_fish": 1.6, &"crab_meat": 2.0, &"grilled_crab": 1.6, &"seaweed": 1.4, &"dried_seaweed": 1.4, &"coconut": 1.7, &"stew": 1.6, &"charcoal": 1.2},
	&"tug": {&"scrap": 2.0, &"metal": 1.7, &"wires": 1.7, &"rubber": 1.5, &"glass": 1.5, &"plastic": 1.2, &"timber": 1.2, &"rope": 1.2, &"stone": 1.0, &"charcoal": 1.4, &"welding_helmet": 1.3, &"tyre_guards": 1.2},
	&"cutter": {&"old_coin": 1.6, &"shark_tooth": 1.5, &"medal": 1.6, &"gold_ring": 1.6, &"head_torch": 1.2, &"dive_mask": 1.2, &"backpack": 1.1},
}
const FISH: Dictionary[StringName, float] = {&"nola": 1.0, &"nan": 1.3} ## who buys whole fish, and how well they pay
const TREASURE: Dictionary[StringName, float] = {&"jasper": 1.0, &"boof": 1.15, &"cutter": 1.35} ## who buys treasure, and how well they pay
const BUYERS: Dictionary[StringName, String] = {&"nola": "Nola, on the trawler", &"jasper": "Jasper, with the patched sail", &"boof": "Boof, on the barge",
	&"nan": "Nan at the market", &"tug": "Tug under the cranes", &"cutter": "Cutter in the Hold, after dark"} ## as people here call them

## What may be in an unopened box, how likely it is, and what there is to say about it.
const IN_THE_BOX: Array[Array] = [
	[20, {&"old_coin": 2}, "Two old coins, wrapped in a bus ticket"], [16, {&"wires": 7}, "Wires. Seven of them, and a note that says sorry"],
	[14, {&"cloth": 5, &"twine": 3}, "Curtains. Very nearly the right length for something"], [12, {&"shark_tooth": 3}, "Three shark teeth, labelled Tuesday"],
	[12, {&"smoked_fish": 3}, "Somebody's lunch. Smoked, luckily"], [10, {&"medal": 1}, "A medal, for something with horses"],
	[10, {&"glass": 6}, "Six panes of glass. Cutter looks as surprised as you are"], [6, {&"gold_ring": 1}, "A gold ring. Inside it says: for the other one"],
]
const THIRD := 0.34

## What they may ask for next time: kind, how many, and what for.
const ORDERS: Dictionary[StringName, Array] = {
	&"nola": [
		{"fish": &"coral_trout", "n": 3, "words": "Three coral trout, any size"}, {"fish": &"red_emperor", "n": 2, "words": "Two red emperor, any size"},
		{"fish": &"barracuda", "n": 2, "words": "Two barracuda. Mind the teeth"}, {"fish": &"mahi_mahi", "n": 1, "words": "One mahi-mahi, from the open sea"},
		{"fish": &"trevally", "n": 1, "words": "One giant trevally"}, {"fish": &"lionfish", "n": 2, "words": "Two lionfish, spines and all"},
		{"goods": &"crab_meat", "n": 6, "words": "Six bits of crab"}, {"goods": &"seaweed", "n": 12, "words": "Twelve bits of seaweed. Don't ask"}],
	&"jasper": [
		{"goods": &"cloth", "n": 10, "words": "Ten bits of cloth, any colour but beige"}, {"goods": &"palm_leaf", "n": 16, "words": "Sixteen palm leaves for a rather large hat"},
		{"goods": &"twine", "n": 14, "words": "Fourteen twine. I am down to my last stitch"}, {"goods": &"palm_hat", "n": 2, "words": "Two palm leaf hats, so I can see how you did it"},
		{"goods": &"rope", "n": 12, "words": "Twelve rope for the washing line"}],
	&"boof": [
		{"goods": &"scrap", "n": 14, "words": "Fourteen scrap metal"}, {"goods": &"metal", "n": 5, "words": "Five metal bars, straight ones"},
		{"goods": &"wires", "n": 6, "words": "Six wires for the radio"}, {"goods": &"rubber", "n": 8, "words": "Eight rubber for the engine mounts"},
		{"goods": &"plastic", "n": 18, "words": "Eighteen plastic. I have a plan"}, {"goods": &"timber", "n": 18, "words": "Eighteen timber for a bigger shed"}],
}


## What they ask for one of these.
static func asks(kind: StringName, scarce := 1.0, trust := 0.0) -> int:
	var base: int = SPECIALS[kind].price if SPECIALS.has(kind) else PRICES.get(kind, 10)
	return maxi(roundi(base * scarce * (1.0 - 0.15 * trust)), 1)


## What they give for one of these. 0 if they don't want it.
static func gives(who: StringName, kind: StringName, trust := 0.0) -> int:
	var keen: float = WANTS[who].get(kind, 0.0)
	return maxi(roundi(PRICES.get(kind, 0) * THIRD * keen * (1.0 + 0.15 * trust)), 1) if keen > 0.0 and PRICES.has(kind) else 0


## What Nola or Nan gives for a fish. Nobody else buys them whole. Heavy ones are worth more, and live ones a good deal more.
static func gives_fish(who: StringName, kind: StringName, kilos: float, alive: bool, trust := 0.0) -> int:
	if not FISH.has(who) or not Species.ALL.has(kind):
		return 0
	var one := Species.ALL[kind]
	var big := clampf(pow(maxf(kilos, 0.001) / (one.kilos as Vector3).y, 0.75), 0.35, 4.0)
	return maxi(roundi(float(one.pays) * big * FISH[who] * (1.5 if alive else 1.0) * (1.0 + 0.15 * trust)), 1)


static func gives_treasure(who: StringName, what: StringName, trust := 0.0) -> int:
	return roundi(float(Treasures.ALL[what].pays) * TREASURE.get(who, 0.0) * (1.0 + 0.10 * trust)) if Treasures.ALL.has(what) else 0


static func name_of(kind: StringName) -> String:
	if SPECIALS.has(kind):
		return SPECIALS[kind].name
	if Species.ALL.has(kind):
		return Species.ALL[kind].name
	if Treasures.ALL.has(kind):
		return Treasures.ALL[kind].name
	return Catalogue.GOODS.get(kind, String(kind).capitalize())


## Opens an unopened box: {"goods", "words"}
static func what_is_in_the_box() -> Dictionary:
	var all := 0
	for row in IN_THE_BOX:
		all += int(row[0])
	var luck := randi() % all
	for row in IN_THE_BOX:
		luck -= int(row[0])
		if luck < 0:
			return {"goods": row[1], "words": row[2]}
	return {"goods": {}, "words": "Nothing. A very well kept nothing"}


## A fresh load for this visit: kind: {"n", "price"}. A few things are hard to get this trip and cost more.
static func load_up(who: StringName, trust: float, crew: Crew) -> Dictionary[StringName, Dictionary]:
	var out: Dictionary[StringName, Dictionary] = {}
	for kind: StringName in BRINGS[who]:
		var row: Array = BRINGS[who][kind]
		if randf() > row[2] or not _is_real(kind, crew):
			continue
		var scarce := 1.0
		var n := randi_range(row[0], row[1])
		if randf() < 0.22 and not SPECIALS.has(kind):
			scarce = randf_range(1.3, 1.7)
			n = maxi(n / 2, 1)
		out[kind] = {"n": n, "price": asks(kind, scarce, trust), "scarce": scarce > 1.0}
	return out


static func _is_real(kind: StringName, crew: Crew) -> bool:
	if not Catalogue.RECIPES.get(kind, {}).get("ready", true):
		return false # nothing to do with it yet, so nobody sells it
	if kind == &"head_torch_plan": # nor the plan for something that can't be made
		return Catalogue.RECIPES.head_torch.get("ready", true) and crew != null and not crew.knows(&"head_torch")
	return SPECIALS.has(kind) or Catalogue.GOODS.has(kind)


## Something to bring next time. It pays a good deal better than the market.
static func new_order(who: StringName, last: Dictionary) -> Dictionary:
	var all: Array = ORDERS[who].filter(func(o: Dictionary) -> bool: return o.words != last.get("words", ""))
	var one: Dictionary = (all.pick_random() as Dictionary).duplicate()
	var each := float(Species.ALL[one.fish].pays) if one.has("fish") else PRICES[one.goods] * 0.62
	one["pays"] = int(ceilf(each * one.n * 1.65 / 5.0) * 5.0)
	one["taken"] = false
	return one
