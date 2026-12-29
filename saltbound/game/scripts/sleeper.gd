class_name Sleeper
extends Node
## Remembers the bunk you slept in last, because that is where you wake. It is saved with you.

const KEPT_AS := "bed"
const TOO_FAR := 90.0 ## metres. With the raft further off than this you wake on it instead, so nobody is left behind on an island

var _bed := {} ## which bunk: "ashore", then "x" and "z" of the building, its "cx" and "cy" cell and its "storey"

@onready var player: Player = get_parent()


func _ready() -> void:
	player.rested.connect(func(bunk: Bunk) -> void:
		var deck := bunk.piece.deck
		_bed = {"ashore": deck.on_land, "x": deck.ship.global_position.x, "z": deck.ship.global_position.z, "cx": bunk.piece.cell.x, "cy": bunk.piece.cell.y, "storey": bunk.piece.storey})


## The bunk itself, or null if it is gone or too far from the raft.
func bunk() -> Bunk:
	if _bed.is_empty():
		return null
	for deck in Land.decks(self):
		if deck.on_land != Saves.yes(_bed, "ashore"):
			continue
		var home := Vector2(Saves.number(_bed, "x", 0, -1e5, 1e5), Saves.number(_bed, "z", 0, -1e5, 1e5))
		var at := Vector2(deck.ship.global_position.x, deck.ship.global_position.z)
		if deck.on_land and (at.distance_to(home) > 0.2 or not _raft_is_near(deck)):
			continue
		var piece := deck.piece_at(Vector2i(int(Saves.number(_bed, "cx", 0, -99, 99)), int(Saves.number(_bed, "cy", 0, -99, 99))), int(Saves.number(_bed, "storey", 0, 0, Deck.STOREYS - 1)))
		if piece and piece.thing is Bunk:
			return piece.thing as Bunk
	return null


func _raft_is_near(deck: Deck) -> bool:
	var raft := Drift.of(player).ship
	return raft != null and raft.global_position.distance_to(deck.ship.global_position) < TOO_FAR


func pack() -> Dictionary:
	return _bed.duplicate()


func unpack(d: Dictionary) -> void:
	_bed = d.duplicate()
