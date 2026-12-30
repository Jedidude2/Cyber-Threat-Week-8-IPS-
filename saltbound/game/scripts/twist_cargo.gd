extends Twist
## The cargo itself is trouble. Once they have it, it starts to leak and brings sharks, to smoke, or to stink so that the gulls come.
## What it does depends on what it is. A job that brings nothing back is given something to bring. trouble.gd does the rest.

const READY := true
const AFTER := Vector2(3.0, 6.0) ## seconds until it starts

## how: what is wrong with it. starts: what you notice first. line: what to do, under the goal. own: what this twist adds to a job
## that brings nothing back itself, and hands: the words that go with that.
const WHAT: Dictionary[StringName, Dictionary] = {
	&"catch": {"how": &"stinks", "starts": "This had squid in it last summer. It stinks, and the gulls know", "line": "It stinks. Cover it with a cloth or a palm leaf"},
	&"salvage": {"how": &"leaks", "starts": "It leaks oil. A film like that can be smelled for miles", "line": "It leaks. Tie a cloth round it before sharks follow the smell"},
	&"salvage_crate": {"how": &"leaks", "starts": "A bottle has broken in there. Cod liver oil. Sharks can smell that for miles", "line": "It leaks fish oil. Tie a cloth round it before sharks follow the smell"},
	&"delivery": {"how": &"smokes", "starts": "Is that smoke? Somebody packed a lamp that was still lit", "line": "It is smouldering. Throw sea water over it"},
	&"rescue": {"how": &"leaks", "bleeds": true, "somebody": true, "starts": "There is a deep cut on that arm. It drips on the deck, and into the water", "line": "It is a bad cut. Tie a cloth round it before sharks come"},
	&"hunt": {"how": &"leaks", "bleeds": true, "starts": "It still drips. Whatever swims about here can smell that", "line": "It drips blood. Tie a cloth round it before sharks follow"},
	&"repair": {"how": &"smokes", "starts": "The old battery gets hot by itself. That is why it had to go", "line": "The old battery is smouldering. Throw sea water over it", "own": &"cargo_battery", "called": "old battery", "hands": "Bring the old battery back too. There is good lead in it"},
	&"tow": {"how": &"leaks", "starts": "Her tank leaks. There is a film of oil behind you, and something follows it", "line": "She leaks oil. Tie a cloth round the pipe, near her stern"},
	&"stakeout": {"how": &"smokes", "starts": "Their lamp was still lit when it went into the bag. It smells of fire", "line": "The bag is smouldering. Throw sea water over it"},
	&"survey": {"how": &"stinks", "starts": "The samples have been in the sun. They stink, and the gulls know", "line": "The samples stink. Cover them with a cloth or a palm leaf", "own": &"cargo_samples", "called": "bucket of samples", "hands": "Samples are wanted too. The bucket is full of whatever lives at the bottom"},
}

var trouble: Trouble = null

var _until := -1.0
var _until_look := 0.0
var _until_say := -1.0
var _saved := {}
var _own: Carried = null
var _own_put := false
var _own_lost := false


static func fits(kind: StringName) -> bool:
	return WHAT.has(kind)


func _what() -> Dictionary:
	var kind := str(job.offer.get("kind", ""))
	var own := StringName("%s_%s" % [kind, str(job.offer.get("what", ""))]) # some sorts of a job need words of their own
	return WHAT[own] if WHAT.has(own) else WHAT.get(StringName(kind), WHAT[&"salvage"])


func begin() -> void:
	if not job.got.is_connected(_on_got):
		job.got.connect(_on_got)


func _on_got() -> void:
	if trouble == null and _until < 0.0 and not _own_lost:
		_until = randf_range(AFTER.x, AFTER.y)


func tick(delta: float) -> void:
	if _until >= 0.0:
		_until -= delta
		if _until < 0.0:
			_start()
	if _until_say >= 0.0:
		_until_say -= delta
		if _until_say < 0.0:
			job.tell_all(_what().starts, 7.0)
	if trouble == null:
		return
	_until_look -= delta
	if _until_look <= 0.0: # a fish may have gone from the tub to the well
		_until_look = 0.5
		var it := _thing()
		if it:
			trouble.on(it)


## What it is about: what the job brings back, or else what this twist has added to it.
func _thing() -> Node3D:
	if _what().has("own"):
		if not is_instance_valid(_own):
			_own = null
			for c in Cargo.for_note(self, int(job.offer.id)):
				if c.kind == _what().own:
					_own = c
		return _own
	var goods: Variant = job.get(&"goods")
	if goods is Array:
		for g: Variant in goods:
			if is_instance_valid(g) and g is Node3D and not (g as Node3D).is_queued_for_deletion():
				return g
	for c in Cargo.for_note(self, int(job.offer.id)):
		return c
	return null


func _start() -> void:
	var d := _what()
	if d.has("own") and not _own_put:
		_own_put = true
		var ship := job.world.ship
		var at := ship.global_transform * Transform3D(Basis.IDENTITY, Deck.centre_of(ship.deck.clear_cell()) + Vector3.UP * 0.6)
		_own = Loose.of(self).drop(d.own, at, Vector3.ZERO, {"wanted_by": int(job.offer.id)})
		_own.set(&"wanted_by", int(job.offer.id))
		_own.title = d.called
	var it := _thing()
	if it == null: # not to be found yet
		_until = 1.0
		return
	trouble = (load("res://scenes/jobs/trouble.tscn") as PackedScene).instantiate() as Trouble
	trouble.how = d.how
	trouble.bleeds = d.get("bleeds", false)
	trouble.somebody = d.get("somebody", false)
	add_child(trouble)
	trouble.on(it)
	trouble.eased.connect(_on_eased)
	trouble.started.connect(func() -> void: job.jobs.changed())
	trouble.burnt_through.connect(_on_burnt)
	if _saved.is_empty():
		trouble.start()
		if d.has("hands"):
			job.tell_all(d.hands, 5.0)
		_until_say = 5.0 if d.has("hands") else 0.1
	else:
		trouble.unpack(_saved)
		_saved = {}
	job.jobs.changed()


func _on_eased(who: Player) -> void:
	const BETTER := {&"leaks": "That stops it for now", &"smokes": "Out. But it is still warm inside", &"stinks": "Better. For now"}
	const OVER := {&"leaks": "That will hold", &"smokes": "Now it is out for good", &"stinks": "That will keep it in"}
	if who:
		who.say((OVER if trouble.is_over() else BETTER)[trouble.how], 4.0)
	else:
		job.tell_all("The sea has put it out" + ("" if trouble.is_over() else ". It is still warm inside"), 4.0)
	if trouble.how == &"smokes" and trouble.target is Cargo:
		var c := trouble.target as Cargo
		c.condition = minf(c.condition, 1.0 - 0.35 * trouble.burnt)
	job.jobs.changed()


func _on_burnt() -> void:
	var it := trouble.target as Carried
	if is_instance_valid(it):
		if it.holder:
			it.holder.hand_over()
		it.queue_free()
	if _what().has("own"):
		_own_lost = true
		job.tell_all("There is nothing left of the %s but a black spot" % _what().called, 6.0)
		job.jobs.changed()
	else:
		job.fail("It has burned through. There is nothing left to hand over")


func words(line: String, who: Player) -> String:
	if trouble and trouble.bad and is_instance_valid(trouble.target):
		var held := trouble.holder()
		var todo := String(_what().line)
		if held: # what is wrong with it you can see. What to do is the last sentence
			todo = ("Put it down first. " if held == who else "Have it put down first. ") + todo.substr(todo.rfind(". ") + 2)
		return "%s\n%s" % [line.get_slice("\n", 0), todo]
	return line


## Without what this twist wanted along, there is less.
func pays(share: float) -> float:
	if not _what().has("own") or not _own_put:
		return share
	var there := not _own_lost and is_instance_valid(_own) and _own.global_position.distance_to(job.pays_at()) < 180.0
	return share if there else share * 0.75


func clear_up() -> void:
	if trouble:
		trouble.clear_up()
	if is_instance_valid(_own):
		if _own.holder:
			_own.holder.hand_over()
		_own.queue_free()


func pack() -> Dictionary:
	return {"on": trouble != null or not _saved.is_empty(), "soon": _until >= 0.0, "put": _own_put, "lost": _own_lost, "trouble": trouble.pack() if trouble else _saved}


func unpack(d: Dictionary) -> void:
	_own_put = Saves.yes(d, "put")
	_own_lost = Saves.yes(d, "lost")
	if _own_lost:
		return
	if Saves.yes(d, "on"):
		_saved = Saves.part(d, "trouble")
		_until = 0.4
	elif Saves.yes(d, "soon"):
		_until = 2.0
