class_name Carpenter
extends NamedBeast
## The Carpenter: a great hammerhead as long as a boat, with a notch out of his tall fin and a beard of broken stingray spines.
##
## He hunts rays along the sand and swims on his side to do it, as they really do. He is shy of people until somebody hurts him.
## Then he turns on the spot and comes straight back at them. A spear holds in his thick skin, and each one drags a float.
## The floats show where he is, tire him and keep him from going deep. When he can't dive any more, a tag goes on his tall fin,
## so that the harbour knows where he hunts, and he is let go.

const FLOATS := 4
const TURNS := 1.25 ## seconds to turn on the spot. That is the sign

var floats: Array[DragFloat] = []
var angry_at: Player = null
var again := 0 ## rushes still to come in this fit of temper


func own_numbers() -> Dictionary:
	return {"harm": 30.0, "cruise": 2.2, "fast": 7.6, "rest": Vector2(9.0, 12.0)}


func ring() -> float:
	return [13.0, 11.0, 10.0][act]


func next_move() -> void:
	if again > 0 and rush():
		again -= 1
		return
	var some: Array[StringName] = []
	match act:
		0: some = [&"take"]
		1: some = [&"take", &"rush"]
		2: some = [&"rush", &"rise", &"take"]
	if act > 0:
		some.shuffle()
		if some[0] == _before:
			some.append(some.pop_front())
	for one in some:
		if (one == &"take" and take()) or (one == &"rush" and rush()) or (one == &"rise" and rise()):
			return
	begin(&"round", randf_range(4.0, 6.0))


## He sweeps his head over the sand and looks for a heartbeat.
func go_about(delta: float) -> void:
	super(delta)
	_want_sweep = sin(_here * 2.4) * 0.40
	_want_roll = 0.55 * _way # on his side, one way and then the other


## A spear stays in, with a float on its line, and he turns round to see who that was.
func stung(who: Player) -> void:
	if floats.size() < FLOATS:
		floats.append(DragFloat.tie(self, Vector3(0.12 * _way, 0.24, -0.1 + 0.32 * floats.size())))
	angry_at = who
	again = 1 if act < 2 else 2
	state = State.CIRCLE
	if is_aboard(who): # he can't get at you there, so he goes for a run up at once
		break_off(who.global_position, 3.0)
		return
	begin(&"turn", TURNS)
	WorldSounds.play_at(&"growl_low", _at, 3.0, 1.25)


func act_out(delta: float) -> void:
	if doing != &"turn":
		super(delta)
		return
	var who := angry_at if is_instance_valid(angry_at) else target
	if who == null:
		break_off(_at - _ahead(), 5.0)
		return
	target = who
	_want_hunch = 1.0
	_want_roll = 0.8 * _way
	_speed = move_toward(_speed, 0.6, 9.0 * delta)
	_for_raft = false
	_turn_to(who.global_position - _at, 4.2, delta)
	_at += _ahead() * _speed * delta * _room(_ahead() * 0.2)
	_at.y = minf(_at.y, _top())
	_place()
	if left <= 0.0:
		again = maxi(again - 1, 0)
		if not rush():
			break_off(who.global_position, 5.0)


func _rush(delta: float) -> void:
	super(delta)
	if doing == &"rush" and phase == 1:
		_want_roll = 1.0 * _way


func break_off(from: Vector3, seconds: float) -> void:
	super(from, seconds if again == 0 else minf(seconds, 3.0))


## The floats slow him down and hold him up.
func _swim(goal: Vector3, fast: float, delta: float, nimble := 1.0) -> void:
	var held := clampf(1.0 - 0.07 * floats.size(), 0.6, 1.0)
	if not floats.is_empty():
		goal.y = maxf(goal.y, _at.y - 6.0 + 1.3 * floats.size())
	super(goal, fast * held, delta, nimble)


func finish(who: Player) -> void:
	super(who)
	_drop_floats()


func leave(seconds: float) -> void:
	super(seconds)
	_drop_floats()


func come_to(what: BeastBait, who: Player) -> bool:
	if not super(what, who):
		return false
	for i in mini(wounds, FLOATS): # he still has them from before
		floats.append(DragFloat.tie(self, Vector3(0.12, 0.24, -0.1 + 0.32 * i)))
	return true


func _drop_floats() -> void:
	for f in floats:
		if is_instance_valid(f):
			f.come_off()
	floats.clear()


func words(who: Player) -> String:
	var wet := who.mode == Player.Mode.SWIM
	match doing:
		&"come": return "A tall fin, a long way off"
		&"round": return "He hunts with his head to the sand. Don't chase him" if floats.is_empty() else "Watch the floats. They show where he is"
		&"take": return "He has the ticker in his jaws. Now!" if phase == 1 else "He hears the ticker. Get close to it"
		&"turn": return "He has turned round. He wants whoever did that"
		&"rise": return "The floats have stopped. He is under you!" if phase >= 1 else "He has gone down, floats and all"
		&"rush": return ("On his side and straight at you. Dodge late" if wet else "He is coming for the raft. Back from the edge, or crouch") if phase == 1 else "He is taking a run up"
		&"dazed": return "He is slow now. Hit him!"
		&"worn": return "He can't go down any more. Put the tag on his fin"
	return "Watch the floats. They show where he is" if not floats.is_empty() else "He has gone off. He will be back for the ticker"


func last_words() -> String:
	return "clip the tag on his fin"


func marked() -> void:
	(get_node(^"WornTag") as MeshInstance3D).show()
