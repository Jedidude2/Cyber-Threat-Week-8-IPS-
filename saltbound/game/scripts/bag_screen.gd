class_name BagScreen
extends Control
## One person's bag, on their own part of the screen. The game goes on behind it.
##
## "bag" opens it at the page that was used last, and closes it again. While it is open the buttons work the page and not
## the person (see PlayerInput.in_list). Other things can open it as well:
##   BagScreen.open_store(who, chest, "Chest")      yours and theirs side by side, for anything that has "goods"
##   BagScreen.open_bench(who, &"workbench")        what can be made at that bench
##   BagScreen.of(who).show_page(page, "Trade")     any other BagPage, see bag_page.gd. It is freed when it closes

signal opened
signal closed

const TALL := Vector2(880, 1080) ## the two shapes it is laid out for. On a smaller screen it shrinks
const LOW := Vector2(1920, 540)
const BROAD := Vector2(1760, 1080) ## and this one for a page that is broad, where there is room for it
const TALL_SHEET := Rect2(24, 16, 832, 872)
const BROAD_SHEET := Rect2(100, 56, 1560, 860)
const LOW_SHEET := Rect2(400, 10, 1500, 520)
const HEM := Vector2(52, 50) ## how far in from the edge of the canvas the pages begin
const TABS := 60.0 ## how high the row of tabs is
const PAGES: Array[StringName] = [&"bag", &"make", &"wear"]
const TITLES: Dictionary[StringName, String] = {&"bag": "Bag", &"make": "Make", &"wear": "Wear"}

var open := false
var now := &"make" ## the page you see, or the one you saw last
var guest: BagPage ## somebody else's page, while it is up
var pointing := false ## the mouse was the last thing used, so its pointer shows
var low := false ## laid out long and low, for the top or bottom half of a screen

var _title := ""
var _slide := 0.0
var _turned := 0.0 # a page that has just come up slides in from this side
var _home := Vector2.ZERO
var _shrink := 1.0
var _warn_time := 0.0
var _until_refresh := 0.0
var _would := &"" # what a click would press
var _tab_at: Dictionary[StringName, Rect2] = {}

@onready var hud: Hud = get_parent()
@onready var player: Player = hud.player
@onready var sheet: Control = $Sheet
@onready var tabs: Control = $Sheet/Tabs
@onready var help: Label = $Sheet/Help
@onready var pointer: Control = $Pointer
@onready var make: CraftList = hud.get_node(^"CraftList")
@onready var pages: Dictionary[StringName, BagPage] = {&"bag": $Sheet/Pouch, &"make": make, &"wear": $Sheet/Wear}


static func of(who: Player) -> BagScreen:
	return who.hud.get_node_or_null(^"BagScreen") as BagScreen if who.hud else null


## Two grids side by side: yours, and what is in this. It needs a dictionary called "goods".
static func open_store(who: Player, owner_of_it: Node3D, title: String) -> void:
	var bag := of(who)
	if bag:
		var page: StorePage = (load("res://scenes/store_page.tscn") as PackedScene).instantiate()
		page.store = owner_of_it
		page.title = title
		bag.show_page(page, title)


## Opens the list of things to make at this bench.
static func open_bench(who: Player, bench: StringName) -> void:
	var bag := of(who)
	if bag:
		bag.make.only_at = bench
		bag.open_at(&"make", String(Catalogue.RECIPES.get(bench, {}).get("name", "Make")))


func _ready() -> void:
	for id in pages:
		_adopt(pages[id])
	sheet.draw.connect(_draw_sheet)
	tabs.draw.connect(_draw_tabs)
	pointer.draw.connect(_draw_pointer)
	player.needs.gave_out.connect(close)
	player.controls.device_changed.connect(_on_device)
	player.pockets.changed.connect(func() -> void: _until_refresh = 0.0)
	player.outfit.changed.connect(func() -> void: _until_refresh = 0.0)
	player.said.connect(func(text: String, seconds: float) -> void:
		if open: # the line for that is behind the bag
			say(text, minf(seconds, 3.5)))
	resized.connect(_fit)
	sheet.hide()
	pointer.hide()
	for kind: StringName in Catalogue.GOODS: # so that the game doesn't stop for them the first time you look
		Letters.picture(kind)
	for kind: StringName in Catalogue.RECIPES:
		Letters.picture(kind)
	if not make.is_node_ready(): # it lies over this, so it comes later
		await make.ready
	_fit()


func _adopt(page: BagPage) -> void:
	page.screen = self
	page.player = player
	if page != make:
		page.hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED: # the menu has opened
		close()


## The page that is up.
func page() -> BagPage:
	return guest if guest else pages[now]


# ---------------------------------------------------------------- opening and closing

func _can_open() -> bool:
	if player.mode == Player.Mode.DOWN:
		return false
	if player.mode != Player.Mode.WALK:
		player.say("Climb out of the water first", 2.5)
		player.sounds.play("cant", -19.0)
		return false
	return not player.builder.active


## Opens one of the three pages. "title" is what to call it, if not by its own name.
func open_at(which: StringName, title := "") -> void:
	if not open and not _can_open():
		return
	_title = title
	if open:
		_leave()
	now = which
	_come_up()


## Opens a page that somebody else made.
func show_page(one: BagPage, title: String) -> void:
	if not open and not _can_open():
		one.queue_free()
		return
	if open:
		_leave()
	guest = one
	_title = title
	one.name = "Guest"
	sheet.add_child(one)
	sheet.move_child(one, tabs.get_index())
	_adopt(one)
	_come_up()


func _come_up() -> void:
	if not open:
		open = true
		player.controls.in_list = true
		pointing = false
		hud.goal.hide()
		sound("bag_open", -17.0, "page")
		opened.emit()
	_warn_time = 0.0
	_fit()
	page().show()
	page().enter()
	_until_refresh = 0.1
	tabs.queue_redraw()
	_show_help()


func _leave() -> void:
	page().leave()
	if guest:
		guest.queue_free()
		guest.hide()
		guest = null
	elif now != &"make":
		pages[now].hide()
	if now == &"make":
		make.only_at = &""


func close() -> void:
	if not open:
		return
	open = false
	_leave()
	player.controls.in_list = false
	hud.goal.visible = player.goals.now != ""
	pointer.hide()
	closed.emit()


func _put_away() -> void:
	sound("bag_close", -18.0, "page", 0.9)
	close()


func turn(by: int) -> void:
	if guest or _title != "": # a locker or a bench has no other pages
		return
	_leave()
	now = PAGES[posmod(PAGES.find(now) + by, PAGES.size())]
	_turned = signf(by)
	player.sounds.play("page", -22.0)
	_come_up()


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	if open:
		if player.mode in [Player.Mode.SWIM, Player.Mode.DOWN]:
			close()
		else:
			_listen(delta)
	elif not player.builder.active and player.controls.take(&"bag", 0.3):
		open_at(now)
	_slide = move_toward(_slide, 1.0 if open else 0.0, delta * 9.0)
	sheet.visible = _slide > 0.0
	make.list.visible = sheet.visible and page() == make
	if not sheet.visible:
		return
	hud.hints.hide() # they would show beside it
	if open:
		hud.goal.hide()
	_turned = move_toward(_turned, 0.0, delta * 8.0)
	_place()
	_warn_time -= delta
	if _warn_time < 0.0 and _warn_time + delta >= 0.0:
		_show_help()
	_until_refresh -= delta
	if _until_refresh <= 0.0 and open:
		_until_refresh = 0.2
		page().refresh()
		if _warn_time <= 0.0:
			_show_help()


func _listen(delta: float) -> void:
	var c := player.controls
	if c.take(&"bag", 0.3, true) or (c.take(&"crouch", 0.3, true) and not page().back()):
		_put_away()
		return
	var by := int(c.take(&"page_next", 0.3, true)) - int(c.take(&"page_last", 0.3, true))
	if by != 0:
		turn(by)
	_move_pointer(c.take_pointer())
	var wheel := c.take_wheel()
	if wheel != 0:
		page().wheel(wheel)
	var way := c.list_way(delta)
	if way != Vector2i.ZERO:
		_hide_pointer()
		page().step(way)
	if c.take(&"use_tool", 0.3, true):
		if pointing:
			_click()
		else:
			page().press(&"main")
	elif c.take(&"jump", 0.3, true):
		page().press(&"main")
	elif c.take(&"aim", 0.3, true):
		page().press(&"second")
	elif c.take(&"drop", 0.3, true):
		page().press(&"third")


func sound(title: String, loud: float, instead: String, pitch := 1.0) -> void:
	player.sounds.play(title if WorldSounds.versions(title) > 0 else instead, loud, 0.05, pitch)


# ---------------------------------------------------------------- the pointer

func _move_pointer(by: Vector2) -> void:
	if by == Vector2.ZERO:
		return
	if not pointing:
		pointing = true
		pointer.show()
		if pointer.position == Vector2.ZERO or not Rect2(Vector2.ZERO, size).has_point(pointer.position):
			pointer.position = sheet.position + sheet.size * _shrink * 0.5
		_show_help()
	var dots := get_tree().root.get_final_transform().get_scale().y # of the real screen, for one of these
	pointer.position = (pointer.position + by / maxf(dots, 0.1) * Settings.mouse_speed).clamp(Vector2.ZERO, size - Vector2(6, 6))
	_would = &""
	for tab in _tab_at:
		if _tab_at[tab].has_point((pointer.position - sheet.position) / _shrink - tabs.position):
			_would = tab
	if _would == &"":
		_would = page().point((pointer.position - sheet.position) / _shrink - _corner())
	tabs.queue_redraw()


func _hide_pointer() -> void:
	if pointing:
		pointing = false
		pointer.hide()
		_would = &""
		if page().card:
			page().card.hot = &""
		tabs.queue_redraw()
		_show_help()


func _on_device() -> void:
	if player.controls.using_controller:
		_hide_pointer()
	tabs.queue_redraw()
	if open:
		page().refresh()
	_show_help()


func _click() -> void:
	if _would in PAGES:
		if _would != now or guest:
			turn(PAGES.find(_would) - PAGES.find(now))
	elif _would != &"":
		page().press(_would)


# ---------------------------------------------------------------- the line at the bottom

## Says why not.
func refuse(words: String) -> void:
	player.sounds.play("cant", -19.0)
	player.controls.rumble(0.0, 0.3, 0.07)
	say(words, 2.5, Letters.WARN)


func say(words: String, seconds := 2.5, colour := Letters.GOLD) -> void:
	help.text = words
	help.add_theme_color_override(&"font_color", colour)
	_warn_time = seconds


func _show_help() -> void:
	if _warn_time > 0.0:
		return
	help.text = page().words()
	help.add_theme_color_override(&"font_color", Letters.PAPER)


## What to call a button. which: main, second or third.
func button(which: StringName) -> String:
	var c := player.controls
	match which:
		&"main": return c.button_name(&"use_tool" if pointing else &"jump")
		&"second": return c.button_name(&"aim")
	return c.button_name(&"drop")


# ---------------------------------------------------------------- where everything goes

func _corner() -> Vector2:
	return HEM + Vector2(0, TABS)


func _fit() -> void:
	if not make.is_node_ready() or size.x < 1.0 or size.y < 1.0:
		return
	low = size.x > size.y * 2.3
	var broad := guest != null and guest.broad and not low and size.x > size.y * 1.3
	var room := LOW if low else (BROAD if broad else TALL)
	_shrink = minf(1.0, minf(size.x / room.x, size.y / room.y))
	var box := LOW_SHEET if low else (BROAD_SHEET if broad else TALL_SHEET)
	var own := guest.sheet_for(size / _shrink, low) if guest else Rect2()
	if own.has_area():
		box = own
	sheet.scale = Vector2(_shrink, _shrink)
	sheet.size = box.size
	_home = box.position * _shrink
	if own.has_area():
		pass # it knows where it wants to be
	elif low:
		_home.x = maxf(size.x - (LOW.x - LOW_SHEET.position.x) * _shrink, 0.0)
	elif size.x < 1300.0 or broad: # half a screen: in the middle of it
		_home.x = (size.x - box.size.x * _shrink) * 0.5
	var inner := box.size - HEM * 2.0
	tabs.position = HEM - Vector2(0, 6)
	tabs.size = Vector2(inner.x, TABS)
	if low: # there is no room for a line at the bottom
		help.position = Vector2(HEM.x + 560.0, HEM.y - 2.0)
		help.size = Vector2(inner.x - 560.0, 44)
		help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		help.position = Vector2(HEM.x, box.size.y - HEM.y - 34.0)
		help.size = Vector2(inner.x, 40)
		help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pointer.scale = Vector2(_shrink, _shrink)
	var space := inner - Vector2(0, TABS + (0.0 if low else 42.0))
	for one: BagPage in pages.values() + ([guest] if guest else []):
		if one != make:
			one.position = _corner()
			one.size = space
		one.lay_out(space, low)
	_place()
	sheet.queue_redraw()
	tabs.queue_redraw()


func _place() -> void:
	var off := pow(1.0 - _slide, 2.0)
	sheet.position = _home + Vector2(-90.0 * off, 0.0) * _shrink
	sheet.modulate.a = _slide
	var one := page()
	var shift := Vector2(46.0 * _turned * absf(_turned), 0.0)
	if one == make:
		make.list.position = sheet.position + (_corner() + shift) * _shrink
		make.list.scale = sheet.scale
		make.list.modulate.a = _slide * (1.0 - absf(_turned) * 0.8)
	else:
		one.position = _corner() + shift
		one.modulate.a = 1.0 - absf(_turned) * 0.8


# ---------------------------------------------------------------- drawing

static var _canvas: StyleBoxTexture

func _draw_sheet() -> void:
	if _canvas == null:
		_canvas = BagCard.patch(&"ui_canvas", 72)
	sheet.draw_style_box(_canvas, Rect2(Vector2.ZERO, sheet.size))


func _draw_tabs() -> void:
	_tab_at.clear()
	if guest or _title != "":
		Letters.write(tabs, _title, Vector2(4, -4), 46, Letters.GOLD, 14, Letters.LEFT, true)
		return
	var c := player.controls
	var x := 2.0
	x += Letters.key(tabs, c.button_name(&"page_last"), Vector2(x, 9), 32.0) + 12.0
	for tab in PAGES:
		var long := Letters.wide(TITLES[tab], 38, true) + 44.0
		var box := Rect2(x, 0, long, 50)
		_tab_at[tab] = box
		if tab == now:
			tabs.draw_style_box(BagCard.paper(), box.grow_individual(4, 4, 4, 6))
			Letters.write(tabs, TITLES[tab], Vector2(box.get_center().x, 1), 38, Letters.INK, 0, Letters.MIDDLE, true)
		else:
			Letters.write(tabs, TITLES[tab], Vector2(box.get_center().x, 2), 36, Letters.GOLD if _would == tab else Color(Letters.PAPER, 0.85), 10, Letters.MIDDLE, true)
		x += long + 6.0
	Letters.key(tabs, c.button_name(&"page_next"), Vector2(x + 8.0, 9), 32.0)


func _draw_pointer() -> void:
	pointer.draw_texture_rect(Letters.sheet(&"ui_pointer"), Rect2(-6, -5, 60, 60), false)
