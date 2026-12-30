extends Twist
## It only shows itself at night. By day there are signs of it, so you know what you are waiting for, and a bunk makes the time go
## by. After dark a light comes up in the water there, and whatever you came for can be had.

const READY := true
const FROM := 19.2 ## the hour it starts to show
const TO := 5.0 ## and when it goes again
const NEAR := 30.0

## What you find by day, and what you see when it is dark.
const SIGNS: Dictionary[StringName, Array] = {
	&"catch": ["Scales on the water, and weed bitten clean through. They feed here, but not while the sun is up.", "The water is full of eyes. They're biting"],
	&"salvage": ["Tooth marks all round the buoy, and a card: \"It sleeps right on top of the thing. When it's dark it goes out to eat. Don't be there while it's in.\"", "Something long swims off into the dark. It has gone out to eat"],
	&"delivery": ["An empty hammock and a cold stove. The note says: \"Asleep. Back when it's dark. If you're selling something, swim.\"", "A light goes on. Somebody is up"],
	&"rescue": ["A card on a string: \"Not while the sun's up. They're looking for me with a telescope. Come when it's dark, and please don't wave.\"", "It's dark enough. Somebody out there waves back"],
	&"hunt": ["Something has rubbed its back on this buoy all night long, and left some of it behind. It sleeps by day, deep down.", "The water goes quiet. It's up"],
	&"repair": ["A card in a bottle top: \"Nothing out here is switched on by day, to save the lamps. You won't see what's wrong until it all starts up at dusk.\"", "It all starts up, coughs and stops. That's the fault"],
	&"tow": ["A card on the mooring line: \"This boat is under arrest until dark. After that the guard has gone home. Signed, the guard.\"", "The guard has gone home. She's all yours"],
	&"survey": ["By day it's water like any other. Somebody has scratched into the buoy: LOOK DOWN WHEN IT'S DARK.", "The whole sea bed is glowing. You can see every rock"],
}

var shows := false ## it is dark, and there it is
var seen := false ## somebody has looked at the sign
var sign_of: Node3D = null


## A stakeout waits for the dark all by itself, and so do the three that are hunted. Somebody adrift can't wait that long.
static func fits(kind: StringName) -> bool:
	return not kind in [&"stakeout", &"hunt", &"rescue"]


static func is_dark() -> bool:
	return Weather.hour >= FROM or Weather.hour < TO


## The sign goes beside the spot, and not in the middle of it. On the docks it stands on the boards.
func begin() -> void:
	sign_of = (load("res://scenes/jobs/night_sign.tscn") as PackedScene).instantiate()
	sign_of.set("twist", self)
	var town := get_tree().get_first_node_in_group(&"town_place")
	var on_land: bool = town != null and town.call(&"is_in_town", job.site)
	sign_of.position = job.site if on_land else Vector3(job.site.x + 5.0, 0.0, job.site.z + 3.0) # first, because a buoy stays where it starts
	add_child(sign_of)
	if on_land:
		sign_of.call(&"on_land")


func signs() -> Array:
	return SIGNS.get(StringName(str(job.offer.get("kind", ""))), SIGNS[&"catch"])


func tick(_delta: float) -> void:
	var now := is_dark()
	if now != shows:
		shows = now
		if now and not job.has_it and job.how_far(job.site) < 170.0:
			job.tell_all(signs()[1], 6.0)
			WorldSounds.play_at(&"ship_bell", sign_of.global_position + Vector3.UP * 2.0, -12.0, 0.8)
		job.jobs.changed()
	sign_of.set("glows", 1.0 if shows and not job.has_it else 0.0)


func allows(_who: Player) -> bool:
	return is_dark()


func why_not() -> String:
	return "Not before dark"


## A bunk makes the day go by.
func wake_at() -> float:
	return -1.0 if is_dark() or job.has_it or job.step == &"back" else FROM + 0.3


## Someone has had a look at the sign.
func looked(who: Player) -> void:
	seen = true
	PaperCard.show_to(who, {"title": "Not by day", "says": signs()[0], "hand": &"plain"})
	job.jobs.changed()


func words(line: String, who: Player) -> String:
	if is_dark() or job.has_it or job.step == &"back" or not (seen or job.is_there):
		return line
	var near := Vector2(who.global_position.x - job.site.x, who.global_position.z - job.site.z).length() < NEAR * 2.0
	if near and not seen:
		return "Nothing to see here by day\nThere is a buoy with something on it. Have a look"
	return "Wait here for the night\nLie down in a bunk, and it will be dark when you get up"


func pack() -> Dictionary:
	return {"seen": seen}


func unpack(d: Dictionary) -> void:
	seen = Saves.yes(d, "seen")
