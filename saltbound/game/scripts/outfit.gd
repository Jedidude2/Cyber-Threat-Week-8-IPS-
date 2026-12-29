class_name Outfit
extends Node
## What one person has on, and what good it does them. Ask it from anywhere, for example  who.outfit.softens(20.0, &"bite")

signal changed

const KEPT_AS := "outfit"
const START: Dictionary[StringName, StringName] = {&"body": &"work_shirt", &"legs": &"shorts", &"hands": &"work_gloves"}

var worn: Dictionary[StringName, StringName] = START.duplicate() ## slot: what is in it

@onready var player: Player = get_parent()


func wears(kind: StringName) -> bool:
	return worn.get(Catalogue.WEAR.get(kind, &""), &"") == kind


## How much of a knock gets through. "from" is bite, sting, cut, knock, fall or nothing.
func softens(amount: float, _from: StringName) -> float:
	return amount


## How much faster or slower you are in the water, and on your feet.
func swim_pace() -> float:
	return 1.0


func walk_pace() -> float:
	return 1.0


## How much longer a breath lasts.
func breath() -> float:
	return 1.0


func pack() -> Dictionary:
	var out := {}
	for slot in worn:
		out[slot] = worn[slot]
	return {"worn": out}


func unpack(d: Dictionary) -> void:
	if d.get("worn") is Dictionary:
		worn.clear()
		for slot: Variant in d.worn:
			var kind := StringName(str(d.worn[slot]))
			if slot is String and Catalogue.WEAR.get(kind, &"") == StringName(slot):
				worn[StringName(slot)] = kind
	changed.emit()
