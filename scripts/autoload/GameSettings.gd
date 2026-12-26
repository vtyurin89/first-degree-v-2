extends Node

signal skip_prologue_changed(value: bool)
signal dev_tools_changed(value: bool)
signal menu_vhs_changed(enabled: bool)

const SETTINGS_PATH := "user://settings.cfg"
const DISPLAY_MODES := [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
const WINDOW_SIZES := [Vector2i(960, 540), Vector2i(1152, 648), Vector2i(1280, 720),
	Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(1920, 1200), Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160)]
var _display: Dictionary = {}
var base_size: Vector2i

var skip_prologue := false
var dev_tools_enabled := true
var controller := preload("res://scripts/exploration/ControllerSettings.gd").new()
var menu_vhs := true
var master_volume := 100
var ambience_volume := 100


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	base_size = get_window().content_scale_size
	load_settings()
	if dev_tools_enabled and OS.is_debug_build():
		controller.load_local()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		skip_prologue = bool(config.get_value("gameplay", "skip_prologue", false))
		dev_tools_enabled = bool(config.get_value("general", "dev_tools", true))
		menu_vhs = bool(config.get_value("general", "menu_vhs", true))
		master_volume = clampi(int(config.get_value("audio", "master", 100)), 0, 100)
		ambience_volume = clampi(int(config.get_value("audio", "ambience", 100)), 0, 100)
		if config.has_section("display") and DisplayServer.get_name() != "headless":
			_display = display_defaults()
			for key in _display:
				var value: Variant = config.get_value("display", key, _display[key])
				if typeof(value) == typeof(_display[key]):
					_display[key] = value
			if not _display.mode in DISPLAY_MODES:
				_display = display_defaults()
			var sizes := resolutions(_display.mode)
			if not _display.resolution in sizes:
				_display.resolution = sizes.back()
			apply_display(_display)


func resolutions(mode: int) -> Array[Vector2i]:
	var screen := get_window().current_screen
	var limit := DisplayServer.screen_get_size(screen)
	if mode == Window.MODE_WINDOWED:
		limit = DisplayServer.screen_get_usable_rect(screen).size - Vector2i(32, 64)
	var result: Array[Vector2i] = []
	for candidate: Vector2i in WINDOW_SIZES:
		if candidate.x <= limit.x and candidate.y <= limit.y:
			result.append(candidate)
	if result.is_empty() or (mode != Window.MODE_WINDOWED and not limit in result):
		result.append(limit)
	return result


func display_defaults() -> Dictionary:
	var sizes := resolutions(Window.MODE_WINDOWED)
	return {"mode": Window.MODE_WINDOWED, "resolution": base_size if base_size in sizes else sizes.back(), "vsync": true}


func current_display() -> Dictionary:
	var w := get_window()
	return {"mode": w.mode if w.mode in DISPLAY_MODES else Window.MODE_WINDOWED,
		"resolution": w.content_scale_size if w.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN] else w.size,
		"vsync": DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED}


func apply_display(options: Dictionary, change_window := true) -> void:
	var w := get_window()
	if change_window:
		var target: Vector2i = options.resolution
		var screen := w.current_screen
		if options.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
			# Godot presents at desktop resolution. Fit the requested scene without stretching the HUD.
			w.mode = options.mode
			w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
			w.content_scale_size = target
			var logical := Vector2(target) / Vector2(base_size)
			w.content_scale_factor = minf(logical.x, logical.y)
			var ratio := Vector2(target) / Vector2(DisplayServer.screen_get_size(screen))
			w.scaling_3d_scale = maxf(ratio.x, ratio.y)
		else:
			w.mode = Window.MODE_WINDOWED
			w.content_scale_size = base_size
			w.content_scale_factor = 1.0
			w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
			w.scaling_3d_scale = 1.0
			w.size = target
			w.position = DisplayServer.screen_get_usable_rect(screen).get_center() - w.size / 2
			if options.mode == Window.MODE_MAXIMIZED:
				w.mode = Window.MODE_MAXIMIZED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if options.vsync else DisplayServer.VSYNC_DISABLED)


func confirm_display(options: Dictionary) -> bool:
	var previous := _display
	_display = options.duplicate()
	if save_settings() != OK:
		_display = previous
		return false
	return true


func set_volumes(master: int, ambience: int) -> void:
	if master_volume == master and ambience_volume == ambience:
		return
	master_volume = clampi(master, 0, 100)
	ambience_volume = clampi(ambience, 0, 100)
	save_settings()


func set_menu_vhs(enabled: bool) -> void:
	if menu_vhs != enabled:
		menu_vhs = enabled
		save_settings()
		menu_vhs_changed.emit(enabled)


func set_skip_prologue(value: bool) -> void:
	if skip_prologue == value:
		return
	skip_prologue = value
	save_settings()
	skip_prologue_changed.emit(skip_prologue)


func set_dev_tools_enabled(value: bool) -> void:
	if dev_tools_enabled == value:
		return
	dev_tools_enabled = value
	save_settings()
	dev_tools_changed.emit(dev_tools_enabled)


func save_settings() -> Error:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("gameplay", "skip_prologue", skip_prologue)
	config.set_value("general", "dev_tools", dev_tools_enabled)
	config.set_value("general", "menu_vhs", menu_vhs)
	config.set_value("audio", "master", master_volume)
	config.set_value("audio", "ambience", ambience_volume)
	for removed in ["fps", "scale", "screen"]:
		if config.has_section_key("display", removed):
			config.erase_section_key("display", removed)
	for key in _display:
		config.set_value("display", key, _display[key])
	return config.save(SETTINGS_PATH)
