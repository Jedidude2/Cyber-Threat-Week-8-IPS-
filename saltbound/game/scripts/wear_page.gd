class_name WearPage
extends BagPage
## What you have on, on your own body, with a slot for every part of you. Pick a slot to see what you own that goes there.

const LEFT: Array[StringName] = [&"head", &"body", &"legs", &"feet"]
const RIGHT: Array[StringName] = [&"face", &"light", &"back", &"hands"]
const NAMES: Dictionary[StringName, String] = {&"head": "Head", &"face": "Face", &"body": "Body", &"legs": "Legs", &"feet": "Feet", &"hands": "Hands", &"back": "Back", &"light": "Light"}
const BARE: Dictionary[StringName, String] = {&"head": "Nothing on your head", &"face": "Nothing on your face", &"body": "Bare chest", &"legs": "Bare legs", &"feet": "Bare feet", &"hands": "Bare hands", &"back": "Nothing on your back", &"light": "No light"}

var slot := &"head" ## the part of you that the row of choices is for

@onready var left: SlotGrid = $Left
@onready var right: SlotGrid = $Right
@onready var choices: SlotGrid = $Choices
@onready var bars: BagCard = $Bars ## only on a low screen. Otherwise they are on the card
@onready var body: BodyView = $Body


func _ready() -> void:
	card = $Card
	grids = [left, right, choices]
	left.columns = 1
	right.columns = 1


func enter() -> void:
	body.who = player
	super()


func lay_out(space: Vector2, low: bool) -> void:
	var tall := 362.0 if low else 520.0
	left.side = 84.0 if low else 92.0
	left.gap = floorf((tall - left.side * 4.0) / 3.0)
	left.position = Vector2(0, 2)
	right.side = left.side
	right.gap = left.gap
	body.position = Vector2(left.side + 8.0, 0)
	body.size = Vector2(160.0 if low else 196.0, tall + 4.0)
	right.position = Vector2(body.position.x + body.size.x + 8.0, 2)
	var next := right.position.x + right.side + 14.0
	bars.visible = low
	if low:
		card.position = Vector2(next, -8)
		card.size = Vector2(424, 384)
		choices.position = Vector2(next + 446.0, 34)
		bars.position = Vector2(next + 436.0, 142)
		bars.size = Vector2(space.x - bars.position.x + 6.0, 234)
	else:
		card.position = Vector2(next, -6)
		card.size = Vector2(space.x - next + 6.0, 534)
		choices.position = Vector2(0, 566)
	choices.fit(6 if low else 8, Vector2(space.x - choices.position.x, 84), 84.0, 6 if low else 8)
	queue_redraw()


func _draw() -> void:
	caption("For your %s" % NAMES[slot].to_lower(), choices)


func refresh() -> void:
	var o := player.outfit
	for g: SlotGrid in [left, right]:
		var out: Array[Dictionary] = []
		for part in (LEFT if g == left else RIGHT):
			var kind: StringName = o.worn.get(part, &"")
			out.append({"kind": kind, "dot": kind == &"" and not o.choices(part).is_empty()} if kind != &"" else {"hint": NAMES[part], "dot": not o.choices(part).is_empty()})
		g.cells = out
	if on == left or on == right:
		slot = (LEFT if on == left else RIGHT)[on.at]
	var some: Array[Dictionary] = []
	for kind in o.choices(slot):
		some.append({"kind": kind, "mark": o.wears(kind)})
	if some.is_empty():
		some.append({"hint": "None"})
	choices.cells = some
	card.about = _tell()
	if bars.visible:
		bars.about = {"bars": _bars(_after())}
	body.dress(o.worn)
	queue_redraw()


func words() -> String:
	return "A gold dot means you own something that goes there" if (left.cells + right.cells).any(func(c: Dictionary) -> bool: return c.get("dot", false)) else "[%s]  close" % player.controls.button_name(&"bag")


## The piece you are on, or nothing.
func _kind() -> StringName:
	return here().get("kind", &"")


## What you would have on after a press.
func _after() -> Dictionary[StringName, StringName]:
	var then := player.outfit.worn.duplicate()
	if on == choices and _kind() != &"" and not player.outfit.wears(_kind()):
		then[slot] = _kind()
	return then


func _tell() -> Dictionary:
	var kind := _kind()
	var o := player.outfit
	var out := {"small": 26}
	if not bars.visible:
		out.bars = _bars(_after())
	if kind == &"":
		out.title = BARE[slot]
		if o.choices(slot).is_empty():
			out.says = "Nothing you own goes here. " + ("Palm leaf and twine make a hat." if slot == &"head" else "A loom and a workbench make clothes.")
		else:
			out.says = "You own something that goes here."
			out.acts = [[&"main", screen.button(&"main"), "Pick one"]]
		return out
	var mine: bool = player.pockets.goods.get(kind, 0) > 0
	out.kind = kind
	out.title = Catalogue.GOODS[kind]
	out.note = "You have it on" if o.wears(kind) else ("In your bag" if mine else "In a locker aboard")
	out.says = About.says(kind)
	out.acts = [[&"main", screen.button(&"main"), "Take it off" if o.wears(kind) else "Put it on"]]
	return out


## Five short bars: [what, how good it is now, how good it would be, where nothing at all would be]. All from 0 to 1.
func _bars(then: Dictionary[StringName, StringName]) -> Array:
	var now := player.outfit.worn
	return [
		["Against bites", _bites(now), _bites(then), 0.0], ["Against stings", _stings(now), _stings(then), 0.0], ["Against knocks", _knocks(now), _knocks(then), 0.0],
		["In the water", _water(now), _water(then), 0.5], ["On your feet", _pace(player.outfit.times("walk", now)), _pace(player.outfit.times("walk", then)), 0.5],
	]


func _bites(w: Dictionary[StringName, StringName]) -> float:
	var o := player.outfit
	return 1.0 - lerpf(o.share(&"bite", &"", w), o.share(&"bite", &"legs", w), 0.25)


func _stings(w: Dictionary[StringName, StringName]) -> float:
	var o := player.outfit
	return 1.0 - (o.share(&"sting", &"", w) * 0.4 + (o.share(&"sting", &"legs", w) + o.share(&"sting", &"feet", w) + o.share(&"sting", &"hands", w)) * 0.2)


func _knocks(w: Dictionary[StringName, StringName]) -> float:
	var o := player.outfit
	return 1.0 - lerpf(o.share(&"knock", &"", w), o.share(&"knock", &"head", w), 0.3)


func _water(w: Dictionary[StringName, StringName]) -> float:
	return _pace(player.outfit.times("swim", w) * sqrt(player.outfit.times("top", w)))


static func _pace(times: float) -> float:
	return clampf(times - 0.5, 0.04, 1.0)


func press(which: StringName) -> void:
	if which != &"main":
		return
	var o := player.outfit
	var kind := _kind()
	var why := ""
	if on == choices:
		if kind == &"":
			return
		why = o.take_off(slot) if o.wears(kind) else o.put_on(kind)
	elif kind != &"":
		why = o.take_off(slot)
	elif not o.choices(slot).is_empty(): # go and pick one
		on = choices
		choices.at = 0
		mark()
		player.sounds.play("tick", -26.0)
	else:
		why = "You have nothing that goes there"
	if why != "":
		on.refuse(on.at)
		screen.refuse(why)
	elif kind != &"":
		on.nudge(on.at)
	refresh()
