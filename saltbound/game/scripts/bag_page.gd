class_name BagPage
extends Control
## One page of the bag screen (bag_screen.gd). A page has grids of slots, and usually a paper card about the slot you are
## on. The screen tells it which way you go and what you press. To make a page of your own, such as a trader's:
##   extend this, add your SlotGrids and a BagCard as children, fill "grids" in _ready(), and write lay_out(), refresh()
##   and press(). Then   BagScreen.of(who).show_page(page, "Trade")

var screen: BagScreen
var player: Player
var grids: Array[SlotGrid] = [] ## every grid you can go to
var on: SlotGrid ## the one you are on
var card: BagCard
var broad := false ## it wants most of a whole screen to itself, and not only the left side. See lay_out()


## It has come up.
func enter() -> void:
	if on == null and not grids.is_empty():
		on = grids[0]
	refresh()
	mark()


## Another page, or the whole screen has closed. Put things back where they were.
func leave() -> void:
	pass


## A page may say where it wants to lie on a screen this big, in the units it is laid out in. Nothing means the usual place.
func sheet_for(_room: Vector2, _low: bool) -> Rect2:
	return Rect2()


## Puts everything in its place. "space" is how big the page is, and "low" is true on a screen that is long and low.
func lay_out(_space: Vector2, _low: bool) -> void:
	pass


## Goods may have changed. This is also asked several times a second, because somebody else may have changed them.
func refresh() -> void:
	pass


## which: "main" (Space, left click, A), "second" (right click, LT) or "third" (G, X).
func press(_which: StringName) -> void:
	pass


## The button that closes the screen. True if it only stopped something you were in the middle of.
func back() -> bool:
	return false


## The line at the bottom.
func words() -> String:
	return ""


## The slot you are on has changed.
func moved() -> void:
	refresh()


## The wheel. Minus is up.
func wheel(steps: int) -> void:
	step(Vector2i(0, steps))


# ---------------------------------------------------------------- going from slot to slot

## Goes to the nearest slot that way, in this grid or another.
func step(way: Vector2i) -> void:
	if on == null:
		return
	var went := false
	for axis: Vector2i in [Vector2i(signi(way.x), 0), Vector2i(0, signi(way.y))]:
		for i in absi(way.x if axis.x != 0 else way.y):
			went = _one(axis) or went
	if went:
		player.sounds.play("tick", -26.0)
		mark()
		moved()


func _one(way: Vector2i) -> bool:
	var here := on.position + on.rect_of(on.at).get_center()
	var best := INF
	var to: SlotGrid = null
	var which := 0
	for g in grids:
		if not g.visible:
			continue
		for i in g.cells.size():
			if g.cells[i].get("shut", false) or (g == on and i == on.at):
				continue
			var by := g.position + g.rect_of(i).get_center() - here
			var along := by.dot(Vector2(way))
			var across := absf(by.dot(Vector2(way).orthogonal()))
			if along > 6.0 and across < along * 2.5 + 40.0 and along + across * 2.0 + (0.0 if g == on else 12.0) < best:
				best = along + across * 2.0 + (0.0 if g == on else 12.0)
				to = g
				which = i
	if to == null:
		return false
	on = to
	on.at = which
	return true


## The pointer is here. Goes to the slot under it, and says what a click would press: "main" on a slot, the act on a card,
## or nothing.
func point(at: Vector2) -> StringName:
	if card and card.visible:
		card.hot = card.act_at(at - card.position)
		if card.hot != &"":
			return card.hot
	for g in grids:
		var i := g.cell_at(at - g.position) if g.visible else -1
		if i >= 0 and not g.cells[i].get("shut", false):
			if g != on or i != on.at:
				on = g
				g.at = i
				player.sounds.play("tick", -30.0)
				mark()
				moved()
			return &"main"
	return &""


## Lights the slot you are on, and no other.
func mark() -> void:
	for g in grids:
		g.lit = g == on


## What is in the slot you are on.
func here() -> Dictionary:
	return on.cells[on.at] if on and on.at < on.cells.size() else {}


## A small heading over a grid, for _draw().
func caption(words: String, over: Control, side_words := "") -> void:
	Letters.write(self, words, over.position + Vector2(2, -33), 25, Letters.PAPER, 8)
	if side_words != "":
		var right := (over as SlotGrid).takes().x if over is SlotGrid else over.size.x
		Letters.write(self, side_words, over.position + Vector2(right, -33), 25, Letters.PAPER, 8, Letters.RIGHT)
