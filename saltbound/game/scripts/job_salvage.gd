extends Job
## Salvage: go down to a wreck, get one thing out of it and bring it to the drop-off. Which wreck decides what sort of work it is.
##   plane      a bright box, strapped down in the cockpit. Undo the straps on one breath, in the dark, while the plane shifts
##   skiff      an outboard motor. It takes lift bags, a raft, and most of an afternoon
##   container  a crate that floats. Lever the door open and everything shoots up at once: catch the one with the red cross
## A float with a flag stands over the wreck, so that you can find it.

const READY := true
const DOCK := 3.4 ## metres from the middle of the drop-off that count as put down there
const QUAY := 26.0 ## the same for a motor, which stays on the raft. The dock hands take it off with the crane
const STRAPS := 3
const HEAVES := 3

const SORTS: Dictionary[StringName, Dictionary] = {
	&"box": {"at": "plane", "loose": "salvage_box", "called": "flight box", "titles": ["The box in the plane", "Get the flight box"],
		"says": ["The little plane still has its flight box, in the nose, strapped down. Orange. Bring it up in one piece.", "There's an orange box in the cockpit of the plane. Whoever flew her would want it back on land."],
		"wrong": ["A flight box to bring up", "There is an orange flight box at %s, strapped down, under water. Bring it up in one piece."]},
	&"motor": {"at": "skiff", "loose": "lost_motor", "called": "motor", "titles": ["A good motor, going begging", "Raise the outboard"],
		"says": ["A launch went down west of the light with a good motor on her. Two lift bags are in the net under the flag. Give them back after.", "The launch by the second bell had a motor that never let anyone down. The launch did. Raise it. Lift bags are on the float."]},
	&"crate": {"at": "container", "loose": "float_crate", "called": "crate with the red cross", "titles": ["The box with the red cross", "Lost container"],
		"says": ["A container went over the side near the pump. Medicine, in the crate with the red cross. It floats, so be quick once the door goes.", "Lever the door of that container and stand back. We only want the one with the red cross on it."]},
}

var goods: Array[Node3D] = []
var what := &"box"
var freed := false ## the straps are off, or the door is open
var loan := false ## they have the lift bags out of the net

var _made := false
var _without := 0.0
var _flag: Node3D = null
var _work: WorkSpot = null
var _net: WorkSpot = null
var _straps: Node3D = null
var _door: Node3D = null
var _steps := 0 # straps undone, or heaves on the door
var _no_bags := 0.0 # seconds that nobody has had a lift bag
var _lent_again := false


static func make_offer(d: Dictionary, luck: RandomNumberGenerator, _from: Jobs) -> void:
	describe(d, SORTS.keys()[luck.randi() % SORTS.size()] as StringName, luck)


## The words on the note. Also for tests, which want a certain sort.
static func describe(d: Dictionary, sort: StringName, luck: RandomNumberGenerator) -> void:
	var s := SORTS[sort]
	d.what = String(sort)
	d.title = s.titles[luck.randi() % (s.titles as Array).size()]
	d.says = s.says[luck.randi() % (s.says as Array).size()]
	match sort:
		&"box": d.where = "plane"
		&"motor": d.where = [88.0, -262.0]
		&"crate": d.where = [-20.0, -345.0]
	if str(d.get("twist", "")) == "wrong" and s.has("wrong"): # in words that would fit any place, because the note names another
		d.title = s.wrong[0]
		d.says = String(s.wrong[1]) % JobNote.the(StringName(d.where))


func begin() -> void:
	what = StringName(str(offer.get("what", "box")))
	if not SORTS.has(what):
		what = &"box"
	_flag = (load("res://scenes/jobs/salvage_flag.tscn") as PackedScene).instantiate()
	_flag.position = site + Vector3(3.5, 0.0, 4.0)
	_flag.get_node("Net").visible = what == &"motor"
	add_child(_flag)
	match what:
		&"box": _strap_down()
		&"motor": _hang_the_net()
		&"crate": _shut_the_door()


func _here(title: String) -> Transform3D:
	return Sites.of(self).spot(StringName(SORTS[what].at), title)


# ---------------------------------------------------------------- the box in the plane

func _strap_down() -> void:
	var at := _here("Goods")
	_straps = (load("res://scenes/jobs/salvage_straps.tscn") as PackedScene).instantiate()
	add_child(_straps)
	_straps.global_transform = at
	_work = WorkSpot.at(self, at, Vector3(0.62, 0.60, 0.78), "Hold to undo a strap")
	_work.goes = STRAPS
	_work.seconds = 1.7
	_work.wet = true
	_work.gives = &"latch"
	_work.pattern = &"strain"
	_work.asks = _may_start
	_work.gave.connect(_on_strap)


func _on_strap(who: Player, step_no: int) -> void:
	_steps = step_no
	_show_straps()
	var at := _here("Cabin").origin
	WorldSounds.play_at(&"metal_groan", at, -7.0 + step_no * 2.0, 1.15 - 0.12 * step_no)
	Bits.dust(self, _work.global_position, 1.0 + step_no * 0.6)
	Bubbles.let_out(self, _work.global_position + Vector3.UP * 0.4, 0.5)
	for p in world.players:
		if p.global_position.distance_to(at) < 9.0:
			p.shake(0.16 + 0.12 * step_no)
			Feel.play(p, &"thud", 0.45 + 0.2 * step_no)
	if step_no >= STRAPS:
		freed = true
		_work.is_open = false
		for g in goods:
			LostGood.tie(g as LostGood, false)
		who.say("It's loose. Take it and get out", 3.5)
		if step == &"out":
			step_to(&"work")
		else:
			jobs.changed()


func _show_straps() -> void:
	if _straps:
		for i in STRAPS:
			(_straps.get_child(i) as Node3D).visible = i >= _steps


# ---------------------------------------------------------------- the motor on the launch

func _hang_the_net() -> void:
	_net = WorkSpot.at(_flag, _flag.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), Vector3(1.1, 1.3, 1.1), "Hold to take the lift bags out of the net")
	_net.seconds = 0.8
	_net.sound = &"stow"
	_net.finished.connect(func(who: Player) -> void:
		loan = true
		(_flag.get_node("Net") as Node3D).hide()
		who.pockets.add_or_drop({Lift.BAG: 2})
		who.sounds.play("stow", -10.0)
		jobs.changed())


## Whoever had the bags may have left the game, or lost them to the sea. Then two more turn up in the net, once.
func _mind_the_bags(delta: float, motor: SalvageMotor) -> void:
	var some := _lent_again or motor.state == Carried.State.ABOARD or not motor.lift.bags.is_empty() or world.players.any(func(p: Player) -> bool: return p.pockets.have(Lift.BAG) > 0)
	_no_bags = 0.0 if some else _no_bags + delta
	if _no_bags < 20.0:
		return
	_no_bags = 0.0
	_lent_again = true
	loan = false
	_net.done = 0
	_net.is_open = true
	(_flag.get_node("Net") as Node3D).show()
	tell_all("Somebody has put two more lift bags in the net")
	jobs.changed()


# ---------------------------------------------------------------- the crate in the container

func _shut_the_door() -> void:
	_door = Sites.of(self).mark(&"container", "Door")
	if _door:
		_door.rotation_degrees.y = 6.0
	_work = WorkSpot.at(self, _here("DoorUse").translated_local(Vector3(0, 0, 0.1)), Vector3(1.3, 2.2, 0.5), "Hold to lever the door")
	_work.goes = HEAVES
	_work.seconds = 1.5
	_work.wet = true
	_work.sound = &"metal_groan"
	_work.pattern = &"creak"
	_work.gives = &"crack"
	_work.asks = _may_start
	_work.gave.connect(_on_heave)


func _on_heave(_who: Player, step_no: int) -> void:
	_steps = step_no
	WorldSounds.play_at(&"tree_crack", _work.global_position, -6.0, 0.7)
	Bubbles.let_out(self, _work.global_position + Vector3.UP * 0.6, 0.8)
	if _door:
		create_tween().tween_property(_door, ^"rotation_degrees:y", 6.0 + 7.0 * step_no, 0.3)
	if step_no >= HEAVES:
		_burst_open()


## Everything that floats has been pressing on that door for weeks.
func _burst_open() -> void:
	freed = true
	_work.is_open = false
	if _door:
		create_tween().tween_property(_door, ^"rotation_degrees:y", 118.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var at := _work.global_transform
	WorldSounds.play_at(&"metal_door", at.origin, -2.0, 0.7)
	Bubbles.let_out(self, at.origin, 2.0)
	for p in world.players:
		if p.global_position.distance_to(at.origin) < 6.0:
			p.shake(0.6)
			Feel.play(p, &"strike", 1.0)
			p.velocity += at.basis.z * 3.0
	var loose := Loose.of(self)
	for g in goods:
		LostGood.tie(g as LostGood, false)
		(g as Carried).let_go(at.translated_local(Vector3(-0.2, 0.1, 0.5)), at.basis.z * 2.6 + Vector3.UP * 1.5)
	for i in 4:
		loose.drop(&"crate", at.translated_local(Vector3([-0.5, 0.4, 0.0, -0.2][i], [-0.4, 0.3, 0.7, -0.7][i], 0.5 + 0.25 * i)), at.basis.z * randf_range(1.6, 3.4) + at.basis.x * randf_range(-1.0, 1.0) + Vector3.UP * randf_range(0.5, 2.0))
	tell_all("There they go! Catch the one with the red cross")
	step_to(&"work")


# ---------------------------------------------------------------- all three

## Why nobody can start on it yet, or nothing.
func _may_start(who: Player) -> String:
	return twist.why_not() if twist and not twist.allows(who) else ""


func _find_goods() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for thing in Loose.of(self).all():
		if (thing is LostGood or thing is SalvageMotor) and int(thing.get("wanted_by")) == int(offer.id):
			out.append(thing)
	return out


func _put_out() -> void:
	_made = true
	_without = 0.0
	var holds := {"wanted_by": int(offer.id)}
	var at := _here("Goods")
	if what != &"motor" and not freed:
		holds.tied = true
	elif what == &"crate" and freed: # the sea has had the first one
		at = Transform3D(Basis.IDENTITY, site + Vector3(2, 0.4, 3))
	var it := Loose.of(self).drop(StringName(SORTS[what].loose), at, Vector3.ZERO, holds)
	if it is Find:
		(it as Find).lie_here(at)
	goods.assign([it])
	jobs.changed()


func tick(delta: float) -> void:
	goods = goods.filter(func(g: Variant) -> bool: return is_instance_valid(g) and not g.is_queued_for_deletion())
	if goods.is_empty() and step != &"back":
		goods.assign(_find_goods())
		_without += delta
		if goods.is_empty() and (not _made or _without > 1.0):
			_put_out()
		return
	_without = 0.0
	if goods.is_empty() or step == &"back":
		return
	if step == &"out" and is_there:
		step_to(&"work")
		return
	var it := goods[0] as Carried
	if not has_it and (it.state == Carried.State.HELD or it.state == Carried.State.ABOARD):
		has_got()
		jobs.changed()
	if has_it and _is_delivered(it):
		_hand_in(it)
	elif loan and it is SalvageMotor:
		_mind_the_bags(delta, it as SalvageMotor)


func drop_off() -> Vector3:
	var at := jobs.spot(&"DropOff").origin
	return at if at.is_finite() else pays_at()


func _is_delivered(it: Carried) -> bool:
	var to := drop_off()
	var far := Vector2(it.global_position.x - to.x, it.global_position.z - to.z).length()
	if it is SalvageMotor:
		return it.state == Carried.State.ABOARD and far < QUAY
	return it.state == Carried.State.LOOSE and far < DOCK and it.linear_velocity.length() < 0.6 and it.global_position.y > 0.2


func _hand_in(it: Carried) -> void:
	goods.clear()
	WorldSounds.play_at(&"coins", it.global_position, -14.0, 0.8)
	it.queue_free()
	if loan: # they want their lift bags back
		for i in 2:
			for who in world.players:
				if who.pockets.use_up(Lift.BAG):
					break
	tell_all("The dock hands have it")
	step_to(&"back")


func mark() -> Vector3:
	if step == &"back":
		return pays_at()
	if goods.is_empty() or not freed and what != &"motor":
		return site
	var it := goods[0] as Carried
	if it.state == Carried.State.HELD or it.state == Carried.State.ABOARD:
		return drop_off()
	return it.global_position


func words(who: Player) -> String:
	var called := String(SORTS[what].called)
	if step == &"back":
		return "Go to %s and be paid" % JobNote.name_of(StringName(offer.from))
	if goods.is_empty() or who.global_position.distance_to(site) > HERE and not has_it:
		return "Sail to the wreck" + ("" if Sites.told_wrong(self) else "\nA float with a flag stands over it")
	var it := goods[0] as Carried
	var held := it.state == Carried.State.HELD
	if held or it.state == Carried.State.ABOARD:
		if it is SalvageMotor:
			return "Take the motor to the town\nBring your raft in at the berths, beside the drop-off"
		return "Take the %s to the drop-off\n%s" % [called, "Put it down on the dock" if held else "Mind it on the way"]
	if has_it and what != &"motor":
		return "Pick up the %s again\nThe mark shows where it is" % called
	match what:
		&"box":
			return "Undo the straps in the cockpit\nThe nose is at the bottom. Go in by the door or the window" if not freed else "Get the flight box out of the plane\nYou can swim with it"
		&"motor":
			if not loan:
				return "Take the lift bags out of the net\nThey hang on the float with the flag"
			return "Raise the motor\nTie a bag on and fill it with your breath, then the other. Heave it aboard once it floats"
	if not freed:
		return "Lever the door of the container\nIt lies right under the flag"
	return "Catch the crate with the red cross\nThe mark shows where it drifts"


func hands_over() -> String:
	return "Your %s is on the dock" % SORTS[what].called


func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	var out := super(resident, who)
	if out.is_empty() and resident == StringName(offer.get("from", "")) and who.carrying and goods.has(who.carrying):
		out.append({"say": "Here is your %s" % SORTS[what].called, "do": func() -> void:
			var it := who.hand_over()
			_hand_in(it)
			jobs.finish(who), "first": true})
	return out


func clear_up() -> void:
	for g in _find_goods():
		var it := g as Carried
		if it.holder:
			it.holder.hand_over()
		it.queue_free()
	if _door and is_instance_valid(_door):
		_door.rotation_degrees.y = 118.0


func pack() -> Dictionary:
	return {"made": _made, "freed": freed, "steps": _steps, "loan": loan, "lent_again": _lent_again}


func unpack(d: Dictionary) -> void:
	_made = Saves.yes(d, "made")
	freed = Saves.yes(d, "freed")
	loan = Saves.yes(d, "loan")
	_lent_again = Saves.yes(d, "lent_again")
	_steps = int(Saves.number(d, "steps", 0, 0, STRAPS))
	if _work:
		_work.done = _steps
		_work.is_open = not freed
	_show_straps()
	if _door and freed:
		_door.rotation_degrees.y = 118.0
	if _net and loan:
		_net.is_open = false
		(_flag.get_node("Net") as Node3D).hide()
