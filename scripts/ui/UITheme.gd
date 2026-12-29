extends RefCounted
class_name UITheme

const DISPLAY := "FDDisplay"
const SUBTITLE := "FDSubtitle"
const QUOTE := "FDQuote"
const NARRATION := "FDNarration"
const BODY := "FDBody"
const BODY_FONT_SIZE := 20
const DIALOGUE_SIDE := 60
const DIALOGUE_PADDING := 18
const DIALOGUE_LINES := 4
const DIALOGUE_MIN_HEIGHT := 120
const VERSION := "FDVersion"
const MENU_ITEM := "FDMenuItem"
const BUTTON := "FDButton"
const MODAL_TITLE := "FDModalTitle"
const MODAL_MESSAGE := "FDModalMessage"
const MODAL_SUB := "FDModalSub"
const STATUS := "FDStatus"
const CHAPTER := "FDChapter"
const LOG := "FDLog"
const NAME := "FDName"
const HINT := "FDHint"
const PORTRAIT := "FDPortrait"
const PORTRAIT_PANEL := "FDPortraitPanel"
const PORTRAIT_SIZE := Vector2i(200, 240)
const PORTRAIT_GRAIN := 0.04
const TACTIC_TITLE := "FDTacticTitle"
const HUD := "FDHud"
const PROMPT := "FDPrompt"
const SMALL := "FDSmall"
const SCREEN_TITLE := "FDScreenTitle"
const INPUT := "FDInput"
const CHECK := "FDCheck"


static func add_desk(parent: Control, show_cup_ring := true) -> void:
	var background := ColorRect.new()
	background.color = UIPalette.DESK_BASE
	var surface := desk_material(false)
	surface.set_shader_parameter("show_cup_ring", show_cup_ring)
	background.material = surface
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(background)
	var scuffs := Control.new()
	scuffs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scuffs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scuffs.draw.connect(_draw_scuffs.bind(scuffs))
	background.add_child(scuffs)


static func desk_material(paper: bool) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shaders/desk_surface.gdshader")
	surface.set_shader_parameter("paper", paper)
	surface.set_shader_parameter("shade", UIPalette.DESK_SHADE)
	surface.set_shader_parameter("light", UIPalette.DESK_LIGHT)
	surface.set_shader_parameter("stain", UIPalette.DESK_STAIN)
	return surface


static func _draw_scuffs(surface: Control) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	for i in 29:
		var start := Vector2(rng.randf(), rng.randf()) * surface.size
		var end := start + Vector2(rng.randf_range(7, 54), rng.randf_range(-23, 12))
		surface.draw_line(start, end, UIPalette.with_alpha(UIPalette.DESK_WEAR, .23), .8, true)
		surface.draw_line(start + Vector2.DOWN, end + Vector2.DOWN, UIPalette.with_alpha(UIPalette.DESK_SHADE, .24), .7, true)


static func build_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = default_font()
	theme.default_font_size = 16

	_register_rich(theme, DISPLAY, 64)
	_register_rich(theme, SUBTITLE, 17)
	_register_rich(theme, QUOTE, 14)
	_register_rich(theme, NARRATION, 24)
	_register_rich(theme, BODY, BODY_FONT_SIZE)

	_register_label(theme, VERSION, 12)
	_register_label(theme, MODAL_TITLE, 18)
	_register_label(theme, MODAL_MESSAGE, 22)
	_register_label(theme, MODAL_SUB, 14)
	_register_label(theme, STATUS, 15)
	_register_label(theme, CHAPTER, 16)
	_register_label(theme, LOG, 17)
	_register_label(theme, NAME, 22)
	_register_label(theme, HINT, 14)
	_register_label(theme, PORTRAIT, 72)
	theme.set_type_variation(PORTRAIT_PANEL, "Panel")
	theme.set_stylebox("panel", PORTRAIT_PANEL, _portrait_background())
	_register_label(theme, TACTIC_TITLE, 18)
	_register_label(theme, HUD, 18)
	_register_label(theme, PROMPT, 20)
	_register_label(theme, SMALL, 14)
	_register_label(theme, SCREEN_TITLE, 42)

	_register_button(theme, MENU_ITEM, 20)
	_register_button(theme, BUTTON, 18)

	_register_line(theme, INPUT, 18)
	_register_check(theme, CHECK, 18)

	return theme


static func _portrait_background() -> StyleBoxTexture:
	var image := Image.create(PORTRAIT_SIZE.x, PORTRAIT_SIZE.y, false, Image.FORMAT_RGB8)
	image.fill(UIPalette.PORTRAIT_BORDER)
	var rng := RandomNumberGenerator.new()
	rng.seed = 104
	for y in range(1, image.get_height() - 1):
		var t := float(y - 1) / (image.get_height() - 3)
		var base := UIPalette.PORTRAIT_TOP.lerp(UIPalette.PORTRAIT_BOTTOM, t)
		for x in range(1, image.get_width() - 1):
			image.set_pixel(x, y, base * (1.0 + rng.randf_range(-PORTRAIT_GRAIN, PORTRAIT_GRAIN)))
	var style := StyleBoxTexture.new()
	style.texture = ImageTexture.create_from_image(image)
	style.set_texture_margin_all(1)
	return style


static func default_font() -> Font:
	return ThemeDB.fallback_font


static func _register_rich(theme: Theme, variation: String, font_size: int) -> void:
	theme.set_type_variation(variation, "RichTextLabel")
	theme.set_font_size("normal_font_size", variation, font_size)
	theme.set_font_size("bold_font_size", variation, font_size)
	theme.set_font_size("italics_font_size", variation, font_size)
	theme.set_font_size("bold_italics_font_size", variation, font_size)
	theme.set_font_size("mono_font_size", variation, font_size)


static func _register_label(theme: Theme, variation: String, font_size: int) -> void:
	theme.set_type_variation(variation, "Label")
	theme.set_font_size("font_size", variation, font_size)


static func _register_button(theme: Theme, variation: String, font_size: int) -> void:
	theme.set_type_variation(variation, "Button")
	theme.set_font_size("font_size", variation, font_size)


static func _register_line(theme: Theme, variation: String, font_size: int) -> void:
	theme.set_type_variation(variation, "LineEdit")
	theme.set_font_size("font_size", variation, font_size)


static func _register_check(theme: Theme, variation: String, font_size: int) -> void:
	theme.set_type_variation(variation, "CheckBox")
	theme.set_font_size("font_size", variation, font_size)
	var outline := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	outline.fill_rect(Rect2i(1, 1, 14, 14), UIPalette.TEXT)
	outline.fill_rect(Rect2i(3, 3, 10, 10), Color.TRANSPARENT)
	theme.set_icon("unchecked", variation, ImageTexture.create_from_image(outline))
