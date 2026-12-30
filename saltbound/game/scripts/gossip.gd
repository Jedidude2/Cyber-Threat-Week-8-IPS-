class_name Gossip
extends RefCounted
## What people in the town can tell you, and all of it is true: where a fish you never caught lives and at what hour, what an old
## treasure lies near, that a storm is on its way, which places nobody has shown you yet, and what a job was really about.
##
##   Gossip.all(node, &"nan")    everything this person could tell just now: [{"id", "words", "deep"}, ...], the best of it first
## "deep" is for after dark or for friends. The id is remembered once it has been told, see residents.gd.

const AT: Dictionary[StringName, String] = {&"reef": "at the reef garden", &"lagoon": "in the lagoon at home", &"sandbar": "off the sandbar", &"rocks": "round Gull Rocks", &"wreck": "at the wreck",
	&"open": "out on the open sea", &"home": "on your own island"}
const WHEN: Dictionary[StringName, String] = {&"day": "by day", &"night": "after dark", &"dusk": "when the sun is low", &"any": "at any hour"}
const HIDDEN: Dictionary[StringName, String] = { ## places that take some finding, and what is there
	&"light": "a lighthouse, up to its waist in the sea", &"plane": "a plane with its tail out of the water", &"pump": "an old platform with a pump on it",
	&"arch": "a stone arch you can sail through", &"vanishing": "a sandbar that is only there for part of the day"}
const LIKES: Dictionary[StringName, Array] = { ## what each of them hears most about
	&"nan": ["fish", "folk", "sky"], &"tug": ["sky", "trade", "place"], &"pip": ["place", "treasure", "fish"], &"marrow": ["sky", "lie", "place"], &"cutter": ["treasure", "lie", "trade"]}


static func all(node: Node, from: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_sky(out)
	_folk(node, from, out)
	_lies(node, out)
	_places(node, out)
	_fish(node, out)
	_treasure(node, out)
	_trade(from, out)
	_tales(node, from, out)
	var likes: Array = LIKES.get(from, [])
	for one in out:
		var sort: String = (one.id as String).get_slice(" ", 0)
		one["rank"] = (likes.find(sort) if likes.has(sort) else 9) + (0.0 if sort == "sky" else randf() * 1.5) - (20.0 if one.get("now", false) else 0.0)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank < b.rank)
	return out


## The compass word for the way from one place to another, as the chart has it. Both are x and z.
static func way(from: Vector2, to: Vector2) -> String:
	return Chart.way_in_words(Vector3(to.x - from.x, 0.0, to.y - from.y))


## "tomorrow, about 3 in the afternoon", for so many hours from now.
static func when_in_words(hours: float) -> String:
	var day := "today"
	if fposmod(Town.now(), 24.0) + hours >= 24.0:
		day = "tomorrow"
	return "%s, about %s" % [day, hour_in_words(fposmod(Town.now() + hours, 24.0))]


## Is there a storm on its way? Seconds, or INF. weather.gd says so if it can.
static func storm_in() -> float:
	var s: Variant = Weather.get(&"storm_in")
	return float(s) if s is float else INF


static func _sky(out: Array[Dictionary]) -> void:
	var hard: Variant = Weather.get(&"storm")
	var due := storm_in()
	if hard is float and hard > 0.15:
		out.append({"id": "sky storm", "again": true, "now": true, "words": "That's a proper storm out there. Tie down whatever you'd miss, and take the sail in before it takes you."})
	elif due < 3600.0:
		var minutes := maxi(roundi(due / 60.0), 1)
		out.append({"id": "sky storm", "again": true, "now": true, "words": "There's a storm coming. %s, by the look of the birds. Be in a berth by then, or have everything tied down." % ("A minute" if minutes == 1 else "%d minutes" % minutes)})
	var squall: Variant = Weather.get(&"_next_squall")
	if squall is float and Weather.squall_near < 0.1:
		var hours: float = squall - Town.now()
		if hours > 0.3 and hours < 16.0:
			out.append({"id": "sky squall %d" % int(squall), "words": "There'll be a squall %s. Rain, wind and a lot of shouting. Good for the rain barrels." % when_in_words(hours)})
	var next: Variant = Weather.get(&"_next_storm") # nothing to see on the horizon yet
	if next is float and is_finite(next) and due == INF:
		var hours: float = next - Town.now()
		if hours > 0.3 and hours < 23.0:
			out.append({"id": "sky storm %d" % int(next), "now": true, "words": "There's a storm coming %s, or near enough. Not a squall. A storm. Be tied up in a berth, or tie down what you'd miss." % when_in_words(hours)})


static func hour_in_words(at: float) -> String:
	var h := posmod(roundi(at), 24)
	if h == 0:
		return "midnight"
	if h == 12:
		return "noon"
	return "%d in the %s" % [h if h < 12 else h - 12, "morning" if h < 12 else ("afternoon" if h < 18 else "evening")]


## Who is who, for those who don't know their way about yet.
static func _folk(node: Node, from: StringName, out: Array[Dictionary]) -> void:
	var town := Town.of(node)
	var folk := Residents.of(node)
	if town == null or folk == null:
		return
	if not town.bridge_is_open() and not town.sold_out and from != &"marrow":
		var left := maxi(Town.TO_THE_BRIDGE - town.trust, 1)
		out.append({"id": "folk bridge", "now": town.trust == 1, "words": "Ines Marrow has the best paid work, up on the Bridge. She doesn't see strangers. Do %s for somebody here and she'll see you." % ("one more job" if left == 1 else "any two jobs")})
	if not folk.has_met(&"cutter") and from != &"cutter":
		out.append({"id": "folk cutter", "words": "If you ever have something old and shiny to sell, there's a door in the hull, down at the waterline. It only opens after dark. Ask for Cutter, and don't ask Cutter anything."})
	if not folk.has_met(&"pip") and from != &"pip":
		out.append({"id": "folk pip", "words": "Pip in the Stacks knows places that aren't on any chart. Because Pip hasn't drawn them yet. Say map maker, and mean it."})


static func _lies(node: Node, out: Array[Dictionary]) -> void:
	var folk := Residents.of(node)
	if folk:
		for one in folk.secrets:
			out.append({"id": "lie %s" % one.id, "words": one.words, "now": true})


## Places that nobody has marked on your chart.
static func unknown_places(node: Node) -> Array[StringName]:
	var out: Array[StringName] = []
	var known := known_places(node)
	for id in HIDDEN:
		if Places.ALL.has(id) and not known.has(id):
			out.append(id)
	return out


## What is on the crew's chart by now.
static func known_places(node: Node) -> Array:
	var chart := Chart.of(node)
	return chart.known if chart else []


## Where a place is, in words, as seen from the town.
static func where_is(id: StringName) -> String:
	var town: Vector2 = Places.ALL[&"town"].at
	var at: Vector2 = Places.ALL[id].at
	return "%d metres %s of here" % [roundi(town.distance_to(at) / 10.0) * 10, way(town, at)]


static func _places(node: Node, out: Array[Dictionary]) -> void:
	for id in unknown_places(node):
		out.append({"id": "place %s" % id, "words": "There's %s, about %s." % [HIDDEN[id], where_is(id)]})


static func _fish(node: Node, out: Array[Dictionary]) -> void:
	var crew := Crew.of(node)
	for kind in Species.ALL:
		if crew and not crew.best(kind).is_empty():
			continue
		var one := Species.ALL[kind]
		var places: Array[String] = []
		for where: StringName in one.lives:
			if AT.has(where) and places.size() < 2:
				places.append(AT[where])
		out.append({"id": "fish %s" % kind, "deep": one.rare >= 2, "words": "You've never brought in a %s. Look %s, %s. %s." % [String(one.name).to_lower(), " or ".join(places), WHEN.get(one.when, "by day"), one.hint]})


static func _treasure(node: Node, out: Array[Dictionary]) -> void:
	var crew := Crew.of(node)
	for what in Treasures.ALL:
		if crew and not crew.treasure.has(what):
			var one := Treasures.ALL[what]
			out.append({"id": "treasure %s" % what, "deep": true, "words": "There's something old %s that nobody has brought up yet. %s." % [AT.get(one.place, "out there"), one.hint]})


## Who pays best for what, straight out of the price lists.
static func _trade(from: StringName, out: Array[Dictionary]) -> void:
	for row: Array in [[&"scrap", "scrap metal"], [&"wires", "wires"], [&"smoked_fish", "smoked fish"], [&"gold_ring", "a gold ring"], [&"cloth", "cloth"]]:
		var best := &""
		var most := 0
		for who: StringName in Market.WANTS:
			var pays := Market.gives(who, row[0])
			if pays > most:
				most = pays
				best = who
		if best != &"" and best != from:
			out.append({"id": "trade %s" % row[0], "words": "Best price for %s is %s. $%d each, on a normal day." % [row[1], Market.BUYERS.get(best, "a passing boat"), most]})


## What they make of the thieves you caught and of the animals with a name, see tales.gd.
const AFTER: Dictionary[StringName, Dictionary] = {
	&"handed_over": {&"nan": "The watch has that thief of yours in the old ice room. I took soup down. Nobody should be hungry in there.", &"tug": "The one you handed in scrapes hulls for me now, until it's paid off. Scrapes well.",
		&"pip": "The watch let me look at the cell! It has a window. Is that allowed?", &"marrow": "One thief handed in. It's in the book. The watch sleeps better now, which isn't what I pay them for.", &"cutter": "You handed one in. People down here have noticed, and they've put their voices down."},
	&"let_go": {&"nan": "Somebody left a bag of mangoes on my step, and a note that said sorry. I won't ask who let them off.", &"tug": "My plugs came back in a sock, every one of them cleaned. You let that one go, didn't you.",
		&"pip": "I saw somebody run over the pontoons that night, and you didn't shout. I won't tell. I've only told you.", &"marrow": "I hear a thief got away from you. I also hear you were standing right there. We'll leave it at that.", &"cutter": "You had one by the collar and you opened your hand. That gets round down here. It does you no harm."},
	&"rags": {&"nan": "I threw my scraps in last night and nothing came. It was a bit lonely.", &"tug": "That iron you pulled out of Old Rags, I know the mark on it. My grandfather's brother made those. Hang it up somewhere.",
		&"pip": "Old Rags went past the arch without the harpoon! She swims straighter now. I've drawn her again.", &"marrow": "Two of my buoys are still where I put them. That hasn't happened in years.", &"cutter": "I'm told Old Rags kept the number plate. Pity."},
	&"lamplighter": {&"nan": "I can wash my pans off the pontoon again, now that the Lamplighter's gone. I still count the spoons.", &"tug": "So the Lamplighter couldn't turn after all. I said so.",
		&"pip": "I've rubbed out the teeth round the drowned light. There's a dent in the paper where they were.", &"marrow": "People wear their rings again. You'd think it was a holiday.", &"cutter": "That spoon out of the Lamplighter. If it's silver, I never said so."},
	&"carpenter": {&"nan": "The rays have gone back out to the bank. The Carpenter's about, then. Good. I missed the clams.", &"tug": "He took four of my floats with him, that Carpenter. I'll put it on the bill. No, I won't.",
		&"pip": "I saw the tag! Number one! He was a long way off and I waved.", &"marrow": "The Carpenter went past the arch on Tuesday, says the tag. The clams are safe, and so is he.", &"cutter": "A brass tag on a living shark. Nobody can say you don't think big."},
}


static func _tales(node: Node, from: StringName, out: Array[Dictionary]) -> void:
	var tales := Tales.of(node)
	if tales == null:
		return
	for what in AFTER:
		var times: int = tales.handed_over if what == &"handed_over" else (tales.let_go if what == &"let_go" else tales.beaten.get(what, 0))
		if times > 0 and AFTER[what].has(from):
			out.append({"id": "tale %s %d %s" % [what, times, from], "now": times == 1, "words": AFTER[what][from]})
