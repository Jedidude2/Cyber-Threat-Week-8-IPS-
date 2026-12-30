class_name TownLaw
extends Node3D
## The rules of the place. Weapons stay sheathed on the docks, so no tool can be drawn there. Whoever hits or shoots somebody is put
## out: the picture goes dark, the crew wakes on its raft outside the reef, and nobody deals with them until morning.
##
## The spear and the hook ask everything in the group "creatures" whether they touched it. This answers for the whole town.

const OUTSIDE := 138.0 ## metres from the middle of the town: that far the raft is put, on the way home
const AGAIN := 45.0 ## seconds in which a second knock counts
const REMIND := 25.0

var folk: Residents

var _sheathed: Dictionary[int, bool] = {} # by the player's instance, because the second player can leave the game at any moment
var _told: Dictionary[int, float] = {} # seconds until they may be told again
var _knocks := 0
var _knocked := 0.0
var _hit: Resident = null
var _putting_out := false
var _until_look := 0.0


func _ready() -> void:
	folk = get_parent()
	add_to_group(&"creatures")
	_listen.call_deferred()


func _listen() -> void:
	var town := Town.of(self)
	if town:
		town.cross.connect(_put_them_out)


## Is this on the docks or the ship itself?
func is_in_town(at: Vector3) -> bool:
	return folk.place != null and folk.place.has_method(&"is_in_town") and folk.place.call(&"is_in_town", at)


func _physics_process(delta: float) -> void:
	_knocked -= delta
	for who in _told:
		_told[who] -= delta
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = 0.15
	for who in folk.world.players:
		var on := who.mode == Player.Mode.WALK and who.ship == null and is_in_town(who.global_position)
		if on != _sheathed.get(who.get_instance_id(), false):
			_sheathed[who.get_instance_id()] = on
			who.hands.sheathed = on
			if on:
				_come_ashore(who)
		if on and who.hands.tried > 0:
			remind(who)
		who.hands.tried = 0


func _come_ashore(who: Player) -> void:
	var town := Town.of(self)
	if town and not town.seen:
		town.seen = true
		folk.world.saves.soon()
	if not _told.has(who.get_instance_id()):
		remind(who)


## Says it once, and again only to somebody who keeps trying.
func remind(who: Player) -> void:
	if _told.get(who.get_instance_id(), 0.0) > 0.0:
		return
	_told[who.get_instance_id()] = REMIND
	who.say("Weapons stay sheathed in town. Your tools are put away", 4.0)


# ---------------------------------------------------------------- somebody has been hit

func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	_hit = null
	if folk.place == null or not folk.visible or from.distance_squared_to(folk.place.global_position) > 40000.0:
		return false
	for p in folk.people:
		if p.hit_by(from, to, radius):
			_hit = p
			return true
	return false


## A spear, or a blow. There are no second chances for that.
func hurt(who: Player) -> void:
	if _hit:
		WorldSounds.play_at(&"hurt", _hit.global_position + Vector3.UP * 1.4, -9.0, 0.95)
		_cry_out(who)
	ban("You hurt somebody")


## The hook only knocks. Once is an accident.
func startle(who: Player = null, _at := Vector3.ZERO) -> void:
	_knocks = _knocks + 1 if _knocked > 0.0 else 1
	_knocked = AGAIN
	if _hit:
		_cry_out(who if who else _hit.nearest)
	if _knocks >= 2:
		ban("You hit somebody, and then you did it again")


func _cry_out(who: Player) -> void:
	if who == null or _hit == null:
		return
	var line := FolkLines.one(_hit.who_is, "hit")
	_hit.say_to(who, line if line != "" else "Oi! Watch where you throw that!", 3.0)


func ban(why: String) -> void:
	var town := Town.of(self)
	if town and not town.is_banned() and not _putting_out:
		_knocks = 0
		town.ban(why)


## Everybody is put on the raft, and the raft outside the reef.
func _put_them_out(why: String) -> void:
	if _putting_out:
		return
	_putting_out = true
	var world := folk.world
	var town: Vector2 = Places.ALL[&"town"].at
	WorldSounds.play_at(&"whistle", Vector3(town.x, 14.0, town.y), 0.0)
	var some := world.players.duplicate()
	for who: Player in some:
		who.say(why, 3.0)
		who.hands.drop_everything()
		world._go_dark(who, 1.1)
	await get_tree().create_timer(1.3, false).timeout
	var out := (Places.ALL[&"home"].at as Vector2 - town).normalized()
	var ship := world.ship
	var berth := Mooring.of(self)
	if berth and berth.is_tied(): # or its ropes would still run all the way to the quay
		berth.let_go()
	var at := town + out * OUTSIDE
	var anchor := ship.get_node(^"Anchor") as Anchor
	var lies := anchor.pack() # and the anchor goes down, whatever it was before, or nobody could haul it up to leave
	lies.merge({"x": at.x, "z": at.y, "turn": atan2(-out.x, -out.y), "up": false}, true)
	anchor.unpack(lies)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for who: Player in some:
		if is_instance_valid(who) and world.players.has(who):
			who.go_home(world._not_inside(world.home_spot(who), who))
			_sheathed.erase(who.get_instance_id())
			who.hands.sheathed = false
	world.saves.save_now()
	await get_tree().create_timer(0.6, false).timeout
	for who: Player in some:
		if is_instance_valid(who) and world.players.has(who):
			who.say("The harbour watch rowed you out past the reef\nNobody in the town deals with you until morning", 8.0)
			world._wake(who, 1.0)
	_putting_out = false
