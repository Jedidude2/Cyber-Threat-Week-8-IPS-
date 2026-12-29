class_name FloorPiece
extends Node3D
## One square of a ship, or of a building on land. One thing can stand on it, or a small one in each corner, with a rug
## underneath, and an edge guard can hang on its open sides.

const BITES := 3 ## how many bites it takes to bring one down
const CHEWED: Array[Mesh] = [preload("res://assets/models/deck_bitten_1.obj"), preload("res://assets/models/deck_bitten_2.obj")]

@export var kind := &"floor"

var deck: Deck
var cell := Vector2i.ZERO
var bites := 0
var bitten_from := Vector2i.ZERO ## the side the last bite came from
var guarded := false
var storey := 0 ## 0 is the deck itself
var thing: Thing = null
var small: Array[Thing] = [null, null, null, null] ## one in each corner: front left, front right, back right, back left
var rug: Thing = null ## lies flat under the rest

var _guards: Array[Node3D] = []
var _shake := 0.0
var _clock := 0.0


func _ready() -> void:
	set_process(false)
	cell = Deck.cell_at(position)
	if has_node(^"Posts"): # only for the drawing. The posts of a building are shared, see frame.gd
		$Posts.free()
	_lay_boards()


func _lay_boards() -> void:
	var n := absi(cell.x * 7 + cell.y * 13 + storey * 5) + (1 if cell.x < 0 else 0)
	if kind == &"floor": # no two pieces quite alike
		($Boards as MeshInstance3D).mesh = load("res://assets/models/deck_%s.obj" % ["a", "b", "c", "a", "b"][n % 5])
		($Boards as Node3D).rotation.y = PI if n % 2 else 0.0
	elif kind == &"upper":
		($Boards as MeshInstance3D).mesh = load("res://assets/models/upper_%s.obj" % ["a", "b"][n % 2])
		($Boards as Node3D).rotation.y = PI if n % 3 else 0.0


## All that stands on it.
func things() -> Array[Thing]:
	var out: Array[Thing] = []
	for t: Thing in [rug, thing] + small:
		if t:
			out.append(t)
	return out


## Is there nothing here that would be in the way of something big? A rug may lie there.
func is_clear() -> bool:
	return thing == null and small.all(func(t: Thing) -> bool: return t == null)


## One of the things on it has gone.
func forget(what: Thing) -> void:
	if thing == what:
		thing = null
	if rug == what:
		rug = null
	for i in small.size():
		if small[i] == what:
			small[i] = null


## Called whenever the ship changes, because a side that was open may not be any more.
func refresh() -> void:
	for g in _guards:
		g.queue_free()
	_guards.clear()
	var open := deck.open_sides(cell)
	if guarded:
		for side in open:
			var g: Node3D = (load("res://scenes/pieces/guard.tscn") as PackedScene).instantiate()
			add_child(g)
			g.rotation.y = atan2(side.x, side.y)
			_guards.append(g)
	if kind == &"floor" and bites > 0:
		var boards := $Boards as MeshInstance3D
		boards.mesh = CHEWED[mini(bites, CHEWED.size()) - 1]
		if not open.is_empty():
			var side := bitten_from if open.has(bitten_from) else open[0]
			boards.rotation.y = atan2(side.x, side.y) # the chewed side faces the sea


func prompt(_who: Player) -> String:
	return ""


func use(_who: Player) -> void:
	pass


## It is about to go. Let go of anything it holds.
func leaving() -> void:
	pass


func bitten(side := Vector2i.ZERO) -> void:
	bites += 1
	bitten_from = side
	jolt(1.0)
	refresh()


## Makes a chewed piece good again.
func mend() -> void:
	bites = 0
	_lay_boards()
	jolt(0.4)


## Rattle it.
func jolt(strength: float) -> void:
	_shake = maxf(_shake, strength)
	set_process(true)


func _process(delta: float) -> void:
	_clock += delta
	_shake = move_toward(_shake, 0.0, delta * 2.2)
	var a := _shake * _shake
	rotation = Vector3(sin(_clock * 47.0) * 0.05, 0.0, sin(_clock * 39.0 + 1.0) * 0.05) * a
	var up := sin(_clock * 53.0) * 0.035 * a
	position.y = storey * Deck.STOREY + up
	for t in things():
		t.position.y = t.high + up
	if _shake <= 0.0:
		set_process(false)


func pack() -> Dictionary:
	return {}


func unpack(_d: Dictionary) -> void:
	pass
