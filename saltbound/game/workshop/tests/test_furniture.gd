extends "res://workshop/tests/test_kit.gd"
## The things that make it a home: a table with things on it, a stool, a shelf, a rug, a sign, a torch and a flagpole.
## Built by hand with real presses, used, saved and loaded.

const KINDS: Array[StringName] = [&"table", &"stool", &"seat", &"shelf", &"rug", &"sign", &"torch", &"flagpole"]


func _init() -> void:
	peaceful = true


func run() -> void:
	await raft(5, 5)
	await put_on_deck(Vector3(0.7, 0, 0.7))
	var b: Builder = player.builder
	for kind in KINDS:
		var r: Dictionary = Catalogue.RECIPES[kind]
		check("%s is in the group for the home" % r.name, Builder.group_of(kind) == &"home" and ResourceLoader.exists("res://scenes/pieces/%s.tscn" % kind))
		check("  and has a picture of its own", ResourceLoader.exists("res://assets/icons/%s.png" % kind))
	check("they can all be built aboard", KINDS.all(func(k: StringName) -> bool: return b.in_group(&"home").has(k)), str(b.in_group(&"home")))
	on_a_table()
	await the_sign()
	await the_torch()
	await nothing_through_the_floor()
	saved()


func on_a_table() -> void:
	var deck := ship.deck
	var table := deck.add_thing(&"table", Vector2i(1, 1), 0)
	var on_it := deck.add_thing(&"torch", Vector2i(1, 1), 0, 0, 2)
	var beside := deck.add_thing(&"stool", Vector2i(0, 1), 0, 0, 1)
	var under := deck.add_thing(&"rug", Vector2i(1, 1), 1)
	check("a torch stands on top of the table", absf(on_it.position.y - 0.75) < 0.01 and table.piece.small[2] == on_it, "%.2f m" % on_it.position.y)
	check("a stool stands on the floor", absf(beside.position.y) < 0.01)
	check("and a rug lies under the table", absf(under.position.y) < 0.01 and table.piece.rug == under)
	check("nobody trips over a rug", under.solids.is_empty() and not table.solids.is_empty())


func the_sign() -> void:
	var sign := ship.deck.add_thing(&"sign", Vector2i(-1, -1), 0, 0, 0) as SignBoard
	await ticks(2)
	check("a new sign has a fish on it", sign.get_node("Fish").visible and not sign.get_node("Sun").visible)
	check("it says what the button does", sign.prompt(player) != "")
	sign.use(player)
	sign.use(player)
	check("two goes with the brush and it is the sun", sign.get_node("Sun").visible and not sign.get_node("Fish").visible)


func the_torch() -> void:
	var torch := ship.deck.add_thing(&"torch", Vector2i(-2, 1), 0, 0, 3) as StandingTorch
	await seconds(1.5)
	var light: OmniLight3D = torch.fire.get_node("Light")
	check("a new torch burns and gives light", light.visible and light.light_energy > 0.2, "%.2f" % light.light_energy)
	check("the light reaches a few metres", light.omni_range > 4.0, "%.1f m" % light.omni_range)
	torch.use(player)
	await seconds(2.5)
	check("put out, it is dark", not light.visible or light.light_energy < 0.02, "%.2f" % light.light_energy)


func saved() -> void:
	var deck := ship.deck
	var before := deck.things().size()
	var packed: Variant = JSON.parse_string(JSON.stringify(deck.pack()))
	deck.unpack(Saves.clean_deck(packed, false))
	check("everything comes back from a save", deck.things().size() == before, "%d of %d" % [deck.things().size(), before])
	var sign := deck.piece_at(Vector2i(-1, -1)).small[0] as SignBoard
	check("the sign still shows the sun", sign != null and sign.look == 2)
	var torch := deck.piece_at(Vector2i(-2, 1)).small[3] as StandingTorch
	check("and the torch is still out", torch != null and not torch.lit)
	var on_it := deck.piece_at(Vector2i(1, 1)).small[2] as Thing
	check("the one on the table is still up there, and burning", on_it is StandingTorch and (on_it as StandingTorch).lit and absf(on_it.position.y - 0.75) < 0.01)
	check("with the rug under it", deck.piece_at(Vector2i(1, 1)).rug != null)


## Flax, stones and sticks that lie where a house goes up are gone until its floor is taken away again.
func nothing_through_the_floor() -> void:
	var land := Land.of(player)
	var lying := get_tree().get_nodes_in_group(&"forage")
	for kind: StringName in Forage.GIVES:
		var one: Forage = lying.filter(func(f: Forage) -> bool: return f.kind == kind)[0]
		var was := one.here() and one.whole.visible
		var house := land.new_plot(Transform3D(Basis.IDENTITY, one.global_position + Vector3(0.3, 0.4, -0.2)))
		house.deck.add_floor(&"floor", Vector2i.ZERO)
		await ticks(2)
		var under := not one.here() and not one.whole.visible and one.collision_layer == 0
		house.deck.add_floor(&"floor", Vector2i(1, 0))
		house.deck.remove_floor(Vector2i.ZERO)
		await ticks(2)
		check("no %s pokes up through a floor, and it is back without one" % Forage.NAMES[kind], was and under and one.here() and one.whole.visible, "%s, %s, %s" % [was, under, one.here()])
		house.deck.remove_floor(Vector2i(1, 0))
