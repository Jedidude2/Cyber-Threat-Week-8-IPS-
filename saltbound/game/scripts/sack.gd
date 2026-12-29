class_name Sack
extends Carried
## Goods that somebody put down, tied up in a sack. Anyone can take what fits in their own bag, and the rest stays in it.
## Sack.drop_from(who, goods)  puts things down at somebody's feet, in the sack that lies there if there is one.

const NEAR := 1.8 ## metres. Things put down this close to a sack go in with the rest

var goods: Dictionary[StringName, int] = {}
var fish: Array[Dictionary] = [] ## dead ones: {"kind": StringName, "kilos": float}


static func drop_from(who: Player, some: Dictionary, string: Array = []) -> Sack:
	var spot := _spot_by(who)
	var sack: Sack = null
	for thing in Loose.of(who).all():
		if thing is Sack and thing.state in [State.LOOSE, State.ABOARD] and thing.global_position.distance_to(spot) < NEAR:
			sack = thing as Sack
	if sack == null:
		var speed := who.ship.velocity_at(spot) if who.ship else Vector3.ZERO
		sack = Loose.of(who).drop(&"sack", Transform3D(Basis(Vector3.UP, randf() * TAU), spot + Vector3.UP * 0.45), speed) as Sack
	for kind: StringName in some:
		if Catalogue.GOODS.has(kind) and int(some[kind]) > 0:
			sack.goods[kind] = sack.goods.get(kind, 0) + int(some[kind])
	sack.fish.append_array(string)
	WorldSounds.play_at(&"item_put", spot, -16.0, 0.8)
	return sack


## In front of you if there is floor there, or else beside you or behind you. Never over the side.
static func _spot_by(who: Player) -> Vector3:
	var ahead := Basis(Vector3.UP, who.camera.global_rotation.y) * Vector3.FORWARD
	var chest := who.global_position + Vector3.UP * 0.7
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, PI]:
		var way := ahead.rotated(Vector3.UP, turn)
		var at := who.global_position + way * 0.7
		if who.ship:
			var cell := Deck.cell_at(who.ship.to_local(at))
			if not who.ship.deck.covers(who.ship.to_local(at + way * 0.2)) or not who.ship.deck.is_solid(cell):
				continue
		var ray := PhysicsRayQueryParameters3D.create(chest, chest + way * 0.95, who.collision_mask, [who.get_rid()])
		if who.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return at
	return who.global_position


func is_empty() -> bool:
	return fish.is_empty() and goods.values().all(func(n: int) -> bool: return n <= 0)


func prompt(_who: Player) -> String:
	if is_empty():
		return "Fold up the empty sack"
	var inside: Array[String] = []
	for kind in Catalogue.GOODS:
		if goods.get(kind, 0) > 0:
			inside.append("%d %s" % [goods[kind], Catalogue.GOODS[kind].to_lower()])
	for f in fish:
		inside.append(String(Species.ALL.get(f.kind, {}).get("name", "fish")).to_lower())
	if inside.size() > 4:
		inside = inside.slice(0, 3) + (["and %d more" % (inside.size() - 3)] as Array[String])
	return "Take what is in the sack   (%s)" % ", ".join(inside)


func use(who: Player) -> void:
	var before := goods.duplicate()
	goods.assign(who.pockets.add_all(goods))
	while not fish.is_empty() and who.pockets.add_fish(fish[-1].kind, fish[-1].kilos):
		fish.pop_back()
	if is_empty():
		who.sounds.play("item_move", -15.0)
		queue_free()
	elif goods == before:
		who.sounds.play("cant", -19.0)
	else:
		who.sounds.play("item_move", -15.0)


func pack() -> Dictionary:
	return {"goods": goods.duplicate(), "fish": fish.duplicate(true)}


func unpack(d: Dictionary) -> void:
	goods.assign(Saves.clean_goods(Saves.part(d, "goods"), 9999))
	fish.assign(Saves.clean_fish(Saves.list(d, "fish"), 99))
