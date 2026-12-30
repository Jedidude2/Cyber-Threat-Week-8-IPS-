class_name Tales
extends Node
## What the harbour remembers about you: which of the named animals you have dealt with, and what you did with the thieves you
## caught. Get it from anywhere with  Tales.of(node)

const KEPT_AS := "tales"

var beaten: Dictionary[StringName, int] = {} ## a named animal, and how often
var handed_over := 0 ## thieves you gave to the harbour watch
var let_go := 0 ## and thieves you let run
var got_away := 0


static func of(node: Node) -> Tales:
	return node.get_tree().get_first_node_in_group(&"tales") as Tales


func _enter_tree() -> void:
	add_to_group(&"tales")
	add_to_group(&"kept")


func beat(what: StringName) -> void:
	beaten[what] = beaten.get(what, 0) + 1


func pack() -> Dictionary:
	return {"beaten": beaten.duplicate(), "handed_over": handed_over, "let_go": let_go, "got_away": got_away}


func unpack(d: Dictionary) -> void:
	beaten.clear()
	for what: Variant in Saves.part(d, "beaten"):
		if what is String and (what as String).length() < 24:
			beaten[StringName(what)] = int(Saves.number(Saves.part(d, "beaten"), what, 0, 0, 1e5))
	handed_over = int(Saves.number(d, "handed_over", 0, 0, 1e5))
	let_go = int(Saves.number(d, "let_go", 0, 0, 1e5))
	got_away = int(Saves.number(d, "got_away", 0, 0, 1e5))
