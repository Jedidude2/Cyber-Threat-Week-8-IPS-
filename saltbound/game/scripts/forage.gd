class_name Forage
extends Area3D
## Something the island gives, a little at a time: a loose stone, a fallen stick, or a flax bush. Bend down for it with the
## same button as everything else. Stones and sticks are washed up again one by one over the next day or two. Flax grows back
## in stages, and an axe gets twice as much twine out of it as your hands do.

const GIVES := {&"stone": &"stone", &"stick": &"timber", &"flax": &"twine"}
const NAMES := {&"stone": "stone", &"stick": "stick", &"flax": "flax"}
const POPS := {&"stone": &"stone_pick", &"stick": &"stow", &"flax": &"pick_plant"}
const BACK_IN := Vector2(20.0, 46.0) ## hours, at the least and at the most
const STAGES: Array[float] = [16.0, 30.0, 44.0] ## hours until flax is half grown, nearly grown, and whole again
const BY_HAND: Array[int] = [0, 0, 1, 2] ## twine, for how far it has grown
const BY_AXE: Array[int] = [0, 1, 3, 4]
const CLOSE := 9.0 ## metres. Nothing comes back while somebody is this near

@export var kind := &"stone"

var away := 0.0 ## hours until it is back
var grown := 3 ## for flax: 0 is cut, 3 is whole
var cut_for := 0.0 ## hours since it was cut
var buried := false ## the floor of a house lies over it

@onready var whole: Node3D = $Whole
@onready var stub: Node3D = get_node_or_null(^"Cut")

var _size := 1.0


func _ready() -> void:
	add_to_group(&"forage")
	_size = whole.scale.x
	if kind == &"flax":
		add_to_group(&"choppable")


func here() -> bool:
	return not buried and away <= 0.0 and (kind != &"flax" or grown >= 2)


func prompt(_who: Player) -> String:
	if kind == &"flax":
		return "Pull some twine from the flax"
	return "Pick up the %s" % NAMES[kind]


func usable(_who: Player) -> bool:
	return here()


func use(who: Player) -> void:
	_give(who, BY_HAND[grown] if kind == &"flax" else 1)


func _give(who: Player, amount: int) -> void:
	var goods: StringName = GIVES[kind]
	if int(who.pockets.room().get(goods, 0)) < 1:
		who.pockets.no_room.emit(goods)
		return
	var look := whole.duplicate(0) as Node3D # what you see fly to your hand
	get_parent().add_child(look)
	look.global_transform = whole.global_transform
	if kind == &"flax":
		look.scale *= 0.45
		grown = 0
		cut_for = 0.0
	else:
		away = randf_range(BACK_IN.x, BACK_IN.y)
	_show()
	Handful.fetch(who, look, goods, amount, POPS[kind], look.queue_free)


func grow(by: float) -> void:
	if kind == &"flax":
		if grown < 3:
			cut_for += by
			var now := 3
			for i in 3:
				if cut_for < STAGES[i]:
					now = i
					break
			if now != grown and not _watched():
				grown = now
				_show()
	elif away > 0.0:
		away = maxf(away - by, 0.01)
		if away <= 0.01 and not _watched():
			away = 0.0
			_show()


## A house stands on it. It is there again once that floor is taken away.
func bury(yes: bool) -> void:
	if yes != buried:
		buried = yes
		_show()


func _watched() -> bool:
	return get_tree().get_nodes_in_group(&"players").any(func(p: Player) -> bool: return p.global_position.distance_to(global_position) < CLOSE)


func _show() -> void:
	whole.visible = not buried and away <= 0.0 and grown > 0
	whole.scale = Vector3.ONE * _size * [0.3, 0.45, 0.76, 1.0][grown]
	if stub:
		stub.visible = not buried and grown < 2
	collision_layer = 8 if here() else 0


# ---------------------------------------------------------------- the axe, for flax

func axe_finds(from: Vector3, look: Vector3, reach: float, spare := 0.0) -> Dictionary:
	if buried or grown < 1 or global_position.distance_squared_to(from) > 16.0:
		return {}
	var to := global_position + Vector3.UP * 0.42 - from
	var far := to.dot(look)
	if far < 0.0 or far > reach or (to - look * far).length() > 0.42 + spare:
		return {}
	return {"far": far, "at": from + look * far, "out": -look, "side": -look, "along": 0.0}


func chop(who: Player, hit: Dictionary, _hard := 1.0) -> Dictionary:
	WorldSounds.play_at(&"cut_plant", hit.at, -10.0)
	Trees.of(self).litter.leaves(global_position + Vector3.UP * 0.5, 9, 0.4, Vector3.UP * 1.5)
	_give(who, BY_AXE[grown])
	return {"before": 0.0, "through": 0.0, "soft": true, "clean": true}


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	if kind == &"flax":
		return {} if grown == 3 else {"cut": snappedf(cut_for, 0.1)}
	return {} if away <= 0.0 else {"away": snappedf(away, 0.1)}


func unpack(d: Dictionary) -> void:
	away = Saves.number(d, "away", 0.0, 0.0, BACK_IN.y)
	grown = 3
	if d.has("cut"):
		cut_for = Saves.number(d, "cut", 0.0, 0.0, STAGES[2])
		for i in 3:
			if cut_for < STAGES[i]:
				grown = i
				break
	_show()
