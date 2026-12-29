class_name UnderWay
extends Node3D
## What you see and hear of the raft on its way: white water along the hull, the run of it past the boards, sand scraping
## underneath and the knock when it hits a rock. The flag on the mast shows the wind as you feel it aboard.

@export var ship: Ship

@onready var foam: MultiMeshInstance3D = $Foam
@onready var _flag := ship.get_node_or_null(^"Mast/Flag") as Node3D

var _out: PackedVector2Array = [] # which way each strip of foam faces, on the ship
var _run: AudioStreamPlayer3D
var _until_foam := 0.0
var _until_scrape := 0.0
var _until_creak := 6.0
var _weather: Node


func _ready() -> void:
	_weather = get_node_or_null(^"/root/Weather")
	_run = WorldSounds.loop(&"hull_run", self, -80.0, 4.0, 45.0)
	ship.deck.changed.connect(_lay_foam, CONNECT_DEFERRED)
	ship.bumped.connect(_bump)
	_lay_foam()


## A strip for each side of the hull that has water beside it.
func _lay_foam() -> void:
	var places: Array[Transform3D] = []
	_out.clear()
	for cell in ship.deck.floors:
		if not ship.deck.is_solid(cell):
			continue
		for side in 4:
			if ship.deck.is_solid(cell + Deck.SIDES[side]):
				continue
			var turned := Basis(Vector3.UP, -side * PI / 2.0)
			places.append(Transform3D(turned, Deck.centre_of(cell) + turned * Vector3(0.0, -0.4, -Deck.CELL * 0.5)))
			_out.append(Vector2(Deck.SIDES[side]))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = foam.multimesh.mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		many.set_instance_custom_data(i, Color(0, 0, 0, 0))
	foam.multimesh = many
	_until_foam = 0.0


func _physics_process(delta: float) -> void:
	var water := ship.through_water(ship.global_position)
	var fast := water.length()
	_until_foam -= delta
	if _until_foam <= 0.0:
		_until_foam = 0.1
		foam.visible = fast > 0.25
		if foam.visible:
			_churn(water.rotated(ship.global_rotation.y))
	_run.volume_db = lerpf(_run.volume_db, linear_to_db(clampf((fast - 0.15) / 2.6, 0.0001, 1.0)) - 9.0, 1.0 - exp(-3.0 * delta))
	_run.pitch_scale = 0.85 + minf(fast, 4.0) * 0.08
	_until_creak -= delta * fast
	if _until_creak <= 0.0:
		_until_creak = randf_range(7.0, 16.0)
		WorldSounds.play_at(&"creak", ship.global_position, -20.0, 0.85)
	_until_scrape -= delta
	if ship.scraping > 0.15 and _until_scrape <= 0.0:
		_until_scrape = 1.1
		WorldSounds.play_at(&"scrape", ship.global_position, -22.0 + minf(ship.scraping, 2.0) * 7.0)
		for who in _aboard():
			who.controls.rumble(0.25 * minf(ship.scraping, 1.0), 0.1, 0.3)
	if _flag and _weather:
		var at := ship.global_position
		var wind: Vector2 = _weather.call(&"wind_at", at.x, at.z)
		wind -= ship.velocity
		var way := atan2(-wind.y, wind.x) - ship.global_rotation.y # its free end lies along +x
		_flag.rotation.y = lerp_angle(_flag.rotation.y, way, 1.0 - exp(-2.0 * delta))


func _churn(water: Vector2) -> void:
	for i in _out.size():
		var into := water.dot(_out[i])
		var along := water.dot(Vector2(-_out[i].y, _out[i].x))
		var amount := clampf(maxf(into, 0.0) * 0.42 + absf(along) * 0.10 + maxf(-into, 0.0) * 0.10, 0.0, 1.0)
		foam.multimesh.set_instance_custom_data(i, Color(amount, clampf(along, -2.0, 2.0), float(i % 7), 0.0))


func _aboard() -> Array[Player]:
	var out: Array[Player] = []
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if p.ship == ship:
			out.append(p)
	return out


func _bump(at: Vector3, speed: float) -> void:
	var hard := clampf(speed / 2.5, 0.15, 1.0)
	WorldSounds.play_at(&"knock", at, -16.0 + hard * 12.0, 0.7)
	WorldSounds.play_at(&"creak", ship.global_position, -20.0 + hard * 8.0, 0.8)
	Bits.splash(self, Vector3(at.x, maxf(at.y, Sea.height_at(at.x, at.z)), at.z), 0.5 + hard)
	if speed > 1.2:
		Bits.splinters(self, at, 0.7)
	for who in _aboard():
		who.shake(0.25 + 0.65 * hard)
		who.controls.rumble(0.5 * hard, 0.9 * hard, 0.25)
