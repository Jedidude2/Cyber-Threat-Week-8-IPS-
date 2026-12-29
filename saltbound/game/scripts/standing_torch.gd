class_name StandingTorch
extends Thing
## A torch on three legs, for a path, a beach or a dark corner. Anyone can light it and put it out.

var lit := true

@onready var fire: Fire = $Fire


func _ready() -> void:
	fire.be(1.0 if lit else 0.0)


func prompt(_who: Player) -> String:
	return "Put out the torch" if lit else "Light the torch"


func use(_who: Player) -> void:
	lit = not lit
	fire.burning = 1.0 if lit else 0.0
	WorldSounds.play_at(&"fire_light" if lit else &"quench", global_position + Vector3.UP * 1.5, -14.0, 1.2)


func pack() -> Dictionary:
	return {"lit": lit}


func unpack(d: Dictionary) -> void:
	lit = bool(d.get("lit", true))
	fire.be(1.0 if lit else 0.0)
