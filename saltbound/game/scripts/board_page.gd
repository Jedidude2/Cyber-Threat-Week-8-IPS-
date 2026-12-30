class_name BoardPage
extends BagPage
## Three notes pinned to a board, on the screen of whoever reads them. Go to one and take it. While a job is on it shows the note
## you have, and you can let it go. With "desk" set it is the one note on Ines Marrow's desk instead.

const GAP := 26.0

var board: Node3D ## what they stand at. They may not walk away from it
var desk := false
var at := 0 ## the note they are on

var _notes: Array[Dictionary] = []
var _where: Array[Rect2] = []
var _lift: Array[float] = [0.0, 0.0, 0.0]
var _sure := 0.0 # seconds left to press again
var _gone := 0.0 # it has been taken, and the page closes in a moment
var _low := false


static func open_for(who: Player, from: Node3D, at_the_desk := false) -> void:
	var bag := BagScreen.of(who)
	if bag == null:
		return
	var page := BoardPage.new()
	page.name = "BoardPage"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.board = from
	page.desk = at_the_desk
	page.broad = true
	bag.show_page(page, "On the harbour desk" if at_the_desk else "Work going")


func enter() -> void:
	_look()
	Jobs.of(player).board_changed.connect(_look)
	player.sounds.play("page", -19.0)


## Your mate may have let the job go, taken one or been paid for it while you read.
func refresh() -> void:
	if _gone <= 0.0:
		_look()


## The number of the note you are on, or -1.
func _on_now() -> int:
	return int(_notes[at].get("id", 0)) if at < _notes.size() else -1


func _look() -> void:
	var jobs := Jobs.of(player)
	_notes.clear()
	if jobs.current and _gone <= 0.0:
		_notes.append(jobs.current.offer)
	elif desk:
		if not jobs.desk.is_empty():
			_notes.append(jobs.desk)
	else:
		_notes.append_array(jobs.offers)
	at = clampi(at, 0, maxi(_notes.size() - 1, 0))
	if screen:
		lay_out(size, _low)


func lay_out(space: Vector2, low: bool) -> void:
	_low = low
	_where.clear()
	var many := maxi(_notes.size(), 1)
	if space.x > space.y * 1.15: # side by side
		var wide := minf((space.x - GAP * 2.0) / 3.0, space.y * (1.5 if low else 0.9))
		var from := (space.x - wide * many - GAP * (many - 1)) * 0.5
		for i in many:
			_where.append(Rect2(from + i * (wide + GAP), 4.0, wide, space.y - 8.0))
	else: # one above the other
		var high := (space.y - GAP * 2.0) / 3.0 if many > 1 else space.y * 0.6
		for i in many:
			_where.append(Rect2(0.0, i * (high + GAP), space.x, high))
	queue_redraw()


func _process(delta: float) -> void:
	if screen == null or not screen.open or screen.page() != self:
		return
	if is_instance_valid(board) and board.global_position.distance_to(player.global_position) > JobBoard.REACH + 1.0:
		screen.close()
		return
	_sure -= delta
	for i in 3:
		_lift[i] = move_toward(_lift[i], 1.0 if i == at else 0.0, delta * 7.0)
	if _gone > 0.0:
		_gone -= delta
		if _gone <= 0.0:
			screen.close()
			return
	queue_redraw()


func step(way: Vector2i) -> void:
	if _notes.size() < 2 or _gone > 0.0:
		return
	var by := way.x if absi(way.x) > absi(way.y) else way.y
	var to := clampi(at + signi(by), 0, _notes.size() - 1)
	if to != at:
		at = to
		player.sounds.play("tick", -26.0)


func point(spot: Vector2) -> StringName:
	for i in mini(_where.size(), _notes.size()):
		if _where[i].has_point(spot):
			if i != at:
				at = i
				player.sounds.play("tick", -30.0)
			return &"main"
	return &""


func press(which: StringName) -> void:
	var jobs := Jobs.of(player)
	if _notes.is_empty() or _gone > 0.0:
		return
	var was := _on_now()
	_look()
	if _on_now() != was: # it has just changed under your hands, so read it first
		return
	if jobs.current:
		if which == &"third":
			if _sure > 0.0:
				_sure = 0.0
				jobs.give_up()
				screen.sound("note_pin", -14.0, "page", 0.8)
				_look()
			else:
				_sure = 3.0
				screen.say("Press %s again to let it go" % screen.button(&"third"), 3.0)
		elif which == &"main":
			screen.refuse("One job at a time. Finish this one, or let it go")
		return
	if which != &"main":
		return
	var note := _notes[at]
	if (jobs.take_desk(player) if desk else jobs.take(at, player)):
		_notes = [note]
		_gone = 0.75
		at = 0
		lay_out(size, _low)
		screen.sound("note_take", -12.0, "page", 1.1)
		player.controls.rumble(0.15, 0.3, 0.08)
		screen.say("It's yours", 1.0)


func words() -> String:
	var c := player.controls
	if Jobs.of(player).current and _gone <= 0.0:
		return "[%s]  let it go      [%s]  back" % [screen.button(&"third"), c.button_name(&"crouch")]
	if _notes.is_empty():
		return "Nothing today. New notes go up in the morning"
	return "[%s]  take it      [%s]  back" % [screen.button(&"main"), c.button_name(&"crouch")]


func _draw() -> void:
	JobNote.board(self, Rect2(-Vector2(38, 96), size + Vector2(76, 176 if not _low else 128)))
	if _notes.is_empty():
		Letters.write(self, "Nothing today", Vector2(size.x * 0.5, size.y * 0.4), 46, Letters.PAPER, 12, Letters.MIDDLE, true)
	for i in mini(_notes.size(), _where.size()):
		if i != at:
			JobNote.draw(self, _where[i], _notes[i], _lift[i])
	if at < mini(_notes.size(), _where.size()):
		var up := _lift[at]
		var r := _where[at]
		if _gone > 0.0: # off the board and towards you
			var t := 1.0 - _gone / 0.75
			r = Rect2(r.position + Vector2(0, -60.0 * t * t), r.size)
			up = 1.0 + t
		JobNote.draw(self, r, _notes[at], up)
