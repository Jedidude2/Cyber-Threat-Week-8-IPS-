class_name RadioBoat
extends Node3D
## Whoever is on the other end of the radio: two people in an old dinghy with one lamp up, who wait for a filter. They keep out of the
## way of your raft. Call over to them from close by. See supply_run.gd.

const CALLS := 15.0 ## metres you can shout in a wind
const KEEPS := 5.6 ## metres it keeps from the raft
const FASTEST := 7.0

var run: SupplyRun
var leaving := false

var _way := Vector2.RIGHT
var _pace := 0.0
var _yaw := 0.0
var _height := 0.0
var _tilt := Vector2.ZERO
var _clock := randf() * 10.0

@onready var _lamp: OmniLight3D = $Lamp/Light


func _ready() -> void:
	add_to_group(&"hailable")
	for i in 2:
		var body := (load(Raid.BODY) as PackedScene).instantiate() as Node3D
		add_child(body)
		body.position = Vector3(0.0, 0.28, [-0.15, 1.05][i])
		if body.has_method(&"wear"):
			body.call(&"wear", Raid.LOOKS[(i + 1) % Raid.LOOKS.size()])
			body.call(&"dress", Raid.WORN[i % Raid.WORN.size()])
		body.set(&"act", &"sit")
	var town := Places.ALL[&"town"].at as Vector2
	_yaw = atan2(position.x - town.x, position.z - town.y) + 1.2
	_height = Sea.height_at(position.x, position.z)


func can_hail(who: Player) -> bool:
	return not leaving and run != null and who.global_position.distance_to(global_position) < CALLS


func prompt(_who: Player) -> String:
	return "Call over to the boat"


func use(who: Player) -> void:
	run.call_over(who)


## They have what they came for.
func leave() -> void:
	leaving = true
	var ship := run.world.ship
	_way = Vector2(global_position.x - ship.global_position.x, global_position.z - ship.global_position.z).normalized()
	WorldSounds.loop(&"outboard", self, -9.0, 8.0, 120.0)


func _physics_process(delta: float) -> void:
	_clock += delta
	var near := INF
	for who in run.world.players:
		near = minf(near, who.global_position.distance_to(global_position))
	if near > 420.0:
		if leaving:
			queue_free()
		return
	var at := Vector2(position.x, position.z)
	if leaving:
		_pace = move_toward(_pace, FASTEST, delta * 1.6)
		at += _way * _pace * delta
		_yaw = lerp_angle(_yaw, atan2(-_way.x, -_way.y), 1.0 - exp(-1.5 * delta))
		if near > 260.0:
			queue_free()
			return
	else: # it gives way
		var ship := run.world.ship
		var gap := ship.deck.half.length() * 0.8 + KEEPS
		var away := at - Vector2(ship.global_position.x, ship.global_position.z)
		if away.length() < gap:
			at += away.normalized() * minf((gap - away.length()) * 1.6, 2.4) * delta
	var ahead := Vector2(-sin(_yaw), -cos(_yaw))
	var side := Vector2(-ahead.y, ahead.x)
	var want := Sea.height_at(at.x, at.y)
	var pitch := (Sea.height_at(at.x + ahead.x * 1.5, at.y + ahead.y * 1.5) - Sea.height_at(at.x - ahead.x * 1.5, at.y - ahead.y * 1.5)) / 3.0
	var roll := (Sea.height_at(at.x + side.x, at.y + side.y) - Sea.height_at(at.x - side.x, at.y - side.y)) / 2.0
	_height = lerpf(_height, want, 1.0 - exp(-14.0 * delta))
	_tilt = _tilt.lerp(Vector2(pitch + _pace * 0.02, roll * 0.8), 1.0 - exp(-8.0 * delta))
	global_transform = Transform3D(Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, atan(_tilt.x)) * Basis(Vector3.BACK, atan(_tilt.y)), Vector3(at.x, _height, at.y))
	_lamp.light_energy = 1.5 + 0.25 * sin(_clock * 11.0) * sin(_clock * 3.7)
