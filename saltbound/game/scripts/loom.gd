class_name Loom
extends Bench
## Weaves twine into cloth, or twists it into rope. Every press sends the shuttle across. Send it back just as it lands and
## it goes faster and faster. Two people can throw it to each other.

const MAKES: Dictionary[StringName, Dictionary] = {
	&"cloth": {"cost": {&"twine": 3}, "gives": 1, "rows": 10},
	&"rope": {"cost": {&"twine": 5}, "gives": 2, "rows": 6}, # by hand 3 twine make 1
}
const WIDE := 0.30 ## how far the shuttle goes from the middle
const SLOW := 0.62 ## seconds across, to begin with
const FAST := 0.24 ## and at a good beat
const ON_TIME := 0.24 ## press this soon after it lands and you are on the beat
const EARLY := 0.14 ## or this soon before

var making := &"" ## what is on it now, or nothing
var rows := 0 ## woven so far
var beat := 0.0 ## 0 to 1, how well it goes

var _side := -1.0 # where the shuttle lies: -1 left, 1 right
var _flying := -1.0 # 0 to 1 on its way, or -1
var _since := 9.0 # since it landed
var _again := false # somebody pressed just before it landed
var _knock := 0.0 # the comb comes down
var _last: Player = null
var _shown := 0.0

@onready var _shuttle: Node3D = $Shuttle
@onready var _beater: Node3D = $Beater
@onready var _cloth: Node3D = $Cloth
@onready var _rope: Node3D = $Rope


func _ready() -> void:
	_show(1.0)


func _options(who: Player) -> Array[StringName]:
	var out: Array[StringName] = [] # &"sew" is the list of clothes that are made here
	for kind in MAKES:
		if who.pockets.can_pay(MAKES[kind].cost):
			out.append(kind)
	if who.pockets.have(&"cloth") > 0:
		out.append(&"sew")
	return out


func prompt_at(part: StringName, who: Player) -> String:
	if making != &"":
		if _flying < 0.0 and rows == 0 and _since > 3.0:
			return "Throw the shuttle"
		return "%s   %d of %d%s" % ["Weave" if making == &"cloth" else "Twist", rows, MAKES[making].rows, "   on the beat" if beat > 0.45 else ""]
	var options := _options(who)
	var kind := choice(part, who, options)
	if kind == &"":
		return "Weaving takes 3 twine"
	if kind == &"sew":
		return "Sew something from cloth%s" % _or_weave(who, options)
	return "%s   (%d twine)%s" % ["Weave cloth" if kind == &"cloth" else "Twist 2 rope", MAKES[kind].cost[&"twine"], _or_weave(who, options, kind)]


func _or_weave(who: Player, options: Array[StringName], now := &"sew") -> String:
	return or_else(now, who, options).replace("for sew", "to sew")


func use_at(part: StringName, who: Player) -> void:
	if making == &"":
		var kind := choice(part, who, _options(who))
		if kind == &"sew":
			if _since > 0.9: # one press too many at the end of a cloth should not open the list
				BagScreen.open_bench(who, &"loom")
			return
		if kind == &"" or not who.pockets.pay(MAKES[kind].cost):
			who.sounds.play("cant", -20.0)
			return
		making = kind
		rows = 0
		beat = 0.0
		_since = 9.0
		who.sounds.play("item_put", -18.0)
	strike(who)


func strike(who: Player) -> void:
	if making == &"":
		return
	_last = who
	var work := BenchWork.of(who)
	if work and work.bench != self and not work.has_bar():
		work.begin(self)
	keep_hands(who, 2.5)
	if _flying >= 0.0:
		_again = (1.0 - _flying) * _time() < EARLY
		if not _again:
			beat = maxf(beat - 0.12, 0.0) # too soon
		return
	beat = minf(beat + 0.22, 1.0) if _since <= ON_TIME else maxf(beat - 0.30, 0.0)
	_throw()


func _throw() -> void:
	_flying = 0.0
	_again = false
	WorldSounds.play_at(&"loom", _shuttle.global_position, -14.0 + 3.0 * beat, 0.92 + 0.22 * beat)
	if _last and is_instance_valid(_last):
		_last.controls.rumble(0.05 + 0.10 * beat, 0.10, 0.05)


## Seconds from one side to the other.
func _time() -> float:
	return lerpf(SLOW, FAST, beat)


func _physics_process(delta: float) -> void:
	_since += delta
	let_go(delta)
	_knock = move_toward(_knock, 0.0, delta * 5.0)
	if _flying >= 0.0:
		_flying += delta / _time()
		if _flying >= 1.0:
			_land()
	elif _since > 1.2:
		beat = move_toward(beat, 0.0, delta * 0.5)
	_show(delta)


func _land() -> void:
	_flying = -1.0
	_side = -_side
	_since = 0.0
	_knock = 1.0
	rows += 1
	if rows >= MAKES[making].rows:
		_done()
	elif _again:
		beat = minf(beat + 0.22, 1.0)
		_throw()


func _done() -> void:
	_again = false
	var gives: int = MAKES[making].gives
	var here := _last != null and is_instance_valid(_last)
	if not here or int(_last.pockets.room().get(making, 0)) < gives:
		if here:
			_last.say("You have no room for it", 2.5)
		rows = MAKES[making].rows - 1 # it stays on the loom, one throw short
		return
	hand_over(_last, making, gives)
	making = &""
	rows = 0
	WorldSounds.play_at(&"ready", global_position + Vector3.UP, -14.0)


func _show(delta: float) -> void:
	var x := WIDE * (_side if _flying < 0.0 else lerpf(_side, -_side, smoothstep(0.0, 1.0, _flying)))
	var share := rows / float(MAKES[making].rows) if making != &"" else 0.0
	_shown = lerpf(_shown, share, 1.0 - exp(-14.0 * delta)) if share >= _shown else share
	var height := 0.52 * _shown if making != &"rope" else 0.0
	_cloth.visible = height > 0.005
	_cloth.scale.y = maxf(height, 0.001)
	_shuttle.position = Vector3(x, 0.47 + height + 0.03 * (1.0 - absf(x) / WIDE), -0.445)
	_shuttle.rotation.z = 0.0 if _flying < 0.0 else 0.10 * _side
	_beater.position.y = 0.47 + height + lerpf(0.22, 0.035, _knock)
	_rope.visible = making == &"rope" and _shown > 0.02
	_rope.scale.x = maxf(_shown, 0.001)
	_rope.rotation.x += delta * 14.0 * float(_flying >= 0.0)


func hands_at(who: Player) -> Array[Transform3D]:
	var y := _shuttle.position.y - 0.02
	var out: Array[Transform3D] = []
	var ahead := -global_basis.z
	for s: float in [1.0, -1.0]:
		var push := 0.0
		if _flying >= 0.0:
			push = maxf(0.0, 1.0 - _flying * 2.5) if signf(_side) == s else maxf(0.0, _flying * 2.0 - 1.0)
		var at := Vector3((WIDE + 0.115 - 0.06 * push) * s, y, -0.40)
		out.append(reach_to(who, global_transform * at, (ahead + global_basis.x * -s * 0.75).normalized()))
	return out


func grips_at(_who: Player) -> Array[StringName]:
	return [&"open", &"open"]


func contents() -> Dictionary:
	return {} if making == &"" else (MAKES[making].cost as Dictionary).duplicate()


func pack() -> Dictionary:
	return {"making": String(making), "rows": rows}


func unpack(d: Dictionary) -> void:
	making = StringName(Saves.word(d, "making"))
	if not MAKES.has(making):
		making = &""
	rows = int(Saves.number(d, "rows", 0.0, 0.0, MAKES[making].rows - 1)) if making != &"" else 0
	_show(1.0)
