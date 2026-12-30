class_name TownGrows
extends Node3D
## The things Container Town gains from the jobs you do. When one of them is new it goes up in front of the first of you who comes
## by: a bit of hammering, some dust, and there it stands. See Town.GROWS and TownPlace.new_here.

const NAMES: Dictionary[StringName, String] = {
	&"smokehouse": "a smokehouse", &"fish_tubs": "tubs of live fish", &"scrap_arch": "an arch made of your scrap", &"bell_post": "a bell by the berth",
	&"tea_stall": "a tea stall", &"parcel_shelf": "a shelf for parcels", &"new_home": "somebody new in the Stacks", &"washing_lines": "a lot more washing",
	&"jaw_gate": "a jaw to walk through", &"crane_lights": "lights on the cranes", &"water_wheel": "a wheel that turns with the sea",
	&"boat_cafe": "a cafe in the boat you towed", &"night_watch": "a lamp for the night watch", &"wall_chart": "Pip's chart on the side of the ship",
	&"garden_1": "tomatoes in the Garden", &"garden_2": "beans in the Garden", &"garden_3": "greens in the Garden, and a gate", &"garden_4": "orange trees in the Garden",
	&"stack_lights_1": "lamps in the Stacks", &"stack_lights_2": "more lamps in the Stacks", &"stack_lights_3": "even more lamps in the Stacks", &"bunting": "bunting. Nobody knows who did it",
}
const COMES_BY := 26.0 ## metres from which you see it go up
const FROM_AFAR := 90.0 ## the same for what hangs high up, where everybody can see it
const HIGH: Array[StringName] = [&"crane_lights", &"stack_lights_1", &"stack_lights_2", &"stack_lights_3", &"wall_chart", &"bunting", &"washing_lines"]
const TURNS := 0.42 ## radians a second, which is four times a minute

var fresh: Array[StringName] = [] ## what nobody has seen yet

var _until := 0.0

@onready var town_place: TownPlace = TownPlace.of(self)
@onready var _wheel: Node3D = $WaterWheel/Look/Town/Turning


func _ready() -> void:
	town_place.new_here.connect(func(what: StringName) -> void: fresh.append(what))


func _process(delta: float) -> void:
	if $WaterWheel.visible:
		_wheel.rotation.x = wrapf(_wheel.rotation.x - TURNS * delta * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.0011)), -PI, PI)
	if fresh.is_empty():
		return
	_until -= delta
	if _until > 0.0:
		return
	_until = 0.4
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		for what in fresh:
			var n := town_place.node_of(what)
			if n and who.global_position.distance_to(n.global_position) < (FROM_AFAR if HIGH.has(what) else COMES_BY):
				fresh.erase(what)
				_goes_up(n, what)
				_until = 3.0 # one after the other
				return


func _goes_up(n: Node3D, what: StringName) -> void:
	var look := n.get_node(^"Look") as Node3D
	look.scale = Vector3(1.0, 0.02, 1.0)
	WorldSounds.play_at(&"hammering", n.global_position + Vector3.UP, -6.0)
	var t := create_tween()
	t.tween_property(look, ^"scale:y", 0.55, 0.5).set_trans(Tween.TRANS_SINE)
	t.tween_property(look, ^"scale:y", 1.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(_stands.bind(n, what))
	if HIGH.has(what):
		return
	for i in 5:
		var a := TAU * i / 5.0
		Bits.dust(self, n.global_position + Vector3(cos(a) * 1.1, 0.15, sin(a) * 1.1), 1.4)


func _stands(n: Node3D, what: StringName) -> void:
	WorldSounds.play_at(&"done", n.global_position + Vector3.UP, -8.0)
	WorldSounds.play_at(&"crowd_cheer", n.global_position + Vector3.UP, -14.0)
	for who: Player in get_tree().get_nodes_in_group(&"players"): # both of you, if you came by together
		if who.global_position.distance_to(n.global_position) < (FROM_AFAR if HIGH.has(what) else COMES_BY) + 8.0:
			who.say("New in town: %s" % NAMES.get(what, String(what).replace("_", " ")), 5.0)
