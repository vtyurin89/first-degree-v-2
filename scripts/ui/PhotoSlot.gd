extends Control
class_name PhotoSlot

const CLIP := preload("res://assets/ui/case_file/case_clip_front.svg")
var _print: TextureRect
var _caption: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var paper := Panel.new()
	paper.mouse_filter = MOUSE_FILTER_IGNORE
	var style := UIPalette.make_style(UIPalette.CASE_PRINT, UIPalette.CLEAR, 0, 0, 0)
	style.shadow_color = UIPalette.with_alpha(UIPalette.DESK_SHADOW, .35)
	style.shadow_size = 5
	style.shadow_offset = Vector2(2, 4)
	paper.add_theme_stylebox_override("panel", style)
	add_child(paper)
	paper.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var mount := ColorRect.new()
	mount.mouse_filter = MOUSE_FILTER_IGNORE
	mount.color = UIPalette.CASE_PHOTO
	add_child(mount)
	mount.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	mount.offset_bottom = -30
	_print = TextureRect.new()
	_print.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_print.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_print.mouse_filter = MOUSE_FILTER_IGNORE
	mount.add_child(_print)
	_print.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.add_theme_color_override("font_color", UIPalette.CASE_SECONDARY)
	_caption.add_theme_font_size_override("font_size", 14)
	add_child(_caption)
	_caption.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_caption.offset_top = -30


func attach_to_sheet() -> void:
	# Anchor the wire to the sheet, independently of the tilt of the print.
	var clip := TextureRect.new()
	clip.texture = CLIP
	clip.mouse_filter = MOUSE_FILTER_IGNORE
	clip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	clip.position = Vector2(position.x + 32, -12)
	clip.size = Vector2(24, 72)
	get_parent().add_child(clip)


func load_photo(path: String, caption := "") -> void:
	_caption.text = caption if not caption.is_empty() else tr("CASE_PHOTO")
	if ResourceLoader.exists(path):
		_print.texture = load(path) as Texture2D
