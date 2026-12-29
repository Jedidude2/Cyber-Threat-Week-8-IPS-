class_name Needs
extends Node
## How one person is holding up. Health, water, food and the air in their lungs run from 0 to 100.
##
## Thirst and hunger are gentle: a full person has about ten minutes of water and twice that of food, then slows down,
## and only then starts to come to harm.
##
## Air lasts 45 seconds under water. Swimming flat out burns it twice as fast, and hanging still half as fast, so a calm
## diver stays down much longer. Give someone air from anywhere with  who.needs.give_air(seconds)

signal hurt(amount: float)
signal gave_out
signal drank
signal ate(kind: StringName)
signal breathed_out(how_much: float) ## under water. 0.1 is a trickle of bubbles and 1 is everything at once
signal came_up(breathless: float) ## your head is out of the water again. 0 is easy, 1 is at the very last moment

const KEPT_AS := "needs"

const PER_MINUTE := 9.0 ## how much water you use up standing about
const HUNGER_PER_MINUTE := 4.2 ## and how much food
const HUNGRY := 20.0 ## below this you slow down a little
const STARVING_HARM := 0.35 ## health lost each second with nothing in you at all
const HARD_WORK := 1.5 ## sprinting and swimming use it this much faster
const THIRSTY := 25.0 ## below this you slow down
const DRY_HARM := 0.7 ## health lost each second with no water at all
const HEALING := 1.6 ## health gained each second, once you have had no knocks for a while
const AWAKE_FOR := 300.0 ## seconds after a rest before you can rest again

const LUNGS := 45.0 ## seconds a full breath lasts while you swim about. Some clothes stretch it, see outfit.gd
const DRIFTING := 0.5 ## hanging still or gliding uses air this much slower
const FLAT_OUT := 2.0 ## and swimming flat out this much faster
const FILLS_IN := 2.0 ## seconds with your head out to get all your air back
const POUNDING := 12.0 ## seconds left when your heart begins to pound and the picture closes in
const DROWNING := 12.0 ## health lost each second with no air at all
const KNOCKED_OUT := 0.30 ## seconds of air you lose for each point of harm when something bites you under water

var health := 100.0
var water := 75.0
var food := 85.0
var until_tired := 0.0
var air := 100.0
var short := 0.0 ## 0 with air to spare, and up to 1 with none. The dark at the edges and your heartbeat go by this
var beat := 0.0 ## jumps to 1 with each heartbeat you can hear, and dies away
var under := false ## you are holding your breath just now
var fed := 0.0 ## seconds of air still coming down a hose. While this lasts your lungs fill up instead of running out
var tank := 0.0 ## how full the tank at the other end of that hose is, 0 to 1
var has_torch: bool: ## a light on your head, or in your bag. See head_torch.gd
	get: return player.outfit.wears(&"head_torch") or player.pockets.have(&"head_torch") > 0

var _since_hurt := 99.0
var _out := false
var _under_for := 0.0
var _above_for := 99.0
var _lowest := 100.0 # how far your air went down on this dive
var _until_beat := 0.0
var _until_gulp := 0.0 # the next pull of water into your lungs, once there is no air
var _until_bubbles := 1.0
var _until_pant := 0.0

@onready var player: Player = get_parent()


func _physics_process(delta: float) -> void:
	if _out:
		return
	until_tired = maxf(until_tired - delta, 0.0)
	var busy := player.mode == Player.Mode.SWIM or player.velocity.length() > player.walk_speed + 0.5
	water = maxf(water - PER_MINUTE / 60.0 * (HARD_WORK if busy else 1.0) * player.outfit.thirst() * delta, 0.0)
	food = maxf(food - HUNGER_PER_MINUTE / 60.0 * (HARD_WORK if busy else 1.0) * delta, 0.0)
	_since_hurt += delta
	if water <= 0.0 or food <= 0.0:
		health -= (DRY_HARM * float(water <= 0.0) + STARVING_HARM * float(food <= 0.0)) * delta
	elif _since_hurt > 8.0 and water > THIRSTY:
		health = minf(health + HEALING * delta, 100.0)
	_breathe(delta)
	if health <= 0.0 and not _out:
		_give_out()


# ---------------------------------------------------------------- air

## How many seconds you have left if you go on swimming about as you are used to.
func air_left() -> float:
	return air / 100.0 * _lungs()


func is_out() -> bool:
	return _out


## Fills your lungs with this many seconds of air, from a hose, a bell or a friend.
func give_air(seconds: float) -> void:
	air = clampf(air + seconds * 100.0 / _lungs(), 0.0, 100.0)


func _lungs() -> float:
	return LUNGS * maxf(player.outfit.breath(), 0.1)


func _breathe(delta: float) -> void:
	var was := under
	under = player.eyes_under
	fed = maxf(fed - delta, 0.0)
	beat = move_toward(beat, 0.0, delta * 3.0)
	if under:
		if not was and _above_for > 1.5:
			_go_under()
		_under_for += delta
		_above_for = 0.0
		if fed > 0.0:
			air = minf(air + 50.0 / FILLS_IN * delta, 100.0)
		else:
			var hard := lerpf(DRIFTING, 1.0, minf(player.effort, 1.0)) if player.effort <= 1.0 else lerpf(1.0, FLAT_OUT, player.effort - 1.0)
			air = maxf(air - 100.0 / _lungs() * hard * delta, 0.0)
		_lowest = minf(_lowest, air)
		_until_bubbles -= delta * (1.0 + 0.5 * player.effort + 1.5 * short)
		if _until_bubbles <= 0.0:
			_until_bubbles = randf_range(3.2, 4.6)
			breathe_out(0.25 if fed <= 0.0 else 0.45)
	else:
		_above_for += delta
		if was and _under_for > 1.2:
			_come_up()
		air = minf(air + 100.0 / FILLS_IN * delta, 100.0)
		if _until_pant > 0.0:
			_until_pant -= delta
			if _until_pant <= 0.0:
				player.sounds.play("breath_in", -20.0, 0.06, 1.06)
		if _above_for > 1.0:
			_under_for = 0.0
			_lowest = 100.0
	short = clampf(1.0 - air_left() / POUNDING, 0.0, 1.0) if under else move_toward(short, 0.0, delta * 1.4)
	_pound(delta)
	if under and air <= 0.0 and fed <= 0.0:
		_until_gulp -= delta
		if _until_gulp <= 0.0:
			_until_gulp += 0.5
			harm(DROWNING * 0.5, &"air")
	else:
		_until_gulp = 0.5


func _go_under() -> void:
	_until_bubbles = 0.5
	player.sounds.play("breath_in", -21.0)


func _come_up() -> void:
	var breathless := clampf(1.0 - _lowest / 70.0, 0.0, 1.0)
	came_up.emit(breathless)
	if breathless > 0.4:
		player.sounds.play("gasp", lerpf(-18.0, -8.0, breathless), 0.04)
		player.controls.rumble(0.12, 0.25 * breathless, 0.3)
		_until_pant = 0.95
	else:
		player.sounds.play("breath_in", -20.0)


## Lets some of it go, as bubbles. It costs nothing by itself.
func breathe_out(how_much: float) -> void:
	breathed_out.emit(how_much)
	player.sounds.play("bubbles", lerpf(-24.0, -12.0, clampf(how_much, 0.0, 1.0)), 0.10)


## Your heart. You hear it, and feel it in your hands, once you are short of air. It gets faster and harder.
func _pound(delta: float) -> void:
	if not under or short <= 0.0:
		_until_beat = 0.0
		return
	_until_beat -= delta
	if _until_beat <= 0.0:
		_until_beat += lerpf(1.05, 0.42, short)
		beat = 1.0
		player.sounds.play("heartbeat", lerpf(-20.0, -7.0, short), 0.02, lerpf(0.95, 1.10, short))
		Feel.play(player, &"heartbeat", lerpf(0.45, 1.15, short))


# ---------------------------------------------------------------- the torch

## Puts a torch on your head, however you came by it. If there is one there already this one goes in your bag.
func give_torch() -> void:
	var o := player.outfit
	if o.worn.get(&"light", &"") == &"":
		o.worn[&"light"] = &"head_torch"
		o.changed.emit()
		player.pockets.changed.emit()
		player.say("A torch for your head. Press [%s] to light it" % player.controls.button_name(&"torch"), 6.0)
	else:
		player.pockets.add(&"head_torch", 1)


# ---------------------------------------------------------------- food, water and harm

## 1 when you are fine, less when you are parched or badly hurt. Walking and swimming are slowed by this much.
func pace() -> float:
	return lerpf(0.62, 1.0, clampf(water / THIRSTY, 0.0, 1.0)) * lerpf(0.75, 1.0, clampf(health / 30.0, 0.0, 1.0)) * lerpf(0.80, 1.0, clampf(food / HUNGRY, 0.0, 1.0))


func drink(amount: float) -> void:
	water = minf(water + amount, 100.0)
	drank.emit()


## Eats one of these out of your pockets. False if there isn't one. What each food does is in catalogue.gd.
func eat(kind: StringName) -> bool:
	if not Catalogue.FOOD.has(kind) or not player.pockets.use_up(kind):
		return false
	var what := Catalogue.FOOD[kind]
	food = clampf(food + float(what.get("food", 0)), 0.0, 100.0)
	water = clampf(water + float(what.get("water", 0)), 0.0, 100.0)
	player.sounds.play("eat", -16.0)
	if randf() < float(what.get("sick", 0.0)):
		harm(9.0, &"sick")
		player.say("That did not agree with you. Cook it first", 4.0)
	ate.emit(kind)
	return true


## Tired, or badly hurt. Nobody can rest all day.
func can_rest() -> bool:
	return until_tired <= 0.0 or health <= 60.0


## from: bite, sting, cut, knock, fall, sick, air or nothing. where: head, legs, feet or hands, if you know it.
## What you wear softens some of them.
func harm(amount: float, from := &"", where := &"") -> void:
	if _out:
		return
	var whole := amount
	amount = player.outfit.softens(amount, from, where)
	player.outfit.took(whole, amount, from)
	if amount <= 0.0:
		return
	if player.eyes_under and from in [&"bite", &"sting", &"knock", &"cut"]: # it takes your breath away
		give_air(-amount * KNOCKED_OUT)
		breathe_out(clampf(amount / 25.0, 0.3, 1.0))
	health -= amount
	_since_hurt = 0.0
	hurt.emit(amount)
	if health <= 0.0:
		_give_out()


func recover() -> void:
	health = 60.0
	water = maxf(water, 50.0)
	food = maxf(food, 50.0)
	air = 100.0
	short = 0.0
	_lowest = 100.0
	_under_for = 0.0
	_since_hurt = 99.0
	_out = false


func _give_out() -> void:
	health = 0.0
	_out = true
	gave_out.emit()


# ---------------------------------------------------------------- saving. Health, water and food are in saves.gd

func pack() -> Dictionary:
	return {"air": snappedf(air, 1.0)}


func unpack(d: Dictionary) -> void:
	air = Saves.number(d, "air", 100.0, 40.0, 100.0)
