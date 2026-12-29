extends "res://workshop/tests/test_wreck.gd"
## Tries to get stuck in the shipwreck: through every doorway and hole both ways, forwards, backwards, and with the button to
## crouch or dive held down.

## From one side to the other: to starboard, up from the keel, forward from the stern.
const WAYS := {
	"the doorway on deck": [Vector3(0, 11, 6.3), Vector3(0, 11, 8.8)],
	"the captain's door": [Vector3(2.1, 11, 12.3), Vector3(2.0, 11, 14.8)],
	"the stairs down": [Vector3(0, 11, 8.8), Vector3(0, 8.9, 13.2)],
	"the door of the mess": [Vector3(-0.1, 8.8, 13.55), Vector3(-1.9, 8.9, 13.55)],
	"the door of the first cabin": [Vector3(-0.1, 8.8, 13.85), Vector3(2.1, 8.8, 13.95)],
	"the door of the second cabin": [Vector3(-0.1, 8.8, 16.3), Vector3(2.1, 8.8, 16.3)],
	"the door of the third cabin": [Vector3(-0.1, 8.7, 18.7), Vector3(2.1, 8.7, 18.6)],
	"the door of the stairwell": [Vector3(0, 8.6, 17.95), Vector3(-1.7, 8.4, 17.95)],
	"the stairs to the engine": [Vector3(-2.5, 7.4, 18.2), Vector3(0.6, 5.4, 17.6)],
	"the way up to the shaft with air in it": [Vector3(-2.3, 5.6, 7.4), Vector3(-2.3, 8.6, 6.8)],
	"the door in the bulkhead": [Vector3(2.9, 2.6, 18.2), Vector3(2.6, 2.5, 21.4)],
	"the hole in the side of the mess": [Vector3(-3.6, 8.9, 14.1), Vector3(-6.8, 8.9, 14.8)],
	"the place where she broke": [Vector3(2.0, 4.0, 32.0), Vector3(1.6, 4.0, 41.0)],
}


func run() -> void:
	wreck = Wreck.of(self)
	stern = wreck.stern
	player.needs.process_mode = Node.PROCESS_MODE_DISABLED
	for title: String in WAYS:
		var a := aboard(WAYS[title][0].x, WAYS[title][0].y, WAYS[title][0].z)
		var b := aboard(WAYS[title][1].x, WAYS[title][1].y, WAYS[title][1].z)
		await put(a + Vector3.DOWN * (1.1 if a.y > 0.2 else 0.6))
		await go(a, 3.0)
		var how := PackedStringArray()
		for backwards: bool in [false, true]:
			if not await go(b, 6.0, 0.6, backwards):
				how.append("in" + (" backwards" if backwards else ""))
			if not await go(a, 6.0, 0.6, not backwards):
				how.append("out" + ("" if backwards else " backwards"))
		if absf(WAYS[title][0].y - WAYS[title][1].y) < 1.9: # not up and down the stairs, where nobody would dive to get up
			if not await go(b, 7.0, 0.6, false, true):
				how.append("in, low")
			if not await go(a, 7.0, 0.6, false, true):
				how.append("out, low")
		await ticks(20)
		check(title, how.is_empty(), "both ways" if how.is_empty() else "stuck: " + ", ".join(how))
