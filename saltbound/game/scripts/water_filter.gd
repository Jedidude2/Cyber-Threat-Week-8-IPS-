class_name WaterFilter
extends Cargo
## The spare water filter of Container Town, strapped down in the hold of the supply barge. A strap comes off with one press. After
## that it is cargo like any other: heavy, quicker with two, and it floats. supply_run.gd looks after it, and saves it.

signal freed ## the last strap is off

const TAKES := 0.75 ## seconds for a strap

var straps := 0 ## how many still hold it

var _busy := 0.0

@onready var _bands: Array[Node3D] = [$Strap1, $Strap2]


func _ready() -> void:
	super()
	_show_straps()


## Ties it to the ship it stands on, the way it was packed.
func strap_down(many := 2) -> void:
	straps = many
	lashed = many > 0
	_show_straps()


func _show_straps() -> void:
	for i in _bands.size():
		_bands[i].visible = i < straps


func is_strapped() -> bool:
	return straps > 0


func prompt(who: Player) -> String:
	if straps > 0:
		return "Undo the strap" if straps == 1 else "Undo the first strap"
	return super(who)


func usable(who: Player) -> bool:
	if straps > 0:
		return who.carrying == null and _busy <= 0.0
	return super(who)


func use(who: Player) -> void:
	if straps <= 0:
		super(who)
		return
	straps -= 1
	_busy = TAKES
	who.pockets.add_all({&"rope": 1}, true) # you will need them again
	WorldSounds.play_at(&"rope_slip", global_position, -8.0, 1.05 if straps else 0.92)
	WorldSounds.play_at(&"knock", global_position, -13.0, 0.7)
	who.controls.rumble(0.25, 0.4, 0.12)
	_show_straps()
	if straps == 0:
		lashed = false
		who.say("It's loose. Keep the ropes, you'll need them on deck", 4.0)
		freed.emit()


func _physics_process(delta: float) -> void:
	super(delta)
	_busy -= delta


func pack() -> Dictionary:
	var d := super()
	d.straps = straps
	return d


func unpack(d: Dictionary) -> void:
	super(d)
	straps = int(Saves.number(d, "straps", 0, 0, 2))
	if is_node_ready():
		_show_straps()
