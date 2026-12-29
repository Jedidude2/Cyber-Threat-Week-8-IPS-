class_name BenchSpot
extends UseSpot
## One of the places on a bench that you can look at and use. A furnace has four. "part" is what the bench calls it.

@export var part := &""


func prompt(who: Player) -> String:
	var bench := of as Bench
	bench.looked_at(part, who)
	return bench.prompt_at(part, who)


func use(who: Player) -> void:
	(of as Bench).use_at(part, who)
