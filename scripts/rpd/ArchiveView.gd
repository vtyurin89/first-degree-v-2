extends RpdPage

const Viewer := preload("res://scripts/rpd/MediaViewer.gd")
var section: String
var folder := ""
var selected := ""
var query := ""
var draft := ""
var _viewer := Viewer.new()


func _init(channel: String) -> void:
	section = channel


func build() -> void:
	if not folder.is_empty() and LIBRARY.list(section, folder).is_empty():
		folder = ""
	var item := LIBRARY.get_material(selected)
	if not item or item.case_id != folder or item.section != section:
		selected = ""
		item = null
	_path(item)
	if item:
		item.view()
		if section == "media":
			_viewer.show_image(self, item)
		else:
			_document(item)
		return
	if section == "media":
		var input := search_bar("OS_MEDIA_QUERY", draft, func(text): draft = text, _submit)
		if query != "":
			action(input.get_parent(), tr("OS_CLEAR"), _clear)
	var body := list_body()
	var items := LIBRARY.list(section, folder, query)
	if items.is_empty():
		label(panel(body, P.OS_PAPER, 18), tr("OS_NO_MEDIA"))
	elif folder == "" and query == "":
		var listed := {}
		for entry in items:
			if not listed.has(entry.case_id):
				listed[entry.case_id] = true
				_case_button(body, entry.case_id)
	elif section == "media":
		_grid(body, items)
	else:
		for entry in items:
			var title := entry.letter + "     /     " + tr(entry.title_key)
			if entry.viewed():
				title += "      ·      " + tr("OS_STUDIED" if entry.studied() else "OS_VIEWED")
			var file := action(body, title, _open.bind(entry), "document")
			file.alignment = HORIZONTAL_ALIGNMENT_LEFT
			file.custom_minimum_size.y = 54
			file.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _path(item: CaseMaterial) -> void:
	var path := row(self)
	var root_title := tr("OS_ARCHIVE" if section == "media" else "OS_CASES")
	if folder == "":
		heading(path, root_title)
		return
	action(path, root_title, _go.bind(""), "folder")
	label(path, "›", 22)
	if not item:
		heading(path, folder)
		return
	action(path, folder, _go.bind(folder), "folder")
	label(path, "›", 22)
	label(path, item.letter + " — " + tr(item.title_key), 19, true, P.OS_INK, true)


func _go(id: String) -> void:
	folder = id
	selected = ""
	refresh()


func _open(item: CaseMaterial) -> void:
	folder = item.case_id
	selected = item.id
	_viewer.reset()
	refresh()


func _submit() -> void:
	query = draft.strip_edges()
	refresh()


func _clear() -> void:
	draft = ""
	_submit()


# Overlay a single keyboard-accessible button across the whole composite row.
func _hit(parent: PanelContainer, callback: Callable, sound: String, title: String) -> void:
	var hit := action(parent, "", callback, sound)
	hit.accessibility_name = title
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		hit.add_theme_stylebox_override(state, style(Color(P.OS_LIGHT, 0 if state == "normal" else .2), 0, true))


func _case_button(body: Control, id: String) -> void:
	var info: Dictionary = LIBRARY.cases[id]
	var tile := panel(body, P.OS_PAPER)
	var line := row(panel(tile, Color.TRANSPARENT, 14), 18)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(44, 36)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(icon)
	icon.draw.connect(_folder_icon.bind(icon))
	var caption := column(line, 0)
	label(caption, id, 23, true)
	label(caption, tr(info.title), 19, false, P.OS_INK, true)
	if info.has("unit"):
		label(caption, tr(info.unit), 15, false, P.OS_MUTED)
	label(line, "›  ", 29, true, P.OS_MUTED)
	_hit(tile, _go.bind(id), "folder", id)


func _folder_icon(icon: Control) -> void:
	var back := PackedVector2Array([Vector2(1,2), Vector2(16,2), Vector2(21,8), Vector2(38,8), Vector2(38,33), Vector2(1,33), Vector2(1,2)])
	var front := PackedVector2Array([Vector2(1,13), Vector2(43,13), Vector2(38,33), Vector2(1,33), Vector2(1,13)])
	icon.draw_colored_polygon(back, P.OS_FOLDER.darkened(.19))
	icon.draw_polyline(back, P.OS_EDGE, 1, true)
	icon.draw_colored_polygon(front, P.OS_FOLDER)
	icon.draw_polyline(front, P.OS_EDGE, 1, true)


func _grid(body: Control, items: Array[CaseMaterial]) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	body.add_child(grid)
	for item in items:
		var tile := panel(grid, P.OS_PAPER)
		tile.size_flags_horizontal = FILL
		var caption := column(panel(tile, Color.TRANSPARENT, 10))
		var preview := panel(caption, P.OS_BAR)
		preview.custom_minimum_size.y = 136
		if item.images.is_empty():
			label(preview, tr("OS_NO_IMAGE"), 16, false, P.OS_LIGHT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			picture(preview, item.images[0], Vector2.ZERO)
		label(caption, item.id, 15, true, P.OS_MUTED)
		label(caption, tr(item.title_key), 19, true, P.OS_INK, true)
		var kind := tr("OS_FRAME" if item.kind == "frame" else "OS_PHOTOS")
		if item.viewed():
			kind += "   ·   " + tr("OS_STUDIED" if item.studied() else "OS_VIEWED")
		label(caption, kind, 16, false, P.OS_MUTED, true)
		_hit(tile, _open.bind(item), "document", item.id)


func _document(item: CaseMaterial) -> void:
	var body := list_body()
	if item.rows.is_empty():
		label(panel(body, P.OS_PAPER, 18), tr("OS_NO_CONTENT"))
		return
	for entry in item.rows:
		var text := tr(entry.body).replace("\\n", "\n")
		var caption := tr(entry.get("label", ""))
		var line := row(body, 0)
		if item.kind == "messages":
			var right: bool = entry.get("outgoing", false)
			if right:
				line.add_spacer(false).custom_minimum_size.x = 140
			var message := panel(line, P.OS_HOVER if right else P.OS_PAPER, 12)
			message.size_flags_horizontal = FILL
			var content := column(message)
			label(content, caption, 16, true, P.OS_MUTED)
			line = row(content)
			if not right:
				message.get_parent().add_spacer(false).custom_minimum_size.x = 140
		elif caption:
			var stamp := panel(line, P.OS_TAB, 12)
			stamp.custom_minimum_size.x = 166
			label(stamp, caption, 18, true, P.OS_LIGHT)
		if entry.has("detail"):
			var link := action(line, text, _inspect.bind(item, entry.detail))
			link.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			link.size_flags_horizontal = FILL
		else:
			var sheet := panel(line, P.OS_PAPER, 12)
			sheet.size_flags_horizontal = FILL
			label(sheet, text, 18, false, P.OS_INK, true)
	if item.can_finish_reading():
		action(body, tr("OS_READ_END"), _finish.bind(item)).size_flags_horizontal = SIZE_SHRINK_END
	elif item.studied():
		heading(body, tr("OS_STUDIED"))


func _finish(item: CaseMaterial) -> void:
	item.finish_reading()
	refresh()


func _inspect(item: CaseMaterial, id: String) -> void:
	item.inspect(id)
	refresh()
