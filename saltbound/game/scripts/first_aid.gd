class_name FirstAid
extends Node
## Bandages. The "heal" button wraps one round your hand, and over the next few seconds you get your health back.

const HEALS := 35.0 ## health that one bandage gives back
const TAKES := 5.0 ## over this many seconds
const WRAP := 1.6 ## seconds your hands are busy with it

var left := 0.0 ## health still to come
var busy := 0.0 ## seconds your hands still need

@onready var player: Player = get_parent()


func _ready() -> void:
	await player.ready # the parts of a player are ready before the player is
	player.needs.gave_out.connect(stop)
	player.needs.hurt.connect(func(_amount: float) -> void:
		if busy > 0.0 and player.mode == Player.Mode.SWIM: # a bite tears it off
			busy = 0.0)


func _physics_process(delta: float) -> void:
	if player.controls.take(&"heal", 0.2):
		var why := bind_up()
		if why != "":
			player.say(why, 3.0)
			player.sounds.play("cant", -19.0)
	busy = maxf(busy - delta, 0.0)
	if left > 0.0:
		var some := minf(HEALS / TAKES * delta, left)
		left -= some
		player.needs.health = minf(player.needs.health + some, 100.0)
		if player.needs.health >= 100.0:
			left = 0.0


## Uses up one bandage. Says why not if it can't be done.
func bind_up() -> String:
	if left > 0.0:
		return "You are wrapped up already"
	if player.needs.health > 99.0:
		return "You are not hurt"
	if player.pockets.have(&"bandage") < 1:
		return "You have no bandage. Cloth and twine make one"
	if not player.pockets.use_up(&"bandage"):
		player.pockets.pay({&"bandage": 1}) # it was in a locker
	left = HEALS
	busy = WRAP
	player.hands.drop_everything()
	player.sounds.play("wear", -14.0)
	player.controls.rumble(0.15, 0.0, 0.25)
	return ""


func stop() -> void:
	left = 0.0
	busy = 0.0
