extends Twist
## The client lied. Once they have it in their hands they find out what it really is. Then they can hand it over as agreed, or take
## it to somebody who ought to know, for less money and more trust. There is a story for each kind of job.

const READY := true
const LESS := 0.6 ## of the pay, from the other one
const WAITS := 1.8 ## seconds between getting it and finding out

## to: who else would like to know, best first. title and says: what they find out. tell: what they say to the other one, and
## answer: what comes back. %s is whoever asked for it.
const STORIES: Dictionary[StringName, Dictionary] = {
	&"catch": {"to": [&"pip", &"marrow"], "title": "It has a name", "says": "There's a tag on its fin, in very small letters. \"Gerald. If found, please return to Pip.\" Nobody said the fish was on the run. Somebody else has the butter ready.",
		"tell": "Is this your Gerald?", "answer": "GERALD! You absolute hero. Did he say anything?"},
	&"salvage": {"to": [&"marrow", &"nan"], "title": "That isn't scrap", "says": "Under the weed it's a ballot box, with the harbour seal still on it. So that's where the last election went. %s must have known, or wouldn't have been so exact about where to look.",
		"tell": "I found your missing votes", "answer": "Sixty for me, and two hundred for the fish. Best keep this between us."},
	&"salvage_motor": {"to": [&"marrow", &"nan"], "title": "She didn't just sink", "says": "There is a neat round hole through the casing, and another in the launch, both made with a drill. Nobody lost this boat. Somebody got paid for it, and that was %s.",
		"tell": "That launch was sunk on purpose", "answer": "I paid out for that launch. In coins. I counted them twice. Give me that."},
	&"salvage_crate": {"to": [&"nan", &"marrow"], "title": "It isn't medicine", "says": "The red cross is still wet. Under the lid are four hundred tins of peaches, all from Nan's own cellar. She has been asking for them since June, and %s has been helping her look.",
		"tell": "Are these your peaches?", "answer": "My PEACHES. I've been serving people turnip, and saying sorry for it. Sit. You eat first."},
	&"delivery": {"to": [&"marrow", &"tug"], "title": "Tea cups, my foot", "says": "The lid has come loose. No straw and no cups: forty silver spoons, each with somebody's name on it. There are forty people in town who've been stirring their tea with a pencil.",
		"tell": "Has anybody here lost a spoon?", "answer": "My spoon. My MOTHER'S spoon. Right. Leave this with me."},
	&"rescue": {"to": [&"pip", &"nan"], "title": "Not lost at all", "says": "They weren't adrift. They were getting away. Eleven years of washing up to pay off one dinner, and %s wants them back at the sink. They ask you very quietly if there is anywhere else.",
		"tell": "Can you find a quiet corner for somebody?", "answer": "There's a hammock behind the water tank. I never saw you, and I never saw them."},
	&"hunt": {"to": [&"nan", &"marrow"], "title": "Some monster", "says": "It's old, and half blind. There are nineteen hooks in its jaw, all of them the kind that %s sells. It never went for anybody. It just stopped being afraid of being hit.",
		"tell": "About that monster. Look at these hooks", "answer": "Nineteen. That poor old thing. I'll be having a word, and it won't be a quiet one."},
	&"repair": {"to": [&"marrow", &"pip"], "title": "What it really runs", "says": "Now that it works, you can smell what it's for. That pipe doesn't carry water. It carries rum, all the way to %s, and it has done for years. You've just mended the longest still in the sea.",
		"tell": "Do you know where the rum comes from?", "answer": "I do now. I'll shut it down. Slowly. On a Monday."},
	&"repair_mast": {"to": [&"marrow", &"nan"], "title": "What the mast says", "says": "The last wire is hardly on when it starts to talk. Names of boats, what is in them, and when they sail tonight. Raiders pay well for that. So this is why %s missed the wireless so much.",
		"tell": "You should hear what that mast tells the raiders", "answer": "So that's how they always knew. Well. Tonight I'll read out some boats of my own."},
	&"repair_buoy": {"to": [&"marrow", &"pip"], "title": "The bell hangs wrong", "says": "Under the new paint there's an old number. This bell belongs over deep water, a long way from here. Where it is now it leads boats onto the rocks, and %s gets first pick of whatever washes up.",
		"tell": "That bell leads boats onto the rocks", "answer": "Four boats since the spring, and I blamed the rum. I'll have it towed back before dark."},
	&"tow": {"to": [&"nan", &"pip"], "title": "Fresh paint", "says": "The paint on the stern is still sticky. Under it is another name: Nan's Joy. That's no broken boat of %s's. It was only broken into.",
		"tell": "Is this one yours, by any chart?", "answer": "My Joy! I thought the sea had her. Eat something. Sit down. EAT."},
	&"stakeout": {"to": [&"pip", &"marrow"], "title": "Whose is it?", "says": "There is a label in the sack, in neat blue letters: \"Property of Pip. Please don't.\" Your thief was only taking it back. The one who steals in this town is %s.",
		"tell": "I think these are yours", "answer": "My pencils! All of them! You're the first grown up who ever checked."},
	&"survey": {"to": [&"marrow", &"tug"], "title": "Not blank by accident", "says": "Somebody rubbed this part out on purpose. It's a safe way in to the town, in any weather, past every rock. Whoever has your drawing can come in the dark. %s swore it was for a school project.",
		"tell": "You had better look at this chart", "answer": "There are three people who know that way in. Four, now. Burn it. Thank you."},
}

var found_out := false
var told_other := false ## they took it to the other one

var _until := -1.0


static func fits(kind: StringName) -> bool:
	return STORIES.has(kind)


func begin() -> void:
	job.got.connect(func() -> void: _until = WAITS)


func story() -> Dictionary:
	var kind := str(job.offer.get("kind", "delivery"))
	var own := StringName("%s_%s" % [kind, str(job.offer.get("what", ""))]) # some sorts of a job have a story of their own
	return STORIES[own] if STORIES.has(own) else STORIES.get(StringName(kind), STORIES[&"delivery"])


## Who would like to know: the first one on the list who isn't the one that asked, and who lets you in.
func other() -> StringName:
	var town := Town.of(job)
	for who: StringName in story().to:
		if who != StringName(job.offer.get("from", "")) and (who != &"marrow" or town == null or town.bridge_is_open()):
			return who
	return &"marrow"


func tick(delta: float) -> void:
	if _until < 0.0:
		return
	_until -= delta
	if _until < 0.0:
		found_out = true
		for who in job.world.players:
			PaperCard.show_to(who, {"title": story().title, "says": _named(story().says), "hand": &"plain"})
			who.sounds.play("lie_reveal", -10.0, 0.0)
			who.controls.rumble(0.1, 0.35, 0.18)
		job.jobs.changed()


func _named(line: String) -> String:
	return line % JobNote.name_of(StringName(job.offer.from)) if line.contains("%s") else line


func words(line: String, _who: Player) -> String:
	if not found_out or job.step != &"back":
		return line
	return "%s\nOr show %s what it really is, for less" % [line.get_slice("\n", 0), JobNote.name_of(other())]


func other_mark() -> Vector3:
	return job.jobs.place_of(other()) if found_out and job.step == &"back" else Vector3.INF


func leads_to(resident: StringName) -> bool:
	return found_out and resident == other()


func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	if not found_out or job.step != &"back" or resident != other() or not _can_tell(who):
		return []
	return [{"say": story().tell, "do": func() -> void: _tell(who), "first": true, "answer": story().answer}]


## Only once the job could be handed in, and a fish has to be here for somebody to know it by its tag.
func _can_tell(who: Player) -> bool:
	if job.has_method(&"take_it"):
		return not job.goods.is_empty() and is_instance_valid(job.goods[0]) and job.goods[0].global_position.distance_to(job.jobs.place_of(other())) < 120.0
	return not job.options_for(StringName(job.offer.from), who).is_empty()


## The other one gets it. Whatever has to be handed over goes the way the job would do it.
func _tell(who: Player) -> void:
	told_other = true
	var jobs := job.jobs
	if job.has_method(&"take_it"): # it goes home, and nobody pays by the kilo for a friend
		job.call(&"take_it")
		jobs.finish(who)
	else:
		(job.options_for(StringName(job.offer.from), who)[0]["do"] as Callable).call()
	if jobs.current == job: # it wouldn't let go of it
		told_other = false
		return
	Town.of(jobs).like(1)


func pays(share: float) -> float:
	return share * LESS if told_other else share


func pack() -> Dictionary:
	return {"found_out": found_out or _until >= 0.0}


func unpack(d: Dictionary) -> void:
	found_out = Saves.yes(d, "found_out")
