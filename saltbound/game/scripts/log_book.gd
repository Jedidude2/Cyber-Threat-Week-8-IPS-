class_name LogBook
extends Control
## The log: an open book on one person's own screen. The "book" button opens and closes it, and the game goes on behind it.
## The fish come first and then the treasure, as black shapes until you have found them.
##
## Anyone can add a page of their own:  LogBook.of(who).add_page("Maps", some_control)
## It gets the whole of both pages, which is PAGE in size. If it has a function  turn(way: Vector2i)  the direction buttons go there.

const PAGE := Vector2(1040, 584) ## dots a page that somebody adds has to fill, both sides together
const SPACE := Vector2(1190, 800) ## the screen the book was drawn for. On a smaller one it shrinks
const PAPER := Color(0.94, 0.90, 0.79)
const PAPER_DARK := Color(0.84, 0.78, 0.64)
const LEATHER := Color(0.36, 0.20, 0.12)
const INK := Color(0.07, 0.08, 0.10)
const FADED := Color(0.07, 0.08, 0.10, 0.62)
const GOLD := Color(0.88, 0.58, 0.12)
const RED := Color(0.68, 0.20, 0.12)
const WHEN := {&"day": "by day", &"night": "at night", &"dusk": "at dusk and dawn", &"any": "day and night"}
const COLUMNS := 3

var open := false
var tab := 0
var at := 0 ## the one you are looking at, on this tab

const ORDER: Array[String] = ["Fish", "Treasure", "To do", "Chart", "Orders", "Maps", "Drawings"]

var _tabs: Array[Dictionary] = [{"title": "Fish", "page": null}, {"title": "Treasure", "page": null}]
var _slide := 0.0
var _flip := 1.0 # a page on its way over, 0 to 1
var _flip_way := 1
var _marker: Font = preload("res://assets/fonts/marker.woff2")
var _label: Font = preload("res://assets/fonts/label.woff2")

@onready var hud: Hud = get_parent()
@onready var player: Player = hud.player
@onready var book: Control = $Book
@onready var pages: Control = $Book/Pages


static func of(who: Player) -> LogBook:
	return who.hud.get_node_or_null(^"LogBook") as LogBook if who.hud else null


## The picture of a fish or a treasure, or nothing if nobody has drawn it yet.
static func picture_of(kind: StringName) -> Texture2D:
	if not _pictures.has(kind):
		for path: String in ["res://assets/icons/fish_%s.png" % kind, "res://assets/icons/treasure_%s.png" % kind]:
			if ResourceLoader.exists(path):
				_pictures[kind] = load(path)
				break
	return _pictures.get(kind)


## A picture has to be kept for as long as it is on the screen, or it turns into a white box.
static var _pictures: Dictionary[StringName, Texture2D] = {}


func _ready() -> void:
	book.hide()
	player.needs.gave_out.connect(close)
	resized.connect(_fit)
	_fit()


static func _rank(title: String) -> int:
	var i := ORDER.find(title)
	return i if i >= 0 else ORDER.size()


## Adds a tab with a page of your own. They stand in the same order for both players, whoever came first.
func add_page(title: String, page: Control) -> void:
	var here: String = _tabs[tab].title
	_tabs.append({"title": title, "page": page})
	_tabs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a.title) < _rank(b.title))
	for i in _tabs.size():
		if _tabs[i].title == here:
			tab = i
	page.position = -PAGE * 0.5
	page.size = PAGE
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.hide()
	pages.add_child(page)
	book.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED: # the menu has opened
		close()


func _process(delta: float) -> void:
	var c := player.controls
	if open:
		if player.mode in [Player.Mode.SWIM, Player.Mode.DOWN]:
			close()
		elif c.take(&"book", 0.3, true) or c.take(&"crouch", 0.3, true) or c.take(&"aim", 0.3, true) or c.take(&"bag", 0.3, true):
			player.sounds.play("page", -21.0, 0.05, 0.85)
			close()
		else:
			_read_buttons(delta)
	elif not player.builder.active and c.take(&"book", 0.3):
		show_book()
	_slide = move_toward(_slide, 1.0 if open else 0.0, delta * 6.5)
	book.visible = _slide > 0.0
	if not book.visible:
		return
	hud.hints.hide() # they would show round the edges
	var up := 1.0 - pow(1.0 - _slide, 3.0)
	book.position = size * 0.5 + Vector2(0.0, lerpf(size.y * 0.5 + 60.0, 6.0, up))
	book.rotation = lerpf(0.10, 0.0, up)
	if _flip < 1.0:
		_flip = minf(_flip + delta / 0.24, 1.0)
		book.queue_redraw()


func show_book() -> void:
	if player.mode == Player.Mode.DOWN:
		return
	if player.mode != Player.Mode.WALK:
		player.say("Climb out of the water first", 2.5)
		player.sounds.play("cant", -19.0)
		return
	open = true
	player.controls.in_list = true
	player.sounds.play("page", -17.0)
	_turn_to(tab, 0)


func close() -> void:
	if not open:
		return
	open = false
	player.controls.in_list = false


func _read_buttons(delta: float) -> void:
	var c := player.controls
	var here: Control = _tabs[tab].page
	var keeps: bool = here != null and here.has_method(&"wants_drop") and here.call(&"wants_drop") # on a controller that is the same button as interact
	var next := int(c.take(&"jump", 0.3, true) or c.take(&"use_tool", 0.3, true) or (not keeps and c.take(&"interact", 0.3, true)))
	if InputMap.has_action(&"page_next"): # E is this one as well, and one press is one page
		var by := int(c.take(&"page_next", 0.3, true)) - int(c.take(&"page_last", 0.3, true))
		next = by if by != 0 else next
	if next != 0:
		_turn_to(posmod(tab + next, _tabs.size()), next)
		return
	var way := _way(delta)
	if way == Vector2i.ZERO:
		return
	var page: Control = _tabs[tab].page
	if page:
		if page.has_method(&"turn"):
			page.call(&"turn", way)
		return
	var many := _list().size()
	var to := at + way.x + way.y * COLUMNS
	if way.x != 0 and (to < 0 or to >= many): # on past the end is the next page
		_turn_to(posmod(tab + signi(way.x), _tabs.size()), signi(way.x))
		return
	to = clampi(to, 0, many - 1)
	if to != at:
		at = to
		player.sounds.play("tick", -25.0)
		book.queue_redraw()


## Sideways and up or down. Where the controls don't know sideways, up and down go one at a time.
func _way(delta: float) -> Vector2i:
	var c := player.controls
	if c.has_method(&"list_way"):
		var way: Vector2i = c.call(&"list_way", delta)
		way.x += int(c.call(&"take_wheel"))
		return way
	return Vector2i(c.list_steps(delta), 0)


func _turn_to(which: int, way: int) -> void:
	if way != 0:
		player.sounds.play("page", -17.0)
		_flip = 0.0
		_flip_way = signi(way)
	if which != tab:
		at = 0
	tab = which
	for i in _tabs.size():
		if _tabs[i].page:
			(_tabs[i].page as Control).visible = i == tab
	book.queue_redraw()


## What is on this tab, in order.
func _list() -> Array:
	return Species.ALL.keys() if tab == 0 else (Treasures.ALL.keys() if tab == 1 else [])


func _fit() -> void:
	var s := minf(1.15, minf(size.x / SPACE.x, size.y / SPACE.y))
	book.scale = Vector2(s, s)


# ---------------------------------------------------------------- drawing it

## Called by the Book control, see drawn.gd. 0, 0 is the middle of the book.
func draw_book(on: Control) -> void:
	var half := Vector2(560, 322)
	on.draw_rect(Rect2(-half - Vector2(10, 10), half * 2.0 + Vector2(20, 24)), INK)
	on.draw_rect(Rect2(-half - Vector2(4, 4), half * 2.0 + Vector2(8, 12)), LEATHER)
	_draw_tabs(on, half)
	for side: float in [-1.0, 1.0]:
		var x := -half.x + 8.0 if side < 0.0 else 0.0
		on.draw_rect(Rect2(x, -half.y + 6.0, half.x - 8.0, half.y * 2.0 - 8.0), PAPER_DARK)
		on.draw_rect(Rect2(x + (0.0 if side > 0.0 else 7.0), -half.y + 6.0, half.x - 15.0, half.y * 2.0 - 15.0), PAPER)
	for i in 9: # it dips towards the middle
		on.draw_rect(Rect2(-5.0 * i - 5.0, -half.y + 6.0, 10.0 * i + 10.0, half.y * 2.0 - 15.0), Color(0.45, 0.36, 0.22, 0.045))
	on.draw_line(Vector2(0, -half.y + 6.0), Vector2(0, half.y - 9.0), Color(INK, 0.55), 2.5, true)
	if _tabs[tab].page == null:
		_draw_grid(on)
		_draw_one(on)
	if _flip < 1.0:
		_draw_flip(on, half)
	var c := player.controls
	var help := "[%s]  next page      [%s]  close" % [c.button_name(&"jump"), c.button_name(&"book")]
	on.draw_string_outline(_label, Vector2(-540, half.y + 46), help, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 10, INK)
	on.draw_string(_label, Vector2(-540, half.y + 46), help, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, PAPER)


func _draw_tabs(on: Control, half: Vector2) -> void:
	var x := -half.x + 26.0
	for i in _tabs.size():
		var title: String = _tabs[i].title
		var wide := _label.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 38.0
		var up := 48.0 if i == tab else 38.0
		var r := Rect2(x, -half.y - up - 4.0, wide, up + 12.0)
		on.draw_rect(r.grow(4.0), INK)
		on.draw_rect(r, PAPER if i == tab else PAPER_DARK.darkened(0.12))
		on.draw_string(_label, Vector2(x + 19.0, -half.y - up + 27.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, INK if i == tab else FADED)
		x += wide + 12.0


func _known(kind: StringName) -> bool:
	var crew := Crew.of(self)
	return crew != null and (not crew.best(kind).is_empty() if tab == 0 else crew.treasure.has(kind))


func _draw_grid(on: Control) -> void:
	var list := _list()
	var found := list.filter(func(k: StringName) -> bool: return _known(k)).size()
	var count := "%d of %d" % [found, list.size()]
	on.draw_string(_marker, Vector2(-528, -262), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, INK)
	var after := -528.0 + _marker.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x + 16.0
	on.draw_string(_label, Vector2(after, -264), "caught" if tab == 0 else "found", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, FADED)
	var rows := ceili(list.size() / float(COLUMNS))
	var cell := Vector2(172, minf(530.0 / rows, 168.0))
	for i in list.size():
		var r := Rect2(Vector2(-532, -240) + cell * Vector2(i % COLUMNS, i / COLUMNS), cell - Vector2(8, 8))
		if i == at:
			on.draw_rect(r, Color(GOLD, 0.28))
			on.draw_rect(r, GOLD, false, 4.0)
		_draw_picture(on, list[i], r.grow(-10.0))
	if found == list.size() and found > 0: # just for show
		on.draw_rect(Rect2(-544, -308, 536, 610), GOLD, false, 5.0)


## Its picture, or its shape in black if you haven't found it.
func _draw_picture(on: Control, kind: StringName, r: Rect2) -> void:
	var picture := picture_of(kind)
	var shade := Color.WHITE if _known(kind) else Color(0.0, 0.0, 0.0, 0.80)
	if picture == null:
		on.draw_circle(r.get_center(), minf(r.size.x, r.size.y) * 0.28, Color(INK, 0.35), true, -1.0, true)
		return
	var big := picture.get_size() * minf(r.size.x / picture.get_width(), r.size.y / picture.get_height())
	on.draw_texture_rect(picture, Rect2(r.get_center() - big * 0.5, big), false, shade)


## The right hand page: everything about the one you are on.
func _draw_one(on: Control) -> void:
	var list := _list()
	var kind: StringName = list[clampi(at, 0, list.size() - 1)]
	var one: Dictionary = Species.ALL[kind] if tab == 0 else Treasures.ALL[kind]
	var known := _known(kind)
	on.draw_rect(Rect2(34, -286, 498, 262), Color(0.70, 0.80, 0.76) if known else PAPER_DARK)
	on.draw_rect(Rect2(34, -286, 498, 262), INK, false, 4.0)
	_draw_picture(on, kind, Rect2(64, -278, 438, 246))
	on.draw_string(_marker, Vector2(36, 34), one.name if known else "Not found yet", HORIZONTAL_ALIGNMENT_LEFT, 498, 40, INK)
	var lines: Array[String] = []
	if tab == 0:
		if known:
			var best := Crew.of(self).best(kind)
			lines.append("Caught  %d" % best.count)
			lines.append("Heaviest  %s, %s" % [Species.in_words(best.best), "by you" if best.by == player.number else "by your mate"])
		lines.append("Lives  %s" % _where(one.lives))
		lines.append("Bites  %s" % WHEN[one.when])
		lines.append("Home  %s" % ("a tank" if one.home == &"tank" else "the pond"))
	else:
		if known:
			lines.append("Found by %s" % ("you" if Crew.of(self).treasure[kind].by == player.number else "your mate"))
		lines.append("From  %s" % String(Places.ALL[one.place].name).to_lower() if known else "Somewhere out there")
	var y := 82.0
	for l in lines:
		on.draw_multiline_string(_label, Vector2(38, y), l, HORIZONTAL_ALIGNMENT_LEFT, 494, 29, 2, INK)
		y += _label.get_multiline_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, 494, 29, 2).y + 5.0
	on.draw_multiline_string(_label, Vector2(38, maxf(y + 12.0, 226.0)), one.hint, HORIZONTAL_ALIGNMENT_LEFT, 494, 27, 2, RED if not known else FADED)


static func _where(lives: Array) -> String:
	var out: Array[String] = []
	for place: StringName in lives:
		out.append({&"lagoon": "the lagoon at home", &"open": "open sea"}.get(place, String(Places.ALL.get(place, {"name": "?"}).name).to_lower()))
	return ", ".join(out)


## The page that is turning, seen from the edge.
func _draw_flip(on: Control, half: Vector2) -> void:
	var t := smoothstep(0.0, 1.0, _flip)
	var x := cos(t * PI) * (half.x - 12.0) * _flip_way
	var lift := sin(t * PI) * 46.0
	var top := -half.y + 6.0
	var low := half.y - 9.0
	on.draw_colored_polygon(PackedVector2Array([Vector2(0, top), Vector2(x * 0.55, top - lift * 0.8), Vector2(x, top - lift), Vector2(x, low - lift * 0.4), Vector2(x * 0.55, low - lift * 0.2), Vector2(0, low)]), PAPER.darkened(0.10 * sin(t * PI)))
	on.draw_polyline(PackedVector2Array([Vector2(0, top), Vector2(x * 0.55, top - lift * 0.8), Vector2(x, top - lift), Vector2(x, low - lift * 0.4), Vector2(x * 0.55, low - lift * 0.2), Vector2(0, low)]), INK, 3.0, true)
