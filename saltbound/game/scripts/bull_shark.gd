class_name BullShark
extends Predator
## The bull shark, in the lagoon and the shallows at dusk. It comes low over the sand, arches its back, and bumps you first.
## That is your chance to get out. If you are still there when it comes round again, it bites, lets go and comes back.

var bumps := 0


func come(who: Player, from := 34.0) -> void:
	bumps = 0
	super(who, minf(from, 26.0))


func suits(who: Player) -> bool:
	return _ground_at(who.global_position) < -1.35


func circle(delta: float) -> void:
	if prey == null:
		_swim(_at + _ahead() * 8.0, numbers.cruise, delta)
		return
	var all := Dangers.of(self)
	bold = minf(bold + delta / 13.0 * (all.nerve(prey) if all else 1.0), 1.0)
	go_round(prey.global_position, lerpf(12.0, 6.5, bold), numbers.cruise, delta, -0.5)
	if bold > 0.85:
		_want_hunch = 1.0 # the arched back means it
	if bold >= 1.0 and _at.distance_to(prey.global_position) < 10.0 and (all == null or all.rested(prey)):
		state = State.WARN
		_until = 0.9
		warned.emit(prey)


func warn(delta: float) -> void:
	if prey == null:
		state = State.CIRCLE
		return
	_want_hunch = 1.0
	_swim(_chest(prey), numbers.cruise, delta, 1.6)
	if _until <= 0.0 and not begin_strike():
		bold = 0.6
		state = State.CIRCLE


func strike(delta: float) -> void:
	super(delta)
	if bumps == 0:
		_want_gape = 0.0 # it only wants to know what you are


func reached(who: Player) -> void:
	if bumps > 0:
		super(who)
		bumps = 1
		return
	bumps = 1
	_shake = 0.4
	var wits := Wits.of(who)
	if wits:
		wits.bumped(_ahead(), numbers.bump)
	_done_with(who) # and the others leave you alone too, so there is time to get out
	bold = 0.35
	_leave(who.global_position, 6.5, false)
