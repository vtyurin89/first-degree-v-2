extends Control
class_name DevMenu

signal closed
signal start_interrogation_requested

var _title: Label
var _hint: Label
var _interrogation_button: Button
const Portrait := preload("res://scripts/ui/DialoguePortrait.gd")
const PREVIEW_PIXELS_PER_METRE := 170.0
var _preview := Portrait.new()
var _portraits := HBoxContainer.new()
var _figures := HBoxContainer.new()
var _full_body := CheckButton.new()
var _header_close: Button
var _close_button: Button
var _built := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_built = true
	_apply_texts()
	LocalizationManager.locale_changed.connect(_on_locale_changed)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = UIPalette.with_alpha(UIPalette.OVERLAY, .62)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 236)
	panel.add_theme_stylebox_override("panel", UIPalette.make_style(UIPalette.BG_PANEL, UIPalette.GREY_LINE, 1, 2, 22))
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	box.add_child(header)

	_title = Label.new()
	_title.theme_type_variation = UITheme.MODAL_TITLE
	_title.add_theme_color_override("font_color", UIPalette.WHITE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)

	_header_close = Button.new()
	_header_close.text = "?"
	_header_close.flat = true
	_header_close.focus_mode = Control.FOCUS_NONE
	_header_close.custom_minimum_size = Vector2(28, 28)
	_header_close.add_theme_font_size_override("font_size", 18)
	_header_close.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
	_header_close.add_theme_color_override("font_hover_color", UIPalette.RED_BRIGHT)
	_header_close.pressed.connect(func() -> void: closed.emit())
	header.add_child(_header_close)

	var line := ColorRect.new()
	line.color = UIPalette.GREY_LINE
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)

	_hint = Label.new()
	_hint.theme_type_variation = UITheme.SMALL
	_hint.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hint)

	_interrogation_button = Button.new()
	_interrogation_button.theme_type_variation = UITheme.BUTTON
	_interrogation_button.custom_minimum_size = Vector2(0, 44)
	_interrogation_button.focus_mode = Control.FOCUS_ALL
	_interrogation_button.add_theme_color_override("font_color", UIPalette.SELECTED_TEXT)
	_interrogation_button.add_theme_stylebox_override("normal", UIPalette.make_style(UIPalette.SELECTED_BG, UIPalette.SELECTED_BG, 1, 2, 10))
	_interrogation_button.add_theme_stylebox_override("hover", UIPalette.make_style(UIPalette.WHITE, UIPalette.WHITE, 1, 2, 10))
	_interrogation_button.add_theme_stylebox_override("pressed", UIPalette.make_style(UIPalette.SELECTED_BG.darkened(0.12), UIPalette.SELECTED_BG, 1, 2, 10))
	_interrogation_button.pressed.connect(func() -> void: start_interrogation_requested.emit())
	box.add_child(_interrogation_button)
	_build_portrait_preview(box)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(footer)
	var player := get_tree().get_first_node_in_group("player") as PlayerController3D
	if player and OS.is_debug_build() and GameSettings.dev_tools_enabled:
		var controller := Button.new()
		controller.text = "CTRL_TITLE"
		controller.theme_type_variation = UITheme.BUTTON
		footer.add_child(controller)
		controller.pressed.connect(func():
			var page := preload("res://scripts/ui/DevController.gd").new()
			page.player = player
			box.hide()
			panel.add_child(page)
			page.back.connect(func():
				page.queue_free()
				box.show()
				controller.grab_focus()))

	_close_button = Button.new()
	_close_button.text = tr("COMMON_CLOSE")
	_close_button.theme_type_variation = UITheme.BUTTON
	_close_button.custom_minimum_size = Vector2(140, 40)
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.pressed.connect(func() -> void: closed.emit())
	footer.add_child(_close_button)
	if get_tree().current_scene.scene_file_path in [GameManager.SCENE_BLOCK, GameManager.SCENE_APARTMENT]:
		var back := Button.new()
		back.name = "ReturnStation"
		back.text = "DEV_RETURN_STATION"
		back.theme_type_variation = UITheme.BUTTON
		back.pressed.connect(func():
			closed.emit()
			GameManager.travel("dev:station"))
		footer.add_child(back)


func _build_portrait_preview(box: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	row.add_child(_portraits)
	row.add_child(_figures)
	_figures.hide()
	for id in ["anna", "weller"]:
		var character := CharacterDatabase.get_character(id)
		var portrait := _preview if id == "anna" else Portrait.new()
		_preview_column(_portraits, character).add_child(portrait)
		portrait.display(id, "neutral")
		_preview_column(_figures, character).add_child(_full_figure(character))
	var controls := VBoxContainer.new()
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 8)
	row.add_child(controls)
	_full_body.theme_type_variation = UITheme.BUTTON
	controls.add_child(_full_body)
	var shots := VBoxContainer.new()
	controls.add_child(shots)
	_full_body.toggled.connect(func(full: bool) -> void:
		_figures.visible = full
		_portraits.visible = not full
		shots.visible = not full
	)
	var group := ButtonGroup.new()
	var anna := CharacterDatabase.get_character("anna")
	var caption := Label.new()
	caption.text = anna.name_key
	caption.add_theme_color_override("font_color", UIPalette.TEXT)
	shots.add_child(caption)
	for shot in [""] + anna.cinematic_portraits.keys():
		var button := Button.new()
		button.text = "Neutral" if shot == "" else String(shot).to_pascal_case()
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = shot == ""
		button.custom_minimum_size.y = 36
		button.pressed.connect(_preview.display.bind("anna", "neutral", shot))
		shots.add_child(button)


func _preview_column(row: HBoxContainer, character: CharacterData) -> VBoxContainer:
	var column := VBoxContainer.new()
	row.add_child(column)
	var title := Label.new()
	title.text = character.full_name_key
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", character.name_color)
	column.add_child(title)
	return column


func _full_figure(character: CharacterData) -> Panel:
	var frame := Panel.new()
	frame.theme_type_variation = UITheme.PORTRAIT_PANEL
	frame.custom_minimum_size = Vector2(230, 336)
	var sprite := TextureRect.new()
	sprite.texture = character.sprite_texture
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.size = sprite.texture.get_size() * character.sprite_pixel_size * PREVIEW_PIXELS_PER_METRE
	# Use the same ground plane and world scale as the 3D billboards.
	var center_y := frame.custom_minimum_size.y - 6 - character.sprite_ground_offset * PREVIEW_PIXELS_PER_METRE
	sprite.position = Vector2(frame.custom_minimum_size.x * .5, center_y) - sprite.size * .5
	frame.add_child(sprite)
	return frame


func _apply_texts() -> void:
	if not _built:
		return
	_title.text = tr("DEV_MENU_TITLE")
	_full_body.text = tr("DEV_FULL_BODY")
	_hint.text = tr("DEV_MENU_INTERROGATION_1_HINT")
	_interrogation_button.text = tr("DEV_MENU_INTERROGATION_1")
	_close_button.text = tr("COMMON_CLOSE")


func _on_locale_changed(_locale: String) -> void:
	_apply_texts()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
