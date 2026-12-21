extends Panel

var image := TextureRect.new()
var _initial := Label.new()


func _init() -> void:
	theme_type_variation = UITheme.PORTRAIT_PANEL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = UITheme.PORTRAIT_SIZE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 1)
	add_child(image)
	_initial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_initial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_initial.theme_type_variation = UITheme.PORTRAIT
	_initial.add_theme_color_override("font_color", UIPalette.with_alpha(UIPalette.WHITE, .85))
	add_child(_initial)
	hide()


func display(subject: String, emotion := "", shot := "") -> void:
	visible = not subject.is_empty()
	var character := CharacterDatabase.get_character(subject)
	var frame: Texture2D
	if character != null and not shot.is_empty():
		frame = character.get_cinematic_portrait(shot)
	image.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if frame != null else TEXTURE_FILTER_PARENT_NODE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if frame != null else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture = frame if frame != null else CharacterDatabase.get_portrait(subject, emotion)
	_initial.visible = image.texture == null
	if _initial.visible:
		_initial.text = CharacterDatabase.get_display_name(subject).left(1).to_upper()
