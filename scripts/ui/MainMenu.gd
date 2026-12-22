extends Control

const Backdrops := preload("res://scripts/ui/MenuBackdrops.gd")
const Tape := preload("res://scripts/ui/MenuTape.gd")

var _menu: MenuScreen
var _slot_id := ""
var _backdrop_id := ""
var _image := TextureRect.new()
var _tape := ColorRect.new()
var _ambience := AudioStreamPlayer.new()
var _starting := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	GameManager.set_state(GameManager.GameState.MAIN_MENU)
	var base := ColorRect.new()
	base.color = UIPalette.MENU_BACKGROUND
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(base)
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := ThemeManager.add_frame(self, ThemeManager.Layout.ART)
	frame.add_child(_image)
	frame.resized.connect(_fit_image)
	_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_tape)
	_ambience.bus = AudioManager.BUS_NAME
	_ambience.volume_db = -32.0
	add_child(_ambience)
	_menu = MenuScreen.new()
	_refresh()
	add_child(_menu)
	_menu.action_selected.connect(_on_action)
	SaveManager.slots_changed.connect(_refresh)
	GameSettings.menu_vhs_changed.connect(_tape.set_visible)


func _refresh() -> void:
	var slot := SaveManager.latest_slot()
	_slot_id = slot.get("slot_id", "")
	_menu.set_continue_available(not _slot_id.is_empty())
	var id := Backdrops.resolve(slot)
	if _backdrop_id == id:
		return
	_backdrop_id = id
	var config := Backdrops.load_config(id)
	for child in _image.get_children():
		child.queue_free()
	_image.texture = config.get("texture")
	_fit_image()
	if config.has("overlay") and ResourceLoader.exists(config.overlay):
		var overlay := load(config.overlay) as Script
		if overlay != null and overlay.can_instantiate():
			_image.add_child(overlay.new())
	_tape.material = Tape.create(false, config.get("vhs", .78))
	_tape.visible = GameSettings.menu_vhs
	_ambience.stream = AudioManager.menu_stream(config.get("ambience", ""))
	if _ambience.stream != null:
		_ambience.play()


func _fit_image() -> void:
	if _image.texture == null:
		return
	_image.size = _image.texture.get_size()
	var area := _image.get_parent_control().size
	var ratio := area / _image.size
	_image.scale = Vector2.ONE * minf(ratio.x, ratio.y)
	_image.position = (area - _image.size * _image.scale) * .5


func _on_action(action_id: String) -> void:
	if _starting or SaveManager.is_loading() or MenuController.has_modal():
		return
	match action_id:
		"continue":
			if not _slot_id.is_empty() and not await SaveManager.load_game(_slot_id):
				_refresh()
		"new_game":
			_starting = true
			GameManager.start_new_game()
		"load_game":
			MenuController.open_load_screen()
		"settings":
			MenuController.open_settings()
		"exit":
			MenuController.confirm_exit()
