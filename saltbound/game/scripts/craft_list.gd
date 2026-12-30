class_name CraftList
extends BagPage
## The MAKE page of the bag: everything one person can make, in groups. Up and down go through it, left and right jump from
## group to group, each to the line you were on last. The frame round it, and opening and closing, are in bag_screen.gd.
##
## A tool, clothes and small things are made on the spot. A piece for the raft goes to build mode, which is builder.gd.
## Something with "at" in its recipe needs that bench within reach. Those only show beside the bench, unless you ask.

const GROUPS: Dictionary[StringName, String] = {&"raft": "Raft", &"tools": "Tools", &"benches": "Benches", &"home": "Home", &"wear": "Wear", &"other": "Other"}
const RAFT: Array[StringName] = [&"floor", &"net", &"guard", &"sail", &"tiller", &"anchor", &"pump"]
const BENCHES: Array[StringName] = [&"still", &"workbench", &"saw_bench", &"grill", &"furnace", &"drying_rack", &"loom"]
const TALL := 84.0 ## one line
const GAP := 6.0
const HEADING := 46.0

var at := 0 ## the line you are on. It is remembered for next time
var only_at := &"" ## only what is made at this bench, while you use it
var everything := false ## show what needs a bench as well, wherever you are
var open: bool: ## it is on the screen
	get:
		return screen != null and screen.open and screen.page() == self
var help: Label:
	get:
		return screen.help

var _lines: Array[Dictionary] = [] # {"kind", "group", "y", "can": you have the goods, "note", "far": its bench is not here}
var _heads: Array[Array] = [] # [group, y]
var _spots: Dictionary[StringName, StringName] = {} # group: the last thing you were on
var _more := 0 # how many are left out because their bench is somewhere else
var _scroll := 0.0
var _out := 0.0 # how far the line you are on has slid out
var _flash := 0.0
var _hop := 0.0

@onready var list: Control = $List
@onready var view: Control = $List/View
@onready var big: BagCard = $List/Card ## the line you are on, writ large. Only on a low screen


func _ready() -> void:
	view.draw.connect(_draw_lines)
	list.hide()


func enter() -> void:
	refresh()
	_scroll = _scroll_to()
	_out = 0.0


func lay_out(space: Vector2, low: bool) -> void:
	view.position = Vector2(-10, 0)
	view.size = Vector2(780.0 if low else space.x + 20.0, space.y)
	big.visible = low
	if low:
		big.position = Vector2(800, -8)
		big.size = Vector2(space.x - 794.0, 384)
	_scroll = _scroll_to()
	view.queue_redraw()


func show_list() -> void:
	screen.open_at(&"make")


func close() -> void:
	if open:
		screen.close()


# ---------------------------------------------------------------- what is on it

static func group_of(kind: StringName) -> StringName:
	var recipe: Dictionary = Catalogue.RECIPES[kind]
	if recipe.has("group"):
		return recipe.group
	if Catalogue.WEAR.has(kind):
		return &"wear"
	if recipe.goes == &"hand":
		return &"tools"
	if kind in RAFT or recipe.goes in [&"beside", &"round"]:
		return &"raft"
	if kind in BENCHES:
		return &"benches"
	return &"other" if recipe.goes in [&"bag", &"arms"] else &"home"


## Is the bench this needs within reach?
func _bench_here(kind: StringName) -> bool:
	var bench: StringName = Catalogue.RECIPES[kind].get("at", &"")
	return bench == &"" or Thing.beside(player, bench) != null


## Goes through the recipes again, and works out where every line is.
func refresh() -> void:
	var was: StringName = _lines[at].kind if at < _lines.size() else &""
	var crew := Crew.of(player)
	_lines.clear()
	_heads.clear()
	_more = 0
	var y := 0.0
	var near: Dictionary[StringName, bool] = {}
	for group in GROUPS:
		var first := true
		for kind in Catalogue.RECIPES:
			if group_of(kind) != group or not Catalogue.is_open(kind, crew) or Catalogue.is_house_part(kind):
				continue
			var bench: StringName = Catalogue.RECIPES[kind].get("at", &"")
			if only_at != &"" and bench != only_at:
				continue
			if not near.has(bench):
				near[bench] = _bench_here(kind)
			if not near[bench]:
				_more += 1
				if not everything and only_at == &"":
					continue
			if first:
				_heads.append([group, y])
				y += HEADING
				first = false
			var owned: bool = Catalogue.RECIPES[kind].goes == &"hand" and player.hands.has(kind)
			_lines.append({"kind": kind, "group": group, "y": y, "far": not near[bench], "owned": owned,
				"can": not owned and near[bench] and (player.pockets.can_pay(Catalogue.RECIPES[kind].cost) or _can_mend_with(kind))})
			y += TALL + GAP
		if not first:
			y += 8.0
	at = clampi(at, 0, maxi(_lines.size() - 1, 0))
	for i in _lines.size(): # stay on the same thing if more of them came or went
		if _lines[i].kind == was:
			at = i
	if big.visible:
		big.about = _tell()
	view.queue_redraw()


## Which line this is on, or -1.
func line_of(kind: StringName) -> int:
	return _lines.find_custom(func(line: Dictionary) -> bool: return line.kind == kind)


func _process(delta: float) -> void:
	if not list.visible:
		return
	_out = lerpf(_out, 1.0, 1.0 - exp(-26.0 * delta))
	_flash = maxf(_flash - delta, 0.0)
	_hop = maxf(_hop - delta * 4.0, 0.0)
	_scroll = lerpf(_scroll, _scroll_to(), 1.0 - exp(-18.0 * delta))
	view.queue_redraw()


## Where the top of the view has to be for the line you are on to be well inside it.
func _scroll_to() -> float:
	if _lines.is_empty():
		return 0.0
	var line := _lines[at]
	var top: float = line.y - TALL * 0.7 - (HEADING if at == 0 or _lines[at - 1].group != line.group else 0.0)
	var bottom: float = line.y + TALL * 1.7
	var last: float = _lines[-1].y + TALL + 4.0
	return clampf(clampf(_scroll, bottom - view.size.y, top), 0.0, maxf(last - view.size.y, 0.0))


# ---------------------------------------------------------------- going through it

func step(way: Vector2i) -> void:
	if way.x != 0:
		_jump(signi(way.x))
	if way.y != 0:
		_go(at + way.y)


func _go(to: int) -> void:
	to = clampi(to, 0, _lines.size() - 1)
	if to == at or _lines.is_empty():
		return
	at = to
	_out = 0.0
	_spots[_lines[at].group] = _lines[at].kind
	player.sounds.play("tick", -26.0)
	if big.visible:
		big.about = _tell()


## To the next group, and the line you were on there.
func _jump(way: int) -> void:
	if _lines.is_empty():
		return
	var groups: Array = _heads.map(func(h: Array) -> StringName: return h[0])
	var group: StringName = groups[posmod(groups.find(_lines[at].group) + way, groups.size())]
	var to := -1
	for i in _lines.size():
		if _lines[i].group == group and (to < 0 or _lines[i].kind == _spots.get(group, &"")):
			to = i
	_go(to)


func point(spot: Vector2) -> StringName:
	if big.visible:
		big.hot = big.act_at(spot - big.position)
		if big.hot != &"":
			return big.hot
	if not Rect2(view.position, view.size).has_point(spot):
		return &""
	var y := spot.y - view.position.y + _scroll
	for i in _lines.size():
		if y >= _lines[i].y and y < _lines[i].y + TALL:
			_go(i)
			return &"main"
	return &""


# ---------------------------------------------------------------- making it

func press(which: StringName) -> void:
	match which:
		&"main": _pick()
		&"second": screen._put_away()
		&"third":
			if only_at == &"" and _more > 0:
				everything = not everything
				player.sounds.play("page", -24.0)
				refresh()


func _pick() -> void:
	if _lines.is_empty():
		return
	var kind: StringName = _lines[at].kind
	var recipe := Catalogue.RECIPES[kind]
	var missing := player.pockets.short_of(recipe.cost)
	if recipe.goes == &"hand" and player.hands.has(kind):
		screen.refuse("You already have one")
	elif not _bench_here(kind):
		screen.refuse("Stand beside a %s to make this" % bench_name(recipe.at))
	elif not missing.is_empty() and not _can_mend_with(kind):
		_flash = 0.66
		screen.refuse(Builder.short_words(missing))
	elif recipe.goes == &"bag": # you may well want more of them
		if player.builder.make(kind):
			_hop = 1.0
			screen.say("%s made. It is in your bag" % recipe.name if not Catalogue.WEAR.has(kind) else "%s made. Turn to Wear to put it on" % recipe.name)
			refresh()
	elif recipe.goes in [&"hand", &"arms"]:
		screen.close()
		player.builder.make(kind)
	elif player.ship == null or player.ship is Visitor or player.ship is AdriftBoat:
		screen.refuse("Stand on your raft to build this")
	else:
		player.sounds.play("page", -23.0, 0.05, 0.9)
		screen.close()
		player.builder.start(kind)


static func bench_name(bench: StringName) -> String:
	return String(Catalogue.RECIPES.get(bench, {}).get("name", bench)).to_lower()


## With something aboard to mend, a floor piece can be picked just for that, without the goods for a new one.
func _can_mend_with(kind: StringName) -> bool:
	return kind == &"floor" and player.builder.could_mend()


func words() -> String:
	if _lines.is_empty():
		return "[%s]  close" % player.controls.button_name(&"bag")
	var out := "[%s]  %s" % [screen.button(&"main"), _verb(_lines[at].kind)]
	if only_at == &"" and _more > 0:
		out += "      [%s]  %s" % [screen.button(&"third"), "hide what needs a bench" if everything else "%d more need a bench" % _more]
	return out + "      [%s]  close" % player.controls.button_name(&"bag")


func _verb(kind: StringName) -> String:
	return "make" if Catalogue.RECIPES[kind].goes in [&"hand", &"bag", &"arms"] else "build"


# ---------------------------------------------------------------- drawing

func _tell() -> Dictionary:
	if _lines.is_empty():
		return {}
	var line := _lines[at]
	var kind: StringName = line.kind
	var recipe := Catalogue.RECIPES[kind]
	var facts := []
	for good in Catalogue.GOODS:
		if recipe.cost.get(good, 0) > 0:
			var have := player.pockets.have(good)
			facts.append([good, "%d/%d" % [have, recipe.cost[good]], Letters.RUST if have < int(recipe.cost[good]) else Letters.INK])
	var out := {"kind": kind, "title": _title(kind), "says": recipe.says + ".", "facts": facts, "acts": [[&"main", screen.button(&"main"), "%s it" % _verb(kind).capitalize()]]}
	if line.owned:
		out.note = "You have one"
		out.acts = []
	elif recipe.has("at"):
		out["warn" if line.far else "note"] = "At a %s" % bench_name(recipe.at)
	return out


static func _title(kind: StringName) -> String:
	var recipe := Catalogue.RECIPES[kind]
	return recipe.name + ("  x%d" % recipe.gives if recipe.get("gives", 1) > 1 else "")


func _draw_lines() -> void:
	for h in _heads:
		var y: float = h[1] - _scroll
		if y > -HEADING and y < view.size.y:
			var long := Letters.write(view, GROUPS[h[0]], Vector2(14, y + 1.0), 33, Letters.GOLD, 11, Letters.LEFT, true)
			Letters.stroke(view, Vector2(long + 28.0, y + 25.0), Vector2(view.size.x - 14.0, y + 25.0), 3.0, Color(Letters.INK, 0.6))
	for i in _lines.size():
		if i != at:
			_draw_line_at(i)
	if at < _lines.size():
		_draw_line_at(at)
	elif _lines.is_empty():
		Letters.write(view, "There is nothing you can make here yet", Vector2(view.size.x * 0.5, 60), 30, Letters.PAPER, 9, Letters.MIDDLE)


func _draw_line_at(i: int) -> void:
	var line := _lines[i]
	var y: float = line.y - _scroll
	if y < -TALL or y > view.size.y:
		return
	var kind: StringName = line.kind
	var recipe := Catalogue.RECIPES[kind]
	var picked := i == at
	var box := Rect2(8.0 + (6.0 * _out if picked else 0.0), y, view.size.x - 24.0, TALL)
	view.draw_style_box(_plank(picked), box)
	var strong: bool = line.can
	var faint := Color(1, 1, 1, 1.0 if strong else (0.66 if picked else 0.45))
	var pic := (TALL - 16.0) * (1.0 + 0.16 * sin(_hop * PI) if picked else 1.0)
	view.draw_texture_rect(Letters.picture(kind), Rect2(box.position + Vector2(46, TALL * 0.5) - Vector2(pic, pic) * 0.5, Vector2(pic, pic)), false, faint)
	var left := box.position.x + 88.0
	var right := box.end.x - 16.0
	# what it costs, from the right
	var x := right
	if line.owned:
		x -= Letters.write(view, "You have one", Vector2(right, y + 10.0), 24, Letters.GOLD, 8, Letters.RIGHT)
	else:
		var goods := Catalogue.GOODS.keys()
		for g in range(goods.size() - 1, -1, -1):
			var takes := int(recipe.cost.get(goods[g], 0))
			if takes > 0:
				var have := player.pockets.have(goods[g])
				var colour := Letters.PAPER if have >= takes else CostRow.SHORT
				if picked and have < takes and _flash > 0.0 and fmod(_flash, 0.22) > 0.11:
					colour = Color.WHITE
				x -= Letters.write(view, "%d/%d" % [have, takes], Vector2(x, y + 9.0), 27, colour, 9, Letters.RIGHT) + 38.0
				view.draw_texture_rect(Letters.picture(goods[g]), Rect2(x, y + 7.0, 36, 36), false)
				x -= 12.0
	var size_now := Letters.fitting(_title(kind), 32, x - left - 8.0)
	Letters.write(view, _title(kind), Vector2(left, y + 24.0 - Letters.high(size_now) * 0.5), size_now, Color(Letters.PAPER, faint.a), 10)
	# and below, what it is for
	var side := right
	if recipe.has("at"):
		side -= Letters.write(view, "%s %s" % ["Needs a" if line.far else "At the", bench_name(recipe.at)], Vector2(right, y + 48.0), 22, Letters.WARN if line.far else Letters.GOLD, 7, Letters.RIGHT) + 14.0
	var small := Letters.fitting(recipe.says, 23, side - left)
	Letters.write(view, recipe.says, Vector2(left, y + 62.0 - Letters.high(small) * 0.5), small, Color(Letters.PAPER, faint.a * 0.92), 7)
	if player.goals.which == kind: # this is what to do next
		view.draw_circle(box.position + Vector2(14, 14), 9.0, Letters.INK, true, -1.0, true)
		view.draw_circle(box.position + Vector2(14, 14), 6.0, Letters.GOLD, true, -1.0, true)
	if picked:
		view.draw_style_box(_frame(), box.grow(5.0))


static var _planks: Array[StyleBoxTexture] = []

## The dark pocket that a line lies in.
static func _plank(picked: bool) -> StyleBoxTexture:
	if _planks.is_empty():
		for tint: Color in [Color.WHITE, Color(1.5, 1.45, 1.35)]:
			var box := StyleBoxTexture.new()
			box.texture = Letters.sheet(&"ui_slot")
			box.set_texture_margin_all(30)
			box.modulate_color = tint
			_planks.append(box)
	return _planks[int(picked)]


static var _gold: StyleBoxTexture

static func _frame() -> StyleBoxTexture:
	if _gold == null:
		_gold = StyleBoxTexture.new()
		_gold.texture = Letters.sheet(&"ui_frame")
		_gold.set_texture_margin_all(36)
	return _gold
