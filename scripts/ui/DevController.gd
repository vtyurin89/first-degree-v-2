extends VBoxContainer

signal back

const Config := preload("res://scripts/exploration/ControllerSettings.gd")
const FIELDS := ["CTRL_DIAMETER", "CTRL_VERTICAL", "CTRL_WALK", "CTRL_RUN"]
var player: PlayerController3D
var settings := GameSettings.controller
var chooser := OptionButton.new()
var sliders: Array[HSlider] = []
var numbers: Array[SpinBox] = []
var details: Array[Label] = []
var status := Label.new()
var pending := false
var refreshing := false
var requested: Vector4
var selected: String
var after_apply: Callable
var revision := 0


func _ready() -> void:
	custom_minimum_size.x = 680
	add_theme_constant_override("separation", 10)
	var header := _row()
	var title := _label(header, "CTRL_TITLE")
	title.theme_type_variation = UITheme.MODAL_TITLE
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(header, "COMMON_BACK", func(): back.emit())
	var presets := _row()
	_label(presets, "CTRL_PRESET")
	chooser.size_flags_horizontal = SIZE_EXPAND_FILL
	presets.add_child(chooser)
	chooser.item_count = Config.PRESETS.size() + 1
	chooser.set_item_disabled(Config.PRESETS.size(), true)
	chooser.item_selected.connect(func(index: int): _preset(Config.PRESETS.keys()[index]))
	for i in FIELDS.size():
		var row := _row()
		_label(row, FIELDS[i]).custom_minimum_size.x = 200
		var slider := HSlider.new()
		slider.size_flags_horizontal = SIZE_EXPAND_FILL
		slider.size_flags_vertical = SIZE_SHRINK_CENTER
		var number := SpinBox.new()
		number.custom_minimum_size.x = 120
		for field: Range in [slider, number]:
			field.min_value = Config.MINIMUM[i]
			field.max_value = Config.MAXIMUM[i]
			field.step = Config.STEP[i]
			row.add_child(field)
		slider.share(number)
		slider.value_changed.connect(_edit.bind(i))
		sliders.append(slider)
		numbers.append(number)
		details.append(_label(self, "", UIPalette.TEXT_DIM))
		if i == 0:
			_label(self, "CTRL_CLEAR_HINT", UIPalette.TEXT_DIM).theme_type_variation = UITheme.SMALL
	var line := ColorRect.new()
	line.color = UIPalette.GREY_LINE
	line.custom_minimum_size.y = 1
	add_child(line)
	details.append(_label(self, "", UIPalette.TEXT_DIM))
	var actions := _row()
	_button(actions, "CTRL_RESET", func(): _preset("CTRL_ORIGINAL"))
	_button(actions, "CTRL_COPY", _when_applied.bind(_copy))
	var storage := _row()
	_button(storage, "CTRL_SAVE", _when_applied.bind(_save))
	_button(storage, "CTRL_DELETE", func(): _message("CTRL_DELETED" if settings.delete_local() else "CTRL_ERROR"))
	add_child(status)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	player.camera.get_viewport().size_changed.connect(_describe)
	LocalizationManager.locale_changed.connect(_translate)
	_translate()
	_refresh()
	set_physics_process(false)


func _translate(_locale := "") -> void:
	var keys := Config.PRESETS.keys()
	keys.append("CTRL_CUSTOM")
	for i in keys.size():
		chooser.set_item_text(i, tr(keys[i]))
	numbers[0].suffix = tr("CTRL_CM")
	numbers[1].suffix = "°"
	for i in [2, 3]:
		numbers[i].suffix = tr("CTRL_MS")
	_describe()


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	return row


func _label(parent: Control, key: String, color := UIPalette.TEXT) -> Label:
	var label := Label.new()
	label.text = key
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(row: Control, key: String, action: Callable) -> void:
	var button := Button.new()
	button.text = key
	button.theme_type_variation = UITheme.BUTTON
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 34
	button.pressed.connect(action)
	row.add_child(button)


func _edit(value: float, index: int) -> void:
	if refreshing:
		return
	if not pending:
		requested = settings.current
	requested[index] = value
	_queue("CTRL_CUSTOM")


func _preset(key: String) -> void:
	requested = Config.PRESETS[key]
	_queue(key)


func _queue(key: String) -> void:
	revision += 1
	after_apply = Callable()
	selected = key
	pending = true
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	pending = false
	var applied := player.apply_controller(requested, selected)
	_message("" if applied else "CTRL_BLOCKED")
	_refresh()
	if applied and after_apply.is_valid():
		after_apply.call()
	after_apply = Callable()


# Clicking an action may commit a SpinBox edit on the same input event.
func _when_applied(action: Callable) -> void:
	if pending:
		after_apply = action
	else:
		action.call()


func _save() -> void:
	_message("CTRL_SAVED" if settings.save_local() else "CTRL_ERROR")


func _message(key: String) -> void:
	revision += 1
	status.text = key
	status.add_theme_color_override("font_color", UIPalette.RED_BRIGHT if key in ["CTRL_ERROR", "CTRL_BLOCKED"] else UIPalette.TEXT)


func _refresh() -> void:
	refreshing = true
	chooser.select(Config.PRESETS.keys().find(settings.preset) if settings.preset in Config.PRESETS else Config.PRESETS.size())
	for i in sliders.size():
		sliders[i].value = settings.current[i]
	refreshing = false
	_describe()


func _describe() -> void:
	var v := settings.current
	var size_px := player.camera.get_viewport().get_visible_rect().size
	var aspect := size_px.x / maxf(size_px.y, 1)
	var horizontal := rad_to_deg(2 * atan(tan(deg_to_rad(v.y) / 2) * aspect))
	details[0].text = tr("CTRL_CLEAR") % [v.x / 2, (97 - v.x) / 2]
	details[1].text = tr("CTRL_VIEW") % [horizontal, aspect, player.head.position.y * 100]
	for i in [2, 3]:
		details[i].text = tr("CTRL_RATE") % [v[i] * 3.6, 10 / v[i]]
	details[4].text = tr("CTRL_BODY") % [player.collision.shape.height * 100, player.gravity, player.floor_snap_length * 100]


func _copy() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		_message("CTRL_ERROR")
		return
	var lines := PackedStringArray([tr(settings.preset)])
	for i in FIELDS.size():
		var amount := ("%.0f" if i < 2 else "%.1f") % settings.current[i]
		lines.append("%s: %s %s" % [tr(FIELDS[i]), amount, numbers[i].suffix])
	for detail in details:
		lines.append(detail.text)
	lines.append(tr("CTRL_CLEAR_HINT"))
	var text := "\n".join(lines)
	var copied_revision := revision
	DisplayServer.clipboard_set(text)
	# Windows can keep the clipboard locked briefly while publishing the text.
	await get_tree().create_timer(.12).timeout
	if copied_revision == revision:
		_message("CTRL_COPIED" if DisplayServer.clipboard_get().replace("\r\n", "\n") == text else "CTRL_ERROR")
