class_name TowLine
extends Node3D
## A line from the bow of a boat to your raft. Take the end off the boat, carry it across, make it fast on your raft, and the boat comes
## along behind. It hangs slack, comes tight with a jerk, and pulls both of them round by the place where it is fast.
##
## It is a child of the boat and sits where the line leaves it. Ask it  fast  and  pull , and it says made_fast and let_go.

signal made_fast(who: Player)
signal let_go(who: Player)
signal jerked(hard: float) ## it came tight. 1 is a hard jerk

const LONG := 11.0 ## metres
const STIFF := 1000.0 ## newtons for each metre it stretches
const STOPS := 750.0 ## and for each metre a second that the two of them move apart while it is tight
const MOST := 5200.0
const HANGS := 110.0 ## what its own weight pulls just before it comes tight
const SLIPS := 4.0 ## metres beyond its length, and it is out of your hands

var boat: AdriftBoat
var raft: Ship
var end: LineEnd = null
var fast := false
var fast_at := Transform3D.IDENTITY ## where on the raft
var pull := 0.0 ## newtons, just now
var may := Callable() ## asks whether this person may take it. It gives back why not, or nothing

var _was_tight := false
var _lying := 0.0 # seconds that the end has been nobody's
var _until_creak := 0.0
var _until_look := 0.0

@onready var coil: Node3D = $Coil
@onready var coil_spot: Area3D = $CoilSpot
@onready var peg: Node3D = $Fast
@onready var fast_spot: Area3D = $FastSpot
@onready var rope: RopeLine = $Rope


func _ready() -> void:
	process_physics_priority = -110 # before the boats move
	process_priority = 14 # after what people carry
	boat = get_parent() as AdriftBoat
	raft = Drift.of(self).ship
	rope.top_level = true
	peg.top_level = true
	peg.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fast_spot.top_level = true
	_show()


func _exit_tree() -> void:
	_drop_end()


# ---------------------------------------------------------------- hands on

func prompt_for(part: StringName, who: Player) -> String:
	if part == &"fast":
		return "Let the line go" if fast else ""
	if fast or end or who.carrying or boat.going_down:
		return ""
	var no: String = may.call(who) if may.is_valid() else ""
	return no if no != "" else "Take the end of the line"


func use_part(part: StringName, who: Player) -> void:
	if part == &"fast":
		if fast:
			slip(who)
		return
	if fast or end or who.carrying or boat.going_down:
		return
	if may.is_valid() and may.call(who) != "":
		who.sounds.play("cant", -20.0)
		return
	end = (load("res://scenes/jobs/line_end.tscn") as PackedScene).instantiate()
	end.line = self
	Jobs.of(self).add_child(end)
	end.global_transform = global_transform
	who.take_up(end)
	if who.carrying != end: # they can't just now
		_drop_end()
		return
	_lying = 0.0
	WorldSounds.play_at(&"rope_tie" if WorldSounds.versions(&"rope_tie") > 0 else &"tug", global_position, -14.0)
	_show()


## Are they on the raft, with room for a peg?
func can_make_fast(who: Player) -> bool:
	return who.ship == raft and not fast and who.global_position.distance_to(global_position) < LONG + 1.0


func make_fast(who: Player) -> void:
	if not can_make_fast(who):
		return
	if who.carrying == end:
		who.hand_over()
	_drop_end()
	tie_to(_edge_near(raft.to_local(who.global_position)))
	WorldSounds.play_at(&"rope_tie" if WorldSounds.versions(&"rope_tie") > 0 else &"tug", raft.global_transform * fast_at.origin, -10.0)
	Feel.play(who, &"latch", 0.8)
	made_fast.emit(who)


## Makes it fast at a place on the raft, without anybody's hands.
func tie_to(at: Transform3D) -> void:
	_drop_end()
	fast = true
	fast_at = at
	_was_tight = false
	pull = 0.0
	boat.set_free()
	_show()


## Off the raft, and back on its coil.
func slip(who: Player = null) -> void:
	if not fast:
		return
	fast = false
	pull = 0.0
	WorldSounds.play_at(&"rope_slip" if WorldSounds.versions(&"rope_slip") > 0 else &"line_run", raft.global_transform * fast_at.origin, -12.0)
	_show()
	let_go.emit(who)


func _drop_end() -> void:
	if is_instance_valid(end):
		if is_instance_valid(end.holder) and end.holder.carrying == end:
			end.holder.hand_over()
		end.queue_free()
	end = null


## The nearest place on the edge of the raft to this point on it.
func _edge_near(p: Vector3) -> Transform3D:
	var best := Transform3D.IDENTITY
	var least := INF
	for cell in raft.deck.floors:
		if not raft.deck.is_solid(cell):
			continue
		for side in raft.deck.open_sides(cell):
			var out := Vector2(side)
			var along := Vector2(-out.y, out.x)
			var mid := (Vector2(cell) + Vector2(0.5, 0.5)) * Deck.CELL + out * (Deck.CELL * 0.5 - 0.10)
			var q := mid + along * clampf((Vector2(p.x, p.z) - mid).dot(along), -0.55, 0.55)
			var far := q.distance_to(Vector2(p.x, p.z))
			if far < least:
				least = far
				best = Transform3D(Basis(Vector3.UP, atan2(-along.y, along.x)), Vector3(q.x, 0.0, q.y))
	return best


# ---------------------------------------------------------------- the pull

func _physics_process(delta: float) -> void:
	pull = 0.0
	if boat.gone:
		return
	if fast:
		_until_look -= delta
		if _until_look <= 0.0: # the shark may have had that piece
			_until_look = 1.0
			if not raft.deck.covers(fast_at.origin, 0.05):
				fast_at = _edge_near(fast_at.origin)
		fast_spot.global_transform = raft.global_transform * fast_at
		_tow(delta)
	elif is_instance_valid(end):
		_mind_the_end(delta)
	elif end:
		end = null
		_show()


func _tow(delta: float) -> void:
	var a := global_position
	var b := raft.global_transform * fast_at.origin
	var way := Vector2(b.x - a.x, b.z - a.z)
	var far := way.length()
	if far < 0.05:
		return
	way /= far
	var its := raft.travel_at(b) - boat.travel_at(a)
	var apart := Vector2(its.x, its.z).dot(way)
	var over := far - LONG
	pull = HANGS * smoothstep(LONG * 0.6, LONG, far)
	if over > 0.0:
		pull += STIFF * over + STOPS * maxf(apart, 0.0)
		if not _was_tight and apart > 0.3:
			_jerk(clampf(apart / 1.8, 0.1, 1.0), b)
	pull = clampf(pull, 0.0, MOST)
	_was_tight = over > 0.0 or (_was_tight and over > -0.35)
	var force := Vector3(way.x, 0.0, way.y) * pull
	boat.push(Vector3(a.x, minf(a.y, boat._water + 0.3), a.z), force)
	raft.push(b, -force)
	_until_creak -= delta
	if pull > 700.0 and _until_creak <= 0.0:
		_until_creak = randf_range(1.6, 3.6)
		WorldSounds.play_at(&"creak", b, lerpf(-26.0, -14.0, clampf(pull / 2500.0, 0.0, 1.0)), 1.3)


func _jerk(hard: float, at: Vector3) -> void:
	WorldSounds.play_at(&"tug", at, lerpf(-20.0, -7.0, hard), 0.7)
	raft.thump(at, hard * 7.0)
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if who.ship == raft or who.ship == boat:
			Feel.play(who, &"bump", 0.35 + 0.65 * hard)
			who.shake(0.12 + 0.30 * hard)
	jerked.emit(hard)


## Somebody has the end, or it is adrift. It only goes as far as the line is long.
func _mind_the_end(delta: float) -> void:
	var a := global_position
	var b := end.global_position
	var far := Vector2(b.x - a.x, b.z - a.z).length()
	var over := far - LONG
	var who := end.holder if end.state == Carried.State.HELD else null
	if who and is_instance_valid(who):
		_lying = 0.0
		if over > 0.0:
			var back := Vector3(a.x - b.x, 0.0, a.z - b.z).normalized()
			boat.push(a, -back * minf(over * 260.0, 420.0)) # you can haul it a little closer like this
			if who.ship == null:
				who.velocity += back * (maxf(-who.velocity.dot(back), 0.0) * minf(over, 1.0) + over * 3.0 * delta)
			Feel.hold(who, &"strain", minf(over / SLIPS, 1.0) * 0.6)
			who.hint("The line is not long enough. Bring the raft closer")
			if over > SLIPS:
				who.say("The line slipped out of your hands", 3.0)
				_drop_end()
				_show()
		return
	_lying += delta
	if over > 0.0:
		end.be_pulled(a, over)
	if _lying > 40.0 or over > 12.0: # nobody wants it. It is back on its coil
		_drop_end()
		_show()


# ---------------------------------------------------------------- what you see

func _show() -> void:
	var out := fast or is_instance_valid(end)
	coil.visible = not out
	coil_spot.collision_layer = 0 if out else 8
	peg.visible = fast
	fast_spot.collision_layer = 8 if fast else 0
	rope.visible = out


func _process(_delta: float) -> void:
	if not rope.visible:
		return
	var from := boat.get_global_transform_interpolated() * position
	var to := from
	if fast:
		peg.global_transform = raft.get_global_transform_interpolated() * fast_at
		to = peg.global_transform * Vector3(0, 0.08, 0)
	elif is_instance_valid(end):
		to = end.global_position if end.state == Carried.State.HELD else end.get_global_transform_interpolated().origin
	var far := from.distance_to(to)
	var slack := maxf(LONG - far, 0.0)
	var sag := sqrt(3.0 * far * slack / 8.0) + 0.05 * far * (1.0 - clampf(pull / 900.0, 0.0, 1.0)) * float(far > LONG * 0.8)
	if not fast:
		sag = minf(sag, 0.25 + far * 0.12) # it is paid out as you go
	rope.draw(from, to, minf(sag, 2.6))


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	if not fast:
		return {}
	var p := fast_at.origin
	return {"fast": [snappedf(p.x, 0.01), snappedf(p.z, 0.01)]}


## If somebody had the end in their hands, it is back on its coil.
func unpack(d: Dictionary) -> void:
	var at := Saves.list(d, "fast")
	if at.size() == 2 and (at[0] is float or at[0] is int) and (at[1] is float or at[1] is int):
		tie_to(_edge_near(Vector3(clampf(at[0], -40, 40), 0.0, clampf(at[1], -40, 40))))
