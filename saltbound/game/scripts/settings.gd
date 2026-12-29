extends Node
## Options the player can change. Saved between sessions.

signal changed

const FILE := "user://settings.cfg"
const SIDE_BY_SIDE := 0
const STACKED := 1

var mouse_speed := 1.0
var stick_speed := 1.0
var invert_look := false
var volume := 0.7
var graphics := 0 ## 0 automatic, 1 low, 2 medium, 3 high
var fullscreen := false
var rumble := 2 ## how hard controllers shake: 0 off, 1 soft, 2 full. See feel.gd
var split := SIDE_BY_SIDE ## how two players share the screen

var _slow_for := 0.0
var _auto_scale := 1.0
var _scale_alone := 1.0 # what it was before a second player came
var _two := false
var _settle := 4.0
var _until_save := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new()) # with the slider at the top, a big splash must not crackle
	load_all()
	apply()


func load_all() -> void:
	var f := ConfigFile.new()
	if f.load(FILE) != OK:
		return
	mouse_speed = clampf(f.get_value("look", "mouse_speed", mouse_speed), 0.2, 3.0)
	stick_speed = clampf(f.get_value("look", "stick_speed", stick_speed), 0.2, 3.0)
	invert_look = f.get_value("look", "invert", invert_look)
	volume = clampf(f.get_value("sound", "level", volume), 0.0, 1.0) # was "volume" before the sounds were made quieter
	graphics = clampi(f.get_value("picture", "graphics", graphics), 0, 3)
	fullscreen = f.get_value("picture", "fullscreen", fullscreen)
	rumble = clampi(f.get_value("controller", "rumble", rumble), 0, 2)
	split = clampi(f.get_value("picture", "split", split), SIDE_BY_SIDE, STACKED)


## Saves in a moment, so that dragging a slider doesn't write the file a hundred times.
func save_soon() -> void:
	_until_save = 0.5


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _until_save > 0.0:
		save_all()


func save_all() -> void:
	_until_save = 0.0
	var f := ConfigFile.new()
	f.set_value("look", "mouse_speed", mouse_speed)
	f.set_value("look", "stick_speed", stick_speed)
	f.set_value("look", "invert", invert_look)
	f.set_value("sound", "level", volume)
	f.set_value("picture", "graphics", graphics)
	f.set_value("picture", "fullscreen", fullscreen)
	f.set_value("controller", "rumble", rumble)
	f.set_value("picture", "split", split)
	f.save(FILE)


func apply() -> void:
	AudioServer.set_bus_volume_linear(0, volume * volume * 2.0) # squared, so each notch sounds like the same change. 0.7 is as mixed
	var halves := get_tree().get_nodes_in_group(&"views")
	if _two == halves.is_empty(): # give the new way a moment, and go back to the old sharpness afterwards
		_two = not _two
		_settle = 4.0
		_slow_for = 0.0
		if _two:
			_scale_alone = _auto_scale
		else:
			_auto_scale = _scale_alone
	var view := get_viewport()
	var shadow_size := 4096
	match graphics:
		1:
			view.scaling_3d_scale = 0.7
			view.msaa_3d = Viewport.MSAA_DISABLED
			shadow_size = 2048
		2:
			view.scaling_3d_scale = 0.85
			view.msaa_3d = Viewport.MSAA_2X
		3:
			view.scaling_3d_scale = 1.0
			view.msaa_3d = Viewport.MSAA_4X
		_:
			view.scaling_3d_scale = _auto_scale
			view.msaa_3d = Viewport.MSAA_4X if _auto_scale > 0.95 else Viewport.MSAA_2X
	if _two: # two pictures are twice the work. Views makes the shadows shorter as well
		shadow_size /= 2
	RenderingServer.directional_shadow_atlas_set_size(shadow_size, true)
	for half: Viewport in halves:
		_like_the_window(half, view)
	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		var now := DisplayServer.window_get_mode()
		var is_full := now == DisplayServer.WINDOW_MODE_FULLSCREEN or now == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if fullscreen and not is_full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif not fullscreen and is_full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	changed.emit()


## Half a screen is drawn the same way as the whole window would be, only with simpler shapes far away.
func _like_the_window(half: Viewport, window: Viewport) -> void:
	for option: StringName in [&"scaling_3d_mode", &"scaling_3d_scale", &"msaa_3d", &"screen_space_aa", &"use_taa", &"use_debanding", &"use_hdr_2d", &"use_occlusion_culling",
			&"texture_mipmap_bias", &"anisotropic_filtering_level", &"positional_shadow_atlas_size", &"positional_shadow_atlas_16_bits", &"positional_shadow_atlas_quad_0",
			&"positional_shadow_atlas_quad_1", &"positional_shadow_atlas_quad_2", &"positional_shadow_atlas_quad_3"]:
		half.set(option, window.get(option))
	half.mesh_lod_threshold = window.mesh_lod_threshold * 2.0


func _process(delta: float) -> void:
	if _until_save > 0.0:
		_until_save -= delta
		if _until_save <= 0.0:
			save_all()
	_keep_up(delta)


## On automatic, draw a little less sharply if the computer can't keep up.
func _keep_up(delta: float) -> void:
	if graphics != 0 or _auto_scale <= 0.55 or get_tree().paused:
		return
	_settle -= delta
	if _settle > 0.0 or delta > 0.5: # ignore loading hiccups
		return
	var most := DisplayServer.screen_get_refresh_rate() # pictures a second the screen can show. Below zero if nobody knows
	var enough := minf(50.0, most * 0.8) if most > 0.0 else 50.0
	_slow_for = _slow_for + delta if delta > 1.0 / enough else maxf(_slow_for - delta * 2.0, 0.0)
	if _slow_for > 1.5:
		_auto_scale = maxf(_auto_scale - 0.15, 0.55)
		_slow_for = 0.0
		_settle = 2.0
		apply()
