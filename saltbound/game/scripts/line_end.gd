class_name LineEnd
extends Carried
## The end of a tow line, in somebody's arms or adrift. On your raft you make it fast, anywhere else you can throw it to your mate.
## It belongs to a job and isn't saved by itself. See tow_line.gd.

var line: TowLine


func _ready() -> void:
	super()
	remove_from_group(&"loose") # the line looks after it


func held_at() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.06, -0.40, -0.50))


func words(who: Player) -> String:
	var c := who.controls
	if line and line.can_make_fast(who):
		return "[%s]  make it fast here      [%s]  put it down" % [c.button_name(&"interact"), c.button_name(&"aim")]
	return "[%s]  throw the line      [%s]  put it down" % [c.button_name(&"use_tool"), c.button_name(&"aim")]


func used(who: Player) -> void:
	if line and line.can_make_fast(who):
		line.make_fast(who)
	else:
		who.put_down(5.0)


func _physics_process(delta: float) -> void:
	super(delta)
	if state == State.HELD and is_instance_valid(holder) and line and line.can_make_fast(holder) and holder._target == null and holder.controls.take(&"interact"):
		line.make_fast(holder)


## On your own raft it goes fast before anything else there, or a mast or a bench in the way would take the button.
func comes_first(who: Player, before: Node) -> bool:
	return line != null and line.can_make_fast(who) and who.ship.is_ancestor_of(before)


## The rope pulls it along.
func be_pulled(to: Vector3, over: float) -> void:
	if state == State.ABOARD:
		return
	var way := Vector3(to.x - global_position.x, 0.0, to.z - global_position.z).normalized()
	linear_velocity += way * minf(over, 2.0) * 0.25
	sleeping = false
