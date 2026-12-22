extends Control
class_name InventoryUI

const INK := UIPalette.NOTEBOOK_INK
const PAPER := UIPalette.NOTEBOOK_PAPER
const NOTES_PER_PAGE := 3
const CASE_VIEWER_SCENE := preload("res://scenes/CaseFileUI.tscn")

const ITEMS := [
	{"id": "case_file", "name_key": "ITEM_CASE_FILE", "icon": "res://assets/icons/items/ic_case_file.png", "pos": Vector2(.265, .36), "size": Vector2(240, 282), "angle": 2.0},
	{"id": "cigarettes", "name_key": "ITEM_CIGARETTES", "icon": "res://assets/icons/items/ic_cigarettes.png", "icon_region": Rect2(318, 34, 421, 697), "pos": Vector2(.67, .23), "size": Vector2(91, 150), "angle": 6.0},
	{"id": "lighter", "name_key": "ITEM_LIGHTER", "icon": "res://assets/icons/items/ic_lighter.png", "pos": Vector2(.86, .31), "size": Vector2(41, 120), "angle": -9.0},
	{"id": "keys", "name_key": "ITEM_KEYS", "icon": "res://assets/icons/items/ic_keys.png", "pos": Vector2(.585, .73), "size": Vector2(156, 108), "angle": -8.0},
	{"id": "badge", "name_key": "ITEM_BADGE", "icon": "res://assets/icons/items/ic_badge.png", "pos": Vector2(.85, .66), "size": Vector2(110, 146), "angle": 5.0},
]

var _tasks_title: Label
var _notes_title: Label
var _close_hint: Label
var _tasks_box: VBoxContainer
var _notes_box: VBoxContainer
var _page_label: Label
var _prev_page: Button
var _next_page: Button
var _notes_page := 0
var _last_notes_count := 0
var _items_area: Control
var _task_rows: Array = []
var _item_slots: Dictionary = {}
var _reading_overlay: Control
var _reading_title: Label
var _reading_body: RichTextLabel
var _reading_hint: Label
var _case_viewer: CaseDocumentViewer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_refresh_tasks()
	_refresh_notes()
	ObjectiveManager.objective_status_changed.connect(_on_objective_changed)
	ObjectiveManager.objectives_reset.connect(_on_objectives_reset)
	NotebookManager.entries_changed.connect(_on_notes_changed)
	LocalizationManager.locale_changed.connect(_on_locale_changed)


func _build() -> void:
	var background := ColorRect.new()
	background.color = UIPalette.DESK_BASE
	background.material = _surface_material(false)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var scuffs := Control.new()
	scuffs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scuffs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scuffs.draw.connect(_draw_scuffs.bind(scuffs))
	background.add_child(scuffs)

	_close_hint = Label.new()
	_close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_hint.theme_type_variation = UITheme.SMALL
	_close_hint.add_theme_color_override("font_color", UIPalette.DESK_HINT)
	_close_hint.anchor_left = 0.0
	_close_hint.anchor_right = 1.0
	_close_hint.anchor_top = 0.0
	_close_hint.anchor_bottom = 0.0
	_close_hint.offset_top = 16
	_close_hint.offset_bottom = 42
	_close_hint.text = tr("INVENTORY_CLOSE_HINT")
	add_child(_close_hint)

	var desk := ThemeManager.add_frame(self, ThemeManager.Layout.ART)
	_build_task_sticky(desk)
	_build_notebook(desk)
	_build_items(desk)
	_build_reading_overlay()
	_build_case_viewer()


func _surface_material(paper: bool) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shaders/desk_surface.gdshader")
	surface.set_shader_parameter("paper", paper)
	surface.set_shader_parameter("shade", UIPalette.DESK_SHADE)
	surface.set_shader_parameter("light", UIPalette.DESK_LIGHT)
	surface.set_shader_parameter("stain", UIPalette.DESK_STAIN)
	return surface


func _draw_scuffs(surface: Control) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	for i in 29:
		var start := Vector2(rng.randf(), rng.randf()) * surface.size
		var end := start + Vector2(rng.randf_range(7, 54), rng.randf_range(-23, 12))
		surface.draw_line(start, end, UIPalette.with_alpha(UIPalette.DESK_WEAR, .23), .8, true)
		surface.draw_line(start + Vector2.DOWN, end + Vector2.DOWN, UIPalette.with_alpha(UIPalette.DESK_SHADE, .24), .7, true)


func _build_task_sticky(desk: Control) -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_set_rect(panel, 0.03, 0.045, 0.38, 0.31, 0, 0, 0, 0)
	panel.rotation = -0.028
	panel.resized.connect(func() -> void: panel.pivot_offset = panel.size * 0.5)
	var sticky_style := UIPalette.make_style(UIPalette.TASK_PAPER, UIPalette.CLEAR, 0, 0, 13)
	sticky_style.shadow_color = UIPalette.with_alpha(UIPalette.DESK_SHADOW, .55)
	sticky_style.shadow_size = 8
	sticky_style.shadow_offset = Vector2(4, 5)
	panel.add_theme_stylebox_override("panel", sticky_style)
	panel.material = _surface_material(true)
	desk.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	_tasks_title = Label.new()
	_tasks_title.theme_type_variation = UITheme.MODAL_TITLE
	_tasks_title.add_theme_color_override("font_color", UIPalette.TASK_INK)
	_tasks_title.add_theme_font_size_override("font_size", 17)
	_tasks_title.text = tr("INVENTORY_TASKS_TITLE")
	vbox.add_child(_tasks_title)

	_tasks_box = VBoxContainer.new()
	_tasks_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tasks_box.add_theme_constant_override("separation", 5)
	vbox.add_child(_tasks_box)


func _build_notebook(desk: Control) -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_set_rect(panel, 0.03, 0.40, 0.38, 0.94, 0, 0, 0, 0)
	var paper_style := UIPalette.make_style(PAPER, UIPalette.NOTEBOOK_EDGE, 1, 3, 18)
	paper_style.shadow_color = UIPalette.with_alpha(UIPalette.DESK_SHADOW, .55)
	paper_style.shadow_size = 10
	paper_style.shadow_offset = Vector2(5, 6)
	panel.add_theme_stylebox_override("panel", paper_style)
	desk.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var spiral := SpiralBinding.new()
	vbox.add_child(spiral)

	_notes_title = Label.new()
	_notes_title.theme_type_variation = UITheme.MODAL_TITLE
	_notes_title.add_theme_color_override("font_color", INK)
	_notes_title.add_theme_font_size_override("font_size", 17)
	_notes_title.text = tr("INVENTORY_NOTES_TITLE")
	vbox.add_child(_notes_title)

	var line := ColorRect.new()
	line.color = UIPalette.NOTEBOOK_RULE
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(line)

	_notes_box = VBoxContainer.new()
	_notes_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_notes_box.add_theme_constant_override("separation", 10)
	vbox.add_child(_notes_box)

	var pagination := HBoxContainer.new()
	pagination.alignment = BoxContainer.ALIGNMENT_CENTER
	pagination.add_theme_constant_override("separation", 12)
	vbox.add_child(pagination)

	_prev_page = Button.new()
	_prev_page.text = "‹"
	_prev_page.custom_minimum_size = Vector2(32, 28)
	_prev_page.focus_mode = Control.FOCUS_NONE
	_prev_page.pressed.connect(_change_notes_page.bind(-1))
	pagination.add_child(_prev_page)

	_page_label = Label.new()
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.theme_type_variation = UITheme.SMALL
	_page_label.add_theme_color_override("font_color", INK)
	pagination.add_child(_page_label)

	_next_page = Button.new()
	_next_page.text = "›"
	_next_page.custom_minimum_size = Vector2(32, 28)
	_next_page.focus_mode = Control.FOCUS_NONE
	_next_page.pressed.connect(_change_notes_page.bind(1))
	pagination.add_child(_next_page)


func _build_items(desk: Control) -> void:
	_items_area = Control.new()
	_items_area.mouse_filter = Control.MOUSE_FILTER_PASS
	_set_rect(_items_area, .40, .07, .97, .94, 0, 0, 0, 0)
	desk.add_child(_items_area)

	for item in ITEMS:
		_make_item_slot(item)
	_items_area.resized.connect(_layout_items)
	_layout_items()
	_refresh_item_visibility()


func _layout_items() -> void:
	var unit := minf(_items_area.size.x / 657., _items_area.size.y / 564.)
	for item in ITEMS:
		var slot: Control = _item_slots[item.id].slot
		slot.size = item.size * unit
		slot.position = _items_area.size * item.pos - slot.size * .5
		for layer in [_item_slots[item.id].shadow, _item_slots[item.id].icon]:
			layer.pivot_offset = slot.size * .5


func _build_reading_overlay() -> void:
	_reading_overlay = Control.new()
	_reading_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reading_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_reading_overlay.visible = false
	add_child(_reading_overlay)

	var dim := ColorRect.new()
	dim.color = UIPalette.with_alpha(UIPalette.OVERLAY, .82)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reading_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_reading_overlay.add_child(center)

	var paper := PanelContainer.new()
	paper.custom_minimum_size = Vector2(760, 540)
	paper.mouse_filter = Control.MOUSE_FILTER_STOP
	var paper_style := UIPalette.make_style(PAPER, UIPalette.NOTEBOOK_EDGE, 1, 4, 24)
	paper_style.shadow_color = UIPalette.with_alpha(UIPalette.OVERLAY, .6)
	paper_style.shadow_size = 14
	paper_style.shadow_offset = Vector2(8, 10)
	paper.add_theme_stylebox_override("panel", paper_style)
	center.add_child(paper)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	paper.add_child(vbox)

	_reading_title = Label.new()
	_reading_title.theme_type_variation = UITheme.MODAL_TITLE
	_reading_title.add_theme_color_override("font_color", INK)
	_reading_title.text = tr("ITEM_CASE_FILE")
	vbox.add_child(_reading_title)

	var line := ColorRect.new()
	line.color = UIPalette.NOTEBOOK_RULE
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(line)

	_reading_body = RichTextLabel.new()
	_reading_body.bbcode_enabled = false
	_reading_body.scroll_active = true
	_reading_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_reading_body.add_theme_color_override("default_color", INK)
	_reading_body.add_theme_font_size_override("normal_font_size", 18)
	vbox.add_child(_reading_body)

	_reading_hint = Label.new()
	_reading_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reading_hint.theme_type_variation = UITheme.SMALL
	_reading_hint.add_theme_color_override("font_color", INK)
	_reading_hint.text = tr("READ_CLOSE_HINT")
	vbox.add_child(_reading_hint)

	var close := Button.new()
	close.text = tr("COMMON_CLOSE")
	close.custom_minimum_size = Vector2(180, 42)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close_reading)
	vbox.add_child(close)


func _build_case_viewer() -> void:
	_case_viewer = CASE_VIEWER_SCENE.instantiate()
	_case_viewer.visible = false
	_case_viewer.document_closed.connect(_close_reading)
	add_child(_case_viewer)


func _open_reading() -> void:
	if not GameManager.has_case_file:
		return
	var case_document := CaseDocumentLibrary.load_document("case_4417_c")
	if case_document != null and _case_viewer != null:
		_reading_overlay.visible = false
		_case_viewer.open_document(case_document)
		return
	var document := DocumentLibrary.load_document("case_file_4417")
	if document == null:
		_reading_title.text = tr("ITEM_CASE_FILE")
		_reading_body.text = tr("DOCUMENT_MISSING")
	else:
		_reading_title.text = document.get_title()
		_reading_body.text = document.get_body()
	_reading_hint.text = tr("READ_CLOSE_HINT")
	_reading_overlay.visible = true


func _close_reading() -> void:
	_reading_overlay.visible = false
	if _case_viewer != null and _case_viewer.visible:
		_case_viewer.close()


func _on_item_gui_input(event: InputEvent, entry: Dictionary) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if String(entry["id"]) == "case_file" and GameManager.has_case_file:
			_open_reading()
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _reading_overlay == null:
		return
	if not event.is_action_pressed("read"):
		return
	if _case_viewer != null and _case_viewer.visible:
		_close_reading()
		get_viewport().set_input_as_handled()
		return
	if _reading_overlay.visible:
		_close_reading()
		get_viewport().set_input_as_handled()
	elif GameManager.has_case_file:
		_open_reading()
		get_viewport().set_input_as_handled()


func _make_item_slot(item: Dictionary) -> void:
	var slot := Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	_items_area.add_child(slot)

	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.rotation_degrees = item.angle
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var texture = load(String(item["icon"]))
	if item.has("icon_region") and texture is Texture2D:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = item["icon_region"]
		texture = atlas
	icon.texture = texture
	var shadow := icon.duplicate() as TextureRect
	var soft := ShaderMaterial.new()
	soft.shader = preload("res://shaders/item_shadow.gdshader")
	soft.set_shader_parameter("tint", UIPalette.with_alpha(UIPalette.DESK_SHADOW, .58))
	shadow.material = soft
	slot.add_child(shadow)
	shadow.position = Vector2(3, 5)
	slot.add_child(icon)

	var name_panel := PanelContainer.new()
	name_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_panel.anchor_left = .5
	name_panel.anchor_right = .5
	name_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	name_panel.anchor_top = 1.0
	name_panel.anchor_bottom = 1.0
	name_panel.offset_top = 10
	name_panel.offset_bottom = 10
	name_panel.visible = false
	var name_style := UIPalette.make_style(UIPalette.DESK_TOOLTIP, UIPalette.CLEAR, 0, 1, 6)
	name_panel.add_theme_stylebox_override("panel", name_style)
	slot.add_child(name_panel)

	var name_label := Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.theme_type_variation = UITheme.SMALL
	name_label.add_theme_color_override("font_color", UIPalette.WHITE)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_panel.add_child(name_label)

	var entry := {
		"id": String(item["id"]),
		"name_key": String(item["name_key"]),
		"slot": slot,
		"icon": icon,
		"shadow": shadow,
		"tween": null,
		"name_panel": name_panel,
		"name_label": name_label,
	}
	_item_slots[entry["id"]] = entry
	slot.mouse_entered.connect(_on_item_hover.bind(entry, true))
	slot.mouse_exited.connect(_on_item_hover.bind(entry, false))
	slot.gui_input.connect(_on_item_gui_input.bind(entry))


func _on_item_hover(entry: Dictionary, hovered: bool) -> void:
	var slot: Control = entry["slot"]
	if not is_instance_valid(slot):
		return
	var shadow: TextureRect = entry["shadow"]
	var name_panel: PanelContainer = entry["name_panel"]
	var name_label: Label = entry["name_label"]
	var icon: TextureRect = entry["icon"]
	name_panel.visible = hovered
	if entry.tween != null:
		entry.tween.kill()
	var tween := slot.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	entry.tween = tween
	tween.tween_property(icon, "scale", Vector2.ONE * (1.03 if hovered else 1.0), .12)
	tween.tween_property(icon, "position:y", -3.0 if hovered else 0.0, .12)
	tween.tween_property(shadow, "position:y", 8.0 if hovered else 5.0, .12)
	if hovered:
		name_label.text = _item_display_name(String(entry["id"]), String(entry["name_key"]))


func _item_display_name(id: String, name_key: String) -> String:
	if id == "cigarettes":
		return tr("ITEM_CIGARETTES") % [GameManager.cigarettes, GameManager.MAX_CIGARETTES]
	if id == "case_file" and GameManager.has_case_file:
		return tr(name_key) + "\n" + tr("ITEM_READ_HINT")
	return tr(name_key)


func _refresh_item_visibility() -> void:
	var case_file = _item_slots.get("case_file")
	if case_file is Dictionary:
		var slot: Control = case_file["slot"]
		if is_instance_valid(slot):
			slot.visible = GameManager.has_case_file


func _refresh_tasks() -> void:
	_task_rows.clear()
	for child in _tasks_box.get_children():
		_tasks_box.remove_child(child)
		child.queue_free()
	var objectives := ObjectiveManager.get_visible_objectives()
	for objective in objectives:
		_tasks_box.add_child(_make_task_row(objective))
	_animate_strikes.call_deferred()


func _on_notes_changed() -> void:
	_refresh_notes()


func _refresh_notes() -> void:
	if _notes_box == null:
		return
	var entries := NotebookManager.get_entries()
	var count := entries.size()
	if count > _last_notes_count:
		_notes_page = maxi(0, int((count - 1) / NOTES_PER_PAGE))
	_last_notes_count = count
	var page_count := maxi(1, int(ceil(float(count) / float(NOTES_PER_PAGE))))
	_notes_page = clampi(_notes_page, 0, page_count - 1)
	for child in _notes_box.get_children():
		_notes_box.remove_child(child)
		child.queue_free()
	if count == 0:
		var empty := Label.new()
		empty.text = tr("NOTEBOOK_EMPTY")
		empty.theme_type_variation = UITheme.SMALL
		empty.add_theme_color_override("font_color", UIPalette.NOTEBOOK_EMPTY)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_notes_box.add_child(empty)
	else:
		var start := _notes_page * NOTES_PER_PAGE
		var end := mini(start + NOTES_PER_PAGE, count)
		for i in range(start, end):
			_notes_box.add_child(_make_note_row(entries[i]))
	if _page_label != null:
		_page_label.text = tr("NOTEBOOK_PAGE") % [_notes_page + 1, page_count]
		_page_label.visible = page_count > 1
	if _prev_page != null:
		_prev_page.visible = page_count > 1
		_prev_page.disabled = _notes_page <= 0
	if _next_page != null:
		_next_page.visible = page_count > 1
		_next_page.disabled = _notes_page >= page_count - 1


func _change_notes_page(delta: int) -> void:
	_notes_page += delta
	_refresh_notes()


func _make_note_row(entry: Dictionary) -> VBoxContainer:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	row.add_child(header)

	var type_label := Label.new()
	type_label.text = "[" + tr(String(entry.get("type_key", "NOTE_TYPE_FACT"))) + "]"
	type_label.add_theme_font_size_override("font_size", 12)
	type_label.add_theme_color_override("font_color", _note_type_color(int(entry.get("type", 1))))
	header.add_child(type_label)

	var title := Label.new()
	var title_key := String(entry.get("title_key", ""))
	title.text = tr(title_key) if title_key != "" else String(entry.get("title", ""))
	title.theme_type_variation = UITheme.SMALL
	title.add_theme_color_override("font_color", INK)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var text := Label.new()
	var text_key := String(entry.get("text_key", ""))
	text.text = tr(text_key) if text_key != "" else String(entry.get("text", ""))
	text.theme_type_variation = UITheme.SMALL
	text.add_theme_color_override("font_color", UIPalette.NOTEBOOK_BODY)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(text)

	var separator := ColorRect.new()
	separator.color = UIPalette.with_alpha(UIPalette.NOTEBOOK_RULE, .35)
	separator.custom_minimum_size = Vector2(0, 1)
	row.add_child(separator)
	return row


func _note_type_color(note_type: int) -> Color:
	match note_type:
		NotebookManager.NoteType.LIE:
			return UIPalette.NOTEBOOK_LIE
		NotebookManager.NoteType.FACT:
			return UIPalette.NOTEBOOK_FACT
		NotebookManager.NoteType.DISCREPANCY:
			return UIPalette.NOTEBOOK_DISCREPANCY
		_:
			return UIPalette.NOTEBOOK_HYPOTHESIS

func _make_task_row(objective: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var checkbox := Panel.new()
	checkbox.custom_minimum_size = Vector2(18, 18)
	checkbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	checkbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var checkbox_style := StyleBoxFlat.new()
	checkbox_style.bg_color = UIPalette.CLEAR
	checkbox_style.border_color = UIPalette.TASK_INK
	checkbox_style.set_border_width_all(1)
	checkbox_style.set_corner_radius_all(1)
	checkbox.add_theme_stylebox_override("panel", checkbox_style)
	row.add_child(checkbox)

	var check := Label.new()
	check.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	check.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	check.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check.add_theme_color_override("font_color", UIPalette.TASK_PEN)
	check.add_theme_font_size_override("font_size", 13)
	check.visible = false
	checkbox.add_child(check)

	var text_label := RichTextLabel.new()
	text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_label.fit_content = true
	text_label.scroll_active = false
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.add_theme_font_size_override("normal_font_size", get_theme_font_size("font_size", UITheme.SMALL))
	text_label.add_theme_color_override("default_color", UIPalette.TASK_INK)
	text_label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := tr(String(objective.get("text_key", "")))
	if bool(objective.get("optional", false)):
		text += " " + tr("OBJECTIVE_OPTIONAL_SUFFIX")
	text_label.text = text
	row.add_child(text_label)

	var strike := Control.new()
	strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strike.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strike.draw.connect(_draw_strike.bind(strike, text_label))
	strike.visible = false
	text_label.add_child(strike)

	var status := int(objective.get("status", ObjectiveManager.Status.HIDDEN))
	if status == ObjectiveManager.Status.COMPLETED:
		check.text = "✕"
		check.visible = true
		strike.visible = true
		_task_rows.append({"strike": strike, "animate": true})
	elif status == ObjectiveManager.Status.FAILED:
		check.text = "✕"
		check.visible = true
		strike.visible = true
		text_label.self_modulate.a = .55
		_task_rows.append({"strike": strike, "animate": false})
	return row


func _draw_strike(stroke: Control, label: RichTextLabel) -> void:
	for i in label.get_line_count():
		var y := label.get_line_offset(i) + label.get_line_height(i) * .55
		var w := minf(label.get_line_width(i) + 4, label.size.x)
		stroke.draw_polyline(PackedVector2Array([Vector2(0, y + 1), Vector2(w * .34, y - .5),
			Vector2(w * .7, y), Vector2(w, y - 1.5)]), UIPalette.TASK_PEN, 1.35, true)


func _animate_strikes() -> void:
	await get_tree().process_frame
	for entry in _task_rows:
		var strike: Control = entry["strike"]
		if not is_instance_valid(strike):
			continue
		strike.pivot_offset = Vector2(0, strike.size.y * 0.5)
		if bool(entry.get("animate", false)):
			strike.scale.x = 0.0
			var tween := create_tween()
			tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			var tweener := tween.tween_property(strike, "scale:x", 1.0, 0.2)
			if tweener != null:
				tweener.set_delay(0.1)
		else:
			strike.scale.x = 1.0


func _on_objective_changed(_id: String, _old_status: int, _new_status: int) -> void:
	_refresh_tasks()
	_refresh_item_visibility()


func _on_objectives_reset() -> void:
	_refresh_tasks()
	_refresh_item_visibility()


func _on_locale_changed(_locale: String) -> void:
	if _tasks_title != null:
		_tasks_title.text = tr("INVENTORY_TASKS_TITLE")
	if _notes_title != null:
		_notes_title.text = tr("INVENTORY_NOTES_TITLE")
	_close_hint.text = tr("INVENTORY_CLOSE_HINT")
	if _reading_hint != null:
		_reading_hint.text = tr("READ_CLOSE_HINT")
	_refresh_tasks()
	_refresh_notes()


func _set_rect(control: Control, left: float, top: float, right: float, bottom: float, offset_left: float, offset_top: float, offset_right: float, offset_bottom: float) -> void:
	control.anchor_left = left
	control.anchor_top = top
	control.anchor_right = right
	control.anchor_bottom = bottom
	control.offset_left = offset_left
	control.offset_top = offset_top
	control.offset_right = offset_right
	control.offset_bottom = offset_bottom
