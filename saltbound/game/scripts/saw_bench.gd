class_name SawBench
extends Thing
## Put a log on it from your shoulder, take hold of the saw, and draw it back and forth. Three cuts make four boards, twice as
## much as an axe gets out of a log. What doesn't fit in your pockets lies on the shelf until somebody takes it.

const BED := 0.56 ## how high the underside of the log is
const BACK := -0.42 ## and where its middle is
const CUTS: Array[float] = [0.060, 0.0, -0.060] ## from the front to the back
const STROKES := 4 ## for one cut
const BOARDS := 4
const SPOTS: Array[Vector3] = [Vector3(0.02, 0.258, -0.33), Vector3(-0.03, 0.258, -0.52), Vector3(0.0, 0.30, -0.38), Vector3(0.03, 0.30, -0.50)]
const HANGS := Vector3(0.0, 0.80, -0.62) ## where the saw is when nobody uses it

var has_log := false
var thick := 1.0
var long := 1.0
var cut := 0 ## which cut it is at
var deep := 0.0 ## 0 to 1, how far down that one is
var left := 0 ## boards on the shelf

@onready var log_look: MeshInstance3D = $Log
@onready var saw: LongSaw = $Saw
@onready var shelf: Node3D = $Shelf

var _wood: CutWood = null
var _paint: Material


func _ready() -> void:
	_paint = log_look.material_override
	saw.bench = self
	_show()


## Someone may be sawing just as it is taken apart.
func _exit_tree() -> void:
	if is_instance_valid(saw) and is_instance_valid(saw.holder) and saw.holder.carrying == saw:
		saw.holder.hand_over()
		saw.holder = null


# ---------------------------------------------------------------- using it

func prompt(who: Player) -> String:
	if who.carrying is FelledLog:
		return "There is a log on it already" if has_log else "Put the log on the bench"
	if who.carrying:
		return ""
	if left > 0:
		return "Take the timber"
	if has_log:
		return "Saw the log" if saw.holder == null else ""
	return "Bring a log to saw"


func use(who: Player) -> void:
	if who.carrying is FelledLog:
		if has_log:
			return
		var log := who.hand_over()
		var d := log.pack()
		log.queue_free()
		log.hide()
		has_log = true
		thick = Saves.number(d, "thick", 1.0, 0.6, 1.8)
		long = Saves.number(d, "long", 1.0, 0.6, 1.3)
		cut = 0
		deep = 0.0
		_show()
		WorldSounds.play_at(&"log_drop", global_position + Vector3.UP * 0.6, -7.0, 1.05)
		who.controls.rumble(0.3, 0.6, 0.12)
	elif who.carrying:
		return
	elif left > 0:
		var before := left
		left = who.pockets.add(&"timber", left)
		if left == before:
			who.pockets.no_room.emit(&"timber")
		else:
			who.sounds.play("stow", -14.0)
		_show()
	elif has_log and saw.holder == null:
		who.take_up(saw)


## How high the blade is in the log just now, 0 at the top.
func blade() -> Vector3:
	if not has_log:
		return HANGS
	var high := FelledLog.THICK * 2.0 * thick
	return Vector3(0.0, BED + high * (1.0 - deep) - 0.004, BACK + CUTS[mini(cut, CUTS.size() - 1)] * thick)


## One pull or push of the saw has gone through.
func sawn(who: Player) -> void:
	if not has_log:
		return
	deep += 0.5 / STROKES
	var at := to_global(blade())
	var trees := Trees.of(self)
	if trees:
		trees.litter.sand(at + global_basis.x * randf_range(-0.5, 0.5) + Vector3.DOWN * 0.05, 2, 0.28, Vector3.DOWN * 0.6, Color(0.98, 0.86, 0.62))
		trees.litter.chips(at + global_basis.x * randf_range(-0.6, 0.6), global_basis.z * 0.3, 2, 0.35)
	if deep >= 0.999:
		deep = 0.0
		cut += 1
		_board_off(who)
		if cut >= CUTS.size():
			has_log = false
			_board_off(who, 0.22)
			who.put_down() # let go of the saw
	_show()


## A board drops off onto the shelf, and from there it goes to whoever sawed it if they have room.
func _board_off(who: Player, later := 0.0) -> void:
	left += 1
	var spot := left - 1
	var from := Vector3(0.0, BED + FelledLog.THICK * thick, BACK + (0.09 if later <= 0.0 else 0.02))
	var look := (shelf.get_child(0) as Node3D).duplicate(0) as Node3D
	add_child(look)
	look.show()
	look.position = from
	look.rotation_degrees = Vector3(90, 0, 0)
	_show()
	var t := look.create_tween()
	t.tween_interval(maxf(later, 0.001))
	var down := SPOTS[mini(spot, SPOTS.size() - 1)]
	t.tween_property(look, ^"position", down, 0.26).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(look, ^"rotation_degrees", Vector3(0, randf_range(-3, 3), 0), 0.26)
	t.tween_callback(func() -> void:
		WorldSounds.play_at(&"log_drop", global_position + Vector3.UP * 0.3, -13.0, 1.5)
		if is_instance_valid(who) and int(who.pockets.room().get(&"timber", 0)) > 0 and left > 0:
			left -= 1
			_show()
			Handful.fetch(who, look, &"timber", 1, &"stow", look.queue_free, false)
		else:
			look.queue_free()
			_show())


func let_go_of_saw() -> void:
	_show()


# ---------------------------------------------------------------- how it looks

func _show() -> void:
	log_look.visible = has_log
	if has_log:
		if _wood == null:
			log_look.material_override = _paint
			_wood = CutWood.new()
			_wood.paint_for(log_look)
		log_look.scale = Vector3(thick, thick, long)
		log_look.position = Vector3(0.0, BED + FelledLog.THICK * thick, BACK)
		_wood.clear()
		var along := Vector3(0, 0, 1)
		# the log lies along the bench, so what is in front of you is its own -x
		if cut > 0:
			_wood.end(Vector3(-CUTS[cut - 1], 0, 0), Vector3(-1, 0, 0), along, FelledLog.THICK)
		if deep > 0.0 and cut < CUTS.size():
			_wood.split(along, Vector3.UP, FelledLog.THICK, deep * 2.0 * FelledLog.THICK, -CUTS[cut], 55.0)
	if saw.holder == null:
		saw.position = blade() + (Vector3(0, 0.03, 0) if has_log else Vector3.ZERO)
	for i in shelf.get_child_count():
		(shelf.get_child(i) as Node3D).visible = i < left
		(shelf.get_child(i) as Node3D).position = SPOTS[i]


# ---------------------------------------------------------------- saving, and taking it apart

func contents() -> Dictionary:
	var timber := left + (BOARDS - cut if has_log else 0)
	return {&"timber": timber} if timber > 0 else {}


func pack() -> Dictionary:
	return {"log": has_log, "thick": snappedf(thick, 0.01), "long": snappedf(long, 0.01), "cut": cut, "deep": snappedf(deep, 0.01), "left": left}


func unpack(d: Dictionary) -> void:
	has_log = Saves.yes(d, "log")
	thick = Saves.number(d, "thick", 1.0, 0.6, 1.8)
	long = Saves.number(d, "long", 1.0, 0.6, 1.3)
	cut = int(Saves.number(d, "cut", 0, 0, CUTS.size() - 1))
	deep = Saves.number(d, "deep", 0.0, 0.0, 0.99)
	left = int(Saves.number(d, "left", 0, 0, BOARDS))
	_show()
