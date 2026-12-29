class_name LiveWell
extends Thing
## An open box of sea water on the deck. One big fish or three small ones live in it for as long as you like, until you get home.
## put_fish() and take_fish() work the same way as on the tub.

const SMALL := 3 ## small ones that fit
const INSIDE := AABB(Vector3(-0.66, 0.05, -0.68), Vector3(1.32, 0.40, 0.87)) ## the water, measured from the middle of the floor piece
const LONGEST := 1.24 ## metres. A longer one lies bent, and is drawn a little smaller

var fish: Array[Dictionary] = [] ## each {"kind", "kilos", "by"}

var _swimmers: Array[LiveFish] = []
var _stir := 0.0
var _slap := 4.0
var _hum: AudioStreamPlayer3D

@onready var water: MeshInstance3D = $Water


func _ready() -> void:
	water.material_override = water.material_override.duplicate()
	_hum = WorldSounds.loop(&"tank", self, -21.0, 2.0, 12.0)
	_show()


func pack() -> Dictionary:
	return {"fish": fish.duplicate(true)}


func unpack(d: Dictionary) -> void:
	fish.clear()
	for one: Variant in Saves.list(d, "fish"):
		var f := BigFish.read(one) if one is Dictionary else {}
		if has_room_for(f):
			fish.append(f)
	_show()


## A well that is taken apart, or bitten away from under it, leaves its fish on the deck.
func _exit_tree() -> void:
	if not is_queued_for_deletion() or fish.is_empty() or Loose.of(self) == null:
		return
	for one in fish:
		var at := Transform3D(Basis(Vector3.UP, randf() * TAU), global_position + Vector3(randf_range(-0.3, 0.3), 0.7, randf_range(-0.3, 0.3)))
		Loose.of(self).drop.call_deferred(&"big_fish", at, Vector3.UP * 1.5, {"fish": one})
	fish.clear()


# ---------------------------------------------------------------- the fish in it

func has_room_for(one: Dictionary) -> bool:
	if one.is_empty() or fish.any(func(f: Dictionary) -> bool: return not BigFish.is_small(f.kind)):
		return false
	return fish.size() < SMALL if BigFish.is_small(one.kind) else fish.is_empty()


## Puts a living fish in. False if there is no room.
func put_fish(one: Dictionary) -> bool:
	if not has_room_for(one):
		return false
	fish.append(one)
	_stir = 1.0
	_show()
	return true


## Takes one out, the last if you don't say which. Nothing if there is none.
func take_fish(which := -1) -> Dictionary:
	if fish.is_empty() or which >= fish.size():
		return {}
	var one: Dictionary = fish.pop_at(which)
	_stir = 1.0
	_show()
	return one


func _show() -> void:
	if not is_node_ready():
		return
	for f in _swimmers:
		f.queue_free()
	_swimmers.clear()
	for one in fish:
		var f := LiveFish.make(one.kind, one.kilos)
		_swimmers.append(f)
		add_child(f)
		if BigFish.is_small(one.kind):
			f.live_in(INSIDE.grow(-0.03))
		else:
			var small := minf(LONGEST / f.metres, 1.0)
			f.weigh(one.kilos * small * small * small)
			f.position = INSIDE.get_center() + Vector3(0.0, 0.02, 0.0)
			f.live_in(AABB(INSIDE.get_center() - Vector3(0.68, 0.10, 0.08), Vector3(1.36, 0.22, 0.16)))
			f.hang(PI * 0.5) # it has hardly room to turn


## The one this person is looking at.
func _looked_at(who: Player) -> int:
	var best := -1
	var most := -2.0
	for i in _swimmers.size():
		var near := (_swimmers[i].global_position - who.camera.global_position).normalized().dot(-who.camera.global_basis.z)
		if near > most:
			most = near
			best = i
	return best


# ---------------------------------------------------------------- using it

func prompt(who: Player) -> String:
	var thing := who.carrying
	if thing is BigFish and not (thing as BigFish).fish.is_empty():
		return "Put the %s in the live well" % (thing as BigFish).title if has_room_for((thing as BigFish).fish) else "No room for it in there"
	if thing is FishBucket:
		var tub := thing as FishBucket
		if not tub.fish.is_empty():
			return "Tip the %s in" % BigFish.name_of(tub.fish) if has_room_for(tub.fish) else "No room for it in there"
		var which := _looked_at(who)
		if which >= 0 and BigFish.is_small(fish[which].kind) and tub.full:
			return "Scoop up the %s" % BigFish.name_of(fish[which])
		return ""
	if thing:
		return ""
	if fish.is_empty():
		return "Live well. Put a living fish in and it stays alive"
	return "Take out the %s   (%s)" % [BigFish.name_of(fish[_looked_at(who)]), Species.in_words(fish[_looked_at(who)].kilos)]


func use(who: Player) -> void:
	var thing := who.carrying
	if thing is BigFish and has_room_for((thing as BigFish).fish):
		_splash(who, put_fish((thing as BigFish).take_fish()))
	elif thing is FishBucket:
		var tub := thing as FishBucket
		if has_room_for(tub.fish):
			_splash(who, put_fish(tub.take_fish()))
		elif tub.fish.is_empty() and tub.full and not fish.is_empty() and BigFish.is_small(fish[_looked_at(who)].kind):
			_splash(who, tub.put_fish(take_fish(_looked_at(who))))
	elif thing == null and not fish.is_empty():
		BigFish.hand_to(who, take_fish(_looked_at(who)))
		_splash(who, true)


func _splash(who: Player, worked: bool) -> void:
	if worked:
		var at := global_transform * Vector3(0.0, 0.5, INSIDE.get_center().z)
		Bits.splash(self, at, 0.6)
		WorldSounds.play_at(&"fish_splash", at, -6.0, 1.1)
		who.controls.rumble(0.2, 0.25, 0.1)


func _process(delta: float) -> void:
	_stir = maxf(lerpf(_stir, 0.12, 1.0 - exp(-0.9 * delta)), 0.12)
	(water.material_override as ShaderMaterial).set_shader_parameter(&"stir", _stir)
	_slap -= delta
	if _slap <= 0.0: # a big one lets you know it is there
		_slap = randf_range(6.0, 15.0)
		if not fish.is_empty() and not BigFish.is_small(fish[0].kind):
			_stir = 0.8
			_swimmers[0]._bend = randf_range(-0.7, 0.7)
			var at := global_transform * Vector3(randf_range(-0.4, 0.4), 0.5, INSIDE.get_center().z)
			Bits.splash(self, at, 0.3)
			WorldSounds.play_at(&"fish_splash", at, -18.0, 1.2)
