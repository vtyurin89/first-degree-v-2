extends Control
class_name SettingsDialog

signal closed

var _title: Label
var _close_x: Button
var _tab_general: Button
var _tab_controls: Button
var _tab_sound: Button
var _pages: TabContainer
var _sound_page: VBoxContainer
var _master_volume: HSlider
var _ambience_volume: HSlider
var _general_page: VBoxContainer
var _controls_page: VBoxContainer
var _language_label: Label
var _language_ru: Button
var _language_en: Button
var _skip_check: CheckBox
var _skip_hint: Label
var _dev_tools_check: CheckBox
var _dev_tools_hint: Label
var _menu_vhs: CheckBox
var _save_button: Button
var _close_button: Button
var _control_actions: Array = []
var _active_tab := "general"
var _built := false
var _draft_locale := ""
var _draft_skip_prologue := false
var _draft_dev_tools := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_built = true
	_snapshot_settings()
	_apply_texts()
	_set_tab("general")
	_tab_general.grab_focus()
	LocalizationManager.locale_changed.connect(_on_locale_changed)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeManager.add_frame(self).add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 460)
	panel.add_theme_stylebox_override("panel", UIPalette.make_style(UIPalette.BG_PANEL, UIPalette.GREY_LINE, 1, 2, 28))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	_title = Label.new()
	_title.theme_type_variation = UITheme.MODAL_TITLE
	_title.add_theme_color_override("font_color", UIPalette.WHITE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)

	_close_x = Button.new()
	_close_x.text = "✕"
	_close_x.flat = true
	_close_x.focus_mode = Control.FOCUS_NONE
	_close_x.custom_minimum_size = Vector2(28, 28)
	_close_x.add_theme_font_size_override("font_size", 18)
	_close_x.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
	_close_x.add_theme_color_override("font_hover_color", UIPalette.RED_BRIGHT)
	_close_x.pressed.connect(func() -> void: closed.emit())
	header.add_child(_close_x)

	var line := ColorRect.new()
	line.color = UIPalette.GREY_LINE
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(line)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vbox.add_child(tabs)

	_tab_general = _make_tab_button()
	_tab_general.pressed.connect(func() -> void: _set_tab("general"))
	tabs.add_child(_tab_general)

	_tab_controls = _make_tab_button()
	_tab_controls.pressed.connect(func() -> void: _set_tab("controls"))
	tabs.add_child(_tab_controls)

	_tab_sound = _make_tab_button()
	_tab_sound.pressed.connect(func() -> void: _set_tab("sound"))
	tabs.add_child(_tab_sound)

	_pages = TabContainer.new()
	_pages.tabs_visible = false
	_pages.use_hidden_tabs_for_min_size = true
	_pages.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_pages)

	_general_page = VBoxContainer.new()
	_general_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_general_page.add_theme_constant_override("separation", 14)
	_pages.add_child(_general_page)

	var language_row := HBoxContainer.new()
	language_row.add_theme_constant_override("separation", 10)
	_general_page.add_child(language_row)

	_language_label = Label.new()
	_language_label.theme_type_variation = UITheme.LOG
	_language_label.add_theme_color_override("font_color", UIPalette.TEXT)
	_language_label.custom_minimum_size = Vector2(220, 0)
	_language_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	language_row.add_child(_language_label)

	var language_spacer := Control.new()
	language_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	language_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	language_row.add_child(language_spacer)

	_language_ru = Button.new()
	_language_ru.custom_minimum_size = Vector2(150, 40)
	_language_ru.theme_type_variation = UITheme.BUTTON
	_language_ru.focus_mode = Control.FOCUS_ALL
	_language_ru.pressed.connect(_on_language_selected.bind("ru"))
	language_row.add_child(_language_ru)

	_language_en = Button.new()
	_language_en.custom_minimum_size = Vector2(150, 40)
	_language_en.theme_type_variation = UITheme.BUTTON
	_language_en.focus_mode = Control.FOCUS_ALL
	_language_en.pressed.connect(_on_language_selected.bind("en"))
	language_row.add_child(_language_en)

	_skip_check = CheckBox.new()
	_skip_check.theme_type_variation = UITheme.CHECK
	_skip_check.focus_mode = Control.FOCUS_ALL
	_skip_check.custom_minimum_size = Vector2(0, 36)
	_skip_check.add_theme_color_override("font_color", UIPalette.TEXT)
	_skip_check.add_theme_color_override("font_hover_color", UIPalette.WHITE)
	_skip_check.add_theme_color_override("font_pressed_color", UIPalette.WHITE)
	_skip_check.add_theme_color_override("font_focus_color", UIPalette.WHITE)
	_skip_check.toggled.connect(_on_skip_toggled)
	_general_page.add_child(_skip_check)

	_skip_hint = Label.new()
	_skip_hint.theme_type_variation = UITheme.SMALL
	_skip_hint.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
	_skip_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_general_page.add_child(_skip_hint)

	_dev_tools_check = CheckBox.new()
	_dev_tools_check.theme_type_variation = UITheme.CHECK
	_dev_tools_check.focus_mode = Control.FOCUS_ALL
	_dev_tools_check.custom_minimum_size = Vector2(0, 36)
	_dev_tools_check.add_theme_color_override("font_color", UIPalette.TEXT)
	_dev_tools_check.add_theme_color_override("font_hover_color", UIPalette.WHITE)
	_dev_tools_check.add_theme_color_override("font_pressed_color", UIPalette.WHITE)
	_dev_tools_check.add_theme_color_override("font_focus_color", UIPalette.WHITE)
	_dev_tools_check.toggled.connect(_on_dev_tools_toggled)
	_general_page.add_child(_dev_tools_check)

	_dev_tools_hint = Label.new()
	_dev_tools_hint.theme_type_variation = UITheme.SMALL
	_dev_tools_hint.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
	_dev_tools_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_general_page.add_child(_dev_tools_hint)
	_menu_vhs = CheckBox.new()
	_menu_vhs.theme_type_variation = UITheme.CHECK
	_menu_vhs.add_theme_color_override("font_color", UIPalette.TEXT)
	_general_page.add_child(_menu_vhs)

	var general_spacer := Control.new()
	general_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	general_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_general_page.add_child(general_spacer)

	_controls_page = VBoxContainer.new()
	_controls_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_controls_page.add_theme_constant_override("separation", 6)
	_pages.add_child(_controls_page)

	_add_control_row("WASD / ARROWS", "CONTROLS_MOVE")
	_add_control_row("MOUSE", "CONTROLS_LOOK")
	_add_control_row("E", "CONTROLS_INTERACT")
	_add_control_row("SPACE / ENTER", "CONTROLS_ADVANCE")
	_add_control_row("LMB", "CONTROLS_PIN")
	_add_control_row("ESC", "CONTROLS_PAUSE")
	_add_control_row("TAB", "CONTROLS_INVENTORY")

	var controls_spacer := Control.new()
	controls_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controls_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_page.add_child(controls_spacer)

	_sound_page = VBoxContainer.new()
	_sound_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sound_page.add_theme_constant_override("separation", 14)
	_pages.add_child(_sound_page)
	_master_volume = _add_volume_row("SETTINGS_MASTER_VOLUME", GameSettings.master_volume)
	_ambience_volume = _add_volume_row("SETTINGS_AMBIENCE_VOLUME", GameSettings.ambience_volume)
	tree_exiting.connect(AudioManager.apply_saved_volumes)

	var footer := HBoxContainer.new()
	vbox.add_child(footer)

	var footer_spacer := Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(footer_spacer)

	_close_button = Button.new()
	_close_button.custom_minimum_size = Vector2(180, 44)
	_close_button.theme_type_variation = UITheme.BUTTON
	_close_button.focus_mode = Control.FOCUS_ALL
	_style_secondary(_close_button)
	_close_button.pressed.connect(func() -> void: closed.emit())
	footer.add_child(_close_button)

	_save_button = Button.new()
	_save_button.custom_minimum_size = Vector2(180, 44)
	_save_button.theme_type_variation = UITheme.BUTTON
	_save_button.focus_mode = Control.FOCUS_ALL
	_style_primary(_save_button)
	_save_button.pressed.connect(_on_save_pressed)
	footer.add_child(_save_button)


func _add_volume_row(key: String, initial: int) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.y = 40
	_sound_page.add_child(row)
	var caption := Label.new()
	caption.text = key
	caption.theme_type_variation = UITheme.LOG
	caption.add_theme_color_override("font_color", UIPalette.TEXT)
	caption.custom_minimum_size.x = 220
	row.add_child(caption)

	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.max_value = 100
	slider.step = 1
	slider.value = initial
	slider.add_theme_stylebox_override("slider", UIPalette.make_style(UIPalette.GREY_LINE, UIPalette.GREY_LINE, 0, 1, 2))
	for state in ["grabber_area", "grabber_area_highlight"]:
		slider.add_theme_stylebox_override(state, UIPalette.make_style(UIPalette.SELECTED_BG, UIPalette.SELECTED_BG, 0, 1, 2))
	row.add_child(slider)

	var percent := Label.new()
	percent.text = "%d%%" % initial
	percent.custom_minimum_size.x = 56
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	percent.add_theme_color_override("font_color", UIPalette.TEXT)
	row.add_child(percent)
	slider.value_changed.connect(func(value: float) -> void:
		percent.text = "%d%%" % value
		AudioManager.apply_volumes(_master_volume.value, _ambience_volume.value)
	)
	return slider


func _make_tab_button() -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(220, 40)
	button.theme_type_variation = UITheme.BUTTON
	button.focus_mode = Control.FOCUS_ALL
	return button


func _add_control_row(key: String, action_key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size = Vector2(0, 32)
	_controls_page.add_child(row)

	var key_label := Label.new()
	key_label.theme_type_variation = UITheme.LOG
	key_label.add_theme_color_override("font_color", UIPalette.RED_BRIGHT)
	key_label.custom_minimum_size = Vector2(220, 0)
	key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key_label.text = key
	row.add_child(key_label)

	var action_label := Label.new()
	action_label.theme_type_variation = UITheme.SMALL
	action_label.add_theme_color_override("font_color", UIPalette.TEXT)
	action_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(action_label)

	_control_actions.append({"label": action_label, "key": action_key})


func _snapshot_settings() -> void:
	_draft_locale = LocalizationManager.current_locale
	_draft_skip_prologue = GameSettings.skip_prologue
	_draft_dev_tools = GameSettings.dev_tools_enabled
	_menu_vhs.button_pressed = GameSettings.menu_vhs


func _apply_texts() -> void:
	_title.text = tr("SETTINGS_TITLE")
	_tab_general.text = tr("SETTINGS_TAB_GENERAL")
	_tab_controls.text = tr("SETTINGS_TAB_CONTROLS")
	_tab_sound.text = tr("SETTINGS_TAB_SOUND")
	_language_label.text = tr("SETTINGS_LANGUAGE")
	_language_ru.text = tr("LANGUAGE_RU")
	_language_en.text = tr("LANGUAGE_EN")
	_skip_check.text = tr("SETTINGS_SKIP_PROLOGUE")
	_skip_check.button_pressed = _draft_skip_prologue
	_skip_hint.text = tr("SETTINGS_SKIP_HINT")
	_dev_tools_check.text = tr("SETTINGS_DEV_TOOLS")
	_menu_vhs.text = tr("SETTINGS_MENU_VHS")
	_dev_tools_check.button_pressed = _draft_dev_tools
	_dev_tools_hint.text = tr("SETTINGS_DEV_TOOLS_HINT")
	_save_button.text = tr("COMMON_SAVE")
	_close_button.text = tr("COMMON_CLOSE")
	for entry in _control_actions:
		var label: Label = entry["label"]
		label.text = tr(String(entry["key"]))
	_style_tabs()
	_style_language_buttons()


func _set_tab(tab: String) -> void:
	_active_tab = tab
	var page: Control = {"general": _general_page, "controls": _controls_page, "sound": _sound_page}[tab]
	_pages.current_tab = _pages.get_tab_idx_from_control(page)
	_style_tabs()


func _on_locale_changed(_locale: String) -> void:
	_apply_texts()
	if _active_tab == "controls":
		_tab_controls.grab_focus()
	elif _active_tab == "sound":
		_tab_sound.grab_focus()
	else:
		_tab_general.grab_focus()


func _on_language_selected(locale: String) -> void:
	_draft_locale = locale
	_style_language_buttons()


func _on_skip_toggled(pressed: bool) -> void:
	_draft_skip_prologue = pressed


func _on_dev_tools_toggled(pressed: bool) -> void:
	_draft_dev_tools = pressed


func _on_save_pressed() -> void:
	GameSettings.set_skip_prologue(_draft_skip_prologue)
	GameSettings.set_dev_tools_enabled(_draft_dev_tools)
	GameSettings.set_menu_vhs(_menu_vhs.button_pressed)
	GameSettings.set_volumes(int(_master_volume.value), int(_ambience_volume.value))
	if LocalizationManager.current_locale != _draft_locale:
		LocalizationManager.set_locale(_draft_locale)
	closed.emit()


func _style_tabs() -> void:
	_style_tab(_tab_general, _active_tab == "general")
	_style_tab(_tab_controls, _active_tab == "controls")
	_style_tab(_tab_sound, _active_tab == "sound")


func _style_tab(button: Button, active: bool) -> void:
	var normal := _make_button_box(UIPalette.SELECTED_BG if active else Color(0, 0, 0, 0))
	var hover := _make_button_box(UIPalette.SELECTED_BG.darkened(0.1) if active else UIPalette.BG_BAR)
	var pressed_style := _make_button_box(UIPalette.SELECTED_BG.darkened(0.15))
	var focus := _make_button_box(UIPalette.SELECTED_BG if active else UIPalette.BG_BAR)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.add_theme_stylebox_override("focus", focus)
	var text_color := UIPalette.SELECTED_TEXT if active else UIPalette.TEXT
	var hover_color := UIPalette.SELECTED_TEXT if active else UIPalette.WHITE
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", hover_color)
	button.add_theme_color_override("font_pressed_color", hover_color)
	button.add_theme_color_override("font_focus_color", hover_color)


func _make_button_box(bg: Color, border_color: Color = Color(0, 0, 0, 0), border_width: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(2)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 9
	box.content_margin_bottom = 9
	return box


func _style_language_buttons() -> void:
	_style_language_button(_language_ru, _draft_locale == "ru")
	_style_language_button(_language_en, _draft_locale == "en")


func _style_language_button(button: Button, active: bool) -> void:
	if active:
		_style_primary(button)
	else:
		_style_secondary(button)


func _style_primary(button: Button) -> void:
	var normal := _make_button_box(UIPalette.SELECTED_BG)
	var hover := _make_button_box(UIPalette.WHITE)
	var pressed_style := _make_button_box(UIPalette.SELECTED_BG.darkened(0.1))
	var focus := _make_button_box(UIPalette.SELECTED_BG)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", UIPalette.SELECTED_TEXT)
	button.add_theme_color_override("font_hover_color", UIPalette.SELECTED_TEXT)
	button.add_theme_color_override("font_pressed_color", UIPalette.SELECTED_TEXT)
	button.add_theme_color_override("font_focus_color", UIPalette.SELECTED_TEXT)


func _style_secondary(button: Button) -> void:
	var normal := _make_button_box(Color(0, 0, 0, 0), UIPalette.GREY_LINE, 1)
	var hover := _make_button_box(UIPalette.BG_BAR, UIPalette.GREY, 1)
	var pressed_style := _make_button_box(UIPalette.BG_DEEP, UIPalette.GREY, 1)
	var focus := _make_button_box(UIPalette.BG_BAR, UIPalette.GREY, 1)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", UIPalette.TEXT)
	button.add_theme_color_override("font_hover_color", UIPalette.WHITE)
	button.add_theme_color_override("font_pressed_color", UIPalette.WHITE)
	button.add_theme_color_override("font_focus_color", UIPalette.WHITE)
