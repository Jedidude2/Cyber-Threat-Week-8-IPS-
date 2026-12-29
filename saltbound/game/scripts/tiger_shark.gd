class_name TigerShark
extends Predator
## The tiger shark: slow, curious and back again and again. Its rings get smaller each time round. As long as somebody looks at it
## it keeps its distance, and when you look away or turn your back it comes. That is what divers really do about them.

const FAR_RING := 14.0
const NEAR_RING := 5.0
const KEPT_OFF_AT := 8.5 ## as near as it comes while you look at it
const LOOKING := 0.80 ## how straight you have to look, as the cosine of the angle

var watched_for := 0.0
var unseen_for := 0.0


## Is anybody looking at it, near enough to count and with nothing in between?
func is_watched() -> bool:
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var to := _at - p.camera.global_position
		if to.length() < 30.0 and to.normalized().dot(-p.camera.global_basis.z) > LOOKING and _clear(p.camera.global_position, _at):
			return true
	return false


func _notice(delta: float) -> void:
	if is_watched():
		watched_for += delta
		unseen_for = 0.0
	else:
		unseen_for += delta
		if unseen_for > 0.35:
			watched_for = 0.0


func circle(delta: float) -> void:
	_notice(delta)
	if prey == null:
		_swim(_at + _ahead() * 8.0, numbers.cruise, delta)
		return
	var all := Dangers.of(self)
	var nerve := all.nerve(prey) if all else 1.0
	var far := _at.distance_to(prey.global_position)
	if watched_for > 0.4:
		bold = maxf(bold - delta / 14.0, 0.0)
	elif far < 24.0:
		bold = minf(bold + delta / 30.0 * nerve * (1.8 if unseen_for > 2.0 else 1.0), 1.0)
	var ring := lerpf(FAR_RING, NEAR_RING, bold)
	if watched_for > 0.2:
		ring = maxf(ring, KEPT_OFF_AT)
	go_round(prey.global_position + Vector3.UP * 0.5, ring, numbers.cruise, delta, 0.4 * sin(_here * 0.3))
	if bold >= 0.92 and unseen_for > 0.8 and far < 11.0 and (all == null or all.rested(prey)):
		warned.emit(prey)
		if not begin_strike():
			bold = 0.8


## Even now a look will turn it, until it is on top of you.
func strike(delta: float) -> void:
	_notice(delta)
	if prey and watched_for > 0.30 and (global_transform * mouth).distance_to(_chest(prey)) > 2.6:
		bold = 0.45
		_let_go()
		gave_up.emit()
		_leave(prey.global_position, 5.0, false)
		return
	super(delta)
