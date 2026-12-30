extends Job
## The other half of a job that was too heavy for one trip, see twist_heavy.gd. It is never on the board. The thing is tied to a buoy:
## get it onto the raft, in worse weather than before, and bring it to whoever asked.

const READY := true
const REACH := 45.0

var goods: Array[Node3D] = []

var _made := false
var _without := 0.0
var _buoy: Node3D = null


func begin() -> void:
	_buoy = (load("res://scenes/jobs/tied_buoy.tscn") as PackedScene).instantiate()
	_buoy.position = site # first, because a buoy stays where it starts
	add_child(_buoy)


func tick(delta: float) -> void:
	goods.assign(goods.filter(func(g: Variant) -> bool: return is_instance_valid(g) and not g.is_queued_for_deletion()))
	if goods.is_empty():
		goods.assign(Cargo.for_note(self, int(offer.id)))
		_without += delta
		if goods.is_empty() and (not _made or _without > 1.0):
			_without = 0.0
			_made = true
			var it := Loose.of(self).drop(StringName("cargo_" + String(offer.get("what", "crate"))), Transform3D(Basis.IDENTITY, site + Vector3(1.4, 0.4, 0.0)), Vector3.ZERO,
					{"wanted_by": int(offer.id), "called": String(offer.get("called", ""))})
			goods.assign([it])
		return
	var it := goods[0] as Cargo
	if not has_it:
		it.tie_to(site + Vector3(1.2, 0.0, 0.0))
		if it.state in [Carried.State.HELD, Carried.State.ABOARD]:
			it.untie()
			has_got()
			step_to(&"back")


func mark() -> Vector3:
	if step == &"back" and not goods.is_empty() and is_instance_valid(goods[0]):
		var it := goods[0] as Cargo
		return pays_at() if it.state == Carried.State.HELD or it.aboard else it.global_position
	return site


func words(_who: Player) -> String:
	var called := String(offer.get("called", "rest"))
	if step == &"back":
		var it := goods[0] as Cargo if not goods.is_empty() else null
		if it and it.state != Carried.State.HELD and it.aboard == null:
			return "Get the %s out of the water\nThe hook can tow it" % called
		return "Bring the %s to %s\nTie it down if it blows" % [called, JobNote.name_of(StringName(offer.from))]
	return "Go back for the %s\nIt is tied to a buoy. The weather is turning" % called


func hands_over() -> String:
	return "And here's the rest of it"


func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	if step != &"back" or resident != StringName(offer.get("from", "")) or goods.is_empty() or not is_instance_valid(goods[0]):
		return []
	if who.carrying != goods[0] and goods[0].global_position.distance_to(jobs.place_of(resident)) > REACH:
		return []
	return [{"say": hands_over(), "do": func() -> void: jobs.finish(who), "first": true}]


func clear_up() -> void:
	for g in Cargo.for_note(self, int(offer.id)):
		if g.holder:
			g.holder.hand_over()
		g.queue_free()


func pack() -> Dictionary:
	return {"made": _made}


func unpack(d: Dictionary) -> void:
	_made = Saves.yes(d, "made")
