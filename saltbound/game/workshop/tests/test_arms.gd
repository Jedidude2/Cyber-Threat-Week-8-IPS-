extends "res://workshop/tests/test_kit.gd"
## Nobody may see where an arm of their own ends, whatever a tool does with their hands and whatever shape the picture has.
## Every pose of every tool is tried here. An elbow may only be a little inside the picture while a hand is at full stretch.

const SHAPES: Dictionary[String, float] = {"one player": 0.6745, "side by side": 0.8226, "one above the other": 0.3356} ## where the bottom of the picture is, see Arm.edge
const MOST := -0.90 ## -1 is the bottom edge and 0 the middle
const STATES: Dictionary[StringName, Array] = { ## what to set in the script of a tool, one pose after the other
	&"hook": [{}, {"state": 1, "power": 0.5}, {"state": 1, "power": 1.0}, {"state": 2}, {"state": 4}],
	&"spear": [{}, {"_clock": 0.05}, {"_clock": 0.1}, {"_clock": 0.25}, {"_drawing": true, "power": 0.0}, {"_drawing": true, "power": 1.0}, {"_loosed": 0.3}],
	&"axe": [{}], &"paddle": [{}], &"spear_gun": [{}, {"_loading": true, "loaded": 0.5}],
	&"rod": [{}, {"state": 1, "power": 0.5}, {"state": 1, "power": 1.0}, {"state": 2}, {"state": 3}, {"state": 3, "bite": 2}, {"state": 6}, {"state": 7}],
}


func _init() -> void:
	peaceful = true


func run() -> void:
	var hands := player.hands
	hands.set_process(false)
	hands.set_physics_process(false)
	for shape: String in SHAPES:
		var worst := -99.0
		var where := ""
		for tool: StringName in STATES:
			var script := hands.tool_named(tool)
			if script == null:
				continue
			script.set_process(false)
			hands._shown = tool
			for state: Dictionary in STATES[tool]:
				var before := {}
				for what: String in state:
					before[what] = script.get(what)
					script.set(what, state[what])
				if tool == &"rod":
					script.set("fight", FishFight.new(&"mahi_mahi", 9.0))
				var at := highest(SHAPES[shape])
				if at > worst:
					worst = at
					where = "%s %s" % [tool, state]
				for what: String in state:
					script.set(what, before[what])
				script.set("fight", null)
		for i in 21: # and the hammer, and hands with nothing in them
			hands._shown = &"hammer"
			hands._swing = i / 20.0
			var at := highest(SHAPES[shape])
			hands._shown = &"swim"
			player.stroke = i / 20.0
			player.effort = 1.0
			var swims := highest(SHAPES[shape])
			if maxf(at, swims) > worst:
				worst = maxf(at, swims)
				where = "hammer or swimming, %d" % i
		check("%s: every elbow is under the edge of the picture" % shape, worst < MOST, "%.2f with %s" % [worst, where])


## The highest elbow: -1 is at the bottom edge of the picture.
func highest(edge: float) -> float:
	var hands := player.hands
	var pose := hands._pose()
	var grips := hands._grips()
	var out := -99.0
	for i in 2:
		var arm: Arm = [hands.right_arm, hands.left_arm][i]
		if grips[i] == &"none" or pose[i].origin.y < -0.7:
			continue
		arm.edge = edge
		for k in 12: # it settles in a few steps
			arm.hold_on(pose[i], grips[i], 0.5)
		var elbow := arm.bones.get_bone_global_pose(arm.bones.find_bone("Forearm")).origin
		if elbow.z < -0.01:
			out = maxf(out, elbow.y / -elbow.z / edge)
	return out
