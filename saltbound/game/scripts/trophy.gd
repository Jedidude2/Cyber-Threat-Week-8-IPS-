class_name Trophy
extends TreasureItem
## What is left of a hunt: a harpoon, a tag or a jaw. It is taken home like a treasure and has a place on top of the cabinet.
## The scenes are scenes/loose/trophy_<id>.tscn, and "what" is a name in ALL.

const ALL: Dictionary[StringName, Dictionary] = {
	&"harpoon": {"name": "The harpoon out of Old Rags", "line": "Somebody lost it in her side years ago"},
	&"jaw": {"name": "The Lamplighter's jaw", "line": "With the old spoon still in it"},
	&"tag": {"name": "The Carpenter's tag", "line": "Number one. The other half is on his fin"},
}

var wanted_by := 0 ## the number of the note it was won for, until that has been paid
var seen := false ## somebody has had a good look at it


func _ready() -> void:
	super()
	title = String(ALL[what].name) if ALL.has(what) else title
	title = title.left(1).to_lower() + title.substr(1) if title.begins_with("The ") else title
	add_to_group(&"trophies")


func prompt(_who: Player) -> String:
	return "Pick up " + title


static func for_note(near: Node, id: int) -> Trophy:
	for n in near.get_tree().get_nodes_in_group(&"trophies"):
		if n is Trophy and (n as Trophy).wanted_by == id and not n.is_queued_for_deletion():
			return n as Trophy
	return null


func is_new(_who: Player) -> bool:
	return not seen


func show_it(_who: Player, card: Node) -> void:
	seen = true
	if card:
		card.call(&"show_words", ALL[what].name, ALL[what].line)


func pack() -> Dictionary:
	return {"wanted_by": wanted_by, "seen": seen}


func unpack(d: Dictionary) -> void:
	wanted_by = int(Saves.number(d, "wanted_by", 0, 0, 1e9))
	seen = Saves.yes(d, "seen")
