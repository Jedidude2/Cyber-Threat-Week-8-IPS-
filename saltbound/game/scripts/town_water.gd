class_name TownWater
extends Node3D
## What can be seen in Container Town of the supply run: the new filter in the market with its tap running, or dry pipes and a sign if
## you sold it, and the board with your ship's name over your own berth. A child of supply_run.gd, laid out in the town's own frame.

const FAR := 260.0 ## metres from the town. Further off than this nobody could see any of it

var _until_look := 0.0
var _drip: AudioStreamPlayer3D

@onready var run: SupplyRun = get_parent()
@onready var good: Node3D = $Good
@onready var bad: Node3D = $Bad
@onready var berth: Node3D = $Berth


func _ready() -> void:
	top_level = true
	run.changed.connect(show_it)
	show_it.call_deferred()


func show_it() -> void:
	var place := get_tree().get_first_node_in_group(&"town_place") as Node3D
	var town := Town.of(self)
	if place == null or town == null:
		hide()
		return
	global_transform = place.global_transform
	_set_there(good, run.step == SupplyRun.Step.DELIVERED)
	_set_there(bad, run.step == SupplyRun.Step.SOLD)
	_set_there(berth, town.berth)
	var called := town.ship_name if town.ship_name != "" else "Kept for a friend"
	for side: String in ["Front", "Back"]:
		var words := berth.get_node(NodePath(side)) as Label3D
		words.text = called
		words.font_size = clampi(roundi(128.0 * 15.0 / maxf(called.length(), 11.0)), 60, 128)
	(good.get_node(^"Words") as Label3D).text = "CLEAN WATER\nfetched through a storm by\n" + (town.ship_name if town.ship_name != "" else "some friends")


func _set_there(n: Node3D, there: bool) -> void:
	n.visible = there
	for s in n.find_children("*", "CollisionShape3D", true, false):
		(s as CollisionShape3D).set_deferred(&"disabled", not there)


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = 1.0
	var near := false
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		near = near or who.global_position.distance_to(global_position) < FAR
	visible = near
	if near and good.visible and _drip == null:
		_drip = WorldSounds.loop(&"water_in", good.get_node(^"Tap"), -24.0, 1.5, 16.0)
		_drip.pitch_scale = 1.25 # a tap, and not a hole in a boat
