class_name BoatDeck
extends Deck
## The deck of a boat that isn't made of pieces. Nothing can be built on it, but whatever is put down there stays there.

var boat: AdriftBoat


func covers(on_ship: Vector3, spare := 0.0) -> bool:
	return boat != null and boat.covers(on_ship, spare)


func things() -> Array[Thing]:
	return []
