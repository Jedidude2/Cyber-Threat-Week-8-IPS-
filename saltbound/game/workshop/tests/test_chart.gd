extends "res://workshop/tests/kit_for_jobs.gd"
## The sea chart, what to do in the corner of the screen, and the note on Marrow's desk.


func run() -> void:
	find_them()
	quiet()
	Weather.hour = 10.0
	await ticks(40)
	await the_desk()
	await the_chart()
	await two_lines()


## Ines Marrow has one of her own, once she knows you.
func the_desk() -> void:
	town.unpack({})
	jobs.desk = {}
	for i in 30:
		if jobs.desk.is_empty():
			jobs.deal()
	check("there is a harder note on the harbour desk", not jobs.desk.is_empty() and Jobs.TWISTS[StringName(jobs.desk.twist)] >= Jobs.HARD and jobs.desk.from == "marrow", str(jobs.desk))
	var usual := jobs.make(StringName(jobs.desk.kind), StringName(jobs.desk.twist), int(jobs.desk.seed))
	check("it pays half as much again", int(jobs.desk.pays) > int(usual.pays) * 1.35, "%d and %d" % [int(jobs.desk.pays), int(usual.pays)])
	town.trust = 2
	town.seen = true
	var note := jobs.desk.duplicate(true)
	var up := jobs.offers.size()
	await talk_to(&"marrow", "Is there a note on your desk")
	var bag := BagScreen.of(player)
	check("she shows it to you", bag.open and bag.page() is BoardPage and (bag.page() as BoardPage).desk)
	await seconds(0.4)
	await tap(KEY_SPACE)
	await ticks(5)
	check("and you can take it", jobs.current != null and jobs.current.offer.id == note.id and jobs.desk.is_empty() and jobs.offers.size() == up)
	await seconds(1.2)
	jobs.give_up()
	town.unpack({})
	if bag.open:
		bag.close()


## A place goes on the chart when you come near it or somebody tells you, and the page draws it.
func the_chart() -> void:
	var chart := Chart.of(world)
	chart.unpack({})
	check("at first you know where you live", chart.all().size() == 1 and chart.has(&"home"))
	chart.hear_of_town(Vector3.ZERO)
	var told := PaperCard.of(player).card
	check("the first time the sail is up: they say there is a town", chart.rumour and not chart.has(&"town") and told.get("sketch") == &"rumour" and told.says.contains("in pencil"), str(told))
	chart.hear_of_town(Vector3.ZERO)
	check("nobody says it twice", is_same(PaperCard.of(player).card, told))
	check("somebody tells you about a place", chart.learn(&"light", player) and chart.has(&"light") and not chart.learn(&"light", player))
	check("a card shows it being drawn", PaperCard.of(player).card.get("sketch") == &"light")
	var wreck: Vector2 = Places.ALL[&"wreck"].at
	ship.put_at(wreck + Vector2(-70, 0), 0.0)
	await put_on_deck(Vector3.ZERO)
	await seconds(1.5)
	check("sail near one and it goes on by itself", chart.has(&"wreck"))
	jobs.offers.assign([jobs.make(&"delivery", &"", 3)])
	jobs.take(0, player)
	await tap(KEY_J)
	await ticks(20)
	var book := LogBook.of(player)
	for i in 12:
		if (book._tabs[book.tab].title as String) == "Chart":
			break
		await tap(KEY_SPACE)
		await ticks(20)
	var page := book._tabs[book.tab].page as ChartPage
	check("it is a page in the log book", book.open and page != null and page.is_visible_in_tree())
	check("new places are drawn while you look", page != null and page._drawing.has(&"light") and chart.fresh.is_empty(), str(page._drawing) if page else "")
	await seconds(4.5)
	check("until they are done", page != null and page._drawing.is_empty())
	await tap(KEY_G)
	await ticks(10)
	check("a job can be let go here, but not by accident", jobs.current != null)
	await tap(KEY_G)
	await ticks(10)
	check("the second time it goes", jobs.current == null and book.open)
	await tap(KEY_J)
	await ticks(20)
	var kept := chart.pack()
	chart.unpack({})
	chart.unpack(JSON.parse_string(JSON.stringify(kept)))
	check("the chart is saved", chart.has(&"light") and chart.has(&"wreck") and not chart.has(&"arch"))


## What to do for a job stays two short lines, one of them the name of it, on half a screen too.
func two_lines() -> void:
	var hud := player.hud
	var whole := hud.size
	for half: Vector2 in [Vector2(957, 1080), Vector2(1920, 537)]:
		var long: Array[String] = []
		var luck := 20
		for kind in Jobs.KINDS:
			luck += 1
			if jobs.current:
				jobs.give_up()
			jobs._put_on(jobs.make(kind, &"", luck))
			for i in 2: # at the start, and once they have what they came for
				hud.size = half
				await ticks(20)
				for title: String in ["Words", "How"]:
					var label := hud.goal.get_node("Lines/" + title) as Label
					var wide := label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
					if label.text == "" or label.text.contains("\n") or hud.goal.position.x + wide > half.x - 60.0:
						long.append("%s: %s, %d wide" % [kind, label.text, wide])
				if jobs.current:
					jobs.current.has_got()
		check("what to do stays two lines on %d by %d" % [half.x, half.y], long.is_empty(), str(long))
	hud.size = whole
	if jobs.current:
		jobs.give_up()
	await ticks(20)
