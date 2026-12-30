class_name Radio
extends Control
## The short-range radio, on a player's own screen: words come up out of the static letter by letter, stay a while and sink back
## into it.  Radio.of(who).hear([...])  is all there is to it.

signal silent ## that was all

const PACE := 27.0 ## letters a second
const STAYS := 2.3 ## seconds each line stays once it is all there
const NOISE := "~/\\|-_:.'*=+"
const WIDE := 780.0

var lines: Array[String] = [] ## what is still to come
var line := ""

var _letters := 0.0
var _left := 0.0
var _shows := 0.0
var _clock := 0.0
var _until_draw := 0.0
var _hiss: AudioStreamPlayer

@onready var hud: Hud = get_parent()
@onready var player: Player = hud.player


static func of(who: Player) -> Radio:
	return who.hud.get_node_or_null(^"Radio") as Radio if who.hud else null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func hear(what: Array) -> void:
	lines.assign(what)
	_next()
	if player == player.get_parent().get(&"player") or player.number == 0: # one loudspeaker is enough
		player.sounds.play("radio_call" if WorldSounds.versions(&"radio_call") else "radio", -12.0)
		_start_hiss()


func is_on() -> bool:
	return line != ""


func _next() -> void:
	line = lines.pop_front() if not lines.is_empty() else ""
	_letters = 0.0
	_left = line.length() / PACE + STAYS + line.length() * 0.016
	if line == "":
		if _hiss:
			_hiss.stop()
			player.sounds.play("radio_click", -12.0)
		silent.emit()


func _start_hiss() -> void:
	var made := WorldSounds.sound("radio_static")
	if made == null:
		return
	if _hiss == null:
		_hiss = AudioStreamPlayer.new()
		_hiss.volume_db = -20.0
		add_child(_hiss)
	_hiss.stream = made
	_hiss.play()


func _process(delta: float) -> void:
	_clock += delta
	_shows = move_toward(_shows, 1.0 if line != "" else 0.0, delta * 5.0)
	visible = _shows > 0.0
	if not visible:
		return
	if line != "":
		_letters += delta * PACE
		_left -= delta
		if _left <= 0.0:
			_next()
	_until_draw -= delta
	if _until_draw <= 0.0:
		_until_draw = 0.045
		queue_redraw()


## The strip lies over the middle of the screen's lower part, clear of what you hold and of the line that says what a button does.
func _draw() -> void:
	var wide := minf(size.x - 36.0, WIDE)
	var big := 27 if size.y > 560.0 else 22
	var room := wide - 92.0
	var words := Letters.break_up(line, big, room)
	var high := maxi(words.size(), 1) * Letters.high(big) * 0.98 + 34.0
	var at := Vector2((size.x - wide) * 0.5, size.y * (0.70 if size.y > 560.0 else 0.62) - high)
	var box := Rect2(at, Vector2(wide, high))
	var shake := Vector2(randf_range(-0.8, 0.8), 0.0)
	draw_rect(Rect2(box.position + shake, box.size), Color(0.05, 0.07, 0.08, 0.80 * _shows))
	for i in 5: # torn lines of static across it
		var y := box.position.y + randf() * high
		var x := box.position.x + randf() * wide * 0.8
		draw_line(Vector2(x, y), Vector2(x + randf_range(12.0, wide * 0.25), y), Color(Letters.PAPER, 0.10 * _shows), randf_range(1.0, 3.0))
	draw_line(box.position + shake, box.position + Vector2(wide, 0) + shake, Color(Letters.GOLD, 0.9 * _shows), 2.0)
	draw_line(box.position + Vector2(0, high) + shake, box.end + shake, Color(Letters.GOLD, 0.9 * _shows), 2.0)
	# how loud it is just now, as a row of bars
	var speaks := _letters < line.length()
	for i in 7:
		var tall := (6.0 + 20.0 * absf(sin(_clock * (7.0 + i * 1.7) + i * 2.0))) if speaks else randf_range(2.0, 6.0)
		var x := box.position.x + 18.0 + i * 6.0
		draw_line(Vector2(x, box.get_center().y - tall * 0.5), Vector2(x, box.get_center().y + tall * 0.5), Color(Letters.GOLD, _shows), 3.0)
	var left := int(_letters)
	var y := box.position.y + 16.0
	for part in words:
		if left <= 0:
			break
		var shown := part.substr(0, left)
		for i in mini(3, shown.length()): # the newest letters are still half noise
			var k := shown.length() - 1 - i
			if left <= part.length() and randf() < 0.75 and shown[k] != " ":
				shown[k] = NOISE[randi() % NOISE.length()]
		if randf() < 0.05 and shown.length() > 4: # and now and then one that was there drops out for a moment
			shown[randi() % shown.length()] = NOISE[randi() % NOISE.length()]
		Letters.write(self, shown, Vector2(box.position.x + 74.0, y) + shake, big, Color(Letters.PAPER, _shows), 0)
		left -= part.length() + 1
		y += Letters.high(big) * 0.98
