extends SceneTree
## Writes the project settings and the controls into project.godot.
## Run:  godot --headless --path game --script res://workshop/setup_project.gd


func _init() -> void:
	var s := {
		"application/config/name": "Saltbound",
		"application/config/version": "0.3.0",
		"application/config/description": "A game about living at sea.",
		"application/run/main_scene": "res://scenes/world.tscn",
		"application/config/icon": "res://assets/icon.png",
		"application/boot_splash/bg_color": Color(0.055, 0.13, 0.155),
		"application/boot_splash/image": "res://assets/splash.png",
		"application/boot_splash/stretch_mode": 1,
		"application/run/max_fps": 0,
		"autoload/Sea": "*res://scripts/sea.gd",
		"autoload/Settings": "*res://scripts/settings.gd",
		"autoload/Weather": "*res://scripts/weather.gd",
		"display/window/size/viewport_width": 1920,
		"display/window/size/viewport_height": 1080,
		"display/window/size/mode": 2,
		"display/window/size/window_width_override": 1280,
		"display/window/size/window_height_override": 720,
		"display/window/stretch/mode": "canvas_items",
		"display/window/stretch/aspect": "expand",
		"gui/theme/custom": "res://assets/theme.tres",
		"physics/3d/physics_engine": "Jolt Physics",
		"physics/common/physics_interpolation": true,
		"physics/common/physics_jitter_fix": 0.0,
		"rendering/renderer/rendering_method": "forward_plus",
		"rendering/renderer/rendering_method.web": "gl_compatibility",
		"rendering/rendering_device/driver.windows": "vulkan",
		"rendering/anti_aliasing/quality/msaa_3d": 2,
		"rendering/textures/default_filters/anisotropic_filtering_level": 3,
		"rendering/lights_and_shadows/directional_shadow/size": 4096,
		"rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality": 2,
		"rendering/environment/defaults/default_clear_color": Color(0.055, 0.13, 0.155),
		"importer_defaults/texture": {"compress/mode": 1, "compress/lossy_quality": 0.92, "mipmaps/generate": true, "detect_3d/compress_to": 0},
		"layer_names/3d_physics/layer_1": "world",
		"layer_names/3d_physics/layer_2": "ship",
		"layer_names/3d_physics/layer_3": "players",
		"layer_names/3d_physics/layer_4": "things to use",
		"layer_names/3d_physics/layer_5": "ground",
		"layer_names/3d_physics/layer_6": "loose things",
		"layer_names/3d_render/layer_1": "world",
		"layer_names/3d_render/layer_11": "only player 1 sees",
		"layer_names/3d_render/layer_12": "only player 2 sees",
		"layer_names/3d_render/layer_13": "body of player 1",
		"layer_names/3d_render/layer_14": "body of player 2",
		"shader_globals/sea_waves_a": {"type": "mat4", "value": Projection.IDENTITY},
		"shader_globals/sea_waves_b": {"type": "mat4", "value": Projection.IDENTITY},
		"shader_globals/sea_shelters": {"type": "mat4", "value": Projection.IDENTITY},
		"shader_globals/sea_shelters_b": {"type": "mat4", "value": Projection.IDENTITY},
		"shader_globals/sea_shelter_least": {"type": "vec4", "value": Vector4(1, 1, 1, 1)},
		"shader_globals/sea_shelter_least_b": {"type": "vec4", "value": Vector4(1, 1, 1, 1)},
		"shader_globals/swimmers": {"type": "vec4", "value": Vector4(1e5, 1e5, 1e5, 1e5)},
	}
	# What scripts/weather.gd tells every kind of paint about the hour. These values only count until it starts.
	for part: String in ["sun_direction", "light_above", "light_below", "light_under", "light_sun", "sun_at", "moon_at", "sky_top", "sky_middle", "sky_low", "sky_haze",
			"cloud_lit", "cloud_dark", "sea_tint", "sea_shoal"]:
		s["shader_globals/" + part] = {"type": "vec3", "value": Vector3(0.5, 0.5, 0.5)}
	for part: String in ["night", "sky_glow", "cloud_glow", "cloud_grow", "cloud_turn", "storm_at", "bolt", "squall", "foul", "wall", "sea_mirror", "sea_glint", "wind"]:
		s["shader_globals/" + part] = {"type": "vec4", "value": Vector4.ZERO}
	s["shader_globals/flat_light"] = {"type": "float", "value": 0.0}
	for key: String in s:
		ProjectSettings.set_setting(key, s[key])

	# The controls. Movement and looking on a controller are read straight from the sticks in player_input.gd.
	action("move_forward", [key_event(KEY_W), key_event(KEY_UP)])
	action("move_back", [key_event(KEY_S), key_event(KEY_DOWN)])
	action("move_left", [key_event(KEY_A), key_event(KEY_LEFT)])
	action("move_right", [key_event(KEY_D), key_event(KEY_RIGHT)])
	action("sprint", [key_event(KEY_SHIFT), pad(JOY_BUTTON_LEFT_STICK)])
	action("jump", [key_event(KEY_SPACE), pad(JOY_BUTTON_A)])
	action("crouch", [key_event(KEY_C), key_event(KEY_CTRL), pad(JOY_BUTTON_B)])
	action("interact", [key_event(KEY_E), pad(JOY_BUTTON_X)])
	action("use_tool", [mouse(MOUSE_BUTTON_LEFT), key_event(KEY_F), trigger(JOY_AXIS_TRIGGER_RIGHT)])
	action("aim", [mouse(MOUSE_BUTTON_RIGHT), key_event(KEY_R), trigger(JOY_AXIS_TRIGGER_LEFT)])
	action("bag", [key_event(KEY_TAB), key_event(KEY_I), pad(JOY_BUTTON_Y)])
	action("build", [key_event(KEY_B), pad(JOY_BUTTON_DPAD_UP)])
	action("book", [key_event(KEY_J), pad(JOY_BUTTON_DPAD_LEFT)])
	action("torch", [key_event(KEY_T), pad(JOY_BUTTON_DPAD_DOWN)])
	action("heal", [key_event(KEY_H), pad(JOY_BUTTON_DPAD_RIGHT)])
	action("next_tool", [mouse(MOUSE_BUTTON_WHEEL_DOWN), key_event(KEY_X), pad(JOY_BUTTON_RIGHT_SHOULDER)])
	action("last_tool", [mouse(MOUSE_BUTTON_WHEEL_UP), key_event(KEY_Z), pad(JOY_BUTTON_LEFT_SHOULDER)])
	action("page_last", [key_event(KEY_Q), pad(JOY_BUTTON_LEFT_SHOULDER)]) # these three only do something in the bag
	action("page_next", [key_event(KEY_E), pad(JOY_BUTTON_RIGHT_SHOULDER)])
	action("drop", [key_event(KEY_G), pad(JOY_BUTTON_X)])
	for n in 9:
		action("tool_%d" % (n + 1), [key_event((KEY_1 + n) as Key)])
	action("pause", [key_event(KEY_ESCAPE), key_event(KEY_P), pad(JOY_BUTTON_START)])
	# Menus. Godot has no controller button for these two until you choose one. MenuPad does the moving about.
	action("ui_accept", [menu_key(KEY_ENTER), menu_key(KEY_KP_ENTER), menu_key(KEY_SPACE), pad(JOY_BUTTON_A)])
	action("ui_cancel", [menu_key(KEY_ESCAPE), pad(JOY_BUTTON_B)])

	var err := ProjectSettings.save()
	print("project settings saved: ", error_string(err))
	quit(0 if err == OK else 1)


func action(title: String, events: Array[InputEvent]) -> void:
	ProjectSettings.set_setting("input/" + title, {"deadzone": 0.3, "events": events})


func key_event(code: Key) -> InputEvent:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.device = -1
	return e


func menu_key(code: Key) -> InputEvent:
	var e := InputEventKey.new()
	e.keycode = code
	e.device = -1
	return e


func mouse(button: MouseButton) -> InputEvent:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.device = -1
	return e


func trigger(axis: JoyAxis) -> InputEvent:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = 1.0
	e.device = -1
	return e


func pad(button: JoyButton) -> InputEvent:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.device = -1
	return e
