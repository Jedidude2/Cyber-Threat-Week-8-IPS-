class_name Skiff
extends AdriftBoat
## A skiff with somebody in it who was here first. They have their reasons, and moments when they don't look. Talk to them, and there
## is more than one way to share the spot. twist_taken.gd puts them there.

signal settled(how: StringName, who: Player) ## &"share", &"favour" or &"waited"

const HAIL := 9.0 ## metres that you can talk across
const FOODS: Array[StringName] = [&"grilled_fish", &"smoked_fish", &"dried_fish", &"grilled_crab", &"stew", &"coconut", &"egg", &"dried_seaweed"]

## "wants" is any one of these goods, "much" of it. "share" is their part of the pay. "stays" is seconds with you about, and then
## they are done anyway. "busy" is how long they don't look, and how long they do.
const PEOPLE: Dictionary[StringName, Dictionary] = {
	&"ferris": {"name": "Ferris", "body": &"a", "skin": Color(0.72, 0.50, 0.38), "hair": Color(0.60, 0.58, 0.54), "shirt": Color(0.36, 0.40, 0.24), "leather": Color(0.30, 0.22, 0.14), "trousers": Color(0.30, 0.28, 0.24),
		"wears": {&"body": &"work_shirt", &"legs": &"work_trousers", &"head": &"palm_hat"}, "holds": &"rod",
		"wants": [&"coconut"], "much": 1, "share": 0.2, "stays": 100.0, "busy": Vector2(24.0, 30.0),
		"hello": "Shh. My line's been in here since sunrise. I'm waiting for one fish, and he knows it.", "asks": "My throat's like old rope. Bring me a coconut and I never saw you.",
		"give": "Have a coconut", "thanks": "Ahh. Go on then. Fish, dive, sing if you must. I'm going to shut my eyes.", "deal": "A fifth? For sitting still? I've been doing it for free.",
		"done": "Tide's turned. He's not coming. It's all yours.", "time": "Until the tide turns. Not long.", "no": "Oi. I was here first.", "sleeps": "Ferris has nodded off. Be quick"},
	&"suli": {"name": "Suli", "body": &"b", "skin": Color(0.50, 0.33, 0.23), "hair": Color(0.08, 0.06, 0.06), "shirt": Color(0.12, 0.30, 0.36), "leather": Color(0.18, 0.16, 0.15), "trousers": Color(0.12, 0.16, 0.20),
		"wears": {&"body": &"wetsuit", &"face": &"dive_mask"}, "holds": &"",
		"wants": [&"rope"], "much": 2, "share": 0.25, "stays": 120.0, "busy": Vector2(26.0, 20.0),
		"hello": "I was down there before you had a boat. Whatever it is, I saw it first.", "asks": "My line has worn through. Two lengths of rope, and I'll look the other way.",
		"give": "Here are two lengths of rope", "thanks": "That's good rope. Mind the sharp edges down there, and we're friends.", "deal": "A quarter, and I keep my air. Done.",
		"done": "That's my last dive for today. My ears hurt. Go ahead.", "time": "Three more dives. Maybe four.", "no": "Hands off. I was here first.", "sleeps": "Suli is under water. Be quick"},
	&"paloma": {"name": "Paloma", "body": &"b", "skin": Color(0.84, 0.62, 0.48), "hair": Color(0.34, 0.16, 0.10), "shirt": Color(0.86, 0.68, 0.30), "leather": Color(0.42, 0.28, 0.18), "trousers": Color(0.28, 0.36, 0.46),
		"wears": {&"body": &"work_shirt", &"head": &"palm_hat"}, "holds": &"",
		"wants": [&"grilled_fish", &"smoked_fish", &"dried_fish", &"grilled_crab", &"stew", &"egg", &"dried_seaweed", &"coconut"], "much": 1, "share": 0.15, "stays": 95.0, "busy": Vector2(20.0, 22.0),
		"hello": "Don't move! No, do move. You're in my picture.", "asks": "I haven't eaten since yesterday. The light was too good. Do you have anything? Anything.",
		"give": "Have something to eat", "thanks": "Oh, that's kind. I'll draw you in. Smaller nose, promise. Do what you need to.", "deal": "I've never been paid for not drawing something. Lovely.",
		"done": "Finished! The gull came out a bit big. It's all yours.", "time": "Ten more lines. Maybe twenty. It's hard to say with lines.", "no": "You're in the picture! Wait, please.", "sleeps": "Paloma is drawing and sees nothing else"},
	&"dudley": {"name": "Dudley", "body": &"a", "skin": Color(0.92, 0.70, 0.60), "hair": Color(0.70, 0.40, 0.18), "shirt": Color(0.70, 0.34, 0.20), "leather": Color(0.26, 0.20, 0.16), "trousers": Color(0.34, 0.36, 0.40),
		"wears": {&"body": &"life_jacket"}, "holds": &"",
		"wants": [], "much": 0, "share": 0.15, "stays": 130.0, "busy": Vector2(20.0, 26.0),
		"hello": "Don't splash! There's a fin. It's been round me three times. It knows my name by now.", "asks": "Make it go away. Then you can have the whole sea for all I care.",
		"give": "", "thanks": "It's a what? A surfboard. Right. Yes. I knew that. Carry on, please.", "deal": "Money? Fine. But if it comes back, I'm standing on your raft.",
		"done": "It hasn't come round for a while. I'm rowing home. Slowly. Don't tell anyone.", "time": "I'll go when it goes. Not before.", "no": "No splashing! It's still out there!", "sleeps": "Dudley has his eyes shut. Be quick"},
}

var id := &"ferris"
var pays := 100 ## what the whole job pays, for working out a share
var why := "" ## what the job wants done here, put into their first words
var done := false ## there is no quarrel any more
var how := &""
var busy := false
var waited := 0.0
var greeted := false

var _spell := 8.0
var _said_no := -99.0
var _up := 1.0 # 1 while they sit in the boat, 0 while they are under it
var _sat := Vector3.ZERO

@onready var them: Body = $Them
@onready var spot: Area3D = $Spot
@onready var board: Node3D = $Board


func _ready() -> void:
	super()
	tight = true
	add_to_group(&"hailable")
	_sat = them.position
	be(id)


func be(who: StringName) -> void:
	id = who if PEOPLE.has(who) else &"ferris"
	var it := me()
	them.wear(it)
	them.dress(it.wears)
	them.hold(it.holds)
	them.act = &"sit"
	board.visible = id == &"paloma"


func me() -> Dictionary:
	return PEOPLE[id]


## Do they mind just now?
func minds() -> bool:
	return not done and not busy


# ---------------------------------------------------------------- talking

func face() -> Vector3:
	return them.global_position + Vector3.UP * 1.14


func can_hail(who: Player) -> bool:
	if _up < 0.9:
		return false
	var to := face() - who.camera.global_position
	return to.length() < HAIL and (-who.camera.global_basis.z).dot(to.normalized()) > 0.95


func usable(_who: Player) -> bool:
	return _up > 0.9


func prompt(_who: Player) -> String:
	return "Talk to %s" % me().name if _up > 0.9 else ""


func use(who: Player) -> void:
	if _up < 0.9:
		return
	var bag := BagScreen.of(who)
	if bag == null:
		return
	if busy: # that woke them up
		_change(false)
	greeted = true
	var page := SeaTalk.new()
	page.mate = self
	bag.show_page(page, me().name)
	if bag.guest == page:
		page.hear([me().hello] if not done else [me().thanks])


## What there is to say to them, for sea_talk.gd.
func choices(who: Player) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not done:
		var good := what_they_want(who)
		if good != &"":
			out.append({"say": me().give, "do": func() -> String: return _take_gift(who, good), "first": true})
		out.append({"say": "Let us work here, and you get $%d of what we're paid" % share(), "do": func() -> String: return settle(&"share", who)})
		out.append({"say": "What would it take?", "answer": me().asks})
		out.append({"say": "How long will you be?", "answer": me().time})
	out.append({"say": "See you" if done else "We'll wait", "bye": true})
	return out


func share() -> int:
	return maxi(roundi(pays * float(me().share) / 5.0) * 5, 5)


## Something of theirs that you have on you, or nothing.
func what_they_want(who: Player) -> StringName:
	for good: StringName in me().wants:
		if who.pockets.have(good) >= int(me().much):
			return good
	return &""


func _take_gift(who: Player, good: StringName) -> String:
	if not who.pockets.pay({good: int(me().much)}):
		return "Where did it go?"
	WorldSounds.play_at(&"item_move", them.global_position + Vector3.UP, -8.0)
	return settle(&"favour", who)


## It is sorted out. They say so, and the twist hears of it.
func settle(in_what_way: StringName, who: Player = null) -> String:
	if done:
		return me().thanks
	done = true
	how = in_what_way
	_change(false)
	settled.emit(in_what_way, who)
	return {&"share": me().deal, &"favour": me().thanks, &"waited": me().done}.get(in_what_way, me().thanks)


## For those near enough to hear.
func say(line: String, seconds := 5.0, within := 26.0) -> void:
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if who.global_position.distance_to(global_position) < within and not (BagScreen.of(who) and BagScreen.of(who).open):
			var card := SpeechCard.of(who)
			if card:
				card.show_line(me().name, line, seconds)


## Somebody has begun while they were looking.
func object() -> void:
	if _clock - _said_no > 7.0:
		_said_no = _clock
		say(me().no, 3.0)


# ---------------------------------------------------------------- what they do meanwhile

func _change(now_busy: bool) -> void:
	busy = now_busy
	_spell = (me().busy as Vector2).x if busy else (me().busy as Vector2).y * randf_range(0.8, 1.2)
	if id == &"suli" and _up != (0.0 if busy else 1.0):
		Bits.splash(self, them.global_position + Vector3(0, 0.3, 0), 0.6)
		WorldSounds.play_at(&"splash_small", them.global_position, -10.0)


func _nearest() -> Player:
	var best: Player = null
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if best == null or who.global_position.distance_squared_to(global_position) < best.global_position.distance_squared_to(global_position):
			best = who
	return best


func _process(delta: float) -> void:
	var who := _nearest()
	var far := who.global_position.distance_to(global_position) if who else INF
	if far > 90.0:
		return
	if not done:
		_spell -= delta
		if _spell <= 0.0 and not _is_talked_to():
			_change(not busy)
	var under := id == &"suli" and busy
	_up = move_toward(_up, 0.0 if under else 1.0, delta / 0.7)
	them.visible = _up > 0.02
	them.position = _sat + Vector3(0.9 * (1.0 - _up), -1.7 * (1.0 - _up) + 0.5 * sin(_up * PI), 0.0)
	spot.position = them.position + Vector3(0, 0.75, 0)
	if board.visible:
		board.transform = Transform3D(Basis(Vector3.RIGHT, 0.42), them.position + Vector3(0, 0.66, -0.42))
	if busy or who == null:
		them.look_at_spot(global_transform * (them.position + Vector3(0, 0.3, -0.9)))
	elif far < 30.0:
		them.look_at_spot(who.camera.global_position)
	elif id == &"ferris":
		them.look_at_spot(global_transform * (them.position + Vector3(0, 0.6, -4.0)))
	else:
		them.look_at_spot(null)


func _is_talked_to() -> bool:
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		var bag := BagScreen.of(who)
		if bag and bag.open and bag.guest is SeaTalk and (bag.guest as SeaTalk).mate == self:
			return true
	return false
