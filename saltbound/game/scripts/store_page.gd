class_name StorePage
extends BagPage
## Your bag beside a locker, a chest or anything else that has "goods". Opened by BagScreen.open_store().

const REACH := 4.0 ## metres. Any further off and it closes

var store: Node3D ## whose goods are on the right. It has a dictionary called "goods"
var title := "Locker"

@onready var mine: SlotGrid = $Mine
@onready var theirs: SlotGrid = $Theirs


func _ready() -> void:
	card = $Card
	grids = [mine, theirs]


func enter() -> void:
	if on == null: # start where there is something to move
		on = theirs if player.pockets.piles().used() == 0 else mine
	super()


func lay_out(space: Vector2, low: bool) -> void:
	if not is_instance_valid(store):
		return
	var yours := maxi(player.pockets.piles().piles.size(), Pockets.SLOTS + Pockets.BACKPACK)
	var other := maxi(_store().piles.size(), _store().slots)
	if low:
		mine.position = Vector2(0, 30)
		mine.fit(yours, Vector2(420, 340), 78.0, 5)
		theirs.position = Vector2(mine.takes().x + 34.0, 30)
		theirs.fit(other, Vector2(420, 340), 78.0, 5)
		card.position = Vector2(theirs.position.x + theirs.takes().x + 26.0, -8)
		card.size = Vector2(space.x - card.position.x + 6.0, 384)
	else:
		mine.position = Vector2(0, 32)
		mine.fit(yours, Vector2(348, 436), 81.0, 4)
		theirs.fit(other, Vector2(348, 436), 81.0, 4)
		theirs.position = Vector2(space.x - theirs.takes().x, 32)
		card.position = Vector2(-6, 482)
		card.size = Vector2(space.x + 12.0, space.y - 478.0)
	queue_redraw()


func _store() -> Piles:
	return Piles.of(store)


func _draw() -> void:
	var piles := player.pockets.piles()
	caption("Your bag", mine, "%d of %d" % [piles.used(), piles.slots])
	if is_instance_valid(store):
		caption(title, theirs, "%d of %d" % [_store().used(), _store().slots])


func _process(_delta: float) -> void:
	if screen and screen.open and screen.page() == self and (not is_instance_valid(store) or store.is_queued_for_deletion() or store.global_position.distance_to(player.global_position) > REACH):
		screen.close() # it has gone, or the sea took you away from it


func refresh() -> void:
	if not is_instance_valid(store):
		return
	var many := mine.cells.size() + theirs.cells.size()
	mine.cells = SlotGrid.cells_of(player.pockets.piles(), Pockets.SLOTS + Pockets.BACKPACK)
	theirs.cells = SlotGrid.cells_of(_store())
	if many != mine.cells.size() + theirs.cells.size():
		lay_out(size, screen.low)
	card.about = _tell()
	queue_redraw()


func words() -> String:
	return "Building takes from lockers by itself      [%s]  close" % player.controls.button_name(&"bag") if store is Locker else "[%s]  close" % player.controls.button_name(&"bag")


func _tell() -> Dictionary:
	var cell := here()
	var acts := [[&"main", screen.button(&"main"), "Move the pile" if on == mine else "Take the pile"],
		[&"second", screen.button(&"second"), "Add to what is there"], [&"third", screen.button(&"third"), "Take everything"]]
	if not cell.has("kind"):
		return {"title": "Empty", "says": "Go to a pile to move it.", "acts": acts.slice(1), "small": 25}
	var kind: StringName = cell.kind
	return {"kind": kind, "title": Catalogue.GOODS[kind], "note": "%d here, %d there" % [player.pockets.goods.get(kind, 0), _store().count(kind)],
		"says": About.says(kind), "acts": acts, "small": 25}


func press(which: StringName) -> void:
	if not is_instance_valid(store):
		return
	match which:
		&"main": _move_pile()
		&"second": _put_away()
		&"third": _take_all()
	player.pockets.changed.emit()
	refresh()


func _move_pile() -> void:
	if not here().has("kind"):
		return
	var from := player.pockets.piles() if on == mine else _store()
	var to := _store() if on == mine else player.pockets.piles()
	var kind: StringName = here().kind
	if from.give(on.at, to, here().n) > 0:
		_landed(theirs if on == mine else mine, kind)
	else:
		on.refuse(on.at)
		screen.refuse("The %s is full" % title.to_lower() if on == mine else "Your bag is full")


## Every pile of something that is in there already goes in with the rest.
func _put_away() -> void:
	var from := player.pockets.piles()
	var to := _store()
	var went := 0
	var last := &""
	for kind: StringName in Catalogue.GOODS:
		if to.count(kind) > 0 and from.count(kind) > 0:
			var n := to.put(kind, from.count(kind))
			from.take(kind, n)
			went += n
			last = kind if n > 0 else last
	if went > 0:
		_landed(theirs, last)
		screen.say("%d put away" % went)
	else:
		screen.refuse("You have nothing that is in there already")


func _take_all() -> void:
	var from := _store()
	var to := player.pockets.piles()
	var went := 0
	var last := &""
	for kind: StringName in Catalogue.GOODS:
		var n := to.put(kind, from.count(kind))
		from.take(kind, n)
		went += n
		last = kind if n > 0 else last
	if went > 0:
		_landed(mine, last)
	if from.used() > 0:
		screen.refuse("The rest does not fit in your bag")
	elif went == 0:
		screen.refuse("There is nothing in there")


func _landed(where: SlotGrid, kind: StringName) -> void:
	screen.sound("item_move", -15.0, "tick")
	refresh()
	for i in where.cells.size():
		if where.cells[i].get("kind", &"") == kind:
			where.nudge(i)
