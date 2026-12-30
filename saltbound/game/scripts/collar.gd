class_name Collar
extends Node
## Somebody has been caught with a hand in a locker. The button hands them over to the harbour watch, the other one lets them go,
## and so does thinking about it for too long. Tales remembers which. Used by job_stakeout.gd and night_thieves.gd.

signal chosen(what: StringName, who: Player) ## &"over" or &"go"

const STANDS := 40.0 ## seconds they stay while you make up your mind
const REACH := 3.6
const BREATH := 0.8 ## seconds before anybody can choose. Both of you may have grabbed at once, and the second press is no answer

var thief: Thief
var watch_from := Vector3.ZERO ## where the watch comes from, and takes them
var off_to := Vector3.ZERO ## and where they go if you let them

var _left := STANDS
var _done := false


static func on(them: Thief, watch: Vector3, off: Vector3) -> Collar:
	var c := Collar.new()
	c.name = "Collar"
	c.thief = them
	c.watch_from = watch
	c.off_to = off
	them.add_child(c)
	return c


func _process(delta: float) -> void:
	if _done:
		return
	_left -= delta
	if _left > STANDS - BREATH:
		return
	if not thief.handed_over.is_connected(_on_button): # until then the thief has no button, see Thief.usable()
		thief.handed_over.connect(_on_button)
	var nearest: Player = null
	for who in thief.people:
		if not is_instance_valid(who):
			continue
		if nearest == null or who.global_position.distance_to(thief.global_position) < nearest.global_position.distance_to(thief.global_position):
			nearest = who
		if who.needs.health <= 0.0 or who.carrying or who.global_position.distance_to(thief.global_position) > REACH:
			continue
		who.hint("[%s]  Let them go" % who.controls.button_name(&"aim"))
		if who.controls.take(&"aim"):
			choose(&"go", who)
			return
	if _left <= 0.0 and nearest:
		choose(&"go", nearest)


func _on_button(who: Player) -> void:
	choose(&"over", who)


func choose(what: StringName, who: Player) -> void:
	if _done:
		return
	_done = true
	var tales := Tales.of(self)
	thief.loaded = false
	thief.goes = &"walk"
	if what == &"over":
		if tales:
			tales.handed_over += 1
		if Town.of(self):
			Town.of(self).like(1)
		WorldSounds.play_at(&"whistle", who.global_position + Vector3.UP * 1.6, -2.0)
		_fetch()
	else:
		if tales:
			tales.let_go += 1
		thief.people = []
		thief.send_off(off_to, 2.4)
	chosen.emit(what, who)


## The watch comes for them, and the two walk off together.
func _fetch() -> void:
	thief.people = []
	var w := (load("res://scenes/jobs/dock_watch.tscn") as PackedScene).instantiate() as DockWalker
	thief.get_parent().add_child(w)
	w.stand_at(watch_from)
	var to := thief.global_position
	w.walk(DockWalker.way_in_town(self, watch_from, to + (watch_from - to).normalized()), 3.6)
	await w.there
	if not is_instance_valid(w) or not is_instance_valid(thief):
		return
	w.turn_to(thief.global_position)
	await get_tree().create_timer(1.6, false).timeout
	if not is_instance_valid(w) or not is_instance_valid(thief):
		return
	thief.send_off(watch_from, 1.3)
	await w.get_tree().create_timer(0.8, false).timeout
	if not is_instance_valid(w):
		return
	w.walk(DockWalker.way_in_town(w, w.global_position, watch_from), 1.3)
	await w.there
	if is_instance_valid(w):
		w.queue_free()
