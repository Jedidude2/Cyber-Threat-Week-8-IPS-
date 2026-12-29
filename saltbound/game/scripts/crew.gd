class_name Crew
extends Node
## What the two of you share: blueprints, money, the best of every fish, and the treasure you have found.
## Get it from anywhere with  Crew.of(node)

signal learned(blueprint: StringName, who: Player)
signal new_catch(kind: StringName, kilos: float, who: Player, news: StringName) ## news: "first", "best" or nothing
signal new_find(treasure: StringName, who: Player)
signal money_changed(now: int, by: int)

const KEPT_AS := "crew"
const BLUEPRINTS: Array[StringName] = [&"tiller", &"sail", &"head_torch"]

var blueprints: Array[StringName] = []
var fish: Dictionary[StringName, Dictionary] = {} ## kind: {"count", "best" in kilos, "by" the number of who landed it}
var treasure: Dictionary[StringName, Dictionary] = {} ## name: {"by" the number of who found it}
var money := 0


static func of(node: Node) -> Crew:
	return node.get_tree().get_first_node_in_group(&"crew") as Crew


func _enter_tree() -> void:
	add_to_group(&"crew")
	add_to_group(&"kept")


# ---------------------------------------------------------------- blueprints

func learn(blueprint: StringName, who: Player = null) -> void:
	if not blueprints.has(blueprint):
		blueprints.append(blueprint)
		learned.emit(blueprint, who)


func knows(blueprint: StringName) -> bool:
	return blueprints.has(blueprint)


# ---------------------------------------------------------------- fish and treasure

## Call this once for each fish somebody lands, by rod or by spear.
func caught(kind: StringName, kilos: float, who: Player) -> void:
	var one: Dictionary = fish.get(kind, {"count": 0, "best": 0.0, "by": 0})
	var news := &"first" if one.count == 0 else (&"best" if kilos > one.best else &"")
	one.count += 1
	if news != &"":
		one.best = kilos
		one.by = who.number if who else 0
	fish[kind] = one
	new_catch.emit(kind, kilos, who, news)


## The biggest so far: {"count", "best", "by"}, or nothing if there hasn't been one.
func best(kind: StringName) -> Dictionary:
	return fish.get(kind, {})


func found(what: StringName, who: Player) -> void:
	if not treasure.has(what):
		treasure[what] = {"by": who.number if who else 0}
		new_find.emit(what, who)


# ---------------------------------------------------------------- money

func earn(amount: int) -> void:
	money = maxi(money + amount, 0)
	money_changed.emit(money, amount)


func spend(amount: int) -> bool:
	if amount > money:
		return false
	money -= amount
	money_changed.emit(money, -amount)
	return true


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	return {"blueprints": blueprints.duplicate(), "fish": fish.duplicate(true), "treasure": treasure.duplicate(true), "money": money}


func unpack(d: Dictionary) -> void:
	blueprints.clear()
	for b: Variant in Saves.list(d, "blueprints"):
		if b is String and BLUEPRINTS.has(StringName(b)) and not blueprints.has(StringName(b)):
			blueprints.append(StringName(b))
	fish.clear()
	for kind in Species.ALL:
		var one := Saves.part(Saves.part(d, "fish"), kind)
		var count := int(Saves.number(one, "count", 0, 0, 1e6))
		if count > 0:
			var k: Vector3 = Species.ALL[kind].kilos
			fish[kind] = {"count": count, "best": Saves.number(one, "best", k.y, k.x * 0.5, k.z * 1.5), "by": int(Saves.number(one, "by", 0, 0, 3))}
	treasure.clear()
	for what in Treasures.ALL:
		if Saves.part(d, "treasure").has(String(what)):
			treasure[what] = {"by": int(Saves.number(Saves.part(Saves.part(d, "treasure"), what), "by", 0, 0, 3))}
	money = int(Saves.number(d, "money", 0, 0, 1e6))
