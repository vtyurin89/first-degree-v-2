extends Node

var _theme: Theme

enum Layout { CONTENT, HUD, ART }


# The window owns scaling. Frames only limit the space available to anchors.
func add_frame(parent: Node, layout := Layout.CONTENT) -> Control:
	var frame := Control.new()
	frame.name = "SafeFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	frame.set_anchors_preset(Control.PRESET_CENTER)
	var source := parent as Control
	var update := func() -> void:
		var extent := source.size if source else frame.get_viewport_rect().size
		var base := Vector2(get_window().content_scale_size)
		var width := base.x if layout != Layout.HUD else base.x * 7.0 / 6.0
		frame.size = extent.min(Vector2(width, base.y if layout == Layout.ART else extent.y))
		frame.position = ((extent - frame.size) * 0.5).floor()
	var changed := source.resized if source else frame.get_viewport().size_changed
	changed.connect(update)
	frame.tree_exiting.connect(func(): changed.disconnect(update), CONNECT_ONE_SHOT)
	update.call()
	return frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_theme = UITheme.build_theme()
	get_tree().root.theme = _theme


func get_theme() -> Theme:
	return _theme
