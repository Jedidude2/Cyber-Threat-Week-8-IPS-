class_name Bunk
extends Thing
## Somewhere to rest. You wake beside it if you pass out, and the shark leaves its floor piece alone.


func prompt(who: Player) -> String:
	if _tossed():
		return "Nobody could sleep now, with a storm coming" if Weather.storm < 0.1 else "Nobody could sleep in this"
	if _waits_for_dark():
		return "Sleep until dark"
	return "Rest a while" if who.needs.can_rest() else "You aren't tired yet"


func use(who: Player) -> void:
	if (who.needs.can_rest() or _waits_for_dark()) and not _tossed():
		who.needs.until_tired = Needs.AWAKE_FOR
		who.rest(self)


## There is a job on that can only be done at night, and it isn't night.
func _waits_for_dark() -> bool:
	var jobs := Jobs.of(self)
	return jobs != null and jobs.wake_at() >= 0.0


## Is it on a raft with a storm about?
func _tossed() -> bool:
	return Weather.storm_in < INF and piece != null and not piece.deck.ship is Plot


## Where to stand someone who has just got up: on the clear side of the floor piece, facing the sea.
func bedside() -> Transform3D:
	var at := global_transform * Vector3(0.0, 0.05, 0.40)
	return Transform3D(Basis(Vector3.UP, global_rotation.y + PI), at)
