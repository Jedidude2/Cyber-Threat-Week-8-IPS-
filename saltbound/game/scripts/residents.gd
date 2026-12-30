class_name Residents
extends Node3D
## The people of Container Town: who they are, where they are at this hour, what they say to you and what they remember.
## Get it from anywhere with  Residents.of(node)   and one of them with  .resident(&"nan")
##
## Each of them is a child of this, see resident.gd, and is put on a spot of the town by its name. Five have a name, a voice in
## folk_lines.gd and a page to talk on (talk_page.gd). The others only say a word or two. Whoever is far off or out of sight is
## hardly looked after at all, so that a whole town of them costs next to nothing.
##
## What can be said to somebody comes from everything in the group "talkers":  options_for(resident, who) -> Array[Dictionary]

signal met(resident: StringName) ## the first time anybody has talked to them

const KEPT_AS := "residents"
const ABOUT := 215.0 ## metres from the middle of the town. Further off than this nobody is about
const MOST_NEW := 3 ## people who were rescued and stayed
const WORDS_APART := 9.0 ## seconds between two people who say a word as you pass
const LATE := 40.0 ## seconds somebody waits until nobody looks, before they go home all the same
const CROWD := 18
const NAMES := 6.0 ## metres from which you can read who somebody is

const WHO: Dictionary[StringName, Dictionary] = {
	&"nan": {"name": "Nan Odell", "is": "Cook, Waterline Market", "day": "Nan", "night": "Nan_night", "trade": "What's cooking?", "gossip": "Heard anything?"},
	&"tug": {"name": "Tug", "is": "Shipwright, Crane Row", "day": "Tug", "night": "Tug_night", "trade": "Got any metal?", "gossip": "Anything I should know?"},
	&"pip": {"name": "Pip", "is": "Map maker, the Stacks", "day": "Pip", "night": "Pip_night", "gossip": "What have you found out?"},
	&"marrow": {"name": "Ines Marrow", "is": "Harbour boss, the Bridge", "day": "Marrow", "night": "Marrow", "gossip": "What's the news?"},
	&"cutter": {"name": "Cutter", "is": "Buys and sells, the Hold", "day": "", "night": "Cutter", "trade": "What have you got?", "gossip": "What are people saying?"},
}
const MARK_COSTS := 20 ## what Pip asks to draw one place on your chart, once a day

var people: Array[Resident] = [] ## all of them
var secrets: Array[Dictionary] = [] ## what jobs were really about: {"id", "words"}
var newcomers: Array[Dictionary] = [] ## people who were rescued and stayed, by their looks
var place: Node3D = null ## the town itself, once it is there
var home_mark: Marker3D = null ## where people go who have nowhere to be at this hour

var _by_name: Dictionary[StringName, Resident] = {}
var _met: Dictionary[StringName, bool] = {}
var _told: Array[String] = [] # gossip that has been told
var _asked: Dictionary[StringName, int] = {} # how many of the questions somebody has had an answer to
var _seen_grown: Dictionary[StringName, Array] = {} # new things each of them has talked about
var _last_job := {} # {"kind", "heard": [names]}
var _to_forgive: Array[StringName] = [] # who still has to say that it is all right again
var _marked_on := -1 # the day Pip last drew something on your chart
var _said: Dictionary[String, String] = {}
var _until_look := 0.0
var _until_word := 0.0
var _awake := false
var _owes_thanks := &"" # who has just been told that a job is done
var _was_sold := false

var waits := &"" ## who the job you are on wants you to talk to now, if anybody

var _until_wave := 0.0

@onready var world: World = get_parent()
@onready var _names: Array[Node] = find_children("Name?", "Label3D", false, false)
@onready var _mark: Label3D = $Mark
@onready var law: TownLaw = $Law


static func of(node: Node) -> Residents:
	return node.get_tree().get_first_node_in_group(&"residents") as Residents


func _enter_tree() -> void:
	add_to_group(&"residents")
	add_to_group(&"kept")
	add_to_group(&"town_spots")


func _ready() -> void:
	for n in get_children():
		if n is Resident:
			people.append(n)
			(n as Resident).folk = self
			_by_name[(n as Resident).who_is] = n
	_mark.text = "!" # it had none, so nobody ever saw it
	hide()
	_listen.call_deferred()


func _listen() -> void:
	var jobs := Jobs.of(self)
	if jobs:
		jobs.finished.connect(_on_finished)
	var town := Town.of(self)
	if town:
		town.trust_changed.connect(_on_trust)
		_was_sold = town.sold_out


func resident(who: StringName) -> Resident:
	return _by_name.get(who)


func has_met(who: StringName) -> bool:
	return _met.get(who, false)


# ---------------------------------------------------------------- where they are

func _marker(called: String) -> Marker3D:
	return place.get_node_or_null("Spots/" + called) as Marker3D if place and called != "" else null


## Where somebody is to be found at this hour, or the job board. INF while there is no town.
func place_of(who: StringName) -> Vector3:
	if place == null:
		return Vector3.INF
	if who == &"board":
		var board := _marker("Board")
		return board.global_position if board else Vector3.INF
	if not WHO.has(who):
		return Vector3.INF
	var there := _marker(WHO[who].night if Weather.is_night() else WHO[who].day)
	if there == null:
		there = _marker(WHO[who].night)
	return there.global_position if there else Vector3.INF


## The town may be put into the world after this, or not be there at all.
func _find_the_place() -> void:
	for n in get_tree().get_nodes_in_group(&"town_place"):
		if n is Node3D and n.has_node(^"Spots"):
			place = n
			_give_out_spots()
			return


## Everybody gets the spots they belong to. The crowd is told apart by what there is to do at each.
func _give_out_spots() -> void:
	for id in WHO:
		var p := _by_name.get(id) as Resident
		if p:
			p.day_spot = _marker(WHO[id].day)
			p.night_spot = _marker(WHO[id].night)
	var free: Array[Resident] = people.filter(func(p: Resident) -> bool: return not p.can_do.is_empty() and not WHO.has(p.who_is) and not p.is_guest)
	var guests: Array[Resident] = people.filter(func(p: Resident) -> bool: return p.is_guest)
	var left_over: Array[Marker3D] = []
	var taken: Array[Marker3D] = []
	for p in free.duplicate() as Array[Resident]:
		var by_day := _marker(p.at[0])
		var by_night := _marker(p.at[1])
		if by_day or by_night:
			free.erase(p)
			_put_on(p, by_day if by_day else by_night, StringName(str((by_day if by_day else by_night).get_meta(&"does", "stand"))))
			p.day_spot = by_day
			p.night_spot = by_night
			taken.append_array([by_day, by_night])
	for i in CROWD:
		var at := _marker("Crowd_%02d" % (i + 1))
		if at == null or taken.has(at):
			continue
		var does := StringName(str(at.get_meta(&"does", "stand")))
		var who: Resident = null
		for p in free:
			if p.can_do.has(does):
				who = p
				break
		if who == null:
			left_over.append(at)
			continue
		free.erase(who)
		_put_on(who, at, does)
	for at in left_over: # somebody stands there all the same
		if not free.is_empty():
			_put_on(free.pop_front(), at, &"stand")
	home_mark = _marker("Pip_night")
	for p in people:
		if p.is_watch:
			p.does = &"night"
			p.day_spot = null
			p.night_spot = _marker("Watch_1")
			p.beat_to = _marker("Watch_2")
		elif p.sits_with != &"":
			var other := _by_name.get(p.sits_with) as Resident
			p.does = &"sit"
			p.day_spot = other.day_spot if other else null
			p.night_spot = other.night_spot if other else null
			p.shift = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -1.24))
	for i in guests.size():
		guests[i].day_spot = _marker("Guest_%d" % (i + 1))
		if guests[i].day_spot == null: # beside somebody who is there all day
			guests[i].day_spot = _marker("Crowd_%02d" % [3, 17, 2][i % 3])
			guests[i].shift = Transform3D(Basis(Vector3.UP, 0.3), Vector3(1.15, 0.0, 0.1))
		guests[i].does = &"stand"
		guests[i].night_spot = guests[i].day_spot
	_let_guests_in()
	for p in people:
		p.go_to_work(Weather.is_night())


func _put_on(p: Resident, at: Marker3D, does: StringName) -> void:
	var when := str(at.get_meta(&"when", "always"))
	p.does = does
	p.day_spot = at if when != "night" else null
	p.night_spot = at if when != "day" else null


# ---------------------------------------------------------------- all the time

func _process(delta: float) -> void:
	if place == null:
		_until_look -= delta
		if _until_look <= 0.0:
			_until_look = 0.5
			_find_the_place()
		return
	if not is_instance_valid(place):
		place = null
		return
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.4
		_look_about()
	if not _awake:
		return
	_until_word -= delta
	for p in people:
		p.wait -= delta
		if p.wait <= 0.0:
			p.tick()
	_show_the_mark(delta)


## Is anybody of the crew near enough for any of this to matter?
func _look_about() -> void:
	var near := INF
	for who in world.players:
		near = minf(near, Vector2(who.global_position.x - place.global_position.x, who.global_position.z - place.global_position.z).length())
	var on := near < ABOUT
	if on != _awake:
		_awake = on
		visible = on
		for p in people:
			p.wake(on)
	if on:
		_look_for_names()
	var night := Weather.is_night()
	for p in people:
		if p.is_late(night):
			p.late += 0.4
			if not on or (p.late > LATE and not p.is_busy()) or not _is_watched(p):
				p.go_to_work(night)
			elif p.late > 2.0 + p.get_index() * 7 % 17 and not p.is_busy() and p.walk_to_work(night): # one after the other
				p.late = 0.0


# ---------------------------------------------------------------- over their heads

## The names of whoever is near, and the mark of whoever waits to hear about your job.
func _look_for_names() -> void:
	waits = &""
	if Jobs.of(self) and Jobs.of(self).current:
		for id in WHO:
			for who in world.players: # what there is to say may depend on who carries it
				if waits == &"" and _by_name.has(id) and Jobs.of(self).options_for(id, who).any(func(one: Dictionary) -> bool: return one.get("first", false)):
					waits = id
	var near := people.filter(func(p: Resident) -> bool: return p.is_here() and p.near < NAMES and not p.is_busy() and p.who_is != waits)
	near.sort_custom(func(a: Resident, b: Resident) -> bool: return a.near < b.near)
	for i in _names.size():
		var label := _names[i] as Label3D
		label.visible = i < near.size()
		if label.visible:
			var p := near[i] as Resident
			label.text = p.title
			label.global_position = p.over_the_head()


func _show_the_mark(delta: float) -> void:
	var p := resident(waits)
	_mark.visible = p != null and p.is_here() and not p.is_busy()
	if not _mark.visible:
		return
	var far := maxf(p.near, 1.0)
	_mark.scale = Vector3.ONE * clampf(far / 11.0, 0.55, 5.0) # as big on the screen from far off as from close by
	_mark.no_depth_test = far < 16.0 # close by it shows through an awning. Tug stands under one, and from his yard nobody saw it
	_mark.global_position = p.over_the_head() + Vector3.UP * (0.10 + 0.22 * _mark.scale.x + 0.05 * absf(sin(Time.get_ticks_msec() * 0.004)))
	_until_wave -= delta
	if _until_wave <= 0.0 and far < 32.0 and far > 3.0:
		_until_wave = randf_range(5.0, 8.0)
		p.figure.wave()


## Would anybody see them go?
func _is_watched(p: Resident) -> bool:
	if p.is_busy():
		return true
	for who in world.players:
		for at: Vector3 in [p.global_position, p.where_to(Weather.is_night())]:
			if at == Vector3.INF:
				continue
			var way := at + Vector3.UP - who.camera.global_position
			if way.length() < 5.0 or (way.length() < 60.0 and way.normalized().dot(-who.camera.global_basis.z) > 0.45):
				return true
	return false


## May somebody who is passed by say a word now? Not all of them at once.
func may_speak(who: Player) -> bool:
	if _until_word > 0.0 or who.controls.in_list:
		return false
	_until_word = WORDS_APART
	return true


# ---------------------------------------------------------------- talking

## Somebody has pressed the button on somebody.
func talk(them: Resident, who: Player) -> void:
	if not WHO.has(them.who_is):
		them.say_to(who, them.a_word(Town.of(self).is_banned()))
		return
	var bag := BagScreen.of(who)
	if bag == null:
		return
	var page := TalkPage.new()
	page.them = them
	page.folk = self
	bag.show_page(page, them.title)
	if bag.guest == page:
		page.hear(greeting(them.who_is))


func _line(who: StringName, sort: String) -> String:
	var line := FolkLines.one(who, sort, _said.get(String(who) + sort, ""))
	_said[String(who) + sort] = line
	return line


## The first thing they say. It depends on what you did.
func greeting(who: StringName) -> Array[String]:
	var town := Town.of(self)
	if town.is_banned():
		return [_line(who, "banned")]
	if who == &"marrow" and not town.lets_you_up() and not town.sold_out:
		return [_line(who, "stranger")]
	if not has_met(who):
		_met[who] = true
		met.emit(who)
		world.saves.soon()
		var out: Array[String] = []
		out.assign(FolkLines.SAYS[who].first)
		return out
	if town.sold_out:
		return [_line(who, "sold")]
	if _to_forgive.has(who):
		_to_forgive.erase(who)
		return [_line(who, "forgiven")]
	var kind := str(_last_job.get("kind", ""))
	if kind != "" and not (_last_job.heard as Array).has(String(who)) and FolkLines.AFTER[who].has(kind):
		(_last_job.heard as Array).append(String(who))
		return [FolkLines.AFTER[who][kind]]
	var told: Array = _seen_grown.get_or_add(who, [])
	for i in range(town.grown.size() - 1, -1, -1):
		var what := town.grown[i]
		if not told.has(String(what)) and FolkLines.GREW.get(what, {}).has(who):
			told.append(String(what))
			return [FolkLines.GREW[what][who]]
	if town.trust >= 4 and randf() < 0.45:
		return [_line(who, "friend")]
	return [_line(who, "night" if Weather.is_night() and randf() < 0.6 else "again")]


## Everything you can say to them now. Work comes first, and goodbye comes last.
func options(them: Resident, who: Player) -> Array[Dictionary]:
	var town := Town.of(self)
	var id := them.who_is
	var out: Array[Dictionary] = []
	var stranger := id == &"marrow" and not town.bridge_is_open()
	if not town.is_banned():
		var later: Array[Dictionary] = []
		for n in get_tree().get_nodes_in_group(&"talkers"):
			for one: Dictionary in n.call(&"options_for", id, who):
				(out if one.get("first", false) else later).append(one)
		out.append_array(later)
		if not stranger:
			_own_options(them, who, out)
	out.append({"say": "See you", "bye": true, "do": func() -> void: _say_goodbye(them, who)})
	return out


func _own_options(them: Resident, who: Player, out: Array[Dictionary]) -> void: # the note on Marrow's desk is one of the talkers', see jobs.gd
	var id := them.who_is
	var town := Town.of(self)
	if id == &"marrow":
		out.append({"say": "How do we stand?", "do": func() -> String: return _how_we_stand()})
	if them.stall:
		out.append({"say": WHO[id].trade, "do": func() -> void: them.stall.open_for(who)})
	if id == &"pip" and _marked_on != Weather.day and not Gossip.unknown_places(self).is_empty() and Chart.of(self):
		var costs := roundi(MARK_COSTS * town.dearer())
		out.append({"say": "Draw me a place I don't know. $%d" % costs, "do": func() -> String: return _mark_one(who, costs)})
	out.append({"say": WHO[id].gossip, "do": func() -> Array: return tell(id)})
	var done: int = _asked.get(id, 0)
	var all: Array = FolkLines.ASKS[id]
	if done < all.size() and int(all[done][2]) <= town.trust:
		out.append({"say": all[done][0], "do": func() -> String:
			_asked[id] = done + 1
			return all[done][1]})


func _say_goodbye(them: Resident, who: Player) -> void:
	BagScreen.of(who).close()
	them.say_to(who, _line(them.who_is, "banned" if Town.of(self).is_banned() else "bye"), 2.6)


## A piece of gossip nobody has told you yet. By day they keep the best of it back, unless they like you.
func tell(who: StringName) -> Array[String]:
	var free := Weather.is_night() or Town.of(self).trust >= 3 or who == &"cutter"
	for one in Gossip.all(self, who):
		if (_told.has(one.id) and not one.get("again", false)) or (one.get("deep", false) and not free):
			continue
		if not _told.has(one.id):
			_told.append(one.id)
		var words: String = one.words
		return [words] if _told.size() % 3 == 0 or words.length() > 130 else [_line(who, "leads") + " " + words]
	return [_line(who, "empty")]


func _how_we_stand() -> String:
	var town := Town.of(self)
	if town.sold_out:
		return "You owe this town %d good turns. I'm counting." % maxi(Town.TO_BE_FORGIVEN - town.trust, 1)
	if town.berth:
		return "%d jobs done, and a berth with your name on it. I had it painted twice. The first one had a spelling in it." % town.jobs_done
	return "%d jobs done, none of them badly. I've stopped using the pencil for you." % town.jobs_done


## Pip draws one place you don't know on your chart.
func _mark_one(who: Player, costs: int) -> String:
	var some := Gossip.unknown_places(self)
	if some.is_empty():
		return "You know everything I know. That's not a nice feeling. For either of us."
	if not Crew.of(self).spend(costs):
		return "It's $%d. Ink isn't free. Well, the squid's free, but then you've got a squid." % costs
	_marked_on = Weather.day
	var id: StringName = some.pick_random()
	Chart.of(self).learn(id)
	_told.append("place %s" % id)
	who.sounds.play("page", -14.0)
	world.saves.soon()
	return "There. %s, %s. I've put a cross on your chart. It's a small cross because I'm not showing off." % [Gossip.HIDDEN[id].capitalize().left(1) + Gossip.HIDDEN[id].substr(1), Gossip.where_is(id)]


# ---------------------------------------------------------------- what they hear about

func _on_finished(job: Job, _pay: int) -> void:
	_last_job = {"kind": str(job.offer.get("kind", "")), "heard": [str(job.offer.get("from", ""))]}
	_owes_thanks = StringName(str(job.offer.get("from", "")))
	var truth: Variant = job.twist.call(&"truth") if job.twist and job.twist.has_method(&"truth") else ""
	if truth is String and truth != "":
		secrets.append({"id": str(int(job.offer.get("id", 0))), "words": truth})
		while secrets.size() > 4:
			secrets.pop_front()


## What they say when you have just told them that it is done, or nothing.
func thanks(who: StringName) -> String:
	if _owes_thanks != who:
		return ""
	_owes_thanks = &""
	return _line(who, "thanks")


func _on_trust(_now: int, _by: int) -> void:
	var town := Town.of(self)
	if _was_sold and not town.sold_out:
		_to_forgive.assign(WHO.keys())
	_was_sold = town.sold_out


## Somebody you pulled out of the sea stays here from now on. "look" is as in looks.gd, and may have a "name" as well.
func move_in(look: Dictionary) -> void:
	if newcomers.size() >= MOST_NEW:
		newcomers.pop_front()
	newcomers.append(look.duplicate())
	_let_guests_in()
	world.saves.soon()


func _let_guests_in() -> void:
	var i := 0
	for p in people:
		if p.is_guest:
			p.move_in(newcomers[i] if i < newcomers.size() else {})
			i += 1


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var stock := {}
	for p in people:
		if p.stall:
			stock[String(p.who_is)] = p.stall.pack()
	var looks := []
	for one in newcomers:
		var plain := {}
		for part: String in one:
			plain[part] = (one[part] as Color).to_html(false) if one[part] is Color else str(one[part])
		looks.append(plain)
	var talked_about := {}
	for who in _seen_grown:
		if not _seen_grown[who].is_empty():
			talked_about[who] = _seen_grown[who].duplicate()
	return {"met": _met.keys(), "told": _told.duplicate(), "asked": _asked.duplicate(), "grown": talked_about, "job": _last_job.duplicate(true), "secrets": secrets.duplicate(true),
		"forgive": _to_forgive.duplicate(), "marked": _marked_on, "stock": stock, "newcomers": looks}


func unpack(d: Dictionary) -> void:
	_met.clear()
	for who: Variant in Saves.list(d, "met"):
		if who is String and WHO.has(StringName(who)):
			_met[StringName(who)] = true
	_told.clear()
	for id: Variant in Saves.list(d, "told").slice(0, 200):
		if id is String:
			_told.append(id)
	_asked.clear()
	_seen_grown.clear()
	for who in WHO:
		var many := int(Saves.number(Saves.part(d, "asked"), who, 0, 0, 99))
		if many > 0:
			_asked[who] = many
		var talked_about := Saves.list(Saves.part(d, "grown"), who).filter(func(one: Variant) -> bool: return one is String)
		if not talked_about.is_empty():
			_seen_grown[who] = talked_about
	var job := Saves.part(d, "job")
	_last_job = {"kind": Saves.word(job, "kind"), "heard": Saves.list(job, "heard").filter(func(one: Variant) -> bool: return one is String)} if Jobs.KINDS.has(StringName(Saves.word(job, "kind"))) else {}
	secrets.clear()
	for one: Variant in Saves.list(d, "secrets").slice(0, 4):
		if one is Dictionary and Saves.word(one, "words") != "":
			secrets.append({"id": Saves.word(one, "id"), "words": Saves.word(one, "words").left(300)})
	_to_forgive.clear()
	for who: Variant in Saves.list(d, "forgive"):
		if who is String and WHO.has(StringName(who)) and not _to_forgive.has(StringName(who)):
			_to_forgive.append(StringName(who))
	_marked_on = int(Saves.number(d, "marked", -1, -1, 1e6))
	for p in people:
		if p.stall:
			p.stall.unpack(Saves.part(Saves.part(d, "stock"), p.who_is))
	newcomers.clear()
	for one: Variant in Saves.list(d, "newcomers").slice(0, MOST_NEW):
		if one is Dictionary:
			var look := {}
			for part: String in one:
				if one[part] is String:
					look[part] = Color.from_string(one[part], Color.GRAY) if part in ["skin", "hair", "shirt", "leather", "trousers"] else (StringName(one[part]) if part == "body" else (one[part] as String).left(24))
			newcomers.append(look)
	if place:
		_let_guests_in()
	var town := Town.of(self)
	_was_sold = town != null and town.sold_out
