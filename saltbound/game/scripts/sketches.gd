class_name Sketches
extends Node
## The drawings this crew has made of places on the chart. They are kept small, inside the saved game, and shown on a page of
## the log book. See job_survey.gd and sketch_page.gd.

signal changed

const KEPT_AS := "sketches"
const MOST := 8 ## and then the oldest goes
const BIGGEST := 60000 ## letters. Nothing we write is as long as this

var all: Array[Dictionary] = [] ## {"place", "day", "by", "picture"}: a name in Places, the day, and the picture as text


static func of(node: Node) -> Sketches:
	return node.get_tree().get_first_node_in_group(&"sketches") as Sketches


func _enter_tree() -> void:
	add_to_group(&"sketches")
	add_to_group(&"kept")


func add(place: StringName, picture: Image) -> void:
	var text := ""
	if picture:
		text = Marshalls.raw_to_base64(picture.save_webp_to_buffer(true, 0.55))
	for i in range(all.size() - 1, -1, -1):
		if all[i].place == String(place):
			all.remove_at(i)
	all.append({"place": String(place), "day": Weather.day, "picture": text})
	while all.size() > MOST:
		all.pop_front()
	changed.emit()


func has(place: StringName) -> bool:
	return all.any(func(d: Dictionary) -> bool: return d.place == String(place))


## The picture of one of them, or null.
static func image_of(d: Dictionary) -> Texture2D:
	var text := str(d.get("picture", ""))
	if text == "":
		return null
	var im := Image.new()
	if im.load_webp_from_buffer(Marshalls.base64_to_raw(text)) != OK or im.is_empty():
		return null
	return ImageTexture.create_from_image(im)


func pack() -> Dictionary:
	return {"all": all.duplicate(true)}


func unpack(d: Dictionary) -> void:
	all.clear()
	for one: Variant in Saves.list(d, "all").slice(0, MOST):
		if one is Dictionary and Places.ALL.has(StringName(Saves.word(one, "place"))) and str(one.get("picture", "")).length() < BIGGEST:
			all.append({"place": Saves.word(one, "place"), "day": int(Saves.number(one, "day", 1, 0, 1e6)), "picture": str(one.get("picture", ""))})
	changed.emit()
