class_name Trader
extends Node3D
## The trade on one boat: its skipper, what they say, what they have and want, and the lamps. The boat itself is a Visitor,
## and visits.gd decides when it comes.

const STAY := 300.0 ## seconds it lies beside you
const LAST_CALL := 60.0 ## the horn goes this long before it leaves
const EARSHOT := 26.0 ## metres you can hear them talk
const CALL := 8.5 ## and how far off you can still trade
const LINES := {
	&"nola": {
		"name": "Nola",
		"hello": ["Nola. This is Patience. We're both slow.", "Morning. Or whatever it is. I buy fish."],
		"again": ["Still floating, I see. Well done.", "Back again. So are you.", "I could smell your lunch from the reef. That's a compliment."],
		"friend": ["There you are. I kept you the good ice.", "The cat asked after you. He didn't, but he looked up."],
		"aboard": ["Mind the winch. It minds nobody.", "Come on, then. Boots are fine. It's a trawler."],
		"chat": ["The cat's name is Admiral. He doesn't answer to it.", "I had a house once. It stood still. Couldn't sleep a wink.",
			"My doctor said less salt. So I moved to sea and stopped seeing him.", "Forty years at this. I've been seasick twice. Both times on land."],
		"night": ["Nice night. Stars don't charge either.", "I leave the lamp on. The fish like a bit of a read."],
		"day": ["Hot one. The ice is mostly for me.", "Wind's fair. Wouldn't trust it, but it's fair."],
		"hint": ["Moray in the reef holes. Don't put your hand in. He won't give it back.", "Coral trout sit under ledges. Go down quiet and wait.",
			"Fish bite best when the sun's low. So do I.", "Trevally hunt where the waves hit rock. Hold on with both hands.", "Mandarinfish come out at dusk, down in the rubble. Prettiest thing you'll ever sell me."],
		"small_fish": ["That's a fish. Technically.", "I've had bigger in a sandwich. Still, I'll take it."],
		"fish": ["Good fish. Fair price. Next.", "That'll do nicely."],
		"big_fish": ["Now that is a fish.", "Did you catch that, or did it give up?"],
		"live_fish": ["Still kicking. Worth more that way. Same as me."],
		"sold": ["Sold. No refunds, no complaints.", "Look after it. Salt gets into everything."],
		"no_money": ["No money. No worries. Bring me a fish."],
		"order": ["I've got a regular who's fussy. Have a look at the note.", "If you're out that way, there's money in it."],
		"paid": ["Exactly what I asked for. That never happens."],
		"last": ["One minute. Then I'm off. The tide doesn't wait and nor does the cat."],
		"bye": ["See you when I see you.", "Mind the shark. He's no conversation."],
		"stowaway": ["You're still on my boat. I'm flattered. Hop off.", "I'm not going anywhere with you on it. Take your time."],
		"hit": ["Oi. That's my good side."], "angry": ["Right. That's enough of that. Sell your own fish."], "moving": ["You're off somewhere. I'll hang back."], "give_up": ["Another day, then."]},
	&"jasper": {
		"name": "Jasper",
		"hello": ["Ahoy! Jasper. I mend, I hem, and I have opinions.", "Oh, thank goodness. People. Look at those sleeves. Hello!"],
		"again": ["You came back! Or I did. Lovely, either way.", "Is that the same shirt? It is. How brave.", "Stand up straight. There. You look nearly expensive."],
		"friend": ["My favourite raft! I put the kettle on when I saw the smoke.", "I made you a discount. It's a bit loose at the back."],
		"aboard": ["Bare feet are welcome here. Boots are tolerated.", "Mind the washing. The red shirt bites."],
		"chat": ["I was in suits, in the city. Then one day I wasn't.", "Every patch on that sail is somewhere I've been. The big button was a dare.",
			"I sail because the engine and I are not on speaking terms.", "The sock on the line is single. If you see the other one, be kind."],
		"night": ["Moonlight is very forgiving. You both look marvellous.", "I sew by feel after dark. That explains the long johns."],
		"day": ["Good drying weather. I judge every day by the washing.", "Sun like this fades everything but me."],
		"hint": ["A palm leaf hat keeps the thirst off. It also suits nobody, so don't worry.", "Someone buried silver where one palm stands alone. A person of taste.",
			"Clownfish never stray far from home. I tried it once. Overrated.", "Cloth burns, tears and fades. Rope just sulks. Use rope.", "There's an old giant of a wrasse at the reef. Wears that forehead very well."],
		"small_fish": ["Oh, no thank you. Try Nola. She has the apron for it."], "fish": ["Oh, no thank you. Try Nola."], "big_fish": ["Goodness. Not near the linen, please."], "live_fish": ["It's looking at me. Please don't."],
		"bought": ["Lovely stuff. I know just the trousers.", "Yes, yes, yes. Into the basket."], "treasure": ["Oh, it's gorgeous. Are you sure? I'm not going to ask again."],
		"sold": ["It's you. I'd say that anyway, but it is.", "Wear it in. Then wear it out. Then come back."],
		"no_money": ["A little short? So are most of my trousers. Bring me something to swap."],
		"order": ["I could use a hand with something. There's a note.", "If you happen to find any of these, I'd be ever so grateful. And generous."],
		"paid": ["You remembered! Look at that. I could cry. I won't, it stains."],
		"last": ["One minute, my dears! The wind has turned and I must pretend it was my idea."],
		"bye": ["Lovely to see you! Do something about that collar!", "Fair winds! Hand wash only!"],
		"stowaway": ["You're still aboard, you know. I can't sail off with half a raft's crew.", "No hurry. I'll just stand here and look at your hems."],
		"hit": ["Careful! That hull is mostly paint!"], "angry": ["Well! I have never. Goodbye. And that colour does nothing for you."], "moving": ["You're on the move! I'll wait till you've settled."], "give_up": ["You're clearly busy. Next time!"]},
	&"boof": {
		"name": "Boof",
		"hello": ["G'DAY! BOOF! WHAT? NO, BOOF! IT'S THE ENGINE! YOU GET USED TO IT!", "HELLO! I BUY SCRAP! SORRY, WAS THAT LOUD?"],
		"again": ["LOOK WHO IT IS! WHO IS IT?", "GOOD TO SEE YOU! WHAT? NO, I'VE EATEN!", "BACK AGAIN! I SAVED YOU A WASHING MACHINE!"],
		"friend": ["BEST CUSTOMERS I'VE GOT! ONLY ONES, TOO!", "MATES' RATES TODAY! WHAT? NO, MATES! NOT CRATES! I'VE GOT CRATES AS WELL!"],
		"aboard": ["COME ABOARD! DON'T TOUCH THE ENGINE! I TOUCHED IT ONCE!", "MIND THE DUCK! HE'S NOT FOR SALE!"],
		"chat": ["YOU WANT SOAP? OH! ROPE! NO, GOT NO SOAP EITHER!", "THAT CARAVAN'S DONE FOUR THOUSAND SEA MILES! NEVER SEEN A ROAD!",
			"I HAD TWO GLOVES ONCE! THOSE WERE THE DAYS!", "THE SOLAR PANELS RUN THE RADIO! THE ENGINE RUNS ON SPITE!"],
		"night": ["LOVELY AND QUIET AT NIGHT, ISN'T IT?", "I PUT THE COLOURED LIGHTS UP FOR THE FISH! THEY'VE NOT SAID ANYTHING!"],
		"day": ["GOOD DAY FOR IT! WHAT ARE WE DOING?", "SUN'S OUT! THE RADIO'S HAPPY!"],
		"hint": ["THE FREIGHTER LOST ITS BELL WHEN THE BOW CAME OFF! STILL DOWN THERE! TOO HEAVY FOR ME!", "SHARK BIT MY RUBBER TYRE ONCE! ONLY ONCE! HANG THEM ROUND YOUR EDGE!",
			"THREE GOOD HITS WITH A SPEAR AND A SHARK LOSES INTEREST! SAME AS MY SISTER!", "SCRAP MELTS IN A FURNACE! SO DOES A BOOT! ASK ME HOW I KNOW!", "SOMETHING SHINES UP BY GULL ROCKS! THE GULLS WON'T DISCUSS IT!"],
		"small_fish": ["IS THAT A FISH? I'M MORE OF A SPANNER MAN!"], "fish": ["NOT ME, MATE! NOLA DOES FISH! LADY WITH THE CAT!"], "big_fish": ["THAT'S HUGE! WHAT WOULD I DO WITH IT?"], "live_fish": ["IT MOVED! TAKE IT AWAY!"],
		"bought": ["BEAUTIFUL! LOOK AT THE RUST ON THAT!", "I'LL HAVE IT! I'VE ALWAYS WANTED ANOTHER ONE!"], "treasure": ["NOW THAT IS OLD! AS OLD AS MY SANDWICH! YOU SURE?"],
		"sold": ["DONE! NO WARRANTY! NO WHAT? NO WARRANTY!", "GOOD CHOICE! IT NEARLY WORKS!"],
		"no_money": ["NO MONEY? NO DRAMA! BRING ME SOMETHING RUSTY!"],
		"order": ["I'M BUILDING SOMETHING! WROTE DOWN WHAT I NEED! SPELLING'S MY OWN!", "SEE THE NOTE! IF YOU FIND ANY, I'M PAYING PROPERLY!"],
		"paid": ["YOU BEAUTY! THAT'S THE LOT! I'D HUG YOU BUT I'M ALL GREASE!"],
		"last": ["ONE MINUTE! THEN I'M OFF! IF SHE STARTS!"],
		"bye": ["SEE YOU LATER! WHAT? LATER!", "HOOROO! DON'T FEED THE SHARK!"],
		"stowaway": ["YOU'RE STILL ON ME BOAT! I DON'T MIND! BUT I'VE GOT A THING AT FOUR!", "OFF YOU HOP! OR GRAB A SPANNER!"],
		"hit": ["DID YOU HEAR SOMETHING?"], "angry": ["RIGHT! THAT WAS ME BOAT! I'M OFF!"], "moving": ["YOU GO AHEAD! I'LL WAIT HERE!"], "give_up": ["YOU'RE A HARD PERSON TO PARK NEXT TO!"]},
}

@export var kind := &"nola"
@export var boat: Visitor
@export var skipper: Skipper
@export var stands := PackedVector3Array() ## beside the stall, at the left rail, where they work, at the right rail
@export var facings := PackedFloat32Array() ## which way they face there
@export var radio_at := Vector3.INF

var stock: Dictionary[StringName, Dictionary] = {} ## kind: {"n", "price", "scarce"}
var left := STAY ## seconds until it goes
var visits: Visits
var angry := false

var _lit := 0.0
var _said := {} # the last line of each sort
var _until_chat := 12.0
var _greeted: Dictionary[Player, bool] = {}
var _waved := 0.0
var _horned := false
var _called := false
var _stowed := 0.0
var _hits := 0
var _radio: AudioStreamPlayer3D
var _lamps: Array[OmniLight3D] = []
var _bright: Array[float] = []


func _ready() -> void:
	for l: OmniLight3D in find_children("*", "OmniLight3D", false):
		_lamps.append(l)
		_bright.append(l.light_energy)
	boat.arrived.connect(_on_arrived)
	boat.gave_up.connect(_on_gave_up)
	if radio_at != Vector3.INF:
		_radio = WorldSounds.loop(&"radio_music", self, -15.0, 7.0, 190.0)
		_radio.position = radio_at
	add_to_group(&"hailable")
	add_to_group(&"creatures")


func title() -> String:
	return LINES[kind].name


func trust() -> float:
	return visits.memory(kind).trust if visits else 0.0


## What they ask for one of these.
func price_of(what: StringName) -> int:
	return int(stock[what].price)


## What they give for something, when it is worth this much to them.
func fair(pays: int) -> int:
	return pays


## They think better of you, or worse.
func like_you(by: float) -> void:
	visits.like(kind, by)


## What they would like you to bring next time. Empty if nothing.
func order() -> Dictionary:
	return visits.memory(kind).order


## Do fish in the live wells on the raft count as well as the ones you carry?
func counts_the_raft(_who: Player) -> bool:
	return true


## Is this person still near enough to deal with?
func hears(who: Player) -> bool:
	return boat.distance_to(who.global_position) <= CALL + 1.5


## Who they are and what they do, for the card when there is nothing else to show on it.
func about() -> Array[String]:
	return [{&"nola": "Nola, fish buyer", &"jasper": "Jasper, tailor", &"boof": "Boof, scrap dealer"}.get(kind, title()),
		{&"nola": "Buys fish, dead or alive. Alive is better.", &"jasper": "Sells clothes and cloth. Buys cloth, and anything old and pretty.", &"boof": "Buys scrap and treasure. Sells what is left of other things."}.get(kind, "")]


## How long you have, in words. Nothing if they aren't going anywhere.
func how_long() -> String:
	return "%s leaves in %s" % [title(), TradePage.time_in_words(left)]


## Somebody pressed the back button on the page. True if there is something to go back to.
func go_back(_who: Player) -> bool:
	return false


## They have just set out. A new load, and they start at the rail.
func set_out() -> void:
	stock = Market.load_up(kind, trust(), Crew.of(self))
	left = STAY
	angry = false
	_hits = 0
	_horned = false
	_called = false
	_stowed = 0.0
	_waved = 0.0
	_greeted.clear()
	_until_chat = 14.0
	skipper.be_at(stands[0], facings[0], &"stand")


# ---------------------------------------------------------------- all the time

func _process(delta: float) -> void:
	if boat.state == Visitor.Way.AWAY:
		return
	_light(delta)
	var who := nearest()
	var far := boat.distance_to(who.global_position) if who else 999.0
	_mind(who, far)
	match boat.state:
		Visitor.Way.COMING:
			if not _horned and far < 210.0:
				_horned = true
				boat.horn()
			_waved += delta
			if far < (150.0 if trust() > 0.4 else 80.0) and _waved > 9.0:
				_waved = 0.0
				skipper.wave(3.6)
		Visitor.Way.LYING:
			_lie(delta, who, far)
		Visitor.Way.WAITING:
			left -= delta * 0.5
		Visitor.Way.GOING:
			_waved += delta
			if far < 40.0 and _waved > 5.0 and not angry:
				_waved = -30.0
				skipper.wave(4.0)


func _lie(delta: float, who: Player, far: float) -> void:
	left -= delta
	for one in visits.world.players:
		if one.ship == boat and not _greeted.get(one, false):
			_greeted[one] = true
			say_to(one, &"aboard")
	if left < LAST_CALL and not _called:
		_called = true
		boat.horn()
		say(&"last")
		skipper.wave(2.0)
	if left <= 0.0:
		_try_to_go(delta)
		return
	_until_chat -= delta
	if _until_chat <= 0.0 and who and far < 7.0 and skipper.talking <= 0.0 and not _is_trading():
		_until_chat = randf_range(20.0, 34.0)
		say([&"chat", &"hint", &"hint", &"night" if Weather.is_night() else &"day", &"chat"].pick_random())


## Nobody is taken along by mistake. It waits until everyone is off, and says so now and then.
func _try_to_go(delta: float) -> void:
	if not boat.aboard().is_empty() or _is_trading():
		_stowed -= delta
		if _stowed <= 0.0 and not _is_trading():
			_stowed = 16.0
			say(&"stowaway")
		return
	say(&"bye")
	skipper.wave(4.0)
	boat.leave()


func _is_trading() -> bool:
	for one in visits.world.players:
		if is_trading_with(one):
			return true
	return false


func is_trading_with(who: Player) -> bool:
	var bag := BagScreen.of(who)
	return bag != null and bag.open and bag.guest is TradePage and (bag.guest as TradePage).trader == self


## Where to stand and what to look at.
func _mind(who: Player, far: float) -> void:
	if who == null or far > 60.0:
		skipper.watch(Vector3.INF)
	else:
		skipper.watch(who.camera.global_position)
	var spot := 0
	var doing := &"stand"
	if boat.state == Visitor.Way.LYING and who:
		if who.ship == boat or far > 24.0:
			spot = 0 if who.ship == boat else 2
			doing = &"stand" if who.ship == boat else &"work"
			if spot == 2:
				skipper.watch(Vector3.INF)
		else: # by the rail, on the side where you are
			spot = 3 if boat.to_local(who.global_position).x > 0.0 else 1
			doing = &"lean" if far < 9.0 else &"stand"
	elif boat.state == Visitor.Way.COMING and who and far < 160.0:
		spot = 3 if boat.to_local(who.global_position).x > 0.0 else 1
	if skipper.waving <= 0.0 or not skipper.walking:
		skipper.go_to(stands[spot], facings[spot], doing)


func _light(delta: float) -> void:
	var want := 1.0 if Weather.hour > 18.2 or Weather.hour < 6.0 or Weather.rain > 0.5 else 0.0
	_lit = move_toward(_lit, want, delta * 0.7)
	(boat.boat_lamps.material_override as ShaderMaterial).set_shader_parameter(&"burn", _lit)
	var near := boat._nearest_person() < 130.0
	for i in _lamps.size():
		_lamps[i].visible = _lit > 0.02 and near
		_lamps[i].light_energy = _bright[i] * _lit * (1.0 + 0.04 * sin(Time.get_ticks_msec() * 0.009 + i * 2.0))


func nearest() -> Player:
	var best: Player = null
	var least := INF
	for who in visits.world.players:
		var d := boat.distance_to(who.global_position)
		if d < least:
			least = d
			best = who
	return best


# ---------------------------------------------------------------- talking

func _on_arrived() -> void:
	var m := visits.memory(kind)
	if m.visits == 0:
		say(&"hello", 7.0)
	else:
		say(&"friend" if m.trust > 0.45 and randf() < 0.6 else &"again", 6.0)
	m.visits += 1
	skipper.wave(3.0)
	visits.arrived(self)


func _on_gave_up() -> void:
	say(&"give_up")
	boat.leave()


## Says one of their lines to everyone who can hear.
func say(sort: StringName, seconds := 0.0) -> void:
	for who in visits.world.players:
		if boat.distance_to(who.global_position) < EARSHOT:
			say_to(who, sort, seconds)


func say_to(who: Player, sort: StringName, seconds := 0.0) -> void:
	var some: Array = LINES[kind].get(String(sort), [])
	if some.is_empty():
		return
	var line: String = some.pick_random()
	if some.size() > 1 and _said.get(sort, "") == line: # not the same one twice running
		line = some[(some.find(line) + 1) % some.size()]
	_said[sort] = line
	tell(who, line, seconds)


## Any words at all.
func tell(who: Player, line: String, seconds := 0.0) -> void:
	var long := seconds if seconds > 0.0 else clampf(2.2 + line.length() * 0.055, 3.0, 8.0)
	skipper.talk(minf(long * 0.6, 3.5))
	var card := SpeechCard.of(who)
	if card:
		card.show_line(title(), line, long)


# ---------------------------------------------------------------- pressing the button

func is_open() -> bool:
	return boat.state == Visitor.Way.LYING and not angry


## Close enough to call across to, and looking at them. player.gd asks this when there is nothing nearer to use.
func can_hail(who: Player) -> bool:
	if not is_open() or who.mode != Player.Mode.WALK or who.global_position.distance_to(skipper.global_position) > CALL + 3.0 or boat.distance_to(who.global_position) > CALL:
		return false
	var way := skipper.global_position + Vector3(0, 1.1, 0) - who.camera.global_position
	return way.normalized().dot(-who.camera.global_basis.z) > 0.955


func usable(_who: Player) -> bool:
	return is_open()


func prompt(who: Player) -> String:
	return "Trade with %s" % title() if who.ship == boat else "Call across to %s" % title()


func use(who: Player) -> void:
	if not is_open():
		return
	var bag := BagScreen.of(who)
	if bag == null:
		return
	var page: TradePage = (load("res://scenes/trade_page.tscn") as PackedScene).instantiate()
	page.trader = self
	bag.show_page(page, title())
	if randf() < 0.5 and not visits.memory(kind).order.is_empty() and not visits.memory(kind).order.taken:
		say_to(who, &"order")


# ---------------------------------------------------------------- being hit. The spear and the hook ask this of anything alive

## A spear in the hull, the deck or the skipper. One that only goes past, after a fish, is nobody's business.
func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	if boat.state == Visitor.Way.AWAY or boat.state == Visitor.Way.GOING:
		return false
	for i in 9:
		var p := boat.to_local(from.lerp(to, i / 8.0))
		if absf(p.x) < boat.wide / 2.0 and absf(p.z) < boat.long / 2.0 and p.y > -0.5 and p.y < boat.deck_height + 0.05:
			return true
		var them := boat.to_local(skipper.global_position)
		if Vector2(p.x - them.x, p.z - them.z).length() < 0.28 + radius and p.y > them.y and p.y < them.y + 1.75:
			return true
	return false


func hurt(who: Player) -> void:
	_hits += 1
	WorldSounds.play_at(&"knock", who.global_position, -10.0)
	if _hits < 2:
		say_to(who, &"hit")
		return
	if not angry:
		angry = true
		visits.like(kind, -0.30)
		say(&"angry")
		boat.horn()
		left = 0.0


func startle(who: Player = null, _at := Vector3.ZERO) -> void:
	if who and skipper.talking <= 0.0:
		say_to(who, &"hit")
