extends Control
class_name CaseDocumentViewer

signal document_closed
signal page_changed(current_page: int)

const FOLDER := preload("res://assets/ui/case_file/case_folder_open.png")
const PAPER := preload("res://assets/ui/case_file/case_document_paper.png")
const TAB := preload("res://assets/ui/case_file/case_folder_tab.png")
const NOTE := preload("res://assets/ui/case_file/case_sticky_note.png")
const PRINT := preload("res://assets/fonts/PTSans-Regular.ttf")
const BOLD := preload("res://assets/fonts/PTSans-Bold.ttf")
const PEN := preload("res://assets/fonts/Caveat.ttf")
const SHEET := Vector2(424, 554)
const TEXT_WIDTH := 374
const TABS_PER_BANK := 6

@export var current_document: DocumentData
@export var open_sound: AudioStream
@export var turn_sound: AudioStream
@export var close_sound: AudioStream
var current_page_index := 0
var spread := 0
var _single: Control
var _material: CaseMaterial
var _transcribed := false
var _zoom := 1.0
var _sheets: Array[Control] = []
var _tabs: Control
var _nav: Control
var _book: Control
var _leaves: Array[Array] = []


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	UITheme.add_desk(self, false)
	_book = ThemeManager.add_frame(self, ThemeManager.Layout.ART)
	_image(_book, FOLDER, Vector2(39, 16), Vector2(932, 620), 0, .6)
	_tabs = _place(_book, Control.new(), Vector2.ZERO, _book.size)
	for x in [62, 524]:
		var origin := Vector2(x, 62)
		_image(_book, PAPER, origin + Vector2(3, 3), SHEET, -.75, .36)
		_image(_book, PAPER, origin + Vector2(-2, 1), SHEET, .55, .26)
		_image(_book, PAPER, origin, SHEET)
		_sheets.append(_place(_book, Control.new(), origin, SHEET))
	_nav = _place(_book, Control.new(), Vector2.ZERO, _book.size)
	_single = _place(_book, Control.new(), Vector2.ZERO, _book.size)
	NotebookManager.entries_changed.connect(_refresh)
	LocalizationManager.locale_changed.connect(func(_locale): _refresh())


func open_document(doc: DocumentData) -> void:
	if doc == null or not doc.can_open():
		return
	current_document = doc
	_material = doc.linked_material()
	if _material:
		_material.view()
	_transcribed = false
	var mark: Dictionary = GameManager.world_state.get("document:" + _key(), {})
	current_page_index = clampi(int(mark.get("page", 0)), 0, doc.pages.size() - 1)
	spread = int(mark.get("spread", 0))
	_zoom = 1.0
	_book.scale = Vector2.ONE
	var folder := doc.layout == DocumentData.Layout.FOLDER
	for child in _book.get_children():
		if child != _nav:
			child.visible = not folder if child == _single else folder
	_clear(_single)
	if not visible:
		_sound(open_sound)
	show()
	_refresh()


func _key() -> String:
	return current_document.document_id if current_document.document_id != "" else current_document.resource_path


func close() -> void:
	if not visible:
		return
	hide()
	_sound(close_sound)
	document_closed.emit()


func _sound(stream: AudioStream) -> void:
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.process_mode = PROCESS_MODE_ALWAYS
	player.finished.connect(player.queue_free)
	# Let the cover finish even if the inventory is dismissed immediately.
	get_tree().root.add_child(player)
	player.play()


func _place(parent: Control, item: Control, pos: Vector2, extent: Vector2) -> Control:
	item.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(item)
	item.position = pos
	item.size = extent
	return item


func _image(parent: Control, tex: Texture2D, pos: Vector2, extent: Vector2, angle := 0., shadow := 0.) -> TextureRect:
	if shadow > 0:
		var shade := _image(parent, tex, pos + Vector2(3, 5), extent, angle)
		var soft := ShaderMaterial.new()
		soft.shader = preload("res://shaders/item_shadow.gdshader")
		soft.set_shader_parameter("tint", UIPalette.with_alpha(UIPalette.DESK_SHADOW, shadow))
		shade.material = soft
	var image := TextureRect.new()
	image.texture = tex
	image.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_place(parent, image, pos, extent)
	image.pivot_offset = extent * .5
	image.rotation_degrees = angle
	return image


func _label(parent: Control, text: String, pos: Vector2, extent: Vector2, px: int, color: Color, font: Font = PRINT, wrap := false) -> Label:
	var label := Label.new()
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(parent, label, pos, extent)
	label.text = text
	return label


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _button(parent: Control, pos: Vector2, extent: Vector2, action: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.flat = true
	for state in ["normal", "pressed", "hover", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_place(parent, button, pos, extent)
	button.mouse_filter = MOUSE_FILTER_STOP
	button.pressed.connect(action)
	return button


func _build_tabs() -> void:
	_clear(_tabs)
	var pages := current_document.pages
	var start := current_page_index - current_page_index % TABS_PER_BANK
	var count := mini(TABS_PER_BANK, pages.size() - start)
	var pitch := minf(100, 520.0 / count)
	var tab := AtlasTexture.new()
	tab.atlas = TAB
	# Only the protruding end of the divider is visible beyond the paper.
	tab.region = Rect2(142, 0, 356, 84)
	for i in range(start, start + count):
		var active := i == current_page_index
		var y := 338 - pitch * count * .5 + (i - start) * pitch
		var button := _button(_tabs, Vector2(948, y), Vector2(164, pitch - 4), _select.bind(i))
		var extent := Vector2(pitch - 4, 171 if active else 160)
		var art := _image(button, tab, (button.size - extent) * .5, extent, 90, .3)
		art.position.x -= 4
		var ink := UIPalette.NOTEBOOK_INK
		_label(button, "%02d" % (i + 1), Vector2(28, pitch * .17), Vector2(114, 21), 17, ink, BOLD)
		var title := tr(pages[i].get("tab_key", pages[i].get("title", "")))
		_label(button, title, Vector2(28, pitch * .41), Vector2(132, 24), 16, ink, BOLD if active else PRINT, true)
		if not active:
			art.modulate = Color.WHITE.darkened(.13)
			button.mouse_entered.connect(func(): art.modulate = Color.WHITE.darkened(.04))
			button.mouse_exited.connect(func(): art.modulate = Color.WHITE.darkened(.13))
	if pages.size() > TABS_PER_BANK:
		_nav_link(_tabs, Vector2(976, 40), "▲", _select.bind(start - 1), start > 0)
		_nav_link(_tabs, Vector2(976, 599), "▼", _select.bind(start + count), start + count < pages.size())


func _nav_link(parent: Control, pos: Vector2, text: String, action: Callable, enabled: bool) -> void:
	if not enabled:
		return
	var link := _button(parent, pos, Vector2(116, 32), action)
	var label := _label(link, text, Vector2.ZERO, link.size, 16, UIPalette.DESK_HINT, BOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	link.mouse_entered.connect(func(): label.modulate = Color.WHITE * 1.3)
	link.mouse_exited.connect(func(): label.modulate = Color.WHITE)


func _select(index: int) -> void:
	if index < 0 or index >= current_document.pages.size() or index == current_page_index:
		return
	current_page_index = index
	spread = 0
	_refresh()
	_sound(turn_sound)


func _turn(delta: int) -> void:
	var stride := 2 if current_document.layout == DocumentData.Layout.FOLDER else 1
	if spread + delta < 0 or (spread + delta) * stride >= _leaves.size():
		return
	spread += delta
	_render()
	_sound(turn_sound)


func _step(delta: int) -> void:
	if current_document.layout == DocumentData.Layout.FOLDER:
		_select(current_page_index + delta)
	else:
		_turn(delta)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("read"):
		close()
	elif event.is_action_pressed("ui_left"):
		_step(-1)
	elif event.is_action_pressed("ui_right"):
		_step(1)
	elif event.is_action_pressed("ui_page_up"):
		_turn(-1)
	elif event.is_action_pressed("ui_page_down"):
		_turn(1)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var direction := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		if event.ctrl_pressed:
			_zoom = clampf(_zoom - direction * .2, 1.0, 2.0)
			_update_zoom()
		else:
			_turn(direction)
	elif event is InputEventMouseMotion and _zoom > 1.0:
		_update_zoom()
		return
	elif not (event is InputEventKey or event is InputEventJoypadButton) or event.is_action("inventory"):
		return
	get_viewport().set_input_as_handled()


func _update_zoom() -> void:
	var point := get_local_mouse_position().clamp(Vector2.ZERO, size)
	_book.pivot_offset = (point - _book.position).clamp(Vector2.ZERO, _book.size)
	_book.scale = Vector2.ONE * _zoom


func _refresh(anchor: Dictionary = {}) -> void:
	if not visible or current_document == null:
		return
	_leaves.clear()
	if current_document.layout != DocumentData.Layout.FOLDER:
		for entry in current_document.pages:
			var start := _leaves.size()
			if is_same(entry, anchor):
				spread = start
			if current_document.layout == DocumentData.Layout.FACSIMILE and not _transcribed and entry.get("artwork", current_document.artwork):
				_leaves.append([{"entry": entry}])
				continue
			_paginate(current_document.page_text(entry, "body"), true)
			for index in range(start, _leaves.size()):
				_leaves[index][0].entry = entry
		spread = clampi(spread, 0, _leaves.size() - 1)
		_render()
		return
	_build_tabs()
	var page: Dictionary = current_document.pages[current_page_index]
	var lines := current_document.page_text(page, "body").split("\n")
	var split := clampi(int(page.get("right_line", lines.size() + 1)) - 1, 0, lines.size())
	_paginate("\n".join(lines.slice(0, split)).strip_edges(), true)
	if split < lines.size():
		_paginate("\n".join(lines.slice(split)).strip_edges(), false)
	var notes := _observations(page)
	if page.get("photo_path", "") != "" or page.get("margin_note", "") != "":
		_leaves.append([{"kind": "attachments", "compact": not notes.is_empty()}])
	for text in notes:
		_paginate_note(text)
	spread = clampi(spread, 0, (_leaves.size() - 1) / 2)
	_render()


func _observations(page: Dictionary) -> PackedStringArray:
	var result := PackedStringArray()
	var suspect := String(page.get("notebook_suspect", ""))
	if suspect.is_empty():
		return result
	for entry in NotebookManager.get_entries():
		if entry.get("influence", {}).get("suspect_id", "") != suspect:
			continue
		var title_key := String(entry.get("title_key", ""))
		var title := tr(title_key) if title_key != "" else String(entry.get("title", ""))
		var text := (title + "\n" + LocalizationManager.get_entry_text(entry)).strip_edges()
		if not text.is_empty():
			result.append(text)
	return result


func _body(parent: Control, text: String, width: float, hand := false) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = not hand
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("normal_font", PEN if hand else PRINT)
	label.add_theme_font_override("bold_font", BOLD)
	label.add_theme_font_size_override("normal_font_size", 20 if hand else 17)
	label.add_theme_font_size_override("bold_font_size", 17)
	label.add_theme_color_override("default_color", UIPalette.CASE_PEN if hand else UIPalette.CASE_INK)
	label.add_theme_constant_override("line_separation", 0)
	label.add_theme_constant_override("paragraph_separation", 0)
	_place(parent, label, Vector2.ZERO, Vector2(width, 1))
	label.text = text
	return label


# Measure with the same shaped text as the print. Windows end at exact line
# boundaries, so BBCode styling survives page breaks even within a paragraph.
func _measure(label: RichTextLabel, first_height: int, next_height: int) -> Array[Vector2i]:
	var sections: Array[Vector2i] = []
	var total := label.get_content_height()
	var start := 0
	var limit := first_height
	for i in range(1, label.get_line_count()):
		var y := roundi(label.get_line_offset(i))
		var end := roundi(label.get_line_offset(i + 1)) if i + 1 < label.get_line_count() else total
		if end - start > limit:
			sections.append(Vector2i(start, y - start))
			start = y
			limit = next_height
	sections.append(Vector2i(start, total - start))
	label.free()
	return sections


func _paginate(text: String, first: bool) -> void:
	for bounds in _measure(_body(_book, text, TEXT_WIDTH), 404 if first else 458, 458):
		_leaves.append([{"kind": "body", "bounds": bounds, "text": text, "first": first}])
		first = false


func _paginate_note(text: String) -> void:
	var last: Array = _leaves.back()
	var shared: bool = last.size() == 1 and last[0].kind == "attachments"
	# A rotated note cannot use an axis-aligned clipping window. Fit whole
	# words to each note and use the larger sheet for any continuation.
	while not text.is_empty():
		var side := 258 if shared else 348
		var probe := _body(_book, "", side - 32, true)
		var low := 1
		var high := mini(text.length(), 1200)
		while low < high:
			var mid := (low + high + 1) / 2
			probe.text = text.left(mid)
			if probe.get_content_height() <= side - 44:
				low = mid
			else:
				high = mid - 1
		probe.free()
		if low < text.length() and text[low] not in [" ", "\n"]:
			var boundary := maxi(text.rfind(" ", low), text.rfind("\n", low))
			if boundary > 0:
				low = boundary
		var note := {"kind": "note", "text": text.left(low), "side": side}
		text = text.substr(low).strip_edges()
		if shared:
			last.append(note)
			shared = false
		else:
			_leaves.append([note])


func _render() -> void:
	GameManager.world_state["document:" + _key()] = {"page": current_page_index, "spread": spread}
	_clear(_nav)
	if current_document.layout != DocumentData.Layout.FOLDER:
		_render_single()
		return
	var page: Dictionary = current_document.pages[current_page_index]
	var hint := _label(_nav, tr("CASE_HINT"), Vector2(336, 2), Vector2(480, 26), 16, UIPalette.DESK_HINT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var count := ceili(_leaves.size() / 2.0)
	if count > 1:
		_nav_link(_nav, Vector2(788, 0), tr("CASE_PREV"), _turn.bind(-1), spread > 0)
		_nav_link(_nav, Vector2(1020, 0), tr("CASE_NEXT"), _turn.bind(1), spread + 1 < count)
		_label(_nav, tr("CASE_SPREAD") % [spread + 1, count], Vector2(896, 0), Vector2(124, 32), 15, UIPalette.DESK_HINT)
	for i in 2:
		var sheet := _sheets[i]
		_clear(sheet)
		var index := spread * 2 + i
		var has_print: bool = index < _leaves.size() and _leaves[index][0].kind == "attachments" and page.get("photo_path", "") != ""
		_stationery(sheet, index, has_print)
		if index >= _leaves.size():
			continue
		for block in _leaves[index]:
			match block.kind:
				"body":
					if block.first:
						_label(sheet, current_document.page_text(page, "title", current_document.title), Vector2(25, 51), Vector2(TEXT_WIDTH, 31), 22, UIPalette.CASE_INK, BOLD)
						_label(sheet, current_document.page_text(page, "subtitle", current_document.subtitle), Vector2(25, 82), Vector2(TEXT_WIDTH, 19), 15, UIPalette.CASE_SECONDARY)
					_print_window(sheet, block, Vector2(25, 110 if block.first else 56), TEXT_WIDTH)
				"attachments":
					_attachments(sheet, page, block.compact)
				"note":
					var side: int = block.side
					var top := 251 if _leaves[index].size() > 1 else 110
					if top == 110:
						_label(sheet, tr("CASE_NOTES"), Vector2(25, 56), Vector2(TEXT_WIDTH, 35), 21, UIPalette.CASE_INK, BOLD)
					var paper := _image(sheet, NOTE, Vector2((SHEET.x - side) / 2, top), Vector2(side, side), -2, .32)
					var writing := _body(paper, block.text, side - 32, true)
					writing.position = Vector2(16, 12)
					writing.size.y = writing.get_content_height()
	page_changed.emit(current_page_index)


func _render_single() -> void:
	_clear(_single)
	var block: Dictionary = _leaves[spread][0]
	var entry: Dictionary = block.entry
	var center := _book.size * .5
	var art: Texture2D = entry.get("artwork", current_document.artwork)
	if current_document.layout == DocumentData.Layout.FACSIMILE:
		if not current_document.page_text(entry, "body").is_empty():
			var caption := tr("DOC_ORIGINAL" if _transcribed else "DOC_TRANSCRIPT")
			_nav_link(_nav, Vector2(18, 0), caption, _toggle_transcript, true)
		if _transcribed:
			art = null
	if current_document.layout == DocumentData.Layout.FACSIMILE and not _transcribed and art:
		var extent := art.get_size()
		extent *= minf(720.0 / extent.x, 500.0 / extent.y)
		_image(_single, art, center - extent * .5, extent, -2, .4)
	else:
		var sheet := _image(_single, art if art else PAPER, center - SHEET * .5, SHEET, 0, .35)
		if block.first:
			_label(sheet, current_document.page_text(entry, "title", current_document.title), Vector2(25, 24), Vector2(TEXT_WIDTH, 74), 20, UIPalette.CASE_INK, BOLD, true)
		_print_window(sheet, block, Vector2(25, 110 if block.first else 56), TEXT_WIDTH)
	var hint := _label(_nav, tr("DOC_CONTROLS"), Vector2.ZERO, Vector2(_book.size.x, 32), 16, UIPalette.DESK_HINT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _leaves.size() > 1:
		var y := center.y - 16
		_nav_link(_nav, Vector2(36, y), tr("CASE_PREV"), _turn.bind(-1), spread > 0)
		_nav_link(_nav, Vector2(_book.size.x - 152, y), tr("CASE_NEXT"), _turn.bind(1), spread + 1 < _leaves.size())
		_label(_nav, "%d / %d" % [spread + 1, _leaves.size()], Vector2(center.x - 24, _book.size.y - 32), Vector2(100, 30), 16, UIPalette.DESK_HINT)
	if _material and _material.can_finish_reading() and spread == _leaves.size() - 1:
		var finish := _button(_nav, Vector2(_book.size.x - 208, 0), Vector2(200, 32), _finish_reading)
		_label(finish, tr("OS_READ_END"), Vector2.ZERO, finish.size, 16, UIPalette.DESK_HINT, BOLD)
	page_changed.emit(spread)


func _finish_reading() -> void:
	_material.finish_reading()
	_refresh()


func _toggle_transcript() -> void:
	var entry: Dictionary = _leaves[spread][0].entry
	_transcribed = not _transcribed
	_refresh(entry)


func _print_window(parent: Control, block: Dictionary, pos: Vector2, width: int) -> void:
	var window := _place(parent, Control.new(), pos, Vector2(width, block.bounds.y))
	window.clip_contents = true
	var label := _body(window, block.text, width)
	label.size.y = label.get_content_height()
	label.position.y = -block.bounds.x


func _stationery(sheet: Control, index: int, has_print: bool) -> void:
	if not has_print:
		_label(sheet, "REDFORD POLICE DEPARTMENT", Vector2(25, 17), Vector2(235, 24), 14, UIPalette.CASE_SECONDARY, BOLD)
	if not has_print and current_document.is_confidential:
		var stamp := _label(sheet, tr("CASE_STAMP"), Vector2(242, 17), Vector2(156, 24), 14, UIPalette.CASE_STAMP, BOLD)
		stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for y in ([518] if has_print else [44, 518]):
		var rule := ColorRect.new()
		rule.color = UIPalette.NOTEBOOK_RULE
		_place(sheet, rule, Vector2(25, y), Vector2(TEXT_WIDTH, 1))
	_label(sheet, current_document.cover_title, Vector2(25, 520), Vector2(294, 23), 13, UIPalette.CASE_SECONDARY)
	var code := "%02d   /   %02d" % [current_page_index + 1, index + 1]
	var number := _label(sheet, code, Vector2(320, 520), Vector2(78, 23), 14, UIPalette.CASE_SECONDARY, BOLD)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _attachments(sheet: Control, page: Dictionary, compact: bool) -> void:
	var path := String(page.get("photo_path", ""))
	var note := String(page.get("margin_note", ""))
	if not path.is_empty():
		var photo := PhotoSlot.new()
		var extent := Vector2(152, 198) if compact else Vector2(278, 334)
		var pos := Vector2(25 if compact else (SHEET.x - extent.x) * .5, 16)
		_place(sheet, photo, pos, extent)
		photo.pivot_offset = extent * .5
		photo.rotation_degrees = -2.2
		photo.load_photo(path, page.get("photo_caption", ""))
		photo.attach_to_sheet()
	if not note.is_empty():
		var pos := Vector2(193, 30) if compact else Vector2(36, 370)
		var extent := Vector2(207, 176) if compact else Vector2(352, 126)
		_label(sheet, note + "\n" + page.get("margin_author", ""), pos, extent, 16, UIPalette.CASE_SECONDARY, PRINT, true)
