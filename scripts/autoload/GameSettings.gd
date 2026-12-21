extends Node

signal skip_prologue_changed(value: bool)
signal dev_tools_changed(value: bool)
signal menu_vhs_changed(enabled: bool)

const SETTINGS_PATH := "user://settings.cfg"

var skip_prologue := false
var dev_tools_enabled := true
var menu_vhs := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		skip_prologue = bool(config.get_value("gameplay", "skip_prologue", false))
		dev_tools_enabled = bool(config.get_value("general", "dev_tools", true))
		menu_vhs = bool(config.get_value("general", "menu_vhs", true))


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


func save_settings() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("gameplay", "skip_prologue", skip_prologue)
	config.set_value("general", "dev_tools", dev_tools_enabled)
	config.set_value("general", "menu_vhs", menu_vhs)
	config.save(SETTINGS_PATH)
