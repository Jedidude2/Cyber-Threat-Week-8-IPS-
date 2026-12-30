class_name OldRags
extends NamedBeast
## Old Rags: a tiger shark twice as heavy as any other, with a back fin like a torn flag and the head of an old harpoon in her side.
##
## She does what tiger sharks do. She goes round slowly, comes for the bait, and for a swimmer who looks away. Once she has been
## hurt she goes deep and comes up from below, and in the end she rushes in as well. She doesn't have to die for it. When she has
## no fight left, somebody can take hold of the harpoon and pull it out. After that she never comes back to the platform.

const LOOKING := 0.80 ## how straight you have to look to keep her off, as the cosine of the angle

var unseen_for := 0.0
var seen_for := 0.0


func own_numbers() -> Dictionary:
	return {"harm": 32.0, "cruise": 2.3, "fast": 7.2, "rest": Vector2(9.0, 12.0)}


func ring() -> float:
	return [12.0, 10.0, 9.0][act]


func next_move() -> void:
	var some: Array[StringName] = []
	match act:
		0: some = [&"take", &"rush"]
		1: some = [&"rise", &"take"]
		2: some = [&"rush", &"rise", &"take"]
	if act > 0:
		some.shuffle()
	if some[0] == _before: # never the same twice running
		some.append(some.pop_front())
	for one in some:
		if (one == &"take" and take()) or (one == &"rush" and rush()) or (one == &"rise" and rise()):
			return
	begin(&"round", randf_range(5.0, 7.0))


## Is anybody looking at her, near enough to count and with nothing in between?
func is_watched() -> bool:
	for p in world.players:
		var to := _at - p.camera.global_position
		if to.length() < 30.0 and to.normalized().dot(-p.camera.global_basis.z) > LOOKING and _clear(p.camera.global_position, _at):
			return true
	return false


func _notice(delta: float) -> void:
	if is_watched():
		seen_for += delta
		unseen_for = 0.0
	else:
		unseen_for += delta
		if unseen_for > 0.35:
			seen_for = 0.0


func go_about(delta: float) -> void:
	_notice(delta)
	super(delta)
	if prey and doing == &"round" and unseen_for > 1.8 and since > 3.0 and _at.distance_to(prey.global_position) < 15.0:
		var all := Dangers.of(self)
		if (all == null or all.rested(prey)) and begin_strike():
			warned.emit(prey)


## Even now a look will turn her, until she is on top of you.
func strike(delta: float) -> void:
	_notice(delta)
	if prey and seen_for > 0.3 and (global_transform * mouth).distance_to(_chest(prey)) > 2.6:
		_let_go()
		gave_up.emit()
		break_off(prey.global_position, 4.5)
		return
	super(delta)


func words(who: Player) -> String:
	var wet := who.mode == Player.Mode.SWIM
	match doing:
		&"come": return "Something big is on its way up"
		&"round": return "Keep your eyes on her. She comes when you look away" if wet else "She goes round and makes up her mind"
		&"take": return "She has the bait and sees nothing else. Now!" if phase == 1 else "She wants the bait. Get close to it"
		&"rise": return "She is under you. Get off that spot!" if phase >= 1 else "She has gone deep. Watch the water"
		&"rush": return ("Here she comes. Dodge at the last moment" if wet else "Here she comes. Back from the edge, or crouch and hold on") if phase == 1 else "She is taking a run up"
		&"dazed": return "She is slow now. Hit her!"
		&"worn": return "She has no fight left. Take hold of the harpoon"
	return "She will be back. Watch for bubbles" if act > 0 else "She has gone off. She will be back"


func last_words() -> String:
	return "pull the harpoon out"


func marked() -> void:
	(get_node(^"WornIron") as MeshInstance3D).hide()
	Wits.cloud(self, hold_at(), true, 0.4)
