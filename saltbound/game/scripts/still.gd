class_name Still
extends Thing
## Sits in the sun and turns sea water into drinking water, one bottle at a time.

@export var every := 70.0 ## seconds to fill a bottle
@export var gives := 35.0 ## how much of your thirst one bottle takes away

var full := 0.0 ## bottles filled so far. 1.4 is one bottle and nearly half of the next

var _until_drip := 2.0

@onready var _water: Array[Node] = $Water.get_children()


func _ready() -> void:
	_show()


func _physics_process(delta: float) -> void:
	if full < _water.size():
		full = minf(full + delta / every * (1.0 + 6.0 * Weather.rain_at(global_position.x, global_position.z)), _water.size()) # rain fills it in no time
		_show()
		_until_drip -= delta
		if _until_drip <= 0.0:
			_until_drip = randf_range(2.4, 4.6)
			WorldSounds.play_at(&"drip", global_position + Vector3.UP * 0.5, -21.0)


func fill_up() -> void:
	full = _water.size()
	_show()


func prompt(who: Player) -> String:
	if full < 1.0:
		return "Filling, %d seconds to go" % ceili((1.0 - full) * every)
	if who.needs.water > 96.0:
		return "%d of %d bottles full. You aren't thirsty" % [int(full), _water.size()]
	return "Drink   (%d of %d bottles)" % [int(full), _water.size()]


func use(who: Player) -> void:
	if full < 1.0 or who.needs.water > 96.0:
		return
	full -= 1.0
	who.needs.drink(gives)
	who.sounds.play("drink", -17.0, 0.04)
	_show()


func _show() -> void:
	for i in _water.size():
		var here := clampf(full - i, 0.0, 1.0)
		var w := _water[i] as Node3D
		w.visible = here > 0.04
		w.scale = Vector3(1.0, maxf(here, 0.05), 1.0)


func pack() -> Dictionary:
	return {"full": snappedf(full, 0.01)}


func unpack(d: Dictionary) -> void:
	full = clampf(float(d.get("full", 0.0)), 0.0, 3.0)
	_show()
