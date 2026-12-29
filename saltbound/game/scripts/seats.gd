class_name Seats
extends Control
## Who holds what, and who is playing. It lies over the whole screen, and shows a card when there is something to ask.
##
## The first player plays with whatever they touch first. From then on a controller is somebody's or it is nobody's, and
## nobody's controller never moves anyone. Press a button on it, and a card asks whose it is:
##   Start   joins as the second player at once        A   does the same from the card        B   gives it to the first player
## The menu has a line for it as well. When somebody's controller is gone the game stops until there is another one.

enum Card { NONE, OFFER, WAIT, UNPLUGGED }

const OFFER_TIME := 9.0 ## seconds the card stays up when nobody answers
const PUSHED := 0.6 ## a stick pushed this far counts as touching something

@export var world: World

var card := Card.NONE
var offered := -1 ## the controller that the card is about
var lost: Player = null ## who is without a controller

var _known := false # the first player has touched something, so it is clear what they play with
var _asker := -1 # who chose "Second player" in the menu: a controller, or -1 for the keyboard
var _left := 0.0
var _awake := -1 # the controller that pressed Play on the web page

@onready var shade: ColorRect = $Shade
@onready var box: Control = $Box
@onready var title: Label = %CardTitle
@onready var lines: Label = %CardLines


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_show(Card.NONE)
	Input.joy_connection_changed.connect(_on_plugged)
	world.menu.second_pressed.connect(_on_second_pressed)
	world.went_out.connect(_on_went_out)


## The player who has this controller in their hands, if anyone does.
func holder_of(controller: int) -> Player:
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if who.controls.has_controller(controller):
			return who
	return null


func _process(delta: float) -> void:
	if card == Card.OFFER:
		_left -= delta
		if _left <= 0.0:
			_show(Card.NONE)
	if _awake >= 0 and world.started():
		_know(_awake)
		_awake = -1


# ---------------------------------------------------------------- everything anyone presses comes by here first

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_from_a_controller(event)
	elif event is InputEventKey or event is InputEventMouseButton:
		_from_the_keys(event)


func _from_a_controller(event: InputEvent) -> void:
	var id := event.device
	var press := (event as InputEventJoypadButton).button_index if event is InputEventJoypadButton and event.is_pressed() else JOY_BUTTON_INVALID
	if not world.started(): # the web page still shows its title
		_awake = id if press != JOY_BUTTON_INVALID else _awake
		return
	var holder := holder_of(id)
	match card:
		Card.WAIT:
			_swallow()
			if press == JOY_BUTTON_INVALID:
				return
			if id != _asker: # a spare one of the first player's will do as well
				_sit_down(PlayerInput.Kind.CONTROLLER, id)
			elif press == JOY_BUTTON_B:
				_show(Card.NONE)
			return
		Card.UNPLUGGED:
			_swallow()
			if press == JOY_BUTTON_INVALID:
				return
			if holder == null or holder == lost:
				_hand_over(id)
			elif press == JOY_BUTTON_B:
				_go_on_alone()
			return
	if holder:
		return
	if not _known and world.players.size() == 1 and world.player.controls.kind == PlayerInput.Kind.ANYTHING and world.player.controls.claimed.is_empty():
		if press != JOY_BUTTON_INVALID or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > PUSHED):
			_know(id)
			return # and what they pressed does what it always did
	_swallow()
	if press == JOY_BUTTON_INVALID or world.players.size() > 1:
		return
	if press == JOY_BUTTON_START or (card == Card.OFFER and offered == id and press == JOY_BUTTON_A):
		_sit_down(PlayerInput.Kind.CONTROLLER, id)
	elif card == Card.OFFER and offered == id and press == JOY_BUTTON_B:
		world.player.controls.claim(id)
		_show(Card.NONE)
	else:
		_offer(id)


func _from_the_keys(event: InputEvent) -> void:
	if not world.started() or not event.is_pressed() or event.is_echo():
		return
	match card:
		Card.WAIT:
			_swallow()
			if event.is_action_pressed(&"ui_cancel"):
				_show(Card.NONE)
			elif _asker >= 0 and event is InputEventKey:
				_sit_down(PlayerInput.Kind.KEYBOARD)
		Card.UNPLUGGED:
			_swallow()
			if not event is InputEventKey:
				return
			var other := world.mouse_holder()
			if other == null or other == lost:
				_hand_over(-1)
			elif event.is_action_pressed(&"ui_cancel") or (event as InputEventKey).physical_keycode == KEY_BACKSPACE:
				_go_on_alone()
		_:
			_known = true


func _swallow() -> void:
	get_viewport().set_input_as_handled()


func _know(controller: int) -> void:
	if not _known and world.player.controls.kind == PlayerInput.Kind.ANYTHING:
		world.player.controls.claim(controller)
	_known = true


# ---------------------------------------------------------------- sitting down and getting up

func _offer(controller: int) -> void:
	offered = controller
	_left = OFFER_TIME
	_show(Card.OFFER)


## "Second player" in the menu. The next press on something else joins, or with two players the second one leaves.
func _on_second_pressed() -> void:
	if world.players.size() > 1:
		world.menu.close()
		world.go_out()
		return
	_asker = world.menu.pad.pad
	_show(Card.WAIT)


func _sit_down(kind: PlayerInput.Kind, controller := -1) -> void:
	_show(Card.NONE)
	_known = true
	var first := world.player.controls
	if kind == PlayerInput.Kind.KEYBOARD: # the first player keeps the controller, and that is all
		first.controller = _asker
		first.kind = PlayerInput.Kind.CONTROLLER
	else:
		first.claimed.erase(controller)
		if first.using_controller and first.claimed.is_empty(): # they handed over the only one, so the keyboard is theirs now
			first.using_controller = false
			first.device_changed.emit()
	if world.menu.visible:
		world.menu.close()
	world.come_in(kind, maxi(controller, 0))


## With one player left, the keyboard and their own controller are both theirs again.
func _on_went_out() -> void:
	var first := world.player.controls
	if first.kind == PlayerInput.Kind.CONTROLLER:
		first.claimed.assign([first.controller])
	first.kind = PlayerInput.Kind.ANYTHING


# ---------------------------------------------------------------- a controller that is gone

func _on_plugged(controller: int, there: bool) -> void:
	if there:
		if card == Card.UNPLUGGED:
			_hand_over(controller)
		elif OS.has_feature("web") and _known and world.players.size() == 1 and holder_of(controller) == null:
			_offer(controller) # a browser only shows a controller once a button is pressed, and keeps that press to itself
		return
	if card == Card.OFFER and offered == controller:
		_show(Card.NONE)
	var who := holder_of(controller)
	if who == null or not who in world.players:
		return
	var in_use := who.controls.kind == PlayerInput.Kind.CONTROLLER or (who.controls.using_controller and who.controls.pads().has(controller))
	who.controls.claimed.erase(controller)
	if in_use:
		lost = who
		get_tree().paused = true
		_show(Card.UNPLUGGED)


## Another controller for whoever lost theirs, or the keyboard if it is -1.
func _hand_over(controller: int) -> void:
	var c := lost.controls
	if controller >= 0:
		c.claim(controller)
	elif c.kind == PlayerInput.Kind.CONTROLLER:
		c.kind = PlayerInput.Kind.KEYBOARD
	c.using_controller = controller >= 0
	c.device_changed.emit()
	_go_on()


func _go_on_alone() -> void:
	if lost.number == 0:
		world.swap_places() # the first player's place is the one that stays
	world.go_out()
	_go_on()


func _go_on() -> void:
	lost = null
	_show(Card.NONE)
	get_tree().paused = world.menu.visible
	for who in world.players:
		who.controls.start_fresh()


# ---------------------------------------------------------------- the card

func _show(which: Card) -> void:
	card = which
	box.visible = card != Card.NONE
	shade.visible = card == Card.UNPLUGGED or card == Card.WAIT
	world.menu.pad.set_process(not shade.visible) # the menu under the card stands still
	match card:
		Card.OFFER:
			title.text = "Another controller"
			lines.text = "Press %s to join as the second player\nPress %s to use this controller yourself" % [_name(JOY_BUTTON_A, offered), _name(JOY_BUTTON_B, offered)]
			_put(Rect2(Vector2.ZERO, size), Vector2(1.0, 1.0))
		Card.WAIT:
			title.text = "Second player"
			if _asker >= 0:
				lines.text = "Press a button on the other controller,\nor any key on the keyboard\n\n%s  back" % _name(JOY_BUTTON_B, _asker)
			else:
				lines.text = "Press a button on the other controller\n\nEscape  back"
			_put(Rect2(Vector2.ZERO, size), Vector2(0.5, 0.5))
		Card.UNPLUGGED:
			title.text = "Controller unplugged"
			lines.text = "Plug it in again, or press A on another one"
			var other := world.mouse_holder()
			if other == null or other == lost:
				lines.text += "\nAny key goes on with the keyboard"
			if world.players.size() > 1:
				var stays := world.players[1 - lost.number].controls
				lines.text += "\n\n%s  the other player goes on alone" % (_name(JOY_BUTTON_B, stays.controller) if stays.kind == PlayerInput.Kind.CONTROLLER else "Backspace")
			_put(Rect2(lost.hud.position, lost.hud.size) if lost.hud else Rect2(Vector2.ZERO, size), Vector2(0.5, 0.5))


func _name(button: JoyButton, controller: int) -> String:
	return PlayerInput.pad_name(button, controller)


## lean: 0, 0 is the top left of the place, and 1, 1 the bottom right.
func _put(place: Rect2, lean: Vector2) -> void:
	box.reset_size()
	var big := box.get_combined_minimum_size()
	var small := minf(1.0, (place.size.x - 40.0) / maxf(big.x, 1.0))
	box.scale = Vector2.ONE * small
	var space := place.grow(-44.0 if lean != Vector2(0.5, 0.5) else 0.0)
	box.position = space.position + (space.size - big * small) * lean
