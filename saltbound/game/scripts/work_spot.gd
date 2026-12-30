class_name WorkSpot
extends Area3D
## Somewhere to put your hands while you do a job: hold the button until it gives. It may take several goes, and with two of
## you it goes faster. The job makes these and hears what comes of it.

signal gave(who: Player, step: int) ## one go is done. The first is 1
signal finished(who: Player) ## and that was the last

var says := "Hold to pull" ## what the prompt says
var seconds := 1.4 ## for one go
var goes := 1
var sound := &"creak"
var pattern := &"creak" ## one of Feel.HOLDS
var gives := &"clunk" ## one of Feel.PATTERNS, for each go that is done
var is_open := true ## there is something to do here now
var wet := false ## only under water
var asks := Callable() ## asks.call(who) gives a reason why not yet, or nothing
var reach := 3.4 ## metres from your eyes that you can still hold on to it
var slips := 1.0 ## how fast it goes back when you let go before it gives. 0 stays

var done := 0
var how_far := 0.0 ## through this go, 0 to 1
var busy: Array[Player] = []

var _until_sound := 0.0


static func at(home: Node, where: Transform3D, size: Vector3, what_it_says: String) -> WorkSpot:
	var w := WorkSpot.new()
	w.collision_layer = 8
	w.collision_mask = 0
	w.monitoring = false
	w.says = what_it_says
	var s := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	s.shape = box
	w.add_child(s)
	home.add_child(w)
	w.global_transform = where
	return w


func usable(who: Player) -> bool:
	return is_open and done < goes and who.carrying == null and (who.eyes_under or not wet)


func prompt(who: Player) -> String:
	var why := str(asks.call(who)) if asks.is_valid() else ""
	if why != "":
		return why
	if busy.has(who):
		return "%s     %d%%" % [says, floori((done + how_far) / goes * 100.0)]
	return says


func use(who: Player) -> void:
	if asks.is_valid() and str(asks.call(who)) != "":
		who.sounds.play("cant", -16.0)
		return
	if not busy.has(who):
		busy.append(who)
		_until_sound = 0.0


func _physics_process(delta: float) -> void:
	for i in range(busy.size() - 1, -1, -1):
		var who := busy[i]
		if not is_instance_valid(who) or not is_open or not who.controls.held(&"interact") or who.carrying or who.camera.global_position.distance_to(global_position) > reach:
			busy.remove_at(i)
	if busy.is_empty():
		how_far = maxf(how_far - delta * slips, 0.0)
		return
	how_far += delta / seconds * (1.0 if busy.size() == 1 else 1.7)
	_until_sound -= delta
	if _until_sound <= 0.0:
		_until_sound = randf_range(0.5, 0.8)
		WorldSounds.play_at(sound, global_position, -10.0, randf_range(0.85, 1.1))
	for who in busy:
		Feel.hold(who, pattern, 0.35 + 0.65 * how_far)
	if how_far < 1.0:
		return
	how_far = 0.0
	done += 1
	var who := busy[0]
	for one in busy:
		Feel.play(one, gives, 0.9)
		one.shake(0.10)
	gave.emit(who, done)
	if done >= goes:
		busy.clear()
		finished.emit(who)
