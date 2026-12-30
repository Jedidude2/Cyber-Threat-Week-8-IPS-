class_name About
extends RefCounted
## One plain line about everything you can carry. What clothes do is in outfit.gd, and what food does in catalogue.gd.

const SAYS: Dictionary[StringName, String] = {
	&"timber": "Boards and beams from who knows how many boats. Half of everything is made of it.",
	&"plastic": "Drums and bottles that will not sink. Good under a floor.",
	&"rope": "Holds a raft together, and most other things too.",
	&"scrap": "Rusty, bent, and still stronger than wood. A furnace turns it into bars.",
	&"cloth": "Sailcloth and old shirts. For clothes, bandages and sails.",
	&"glass": "Clear and brittle. For masks, lamps and tanks.",
	&"wires": "Copper out of something that used to work.",
	&"stone": "Heavy, and it does not burn. For a hearth or a furnace.",
	&"twine": "Thin cord twisted from palm fibre. A loom weaves it into cloth.",
	&"palm_leaf": "Strip it for twine, or lay it on a roof.",
	&"sand": "A furnace melts it into glass.",
	&"charcoal": "Burns hotter and longer than wood.",
	&"metal": "Clean bars, ready to be worked.",
	&"rubber": "Cut from tyres. It keeps water out and teeth off.",
	&"coconut": "Sweet water and white flesh. Good for thirst.",
	&"raw_fish": "You could eat it like this. Your belly may not thank you.",
	&"grilled_fish": "Hot, and it fills you up.",
	&"smoked_fish": "Fills you well, and makes you a little thirsty.",
	&"dried_fish": "Dried in the sun and the wind for nothing. Makes you a little thirsty.",
	&"crab_meat": "Raw crab is a gamble. Cook it first.",
	&"grilled_crab": "Worth the pinched fingers.",
	&"bait": "Nobody asks what is in it. Choose it for your hook, and rarer fish come round for a while.",
	&"seaweed": "Slimy, salty, and better than nothing.",
	&"dried_seaweed": "Crisp and salty. It keeps for ever.",
	&"stew": "Everything in one pot. The best meal there is out here.",
	&"bandage": "Wrap yourself up and get 35 health back over 5 seconds.",
	&"lift_bag": "Tie it to something heavy on the bottom and fill it with your breath.",
}


static func says(kind: StringName) -> String:
	if Outfit.DOES.has(kind):
		return Outfit.DOES[kind].says + "."
	return SAYS.get(kind, Catalogue.RECIPES.get(kind, {}).get("says", ""))


## What eating it does, for a card: [picture, words, colour].
static func facts(kind: StringName) -> Array:
	var out := []
	for pair: Array in [[&"food", "food"], [&"water", "water"]]:
		var n := int(Catalogue.FOOD.get(kind, {}).get(pair[1], 0))
		if n != 0:
			out.append([pair[0], "%+d" % n, Letters.RUST if n < 0 else Letters.INK])
	return out
