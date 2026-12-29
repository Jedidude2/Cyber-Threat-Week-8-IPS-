class_name RainBarrel
extends Bench
## Stands open under the sky and fills when it rains. Anyone can drink from it.

const HOLDS := 12.0 ## drinks in a full barrel
const FILLS_IN := 170.0 ## seconds of the hardest rain
const DRINK := 18.0 ## how much of your thirst one drink takes away

var full := 0.0 ## drinks in it

var _until_look := 0.0
var _roofed := false
var _until_drop := 0.0

@onready var _water: Node3D = $Water


func _ready() -> void:
	_show()


func _physics_process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 2.0
		_roofed = Weather.rain > 0.05 and is_sheltered()
	if Weather.rain > 0.05 and not _roofed and full < HOLDS:
		full = minf(full + Weather.rain * HOLDS / FILLS_IN * delta, HOLDS)
		_show()
		_until_drop -= delta
		if _until_drop <= 0.0:
			_until_drop = randf_range(0.5, 1.4)
			WorldSounds.play_at(&"drip", _water.global_position, -19.0)


func prompt_at(_part: StringName, who: Player) -> String:
	if full < 1.0:
		return "It fills when it rains" if not _roofed else "No rain gets in here under a roof"
	if who.needs.water > 96.0:
		return "You aren't thirsty   (%d drinks)" % int(full)
	return "Drink   (%d left)" % int(full)


func use_at(_part: StringName, who: Player) -> void:
	if full < 1.0 or who.needs.water > 96.0:
		who.sounds.play("cant", -20.0)
		return
	full -= 1.0
	who.needs.drink(DRINK)
	who.sounds.play("drink", -17.0, 0.04)
	_show()


func _show() -> void:
	_water.visible = full > 0.05
	_water.position.y = lerpf(0.09, 0.70, full / HOLDS)


func pack() -> Dictionary:
	return {"full": snappedf(full, 0.01)}


func unpack(d: Dictionary) -> void:
	full = Saves.number(d, "full", 0.0, 0.0, HOLDS)
	_show()
