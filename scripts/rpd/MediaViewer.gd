extends RefCounted

const UI := preload("res://scripts/rpd/RpdPage.gd")
const P := preload("res://scripts/ui/UIPalette.gd")
var index := 0
var zoom := 1.0


func reset() -> void:
	index = 0
	zoom = 1.0


func show_image(page: RpdPage, item: CaseMaterial) -> void:
	var tools := UI.row(page)
	UI.label(tools, item.id, 18, true).size_flags_horizontal = UI.FILL
	for key in item.metadata:
		UI.label(tools, tr(key) + ":  " + tr(item.metadata[key]), 17, true, P.OS_MUTED)
	var well := UI.panel(page, P.OS_BAR)
	well.size_flags_vertical = UI.FILL
	if item.images.is_empty():
		UI.label(well, tr("OS_NO_IMAGE"), 19, false, P.OS_LIGHT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	index = clampi(index, 0, item.images.size() - 1)
	if item.images.size() > 1:
		page.action(tools, "‹", _turn.bind(page, -1, item.images.size())).tooltip_text = tr("OS_PREV")
		UI.label(tools, "%d / %d" % [index + 1, item.images.size()])
		page.action(tools, "›", _turn.bind(page, 1, item.images.size())).tooltip_text = tr("OS_NEXT")
	page.action(tools, "−", _scale.bind(page, .5)).tooltip_text = tr("OS_ZOOM_OUT")
	UI.label(tools, "%d%%" % int(zoom * 100))
	page.action(tools, "+", _scale.bind(page, 2.0)).tooltip_text = tr("OS_ZOOM_IN")
	var scroll := ScrollContainer.new()
	well.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = UI.FILL
	center.size_flags_vertical = UI.FILL
	scroll.add_child(center)
	var image := UI.picture(center, item.images[index], Vector2.ZERO)
	scroll.resized.connect(_fit.bind(scroll, image))
	for key in item.details:
		var detail: Dictionary = item.details[key]
		if not detail.has("rect") or detail.get("image", 0) != index:
			continue
		var area: Rect2 = detail.rect
		var hit := TextureButton.new()
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.pressed.connect(func():
			page.cue.emit("click")
			item.inspect(key))
		image.add_child(hit)
		hit.anchor_left = area.position.x
		hit.anchor_top = area.position.y
		hit.anchor_right = area.end.x
		hit.anchor_bottom = area.end.y


func _fit(scroll: ScrollContainer, image: TextureRect) -> void:
	var pixels := image.texture.get_size()
	var ratios := scroll.size / pixels
	image.custom_minimum_size = (pixels * minf(ratios.x, ratios.y) * zoom).floor()


func _turn(page: RpdPage, delta: int, count: int) -> void:
	index = posmod(index + delta, count)
	zoom = 1.0
	page.refresh()


func _scale(page: RpdPage, factor: float) -> void:
	zoom = clampf(zoom * factor, 1, 8)
	page.refresh()
