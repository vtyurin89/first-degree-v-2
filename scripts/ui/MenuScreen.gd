extends Control
class_name MenuScreen

signal action_selected(action_id: String)

enum Mode { MAIN, PAUSE }

const Tape := preload("res://scripts/ui/MenuTape.gd")
const ITEMS_MAIN := [
	{"id": "continue", "key": "MENU_CONTINUE"},
	{"id": "new_game", "key": "MENU_NEW_GAME"},
	{"id": "load_game", "key": "MENU_LOAD_GAME"},
	{"id": "settings", "key": "MENU_SETTINGS"},
	{"id": "exit", "key": "MENU_QUIT"},
]
const ITEMS_PAUSE := [
	{"id": "continue", "key": "MENU_CONTINUE"},
	{"id": "save_game", "key": "MENU_SAVE_GAME"},
	{"id": "load_game", "key": "MENU_LOAD_GAME"},
	{"id": "settings", "key": "MENU_SETTINGS"},
	{"id": "exit", "key": "MENU_EXIT"},
]

var _mode := Mode.MAIN
var _can_continue := false
var _pause_tape: Control
var _letters := CanvasGroup.new()
var _title := Label.new()
var _items := VBoxContainer.new()
var _mono := SystemFont.new()
var _switch := AudioStreamPlayer.new()
var _selected: Button


func configure(mode: int) -> void:
	assert(not is_inside_tree(), "Configure a menu before adding it to the scene tree")
	_mode = mode


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _mode == Mode.PAUSE:
		_build_pause_backdrop()
	_letters.clear_margin = 8
	_letters.fit_margin = 5
	var frame := ThemeManager.add_frame(self, ThemeManager.Layout.ART)
	frame.add_child(_letters)
	_set_vhs(GameSettings.menu_vhs)
	GameSettings.menu_vhs_changed.connect(_set_vhs)
	_mono.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Menlo", "monospace"])
	_title.text = "FIRST DEGREE"
	_title.add_theme_font_override("font", _mono)
	_title.add_theme_color_override("font_color", UIPalette.MENU_TITLE)
	_letters.add_child(_title)
	_items.mouse_filter = Control.MOUSE_FILTER_PASS
	_letters.add_child(_items)
	_switch.stream = AudioManager.menu_stream("res://assets/audio/ui/menu_A.wav")
	_switch.volume_db = -18
	add_child(_switch)
	_build_items()
	frame.resized.connect(_layout_menu)
	LocalizationManager.locale_changed.connect(_on_locale_changed)
	MenuController.menu_uncovered.connect(_restore_focus, CONNECT_DEFERRED)


func _build_pause_backdrop() -> void:
	var dim := ColorRect.new()
	dim.color = UIPalette.MENU_PAUSE_DIM
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	# Capture the dimmed scene even if gameplay already sampled the screen.
	_pause_tape = Control.new()
	_pause_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_tape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_pause_tape)
	var capture := BackBufferCopy.new()
	capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_pause_tape.add_child(capture)
	var effect := ColorRect.new()
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	effect.material = Tape.create(false, .78)
	_pause_tape.add_child(effect)


func _set_vhs(enabled: bool) -> void:
	_letters.material = Tape.create(true, .92) if enabled else null
	if _pause_tape != null:
		_pause_tape.visible = enabled


func set_continue_available(available: bool) -> void:
	_can_continue = available
	if is_node_ready() and _mode == Mode.MAIN:
		var button := _items.get_child(0) as Button
		button.disabled = not available
		button.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
		if not available and _selected == button:
			_selected = _items.get_child(1) as Button


func _layout_menu() -> void:
	var area := (_letters.get_parent() as Control).size
	var unit := minf(area.y / 1080., area.x / 1350.)
	_title.position = area * Vector2(.066, .193)
	_title.add_theme_font_size_override("font_size", roundi(71 * unit))
	_items.position = area * Vector2(.06, .365)
	_items.add_theme_constant_override("separation", roundi(6 * unit))
	for button: Button in _items.get_children():
		button.custom_minimum_size = Vector2(490, 60) * unit
		button.add_theme_font_size_override("font_size", roundi(45 * unit))
		var cursor := button.get_child(0) as Label
		cursor.add_theme_font_size_override("font_size", roundi(45 * unit))
	_items.reset_size()


func _restore_focus() -> void:
	if is_instance_valid(_selected) and not MenuController.has_modal() and not SaveManager.is_loading():
		_selected.grab_focus()


func _on_locale_changed(_locale: String) -> void:
	var list := ITEMS_MAIN if _mode == Mode.MAIN else ITEMS_PAUSE
	for i in list.size():
		_items.get_child(i).text = "  " + tr(list[i].key)
	_layout_menu()


func _build_items() -> void:
	var list := ITEMS_MAIN if _mode == Mode.MAIN else ITEMS_PAUSE
	var first: Button
	for item in list:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.theme_type_variation = UITheme.MENU_ITEM
		button.disabled = _mode == Mode.MAIN and item.id == "continue" and not _can_continue
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		_style_item(button)
		button.mouse_entered.connect(func():
			if not button.disabled:
				button.grab_focus()
		)
		button.pressed.connect(action_selected.emit.bind(item.id))
		_items.add_child(button)
		if first == null and not button.disabled:
			first = button
	_on_locale_changed(LocalizationManager.current_locale)
	first.grab_focus()


func _style_item(button: Button) -> void:
	button.add_theme_font_override("font", _mono)
	for state in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", UIPalette.MENU_TEXT)
	button.add_theme_color_override("font_hover_color", UIPalette.MENU_TEXT)
	button.add_theme_color_override("font_pressed_color", UIPalette.MENU_SELECTED)
	button.add_theme_color_override("font_focus_color", UIPalette.MENU_SELECTED)
	button.add_theme_color_override("font_disabled_color", UIPalette.MENU_DISABLED)
	var cursor := Label.new()
	cursor.text = ">"
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor.add_theme_font_override("font", _mono)
	cursor.add_theme_color_override("font_color", UIPalette.MENU_CURSOR)
	cursor.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cursor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cursor.hide()
	button.add_child(cursor)
	button.focus_entered.connect(func():
		if is_instance_valid(_selected) and _selected != button:
			_switch.play()
		_selected = button
		cursor.show()
		button.add_theme_color_override("font_hover_color", UIPalette.MENU_SELECTED)
	)
	button.focus_exited.connect(func():
		cursor.hide()
		button.add_theme_color_override("font_hover_color", UIPalette.MENU_TEXT)
	)
