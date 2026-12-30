class_name NamePage
extends BagPage
## What is your ship called? A dozen names to pick from, or one of your own: typed on the keyboard, or put together letter by letter
## with a controller. What you are on is painted on the board at the top, the way it will hang over your berth.

const NAMES: Array[String] = ["Second Wind", "Long Way Home", "Lucky Splinter", "Bread and Butter", "Kookaburra", "Northern Star",
	"Unsinkable II", "Salt and Vinegar", "The Wet Sock", "Magpie", "Plan B", "Petrel"]
const KEYS: Array[String] = ["ABCDEFGHI", "JKLMNOPQR", "STUVWXYZ'", "0123456789"]
const OWN := "One of your own"
const GAP := 8.0

var them: Node3D ## who paints it. You may not walk away from them
var run: SupplyRun
var typing := false
var typed := ""

var _at := 0
var _key := Vector2i.ZERO
var _rows: Array[Rect2] = []
var _keys: Array[Dictionary] = [] # {"box", "says"}
var _board := Rect2()
var _low := false
var _clock := 0.0


static func open_for(who: Player, from: Node3D, of_run: SupplyRun) -> void:
	var bag := BagScreen.of(who)
	if bag == null:
		return
	var page := NamePage.new()
	page.name = "NamePage"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.them = from
	page.run = of_run
	page.broad = true
	page.typed = Town.of(who).ship_name
	bag.show_page(page, "What is she called?")


func enter() -> void:
	_at = maxi(NAMES.find(typed), 0)
	player.sounds.play("page", -19.0)
	queue_redraw()


func lay_out(space: Vector2, low: bool) -> void:
	_low = low
	var high := 96.0 if low else 150.0
	_board = Rect2(space.x * 0.5 - minf(space.x * 0.42, 420.0), 0.0, minf(space.x * 0.84, 840.0), high)
	var across := 2 if space.x < 760.0 else 3
	var many := NAMES.size() + 1
	var down := ceili(many / float(across))
	var top := high + (14.0 if low else 30.0)
	var tall := minf((space.y - top) / down - GAP, 62.0)
	var wide := (space.x - GAP * (across - 1)) / across
	_rows.clear()
	for i in many:
		_rows.append(Rect2((i % across) * (wide + GAP), top + (i / across) * (tall + GAP), wide, tall))
	_keys.clear()
	var each := minf((space.x - GAP * 9.0) / 10.0, 92.0)
	var key_high := minf((space.y - top) / 5.0 - GAP, 62.0)
	var left := (space.x - each * 10.0 - GAP * 9.0) * 0.5
	for y in 4:
		for x in KEYS[y].length():
			_keys.append({"box": Rect2(left + x * (each + GAP), top + y * (key_high + GAP), each, key_high), "says": KEYS[y][x], "at": Vector2i(x, y)})
	var y4 := top + 4 * (key_high + GAP)
	var part := each * 3.0 + GAP * 2.0
	for i in 3:
		_keys.append({"box": Rect2(left + i * (part + GAP + each * 0.5), y4, part, key_high), "says": ["Space", "Rub out", "Paint it"][i], "at": Vector2i(i, 4)})
	queue_redraw()


func _process(delta: float) -> void:
	if screen == null or not screen.open or screen.page() != self:
		return
	if is_instance_valid(them) and them.global_position.distance_to(player.global_position) > 6.0:
		screen.close()
		return
	_clock += delta
	queue_redraw()


## The keyboard writes straight into the board, as long as you are writing.
func _input(event: InputEvent) -> void:
	if not typing or screen == null or not screen.open or screen.page() != self or not event is InputEventKey or player.controls.using_controller:
		return
	var k := event as InputEventKey
	get_viewport().set_input_as_handled()
	if not k.pressed:
		return
	match k.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_paint_it()
		KEY_BACKSPACE:
			_rub_out()
		KEY_ESCAPE:
			back()
		_:
			if k.unicode >= 32 and k.unicode < 0x250:
				_type(char(k.unicode))


func _type(letter: String) -> void:
	if typed.length() >= SupplyRun.NAMES or (letter == " " and (typed == "" or typed.ends_with(" "))):
		screen.refuse("" if letter == " " else "There is no more room on the board")
		return
	if player.controls.using_controller or letter.length() > 1: # small letters after the first one of each word
		letter = letter.to_upper() if typed == "" or typed.ends_with(" ") else letter.to_lower()
	typed += letter
	player.sounds.play("tick", -20.0)
	queue_redraw()


func _rub_out() -> void:
	if typed != "":
		typed = typed.left(-1)
		player.sounds.play("tick", -24.0)
		queue_redraw()


func _paint_it() -> void:
	var called := typed.strip_edges() if typing else NAMES[_at]
	if called == "":
		screen.refuse("She has to be called something")
		return
	run.name_her(called)
	screen.sound("note_pin", -12.0, "page", 1.1)
	player.controls.rumble(0.2, 0.35, 0.1)
	player.say("The %s. They'll paint it on the board over your berth" % called if not called.to_lower().begins_with("the ") else "%s. They'll paint it on the board over your berth" % called, 5.0)
	screen.close()


func step(way: Vector2i) -> void:
	player.sounds.play("tick", -26.0)
	if not typing:
		var across := 2 if _rows.size() > 2 and _rows[2].position.y > _rows[0].position.y + 1.0 else 3
		var to := _at + way.x + way.y * across
		_at = clampi(to, 0, NAMES.size())
	else:
		var y := clampi(_key.y + signi(way.y), 0, 4)
		var room := KEYS[y].length() if y < 4 else 3
		if y != _key.y and (y == 4 or _key.y == 4): # from ten keys to three, and back
			_key.x = clampi(_key.x * 3 / 10 if y == 4 else _key.x * 10 / 3, 0, room - 1)
		_key = Vector2i(posmod(_key.x + signi(way.x), room), y)
	queue_redraw()


func point(spot: Vector2) -> StringName:
	if typing:
		for k in _keys:
			if (k.box as Rect2).has_point(spot):
				_key = k.at
				return &"main"
		return &""
	for i in _rows.size():
		if _rows[i].has_point(spot):
			_at = i
			return &"main"
	return &""


func press(which: StringName) -> void:
	if not typing:
		if which != &"main":
			return
		if _at < NAMES.size():
			_paint_it()
		else:
			typing = true
			if NAMES.has(typed):
				typed = ""
			player.sounds.play("page", -20.0)
			queue_redraw()
		return
	match which:
		&"main":
			if _key.y < 4:
				_type(KEYS[_key.y][_key.x])
			elif _key.x == 0:
				_type(" ")
			elif _key.x == 1:
				_rub_out()
			else:
				_paint_it()
		&"third":
			_rub_out()


func back() -> bool:
	if not typing:
		return false
	typing = false
	player.sounds.play("page", -22.0)
	queue_redraw()
	return true


func words() -> String:
	var c := player.controls
	if typing:
		if c.using_controller:
			return "[%s]  this letter      [%s]  rub out      [%s]  back" % [screen.button(&"main"), screen.button(&"third"), c.button_name(&"crouch")]
		return "Type it      [Enter]  paint it      [Esc]  back"
	return "[%s]  paint it on the board      [%s]  not now" % [screen.button(&"main"), c.button_name(&"crouch")]


func _draw() -> void:
	var called := typed if typing else (NAMES[_at] if _at < NAMES.size() else "...")
	_plank(_board)
	var big := Letters.fitting(called if called != "" else " ", 62 if not _low else 46, _board.size.x - 90.0, true)
	var caret := "|" if typing and fmod(_clock, 1.0) < 0.55 else ""
	var mid := _board.get_center()
	Letters.write(self, called + caret, Vector2(mid.x, mid.y - Letters.high(big, true) * 0.5), big, Letters.PAPER, 0, Letters.MIDDLE, true)
	if typing:
		for k in _keys:
			var here: bool = k.at == _key
			var box: Rect2 = k.box
			draw_style_box(BagCard.paper(), box.grow(3.0 if here else 0.0))
			if here:
				draw_rect(box.grow(1.0), Color(Letters.GOLD, 0.45))
			Letters.write(self, k.says, Vector2(box.get_center().x, box.get_center().y - Letters.high(28) * 0.5), Letters.fitting(k.says, 28, box.size.x - 10.0), Letters.INK, 0, Letters.MIDDLE)
		return
	for i in _rows.size():
		var box := _rows[i]
		var says := NAMES[i] if i < NAMES.size() else OWN
		if i == _at:
			draw_style_box(BagCard.paper(), box.grow(3.0))
		Letters.write(self, says, Vector2(box.get_center().x, box.get_center().y - Letters.high(28) * 0.5), Letters.fitting(says, 28, box.size.x - 20.0), Letters.INK if i == _at else (Letters.GOLD if i == NAMES.size() else Letters.PAPER), 0 if i == _at else 8, Letters.MIDDLE)


## The board itself: three planks, a nail in each corner.
func _plank(box: Rect2) -> void:
	draw_rect(box.grow(5.0), Letters.INK)
	for i in 3:
		var strip := Rect2(box.position.x, box.position.y + i * box.size.y / 3.0, box.size.x, box.size.y / 3.0 - 2.0)
		draw_rect(strip, [Color(0.15, 0.31, 0.36), Color(0.13, 0.28, 0.33), Color(0.16, 0.33, 0.38)][i])
	for x: float in [0.0, 1.0]:
		for y: float in [0.0, 1.0]:
			draw_circle(box.position + Vector2(lerpf(16.0, box.size.x - 16.0, x), lerpf(16.0, box.size.y - 16.0, y)), 4.5, Letters.INK)
