extends Twist
## Rivals: raiders want the same thing. You hear their engine first. They take what is floating free if they get there before you, or
## wait until you have done the work and then want it. Pay them, look them in the eye until they lose their nerve (a spear helps),
## go where it is too shallow for them, or get into the town's calm water. Be too slow and they take it, or half of it.

const READY := true
const COMES_FROM := Vector2(230.0, 290.0) ## metres
const SETS_OUT := Vector2(9.0, 22.0) ## seconds after you get there, or have it
const OUT_OF_TOWN := 175.0 ## metres from the middle of the town. They don't show themselves any nearer
const TOWN_WATER := 165.0 ## and nearer than this they turn round
const BESIDE := 7.0 ## metres from the middle of their boat to the edge of your raft
const PATIENCE := 26.0 ## seconds beside you, and then they take it
const TAKES := 9.0 ## seconds beside something that is adrift
const LOST := 13.0 ## seconds that they can't get near you
const PRICE := 0.28 ## of the pay

enum Stage { QUIET, COMING, WAITS, ASKS, OVER }

## What they say when they come, and what they call it.
const WANTS: Dictionary[StringName, Dictionary] = {
	&"catch": {"it": "the fish", "lost": "", "says": "That's a lot of fish for one little raft. We'll help you carry it."},
	&"salvage": {"it": "your find", "lost": "The raiders have your find", "says": "That came off our wreck. We just hadn't got round to it."},
	&"delivery": {"it": "the goods", "lost": "The raiders have the goods", "says": "What's in the box? Doesn't matter. Hand it over."},
	&"rescue": {"it": "whoever you pulled out", "lost": "The raiders brought them in, and took the pay", "says": "There's money for bringing that one in. We'll take it from here."},
	&"hunt": {"it": "the trophy", "lost": "The raiders have the trophy", "says": "We've been after that beast for a month. So it's ours, really."},
	&"repair": {"it": "the copper", "lost": "The raiders stripped it bare", "says": "Lovely repair. There's good copper in it now. We'll have that."},
	&"tow": {"it": "the boat", "lost": "The raiders towed it off", "says": "That's our boat. Look, it has our scratches on it."},
	&"survey": {"it": "your drawing", "lost": "The raiders sold it first", "says": "Nice drawing. We know somebody who pays for drawings."},
}

var stage := Stage.QUIET
var boat: RivalBoat = null
var price := 20
var took := "" ## "all" or "half", once they have

var _until := -1.0
var _beside := 0.0
var _heard := false
var _waited := false
var _until_look := 0.0


## Not for the one on the dock: raiders keep out of the town's water, and nobody who steals from a locker is a friend of theirs.
static func fits(which: StringName) -> bool:
	return which != &"stakeout" and WANTS.has(which)


static func on_the_board() -> String:
	return "Somebody else was reading this one"


func begin() -> void:
	price = maxi(roundi(float(job.offer.get("pays", 80)) * PRICE / 5.0) * 5, 15)


func kind() -> StringName:
	return StringName(str(job.offer.get("kind", "")))


func raft() -> Ship:
	return job.world.ship


## What there is to take, that can be touched.
func things() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for g: Variant in (job.get("goods") if job.get("goods") is Array else []):
		if is_instance_valid(g) and g is Node3D and not (g as Node3D).is_queued_for_deletion():
			out.append(g)
	return out


## Something that is adrift, and anybody's until you have it.
func _adrift() -> Node3D:
	if job.has_it or not kind() in [&"tow", &"rescue"]:
		return null
	var all := things()
	return all[0] if not all.is_empty() else null


# ---------------------------------------------------------------- how it goes

func tick(delta: float) -> void:
	match stage:
		Stage.QUIET:
			if not (job.is_there or job.has_it):
				return
			var here := raft().global_position
			if Places.far_from(&"town", here.x, here.z) < OUT_OF_TOWN + 15.0:
				return
			if _until < 0.0:
				_until = randf_range(SETS_OUT.x, SETS_OUT.y)
			_until -= delta
			if _until <= 0.0:
				_set_out()
		Stage.COMING, Stage.WAITS, Stage.ASKS:
			if not is_instance_valid(boat):
				stage = Stage.OVER
				return
			_follow(delta)


func _set_out() -> void:
	var chart := Visits.of(self).chart
	if not chart.done:
		chart.feel_all(get_world_3d().direct_space_state)
	var to := _where()
	var best := to + Vector2(COMES_FROM.y, 0)
	var least := INF
	for i in 24:
		var way := Vector2.from_angle(randf() * TAU)
		var from := Places.inside(to + way * randf_range(COMES_FROM.x, COMES_FROM.y))
		var cost := (1.0 - chart.open_line(from, to)) * 2.0 + (4.0 if not chart.is_open(from) else 0.0) + randf() * 0.3
		cost += 5.0 if from.distance_to(to) < 150.0 or Places.far_from(&"town", from.x, from.y) < OUT_OF_TOWN else 0.0
		if cost < least:
			least = cost
			best = from
	boat = (load("res://scenes/jobs/launch.tscn") as PackedScene).instantiate()
	add_child(boat)
	boat.chart = chart
	boat.put_at(best, atan2(-(to - best).x, -(to - best).y))
	boat.paid.connect(_on_paid)
	boat.scared.connect(_on_scared)
	stage = Stage.COMING
	job.jobs.changed()


## Where the raft or the thing is that they want to be next to.
func _where() -> Vector2:
	var free := _adrift()
	if free:
		return _flat(free.global_position)
	return _flat(raft().global_position)


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _follow(delta: float) -> void:
	var to := _where()
	var free := _adrift()
	var far := _flat(boat.global_position).distance_to(to)
	var near := (maxf(raft().deck.half.x, raft().deck.half.y) if not free else 0.5) + BESIDE
	if not _heard and far < 190.0:
		_heard = true
		job.tell_all("An engine. Somebody is in a hurry" if free == null else "An engine. Somebody else is after %s" % WANTS[kind()].it)
	if not free and Places.far_from(&"town", raft().global_position.x, raft().global_position.z) < TOWN_WATER:
		_give_up("Not in there. Marrow's people throw things.", "The raiders don't follow you into the town's water")
		return
	var moves := raft().velocity if free == null and far < near + 14.0 else Vector2.ZERO
	if boat.stuck > LOST:
		_give_up("Come out of there! It's too shallow! Fine. Keep it!", "It is too shallow for them here. They have lost you")
		return
	if not job.has_it and free == null: # you do the work, they watch
		stage = Stage.WAITS
		boat.go_to(to, near + 26.0, Vector2.ZERO)
		if not _waited and far < near + 40.0:
			_waited = true
			boat.say("Don't mind us. Take your time.")
		return
	boat.go_to(to, near, moves)
	if far > near + 3.0:
		if stage == Stage.WAITS:
			stage = Stage.COMING
		_beside = maxf(_beside - delta * 0.5, 0.0)
		return
	if stage != Stage.ASKS:
		stage = Stage.ASKS
		_beside = 0.0
		boat.ask(price)
		boat.say(WANTS[kind()].says if free == null else "We saw it first! Well, we saw it.", 6.0)
		job.jobs.changed()
	_beside += delta
	var most := PATIENCE if free == null else TAKES
	if free and job.how_far(free.global_position) < 16.0: # not while you stand there looking
		most = PATIENCE
	if _beside > most * 0.62 and _beside - delta <= most * 0.62:
		boat.say("Last chance. $%d, or we help ourselves." % price)
	if _beside > most:
		_take()


# ---------------------------------------------------------------- how it ends

func _on_paid(_who: Player) -> void:
	_give_up("Pleasure doing business.", "They take the $%d and go" % price)


func _on_scared(who: Player) -> void:
	if who:
		Feel.play(who, &"thud", 0.5)
	_give_up("Alright! Alright. Keep it. Go, go, go!", "They have lost their nerve")


func _give_up(line: String, told: String) -> void:
	stage = Stage.OVER
	boat.say(line)
	boat.go_away()
	job.tell_all(told)
	job.jobs.changed()


## They were not stopped. With more than one thing they take half, one thing they take whole, and if there is nothing to carry off
## they sell the news of it and you get half.
func _take() -> void:
	var all := things().filter(func(g: Node3D) -> bool: return _flat(g.global_position).distance_to(_flat(boat.global_position)) < 30.0)
	boat.say(["Too slow.", "Thank you kindly.", "Say hello to Tug for us."].pick_random())
	WorldSounds.play_at(&"line_zip", boat.global_position + Vector3.UP, -8.0)
	stage = Stage.OVER
	var what := String(WANTS[kind()].it)
	if all.is_empty():
		took = "half"
		job.offer.pays = maxi(roundi(int(job.offer.pays) * 0.5 / 5.0) * 5, 5)
		job.tell_all("They got their share of %s. It is worth half now" % what)
	elif all.size() > 1 or kind() == &"catch":
		took = "half"
		for i in ceili(all.size() / 2.0):
			_carry_off(all[i])
		job.tell_all("They took %s" % ("half of it" if all.size() > 1 else "it. There are more fish in the sea"))
	else:
		took = "all"
		_carry_off(all[0])
	boat.go_away()
	job.jobs.changed()
	if took == "all":
		job.fail(WANTS[kind()].lost)


func _carry_off(thing: Node3D) -> void:
	if thing is Castaway: # they climb over by themselves, and will be in the town before you
		var them := thing as Castaway
		them._cross(boat, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 1.05)), Castaway.State.CROSSES)
		return
	if thing is AdriftBoat:
		var line: Variant = job.get("line")
		if line is TowLine:
			(line as TowLine).slip()
		return
	if thing is Carried:
		var it := thing as Carried
		if is_instance_valid(it.holder):
			it.holder.hand_over()
		Bits.splash(boat, it.global_position, 0.3)
		it.queue_free()


# ---------------------------------------------------------------- what they are told

func words(line: String, who: Player) -> String:
	if stage != Stage.ASKS or not is_instance_valid(boat) or _flat(who.global_position).distance_to(_flat(boat.global_position)) > 90.0: # nothing that a mate in the town can do
		return line
	return "Raiders want %s\nPay $%d, keep looking them in the eye, or get to the shallows" % [WANTS[kind()].it, price]


func clear_up() -> void:
	if is_instance_valid(boat):
		boat.go_away()
		Leftover.leave(boat, job.world, 60.0, 150.0)


func pack() -> Dictionary:
	return {"over": stage == Stage.OVER, "took": took, "came": stage != Stage.QUIET}


func unpack(d: Dictionary) -> void:
	took = str(d.get("took", "")) if str(d.get("took", "")) in ["all", "half"] else ""
	if Saves.yes(d, "over"):
		stage = Stage.OVER
	elif Saves.yes(d, "came"): # they come again, from a good way off
		_until = 15.0
