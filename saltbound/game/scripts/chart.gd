class_name Chart
extends Node
## What the crew has on its sea chart. Places they come near go on it by themselves. Get it from anywhere with  Chart.of(node)
##
##   Chart.of(node).learn(&"light", who)                          somebody told you about one of the places in places.gd
##   Chart.of(node).mark_down(&"bell_1", "Bell buoy", at, &"buoy")   anything else worth a mark: at is x and z, looks are in chart_ink.gd

signal learned(place: StringName, who: Player) ## a new one, by its name in Places or the one it was marked down with

const KEPT_AS := "chart"
const NEAR := 48.0 ## metres from its edge at which you can see enough of a place to draw it
const MOST := 40 ## marks of your own

var known: Array[StringName] = [&"home"]
var marks: Dictionary[StringName, Dictionary] = {} ## the rest: {"name", "at": Vector2, "look"}
var rumour := false ## they have heard that there is a town, but nobody has seen it. It is on the chart in pencil
var fresh: Array[StringName] = [] ## not looked at yet, so the pen draws them when somebody opens the page

var _until_look := 0.0


static func of(node: Node) -> Chart:
	return node.get_tree().get_first_node_in_group(&"chart") as Chart


func _enter_tree() -> void:
	add_to_group(&"chart")
	add_to_group(&"kept")


func has(place: StringName) -> bool:
	return known.has(place) or marks.has(place)


## Puts a place on the chart. True if it wasn't there yet.
func learn(place: StringName, who: Player = null) -> bool:
	if known.has(place) or not Places.ALL.has(place):
		return false
	known.append(place)
	_tell(place, who, String(Places.ALL[place].name))
	return true


## The first time a sail goes up there is somewhere to go. sail.gd calls this.
func hear_of_town(by: Vector3) -> void:
	if rumour or known.has(&"town"):
		return
	rumour = true
	var way := way_in_words(Vector3(Places.ALL[&"town"].at.x - by.x, 0.0, Places.ALL[&"town"].at.y - by.z))
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		PaperCard.show_to(p, {"title": "They say there is a town", "says": "A long way %s, built out of the ship that sank there. It is on your chart in pencil. The chart is in the log book." % way, "hand": &"plain", "sketch": &"rumour"}, 11.0)
		p.sounds.play("sketch", -16.0)


func mark_down(id: StringName, called: String, at: Vector2, look := &"spot", who: Player = null) -> bool:
	if marks.has(id) or Places.ALL.has(id) or marks.size() >= MOST:
		return false
	marks[id] = {"name": called, "at": at, "look": look}
	_tell(id, who, called)
	return true


func _tell(id: StringName, who: Player, called: String) -> void:
	fresh.append(id)
	learned.emit(id, who)
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if who == null or who == p:
			PaperCard.show_to(p, {"title": called, "says": "It is on your chart now.", "hand": &"pip", "sketch": id}, 5.0)
			p.sounds.play("sketch", -16.0)


## Where something on the chart is, x and z.
func spot_of(id: StringName) -> Vector2:
	if marks.has(id):
		return marks[id].at
	return Places.ALL[id].at if Places.ALL.has(id) else Vector2.ZERO


func name_of(id: StringName) -> String:
	if marks.has(id):
		return marks[id].name
	return String(Places.ALL[id].name) if Places.ALL.has(id) else ""


func look_of(id: StringName) -> StringName:
	return StringName(marks[id].look) if marks.has(id) else id


func all() -> Array[StringName]:
	var out := known.duplicate()
	for id in marks:
		out.append(id)
	return out


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = 1.0
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		for id in Places.ALL:
			if not known.has(id) and Places.far_from(id, who.global_position.x, who.global_position.z) < float(Places.ALL[id].wide) + NEAR:
				learn(id)
	var town := Town.of(self)
	if town and town.seen and not known.has(&"town"):
		learn(&"town")


## "north-east", for a way along the sea. North is -z.
static func way_in_words(by: Vector3) -> String:
	const WAYS: Array[String] = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	return WAYS[posmod(roundi(atan2(by.x, -by.z) / (PI / 4.0)), 8)]


func pack() -> Dictionary:
	var some := {}
	for id in marks:
		some[String(id)] = {"name": marks[id].name, "at": [snappedf(marks[id].at.x, 0.1), snappedf(marks[id].at.y, 0.1)], "look": String(marks[id].look)}
	return {"known": known.duplicate(), "marks": some, "rumour": rumour, "fresh": fresh.duplicate()}


func unpack(d: Dictionary) -> void:
	known = [&"home"]
	for one: Variant in Saves.list(d, "known"):
		if one is String and Places.ALL.has(StringName(one)) and not known.has(StringName(one)):
			known.append(StringName(one))
	marks.clear()
	var some := Saves.part(d, "marks")
	for id: Variant in some.keys().slice(0, MOST):
		var one := Saves.part(some, str(id))
		var at := Saves.list(one, "at")
		if at.size() >= 2 and at.all(func(n: Variant) -> bool: return (n is float or n is int) and is_finite(n)):
			marks[StringName(str(id))] = {"name": Saves.word(one, "name").left(40), "at": Vector2(clampf(at[0], -900, 900), clampf(at[1], -900, 900)), "look": StringName(Saves.word(one, "look"))}
	rumour = Saves.yes(d, "rumour")
	fresh.clear()
	for one: Variant in Saves.list(d, "fresh"):
		if one is String and has(StringName(one)):
			fresh.append(StringName(one))
