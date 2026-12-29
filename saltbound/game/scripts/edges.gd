class_name Edges
extends Node
## How sharp one person's tools are. A part of the player. The grindstone puts an edge on, and every hit takes a little off.
## Whoever deals out the hits asks  who.hands.edge(&"axe")  once for each, and gets how much harder it bites.

const KEPT_AS := "edges"
const HITS := 40 ## good hits in a fresh edge
const BITES := 1.35

var sharp: Dictionary[StringName, int] = {} ## tool -> good hits left


static func of(who: Player) -> Edges:
	return who.get_node(^"Edges") as Edges


func hits(tool: StringName) -> int:
	return sharp.get(tool, 0)


func sharpen(tool: StringName) -> void:
	sharp[tool] = HITS


## For one hit: 1.35 with a sharp blade, 1 with a dull one.
func spend(tool: StringName) -> float:
	var left := hits(tool)
	if left <= 0:
		return 1.0
	sharp[tool] = left - 1
	return BITES


func pack() -> Dictionary:
	var out := {}
	for tool in sharp:
		out[String(tool)] = sharp[tool]
	return out


func unpack(d: Dictionary) -> void:
	sharp.clear()
	for tool in Hands.ORDER:
		var n := int(Saves.number(d, String(tool), 0.0, 0.0, HITS))
		if n > 0:
			sharp[tool] = n
