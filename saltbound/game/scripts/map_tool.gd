class_name MapTool
extends HandTool
## The maps you have found, in both hands. Hold the use button to bring the map up in front of your eyes, and walk with it.
## The other button turns to the next one. Everybody in the crew has the same maps.

const LOW := Vector3(0.0, -0.255, -0.42) ## where it is while you walk
const UP := Vector3(0.0, -0.012, -0.315) ## and while you read it
const WIDE := 0.42 ## metres, unrolled

var which := -1 ## which map is on top: a number in TreasureHunt.spots

var _up := 0.0
var _open := 0.0
var _want := -1 # the one that comes next, once this one has rolled up
var _until_check := 0.0

@onready var _paper := $Paper as MeshInstance3D
@onready var _view := $View as SubViewport
@onready var _sheet := $View/Sheet as MapSheet


func _ready() -> void:
	process_priority = 11 # after the hands have moved
	_paper.material_override = _paper.material_override.duplicate()
	(_paper.material_override as ShaderMaterial).set_shader_parameter(&"picture", _view.get_texture())
	_paper.hide()
	_add_page.call_deferred()


## All the maps are in the log book as well.
func _add_page() -> void:
	var book := LogBook.of(player) if player.hud else null
	if book:
		var page := MapPage.new()
		page.player = player
		book.add_page("Maps", page)


func work(delta: float) -> void:
	var c := player.controls
	var hunt := TreasureHunt.of(player)
	if hunt == null:
		return
	_until_check -= delta
	if _until_check <= 0.0:
		_until_check = 0.5
		_keep_up(hunt)
	if c.take(&"aim"):
		var all := in_order(hunt)
		if all.size() > 1:
			_turn_to(all[(all.find(which) + 1) % all.size()])


## Open maps first, and then the ones that have been followed.
static func in_order(hunt: TreasureHunt) -> Array[int]:
	var out := hunt.open_maps()
	for i in hunt.maps():
		if not out.has(i):
			out.append(i)
	return out


## Something may have been dug up, or a save read in.
func _keep_up(hunt: TreasureHunt) -> void:
	var all := in_order(hunt)
	if all.is_empty():
		which = -1
		return
	if not all.has(which):
		_draw(all[0])
	elif _sheet.done != bool(hunt.spots[which].out) or _sheet.way.get("paces") != hunt.spots[which].paces:
		_draw(which)


func _turn_to(next: int) -> void:
	_want = next
	player.sounds.play("page", -13.0)


## A new one, straight out of the bottle: it unrolls in front of your eyes.
func show_new(new_one: int) -> void:
	_draw(new_one)
	_open = 0.0
	_want = -1
	player.sounds.play("page", -11.0)


func _draw(new_one: int) -> void:
	var hunt := TreasureHunt.of(player)
	which = new_one
	var d := hunt.spots[which]
	_sheet.show_way(hunt.land(StringName(d.place)), d, d.out)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func put_away() -> void:
	_want = -1


func reading() -> bool:
	return _up > 0.6


func _process(delta: float) -> void:
	var out := player.hands.shows(&"map") and player.hands.visible
	_paper.visible = out and which >= 0
	if not out:
		_open = 0.0
		_up = 0.0
		return
	if which < 0:
		var hunt := TreasureHunt.of(player)
		if hunt:
			_keep_up(hunt)
		return
	var reads := player.controls.held(&"use_tool") and not player.controls.asleep and not player.controls.in_list
	_up = move_toward(_up, 1.0 if reads else 0.0, delta * 4.5)
	if _want >= 0:
		_open = move_toward(_open, 0.0, delta * 5.0)
		if _open <= 0.0:
			_draw(_want)
			_want = -1
	else:
		_open = move_toward(_open, 1.0, delta * 1.9)
	(_paper.material_override as ShaderMaterial).set_shader_parameter(&"open", _unrolled())
	_paper.transform = _held()


func _unrolled() -> float:
	return smoothstep(0.0, 1.0, _open)


## Where the paper is, measured from your eyes.
func _held() -> Transform3D:
	var k := smoothstep(0.0, 1.0, _up)
	var tilt := lerpf(-0.92, -0.06, k)
	return Transform3D(Basis(Vector3.RIGHT, tilt), LOW.lerp(UP, k))


func pose() -> Array[Transform3D]:
	var at := _held()
	var half := (WIDE * 0.5 - 0.022) * _unrolled() + 0.012
	var k := smoothstep(0.0, 1.0, _up)
	var low := lerpf(0.0, -0.075, k)
	return [Hands.at(at * Vector3(half + 0.012, low, 0.03), Vector3(38 - 4 * k, 46, 8)), Hands.at(at * Vector3(-half - 0.012, low, 0.03), Vector3(38 - 4 * k, -46, -8))]


func grips() -> Array[StringName]:
	return [&"pinch", &"pinch"]
