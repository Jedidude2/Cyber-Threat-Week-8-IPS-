class_name Folk
extends Node3D
## How one person of the town looks and moves. It is one mesh with one paint, and what they do with their hands is a short round
## of keys that was worked out while the game was being built, see workshop/build/folk_moves.gd. On top of that they turn their
## head to whoever comes by, blink, and move their mouth when they talk.
##
## resident.gd tells them what to do and calls think() as often as they are worth, which is all the time close by and never
## when nobody sees them.

const FACES := 15.0 ## metres from which nobody sees a face move
const SHADOWS := 13.0 ## and beyond which they throw no shadow
const STILL := 27.0 ## and beyond which they stand still, unless they are walking somewhere
const TURNS := 5.0 ## how fast a head turns
const USUAL: Dictionary[StringName, StringName] = {&"stand": &"idle", &"sit": &"cards", &"lean": &"rail", &"work": &"hammer", &"sweep": &"sweep", &"fish": &"fish", &"carry": &"carry"}

@export var tall := 1.68
@export var eyes := Vector3(0, 1.575, -0.13)
@export var moves_for: Dictionary = {} ## what they do at a kind of spot, or by day and by night, or as they talk
@export var guest := false
@export var fixed := false ## there is something in front of them that stands on the ground, so only their head turns

var now := &"" ## what they are doing
var _usual := &"idle" # and what they go back to
var _busy := 0.0 # seconds until they do
var _talks := 0.0
var _pace := 0.0
var _stare: Variant = null
var _turned := Vector2.ZERO
var _much := 0.0 # how much of the head follows somebody
var _blink := 2.0
var _mood := Vector4.ZERO
var _clock := 0.0
var _holds: Array[StringName] = [&"", &""]
var _left_them := false # their things are where they work, and they are not
static var _bent := {} # how fingers are bent to hold things, for each of the two books of moves

@onready var bones: Skeleton3D = $Bones
@onready var skin: MeshInstance3D = $Bones/Skin
@onready var moves: AnimationPlayer = $Moves
@onready var things: MeshInstance3D = get_node_or_null(^"Things")
@onready var _head := bones.find_bone("Head")
@onready var _neck := bones.find_bone("Neck")
@onready var _chest := bones.find_bone("Chest")


func _ready() -> void:
	_clock = randf() * 20.0


## The colours of somebody who came later, see looks.gd.
func wear(look: Dictionary) -> void:
	if not guest:
		return
	var own := (skin.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	for part: String in ["skin", "hair", "shirt", "leather", "trousers"]:
		if look.get(part) is Color:
			own.set_shader_parameter(StringName("own_" + part), look[part])
	skin.material_override = own


# ---------------------------------------------------------------- what they do

## They have come to the place where they do this.
func begin(does: StringName, night: bool) -> void:
	_usual = moves_for.get(&"night" if night else &"day", moves_for.get(does, USUAL.get(does, &"idle")))
	_busy = 0.0
	_pace = 0.0
	_play(_usual, 0.0)
	moves.seek(randf() * moves.current_animation_length, true)


## What stands on the ground stays where the work is: an anvil does not come along to supper.
func put_things(at: Transform3D, left: bool) -> void:
	if things == null:
		return
	_left_them = left
	things.top_level = true
	things.global_transform = at


## Something else in the place of what they usually do here.
func settle(what: StringName) -> void:
	_usual = what
	_busy = 0.0


func _play(what: StringName, fade := 0.35) -> void:
	if now == what or not moves.has_animation(what):
		return
	now = what
	moves.play(what, fade)
	var hands: Array = moves.get_animation(what).get_meta(&"hands", [&"rest", &"rest"])
	var book := moves.get_animation_library(&"")
	if not _bent.has(book): # bones go by their names there, and by their numbers here
		var all := {}
		var named: Dictionary = book.get_meta(&"fingers")
		for how: StringName in named:
			all[how] = [{}, {}]
			for side in 2:
				for title: String in named[how][side]:
					all[how][side][bones.find_bone(title)] = named[how][side][title]
		_bent[book] = all
	for side in 2:
		if _holds[side] != hands[side]:
			_holds[side] = hands[side]
			var turns: Dictionary = _bent[book][hands[side]][side]
			for i: int in turns:
				bones.set_bone_pose_rotation(i, turns[i])


## Do they turn round to whoever talks to them?
func may_turn() -> bool:
	return (not fixed or _left_them) and now not in [&"cards", &"rail", &"wall", &"fish", &"sleep", &"mend"]


func look_at_spot(at: Variant) -> void:
	_stare = at


func walk(pace: float) -> void:
	_pace = pace


func wave() -> void:
	if _busy <= 0.0 and _pace <= 0.0:
		_busy = 1.6
		_play(&"wave", 0.25)


func talk(seconds: float) -> void:
	_talks = seconds
	var with := moves_for.get(&"talk", &"") as StringName
	if with != &"" and _pace <= 0.0:
		_busy = seconds + 0.8
		_play(with, 0.3)


## Where their face is, in the world.
func face() -> Vector3:
	return (bones.global_transform * bones.get_bone_global_pose(_head)) * (eyes - bones.get_bone_global_rest(_head).origin + Vector3(0.0, -0.04, 0.0))


func rest() -> void:
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- as often as they are worth

func think(delta: float, near: float, seen: bool) -> void:
	_talks -= delta
	_busy -= delta
	if _pace > 0.0:
		_play(&"carry_walk" if _usual == &"carry" else (&"lamp_walk" if _usual == &"lamp" else &"walk"), 0.25)
		moves.speed_scale = _pace / (1.15 * bones.motion_scale)
	elif _busy <= 0.0:
		_play(_usual, 0.45)
		moves.speed_scale = 1.0
	if not seen:
		return
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near < SHADOWS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# all their triangles within 5 metres, half of them within 9, a quarter within 25, whatever the size of the screen
	skin.lod_bias = clampf(14.0 / maxf(near * near, 1.0), 0.2, 2.0)
	if things:
		things.lod_bias = 1.0 if _left_them else skin.lod_bias
		things.cast_shadow = skin.cast_shadow
	if near > STILL and _pace <= 0.0:
		return
	moves.advance(delta)
	_look_round(delta)
	if near < FACES:
		_make_a_face(delta)


## Their head goes after somebody who comes by, as far as a neck lets it.
func _look_round(delta: float) -> void:
	var much := 0.0
	if _stare is Vector3 and now != &"sleep":
		var way := (_stare as Vector3) - to_global(eyes)
		way = way * global_basis # seen from the body
		var round_to := atan2(-way.x, -way.z)
		if absf(round_to) < 1.9:
			_turned = _turned.lerp(Vector2(clampf(atan2(way.y, Vector2(way.x, way.z).length()), -0.6, 0.5), clampf(round_to, -1.15, 1.15)), 1.0 - exp(-TURNS * delta))
			much = 0.92
	_much = move_toward(_much, much, delta * 2.2)
	if _much < 0.01:
		return
	var soft := smoothstep(0.0, 1.0, _much)
	var chest := bones.get_bone_global_pose(_chest).basis.orthonormalized()
	var neck := chest * Basis(bones.get_bone_pose_rotation(_neck))
	var head := neck * Basis(bones.get_bone_pose_rotation(_head))
	neck = neck.slerp(Basis.from_euler(Vector3(_turned.x * 0.4, _turned.y * 0.55, 0.0)), soft)
	head = head.slerp(Basis.from_euler(Vector3(_turned.x, _turned.y, 0.0)), soft)
	bones.set_bone_pose_rotation(_neck, (chest.inverse() * neck).get_rotation_quaternion())
	bones.set_bone_pose_rotation(_head, (neck.inverse() * head).get_rotation_quaternion())


func _make_a_face(delta: float) -> void:
	_clock += delta
	_blink -= delta
	if _blink < -0.16:
		_blink = randf_range(1.6, 5.5)
	var shut := 1.0 if now == &"sleep" else clampf(1.0 - absf(_blink + 0.08) / 0.08, 0.0, 1.0)
	var open := 0.0
	if _talks > 0.0:
		open = clampf(0.45 + 0.5 * sin(_clock * 17.0) + 0.35 * sin(_clock * 7.3 + 1.0), 0.0, 1.0) * minf(_talks * 5.0, 1.0)
	elif now == &"sleep":
		open = 0.18 + 0.12 * sin(_clock * 1.25)
	var mood := Vector4(shut, open, 0.0, 0.0)
	if mood != _mood:
		_mood = mood
		skin.set_instance_shader_parameter(&"mood", mood)
