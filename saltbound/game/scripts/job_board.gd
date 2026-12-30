class_name JobBoard
extends StaticBody3D
## The board in Container Town with three notes pinned to it. Walk up, press the button and read them, see board_page.gd.
## It stands itself on the spot called "Board" that the town has for it. After dark its lamp is out and it is shut.

const REACH := 4.2 ## metres. Any further off and the page closes
const NOTES := 3
const NOWHERE := Vector3(0, -400, 0) ## until there is a town

@export var sheets: Array[Mesh] = [] ## what each person's note looks like from here, in the order of notes_pinned.webp

var _until_look := 0.0

@onready var lamp: Node3D = $Lamp
@onready var glow: Light3D = $Lamp/Light


func _ready() -> void:
	add_to_group(&"job_board")
	hide()
	position = NOWHERE
	var jobs := Jobs.of(self)
	jobs.board_changed.connect(_show_notes)
	jobs.failed.connect(func(_j: Job, _why: String) -> void: _show_notes())
	_show_notes()


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = 0.5
	var at := Jobs.of(self).spot(&"Board")
	visible = at.origin.is_finite()
	if visible and not global_transform.is_equal_approx(at):
		global_transform = at
		reset_physics_interpolation()
	var on := is_open() and (Weather.hour < 8.0 or Weather.hour > 16.5 or Weather.rain > 0.3)
	if glow.visible != on:
		glow.visible = on
		light_up(lamp.get_node("Iron"), on)


## Lights a lantern that hangs somewhere for good, or puts it out. See lantern() in workshop/build/work.gd.
static func light_up(iron: Node, on: bool) -> void:
	(iron.get_node("Lit") as Node3D).visible = on
	(iron.get_node("Dark") as Node3D).visible = not on


## Only by day.
static func is_open() -> bool:
	return not Weather.is_night()


func _show_notes() -> void:
	var offers := Jobs.of(self).offers
	for i in NOTES:
		var note := get_node("Note%d" % (i + 1)) as MeshInstance3D
		note.visible = i < offers.size()
		if note.visible:
			note.mesh = sheets[int(JobNote.HANDS.get(StringName(str(offers[i].from)), JobNote.HANDS[&"nan"]).sheet)]


func prompt(_who: Player) -> String:
	if Town.of(self).is_banned():
		return "Nobody here will deal with you until morning"
	return "Read the job board" if is_open() else "The board is shut. Come back in the morning"


func use(who: Player) -> void:
	if Town.of(self).is_banned() or not is_open():
		who.sounds.play("cant", -19.0)
		return
	BoardPage.open_for(who, self)
