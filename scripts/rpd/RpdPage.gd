extends VBoxContainer
class_name RpdPage

signal cue(event: String)

const P := preload("res://scripts/ui/UIPalette.gd")
const BOLD := preload("res://assets/fonts/PTSans-Bold.ttf")
const FILL := Control.SIZE_EXPAND_FILL
const LIBRARY: CaseMaterialLibrary = preload("res://data/cases/materials.tres")
const DIRECTORY: RpdDirectory = preload("res://data/rpd/directory.tres")


func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_constant_override("separation", 12)
	build()


func build() -> void:
	pass


static func style(color: Color, pad := 0, border := false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_content_margin_all(pad)
	if border:
		box.set_border_width_all(1)
		box.border_color = P.OS_LINE
	return box


static func panel(parent: Control, color: Color, pad := 0) -> PanelContainer:
	var control := PanelContainer.new()
	control.add_theme_stylebox_override("panel", style(color, pad))
	parent.add_child(control)
	return control


static func row(parent: Control, gap := 12) -> HBoxContainer:
	var control := HBoxContainer.new()
	control.add_theme_constant_override("separation", gap)
	parent.add_child(control)
	return control


static func column(parent: Control, gap := 6) -> VBoxContainer:
	var control := VBoxContainer.new()
	control.size_flags_horizontal = FILL
	control.add_theme_constant_override("separation", gap)
	parent.add_child(control)
	return control


static func label(parent: Control, text: String, points := 18, bold := false, color := P.OS_INK, wrap := false) -> Label:
	var control := Label.new()
	control.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	control.text = text
	control.add_theme_font_size_override("font_size", points)
	control.add_theme_color_override("font_color", color)
	control.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	if bold:
		control.add_theme_font_override("font", BOLD)
	if wrap:
		control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		control.size_flags_horizontal = FILL
	parent.add_child(control)
	return control


static func button(parent: Control, text: String, callback: Callable, bg := P.OS_PAPER, fg := P.OS_INK, height := 36) -> Button:
	var control := Button.new()
	control.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	control.text = text
	control.custom_minimum_size.y = height
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.add_theme_font_override("font", BOLD)
	control.add_theme_font_size_override("font_size", 17)
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var color := bg if state == "normal" else bg.lightened(.14)
		var box := style(color, 4, true)
		box.content_margin_left = 12
		box.content_margin_right = 12
		box.border_color = P.OS_MUTED if state != "normal" else P.OS_LINE
		control.add_theme_stylebox_override(state, box)
		control.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", fg)
	control.pressed.connect(callback)
	parent.add_child(control)
	return control


func action(parent: Control, text: String, callback: Callable, sound := "click") -> Button:
	return button(parent, text, func():
		cue.emit(sound)
		callback.call())


func list_body() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	return column(scroll, 9)


func heading(parent: Control, title: String) -> void:
	label(parent, title.to_upper(), 17, true, P.OS_MUTED)


func field(parent: Control, key: String, value: String) -> void:
	if value.is_empty():
		return
	var line := row(parent)
	label(line, tr(key), 17, true, P.OS_MUTED).custom_minimum_size.x = 248
	label(line, value, 18, false, P.OS_INK, true)


func search_bar(hint: String, draft: String, edit: Callable, submit: Callable) -> LineEdit:
	var bar := row(self, 6)
	var input := LineEdit.new()
	input.size_flags_horizontal = FILL
	input.placeholder_text = tr(hint)
	input.text = draft
	input.max_length = 160
	input.add_theme_stylebox_override("normal", style(P.OS_HOVER, 8, true))
	input.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, 8, true))
	input.add_theme_color_override("font_color", P.OS_INK)
	input.add_theme_color_override("font_placeholder_color", P.OS_MUTED)
	input.add_theme_color_override("caret_color", P.OS_INK)
	input.add_theme_color_override("selection_color", P.OS_LINE)
	input.add_theme_font_size_override("font_size", 19)
	bar.add_child(input)
	input.text_changed.connect(edit)
	input.text_submitted.connect(func(text):
		edit.call(text)
		cue.emit("click")
		submit.call())
	var search := action(bar, tr("OS_SEARCH"), func():
		edit.call(input.text)
		submit.call())
	search.custom_minimum_size.x = 128
	return input


static func picture(parent: Control, texture: Texture2D, extent: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = extent
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image
