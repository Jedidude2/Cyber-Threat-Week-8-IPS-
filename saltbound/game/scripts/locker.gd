class_name Locker
extends Thing
## Room for more. Whatever is in here is safe if you pass out, and building takes from it by itself.

const SLOTS := 20 ## how many piles it holds

var goods: Dictionary[StringName, int] = {}
var piles := Piles.new(self, SLOTS)


func prompt(_who: Player) -> String:
	var n := piles.used()
	return "Open the locker" + ("   (empty)" if n == 0 else ("   (full)" if n >= SLOTS else ""))


func use(who: Player) -> void:
	BagScreen.open_store(who, self, "Locker")


## Puts some in and says how much fitted.
func put(kind: StringName, amount: int) -> int:
	return piles.put(kind, amount)


## Takes some out and says how much there was.
func take(kind: StringName, amount: int) -> int:
	return piles.take(kind, amount)


func contents() -> Dictionary:
	return goods


func pack() -> Dictionary:
	return {"goods": goods.duplicate(), "piles": piles.pack()}


func unpack(d: Dictionary) -> void:
	goods.clear()
	for kind: String in d.get("goods", {}):
		if Catalogue.GOODS.has(StringName(kind)):
			goods[StringName(kind)] = clampi(int(d.goods[kind]), 0, Catalogue.LOCKER)
	piles.unpack(Saves.list(d, "piles"))
