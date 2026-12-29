class_name Locker
extends Thing
## Room for more. Whatever is in here is safe if you pass out, and building takes from it by itself.

var goods: Dictionary[StringName, int] = {}


func prompt(who: Player) -> String:
	if not who.pockets.is_empty() and _has_room_for(who):
		return "Stow what you carry"
	var inside := Catalogue.in_words(goods)
	return "Locker:  " + (inside if inside != "" else "empty")


func use(who: Player) -> void:
	if who.pockets.is_empty() or not _has_room_for(who):
		return
	for kind in who.pockets.goods.keys():
		who.pockets.goods[kind] -= put(kind, who.pockets.goods[kind])
	who.pockets.changed.emit()
	who.sounds.play("stow", -14.0)


## Puts some in and says how much fitted.
func put(kind: StringName, amount: int) -> int:
	var fits := clampi(amount, 0, Catalogue.LOCKER - int(goods.get(kind, 0)))
	goods[kind] = goods.get(kind, 0) + fits
	return fits


## Takes some out and says how much there was.
func take(kind: StringName, amount: int) -> int:
	var got := clampi(amount, 0, goods.get(kind, 0))
	goods[kind] = goods.get(kind, 0) - got
	return got


func contents() -> Dictionary:
	return goods


func _has_room_for(who: Player) -> bool:
	for kind in who.pockets.goods:
		if who.pockets.goods[kind] > 0 and goods.get(kind, 0) < Catalogue.LOCKER:
			return true
	return false


func pack() -> Dictionary:
	return {"goods": goods.duplicate()}


func unpack(d: Dictionary) -> void:
	goods.clear()
	for kind: String in d.get("goods", {}):
		if Catalogue.GOODS.has(StringName(kind)):
			goods[StringName(kind)] = clampi(int(d.goods[kind]), 0, Catalogue.LOCKER)
