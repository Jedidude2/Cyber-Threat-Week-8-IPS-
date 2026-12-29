class_name Species
extends RefCounted
## The fish you can catch. Real ones only, with their real sizes. FISH ART draws them, see live_fish.gd.
##
## long: metres, nose to tail, of an ordinary one. kilos: the smallest, an ordinary one and the biggest.
## home: "tank" for small ones, "pond" for big ones. lives: where to look, see places.gd, or "lagoon" or "open" for open sea.
## when: "day", "night", "dusk" or "any". rare: 0 common, 1 now and then, 2 rare, 3 once in a long while.
## fight: how hard it pulls, from 0 to 1. pays: what a trader gives for an ordinary one. hint: for the log book, before you have one.

const ALL: Dictionary[StringName, Dictionary] = {
	&"clownfish": {"name": "Clown anemonefish", "long": 0.14, "kilos": Vector3(0.02, 0.04, 0.08), "home": &"tank", "lives": [&"reef", &"lagoon"], "when": &"day", "rare": 0, "fight": 0.05, "pays": 6, "hint": "Never strays far from its anemone"},
	&"butterflyfish": {"name": "Threadfin butterflyfish", "long": 0.21, "kilos": Vector3(0.08, 0.16, 0.30), "home": &"tank", "lives": [&"lagoon", &"reef", &"sandbar"], "when": &"day", "rare": 0, "fight": 0.10, "pays": 7, "hint": "Goes about in pairs, in the shallows at home"},
	&"blue_tang": {"name": "Blue tang", "long": 0.25, "kilos": Vector3(0.20, 0.35, 0.60), "home": &"tank", "lives": [&"reef", &"rocks"], "when": &"day", "rare": 1, "fight": 0.18, "pays": 12, "hint": "In a crowd, over living coral"},
	&"moorish_idol": {"name": "Moorish idol", "long": 0.24, "kilos": Vector3(0.12, 0.25, 0.45), "home": &"tank", "lives": [&"rocks", &"wreck"], "when": &"day", "rare": 1, "fight": 0.15, "pays": 14, "hint": "Where rock drops into deep water"},
	&"lionfish": {"name": "Lionfish", "long": 0.34, "kilos": Vector3(0.40, 0.80, 1.30), "home": &"tank", "lives": [&"wreck", &"reef"], "when": &"dusk", "rare": 1, "fight": 0.25, "pays": 20, "hint": "Hangs in the shade of wreckage. Mind the spines"},
	&"mandarinfish": {"name": "Mandarinfish", "long": 0.12, "kilos": Vector3(0.01, 0.03, 0.05), "home": &"tank", "lives": [&"reef"], "when": &"dusk", "rare": 3, "fight": 0.04, "pays": 60, "hint": "Comes out of the rubble as the sun goes down"},
	&"coral_trout": {"name": "Coral trout", "long": 0.70, "kilos": Vector3(1.5, 4.0, 14.0), "home": &"pond", "lives": [&"reef", &"rocks", &"wreck"], "when": &"any", "rare": 0, "fight": 0.45, "pays": 30, "hint": "Waits under ledges on any reef"},
	&"red_emperor": {"name": "Red emperor", "long": 0.70, "kilos": Vector3(2.0, 6.0, 20.0), "home": &"pond", "lives": [&"wreck", &"rocks"], "when": &"any", "rare": 1, "fight": 0.55, "pays": 45, "hint": "Deep, close to something big and broken"},
	&"trevally": {"name": "Giant trevally", "long": 1.05, "kilos": Vector3(6.0, 18.0, 55.0), "home": &"pond", "lives": [&"rocks", &"sandbar", &"open"], "when": &"dusk", "rare": 1, "fight": 0.90, "pays": 60, "hint": "Hunts where the waves hit rock. Hold on tight"},
	&"barracuda": {"name": "Great barracuda", "long": 1.20, "kilos": Vector3(3.0, 9.0, 30.0), "home": &"pond", "lives": [&"wreck", &"open", &"sandbar"], "when": &"any", "rare": 1, "fight": 0.75, "pays": 40, "hint": "Hangs dead still, and likes anything that glints"},
	&"mahi_mahi": {"name": "Mahi-mahi", "long": 1.20, "kilos": Vector3(4.0, 10.0, 30.0), "home": &"pond", "lives": [&"open"], "when": &"day", "rare": 1, "fight": 0.80, "pays": 55, "hint": "Under anything afloat, far from land"},
	&"maori_wrasse": {"name": "Humphead wrasse", "long": 1.60, "kilos": Vector3(18.0, 45.0, 150.0), "home": &"pond", "lives": [&"reef"], "when": &"day", "rare": 3, "fight": 0.70, "pays": 220, "hint": "One old giant rules the reef garden"},
}


## How long one of this weight is, in metres.
static func length_of(kind: StringName, kilos: float) -> float:
	var one := ALL[kind]
	return float(one.long) * pow(maxf(kilos, 0.001) / (one.kilos as Vector3).y, 1.0 / 3.0)


## A likely weight. Most are ordinary, and now and then there is a very big one. "luck" from 0 to 1 pushes it up.
static func weigh(kind: StringName, luck := 0.0) -> float:
	var k: Vector3 = ALL[kind].kilos
	var r := clampf(randfn(0.0, 0.42) + luck * 0.6, -1.0, 1.0)
	var kilos := lerpf(k.y, k.z, r * r) if r > 0.0 else lerpf(k.y, k.x, -r)
	return snappedf(kilos, 0.01 if k.y < 1.0 else 0.1)


static func in_words(kilos: float) -> String:
	return "%d g" % roundi(kilos * 1000.0) if kilos < 1.0 else "%.1f kg" % kilos
