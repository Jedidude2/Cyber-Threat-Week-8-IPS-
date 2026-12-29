class_name Workbench
extends Bench
## Where finer things are made. Picking something from the list that needs a workbench puts what it takes on the bench, and
## then it is up to your hands: three or four blows, each when the hammer is up. A good beat makes it quicker, and nothing
## can go wrong. Fish and red hot bars are worked here too.

const BLOWS := 4.0 ## what one job takes. A blow counts 1, or more on the beat
const ON_BEAT := 1.5
const BEAT := Vector2(0.42, 0.85) ## seconds after the last blow when the next one is on the beat
const SOONEST := 0.24 ## nobody can swing faster than this
const SPARE := 3 ## hammer this many bars while they are red and you have made one more

var job: Dictionary = {} ## {"what": make cut hammer, "kind", "blows", "who"}
var lies := {} ## goods that were left here when the game was closed in the middle of a job
var hammered := 0 ## red bars worked since the last spare one

var _since := 9.0 # since the last blow
var _swing := 0.0 # 1 as the hammer comes down
var _idle := 0.0
var _good := 0
var _bar_age := 0.0
var _pop := 0.0
var _rest := 0.0 # one blow too many should not start something else

@onready var _work: Node3D = $Work
@onready var _bar: MeshInstance3D = $Work/Bar
@onready var _card: Sprite3D = $Card


func _ready() -> void:
	_bar.material_override = _bar.material_override.duplicate()
	_show()


# ---------------------------------------------------------------- starting something

## Puts the work on the bench. The list calls this for anything that has to be made here. False if the bench is taken.
func begin(who: Player, what: StringName) -> bool:
	if not job.is_empty():
		who.say("The bench is taken", 2.0)
		return false
	var short := who.pockets.short_of(Catalogue.RECIPES[what].cost)
	if not short.is_empty():
		who.say(Builder.short_words(short), 2.5)
		return false
	var bag := BagScreen.of(who)
	if bag:
		bag.close()
	_start(who, "make", what)
	who.say("Strike when the hammer is up. Press %s or %s" % [who.controls.button_name(&"interact"), who.controls.button_name(&"use_tool")], 4.0)
	return true


func _start(who: Player, what: String, makes := &"") -> void:
	job = {"what": what, "kind": makes, "blows": 0.0, "who": who.number}
	_since = 9.0
	_idle = 0.0
	_good = 0
	_take_hold(who)
	WorldSounds.play_at(&"item_put", _work.global_position, -14.0)
	_show()


func _take_hold(who: Player) -> void:
	var work := BenchWork.of(who)
	if work == null:
		return
	match String(job.what):
		"cut": work.begin(self, &"knife")
		"hammer": work.begin(self, &"hammer", &"tongs")
		_: work.begin(self, _tool_for(job.kind))


## The sound and the tool that suit what is being made: cloth is cut, everything else is hammered.
static func _tool_for(makes: StringName) -> StringName:
	return &"knife" if makes in [&"rubber", &"wetsuit", &"life_jacket", &"backpack", &"lift_bag", &"flippers", &"work_shirt", &"work_trousers", &"shorts"] else &"hammer"


# ---------------------------------------------------------------- hands on

func prompt_at(_part: StringName, who: Player) -> String:
	if not job.is_empty():
		var left := ceili(BLOWS - job.blows)
		match String(job.what):
			"cut": return "Cut   (%d to go)" % left
			"hammer": return "Hammer the bar while it is red   (%d to go)" % left
		return "Work on the %s   (%d to go)" % [String(Catalogue.RECIPES[job.kind].name).to_lower(), left]
	if not lies.is_empty():
		return "Take what lies here"
	var work := BenchWork.of(who)
	if work and work.has_bar():
		return "Hammer the bar out" if work.is_red() else "Put down the bar"
	if not who.pockets.fish.is_empty():
		var fish: Dictionary = who.pockets.fish.back()
		return "Cut up your %s   (%d pieces)" % [Grill._name_of(fish), Pockets.portions(fish.kilos)]
	return "Make something"


func use_at(_part: StringName, who: Player) -> void:
	if not job.is_empty():
		_take_hold(who)
		strike(who)
		return
	if _rest > 0.0:
		return
	if not lies.is_empty():
		lies = who.pockets.add_all(lies)
		who.sounds.play("item_move", -16.0)
		return
	var work := BenchWork.of(who)
	if work and work.has_bar():
		if not work.is_red():
			work.finish()
			who.sounds.play("item_put", -16.0)
			return
		_bar_age = work.bar
		work.bar = -1.0
		_start(who, "hammer", &"metal")
	elif not who.pockets.fish.is_empty():
		var fish: Dictionary = who.pockets.fish.back()
		if int(who.pockets.room().get(&"raw_fish", 0)) < Pockets.portions(fish.kilos):
			who.say("You have no room for %d pieces of fish" % Pockets.portions(fish.kilos), 3.0)
			return
		_start(who, "cut", &"raw_fish")
	else:
		BagScreen.open_bench(who, kind)


# ---------------------------------------------------------------- blows

func strike(who: Player) -> void:
	if job.is_empty() or _since < SOONEST:
		return
	var beat := _since >= BEAT.x and _since <= BEAT.y
	if job.blows == 0.0:
		_good = 0
	_good = _good + 1 if beat else 0
	job.blows += ON_BEAT if beat else 1.0
	_since = 0.0
	_swing = 1.0
	_idle = 0.0
	var where := _work.global_position + Vector3.UP * 0.05
	var how := 1.0 + 0.05 * minf(_good, 4.0)
	match String(job.what):
		"cut":
			WorldSounds.play_at(&"chop_board", where, -12.0, how)
		"hammer":
			WorldSounds.play_at(&"anvil", where, -9.0, how)
			Fire.sparks(self, where, Vector3.UP, 16 if beat else 9, 3.4)
		_:
			var soft := _tool_for(job.kind) == &"knife"
			WorldSounds.play_at(&"sew" if soft else &"anvil" if Catalogue.RECIPES[job.kind].cost.has(&"metal") else &"build", where, -11.0, how)
			if not soft:
				Bits.splinters(self, where, 0.35)
	who.controls.rumble(0.35 if beat else 0.2, 0.25, 0.09)
	who.shake(0.10 if beat else 0.05)
	if job.blows >= BLOWS - 0.01:
		_done(who)
	_show()


func _done(who: Player) -> void:
	var was := job
	job = {}
	_rest = 0.9
	var maker := who
	for p in people():
		if p.number == int(was.who):
			maker = p # a mate can help, and it is still yours
	match String(was.what):
		"cut":
			Grill.cut_up(maker)
			_pop_up(&"raw_fish")
		"hammer":
			var n := 1
			if BenchWork.glow_after(_bar_age) >= Furnace.TOUCH:
				hammered += 1
				if hammered >= SPARE:
					hammered = 0
					n = 2
					maker.say("Hammered out so well that there is a bar to spare", 4.0)
				else:
					maker.say("Beaten while it was red. %d of %d for a spare bar" % [hammered, SPARE], 3.0)
			else:
				maker.say("It went cold under the hammer", 2.5)
			maker.pockets.add_or_drop({&"metal": n})
			_pop_up(&"metal")
		_:
			maker.builder.make(was.kind, true)
			_pop_up(was.kind)
	WorldSounds.play_at(&"ready", _work.global_position, -14.0)
	for p in people():
		var work := BenchWork.of(p)
		if work and work.is_busy() and work.bench == self:
			work.finish()


func left_by(who: Player) -> void:
	if job.is_empty() or int(job.get("who", -1)) != who.number:
		return
	# Nothing is lost. What it takes was never paid, and what you brought goes back to you.
	var was := job
	job = {}
	if was.what == "hammer":
		who.pockets.add_or_drop({&"metal": 1})
	_show()


func _physics_process(delta: float) -> void:
	_since += delta
	_rest = maxf(_rest - delta, 0.0)
	_swing = move_toward(_swing, 0.0, delta * 4.0)
	_pop = maxf(_pop - delta, 0.0)
	if _pop > 0.0 or _card.visible:
		_card.visible = _pop > 0.0
		_card.position.y = 1.32 - 0.22 * _pop
		_card.modulate.a = clampf(_pop * 3.0, 0.0, 1.0)
	if job.is_empty():
		return
	_idle += delta
	if job.what == "hammer":
		_bar_age += delta
		(_bar.material_override as ShaderMaterial).set_shader_parameter(&"heat", BenchWork.glow_after(_bar_age))
	if _idle > 12.0: # they walked off
		for p in get_tree().get_nodes_in_group(&"players"):
			if (p as Player).number == int(job.who):
				var work := BenchWork.of(p)
				if work and work.bench == self:
					work.finish()
				else:
					left_by(p)
				return
		if job.what == "hammer": # they stopped playing
			lies[&"metal"] = int(lies.get(&"metal", 0)) + 1
		job = {}
		_show()


## The next blow is on the beat just now. The hammer in your hand shows it.
func on_beat() -> bool:
	return not job.is_empty() and _since >= BEAT.x and _since <= BEAT.y


# ---------------------------------------------------------------- hands and pictures

func hands_at(who: Player) -> Array[Transform3D]:
	var where := _work.global_position + Vector3.UP * 0.06
	var side := who.camera.global_basis.x
	var ahead := -who.camera.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var knife: bool = not job.is_empty() and (job.what == "cut" or _tool_for(job.kind) == &"knife")
	# up after a blow, highest when the next one is due, and down fast
	var lift := smoothstep(0.02, BEAT.x, _since) * (1.0 - _swing)
	var tilt := lerpf(-0.25, 1.05, lift) if not knife else lerpf(-0.45, 0.10, lift)
	var way := (ahead * cos(tilt) + Vector3.UP * sin(tilt)).normalized()
	var long_way := 0.27 if not knife else 0.16
	var grip := where - ahead * long_way * 0.95 + side * 0.05 + Vector3.UP * (0.04 + lift * (0.16 if not knife else 0.07))
	var right := reach_to(who, grip, way, Vector3.UP)
	if knife:
		right = right * Transform3D(Basis(Vector3.BACK, 0.0), Vector3.ZERO)
	var other := reach_to(who, where - side * 0.17 - ahead * 0.02, (side * 0.55 + ahead).normalized())
	if not job.is_empty() and job.what == "hammer":
		other = reach_to(who, where - side * 0.30 - ahead * 0.33 + Vector3.UP * 0.02, (side * 0.62 + ahead * 0.78).normalized())
	return [right, other]


func grips_at(_who: Player) -> Array[StringName]:
	return [&"hold", &"hold" if not job.is_empty() and job.what == "hammer" else &"open"]


func _pop_up(what: StringName) -> void:
	_card.texture = Catalogue.icon(what)
	_card.pixel_size = 0.34 / maxf(_card.texture.get_width(), 1.0)
	_pop = 1.1


## What lies on the bench: a few of the things it takes.
func _show() -> void:
	_bar.visible = not job.is_empty() and job.what == "hammer"
	var wants: Array[StringName] = []
	if not job.is_empty():
		match String(job.what):
			"cut": wants = [&"fish"]
			"make":
				for good: StringName in Catalogue.RECIPES[job.kind].cost:
					wants.append(good)
	var together := clampf(float(job.get("blows", 0.0)) / BLOWS, 0.0, 1.0)
	var i := 0
	for m: Node3D in $Work/Parts.get_children():
		m.visible = StringName(m.name.to_snake_case()) in wants
		if m.visible:
			var spread := (i - (wants.size() - 1) * 0.5) * 0.17
			m.position.x = spread * (1.0 - 0.72 * together)
			i += 1


# ---------------------------------------------------------------- keeping it

func contents() -> Dictionary:
	if not job.is_empty() and job.what == "hammer":
		return {&"metal": 1}
	return lies.duplicate()


func pack() -> Dictionary:
	return {"hammered": hammered, "lies": contents()}


func unpack(d: Dictionary) -> void:
	hammered = int(Saves.number(d, "hammered", 0.0, 0.0, SPARE - 1))
	lies = {}
	var bars := int(Saves.number(Saves.part(d, "lies"), "metal", 0.0, 0.0, SPARE))
	if bars > 0:
		lies[&"metal"] = bars
	job = {}
	_show()
