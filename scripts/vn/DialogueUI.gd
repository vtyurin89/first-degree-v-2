extends Control
class_name DialogueUI

signal finished
signal choice_selected(choice: DialogueChoice)
signal meta_clicked(url_id: String)
signal line_shown(line: DialogueLine)

const CHARS_PER_SEC := 45.0

@export var interrogation_mode := false
@export var dialogue_path := ""
@export var auto_start_interrogation := true

var _manager: BaseDialogueSession
var interrupted := false
var _mode := "idle"
var _manager_mode := false
var _queue: Array[DialogueLine] = []
var _current: DialogueLine = null
var _typing := false
var _char_accum := 0.0
var _waiting_choice := false
var _last_meta_frame := -1
var _active_dialogue_path := ""
var _line_source_text := ""
var _line_plain_text := ""
var _line_id := ""
var _line_meta_locked := false
var _line_parts: Array = []
var _updating_text := false
var _hovered_meta := ""
var _hold_active := false
var _hold_meta := ""
var _hold_elapsed := 0.0
var _hold_duration := 0.0
var _hold_ring: HoldProgressRing
var _cost_hint: CostHint
var _clue_underlay: ClueUnderlay
var _energy_meter: EnergyMeter

var _nameplate: Label
var _text_label: RichTextLabel
var _choice_container: VBoxContainer
var _hint: Label
var _portrait_panel := preload("res://scripts/ui/DialoguePortrait.gd").new()
var _stage := preload("res://scripts/ui/DialogueStage.gd").new()
var _indicator: Label
var _tactic_panel: PanelContainer
var _tactic_title: Label
var _tactic_container: VBoxContainer

var _back_button: Button
var _status_label: Label
var _chapter_label: Label
var _log_label: Label
var _log_tween: Tween
var _flash: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	theme = ThemeManager.get_theme()
	if interrogation_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		GameManager.set_state(GameManager.GameState.INTERROGATION)
	_build_ui()
	_build_meta_feedback()
	_setup_energy_meter()
	if interrogation_mode:
		_connect_game()
		if auto_start_interrogation:
			_start_interrogation()
	LocalizationManager.locale_changed.connect(_on_locale_changed)


func start_interrogation(path: String = "") -> void:
	if path != "":
		dialogue_path = path
	_start_interrogation()


func _start_interrogation() -> void:
	var path := dialogue_path
	if path == "":
		path = LocalizationManager.scolfield_ink_path()
	if not SaveManager.is_loading():
		DialogueStateManager.clear_ink_state()
	var manager := InkStorySession.new()
	if not manager.load_script(path):
		_on_dialogue_failed()
		return
	_active_dialogue_path = path
	_begin_manager(manager)
	_refresh_status()
	manager.start()
	if not SaveManager.is_loading() and _mode != "error":
		SaveManager.autosave_checkpoint()


func _begin_manager(manager: BaseDialogueSession) -> void:
	_reset_portrait()
	_manager_mode = true
	_manager = manager
	_queue.clear()
	_current = null
	_mode = "idle"
	_typing = false
	_waiting_choice = false
	_clear_choices()
	_text_label.text = ""
	_text_label.visible = true
	_nameplate.text = ""
	_hint.text = ""
	_manager.line_ready.connect(_on_manager_line)
	_manager.choices_ready.connect(_on_manager_choices)
	_manager.clue_registered.connect(_on_clue_registered)
	_manager.energy_depleted.connect(_on_energy_depleted)
	_manager.milestone_reached.connect(_on_milestone_reached)
	_manager.dialogue_ended.connect(_on_manager_ended)
	_manager.dialogue_failed.connect(_on_dialogue_failed)


func play(lines: Array) -> void:
	_reset_portrait()
	_manager_mode = false
	_manager = null
	_active_dialogue_path = ""
	_queue.clear()
	for line in lines:
		if not line is DialogueLine:
			_on_dialogue_failed()
			return
		_queue.append(line)
	_current = null
	_mode = "idle"
	_typing = false
	_waiting_choice = false
	_clear_choices()
	_text_label.text = ""
	_text_label.visible = true
	_nameplate.text = ""
	_hint.text = ""
	_next()


func play_session(manager: BaseDialogueSession) -> void:
	if manager == null:
		_on_dialogue_failed()
		return
	_begin_manager(manager)
	manager.start()


func bind_billboards(sprites: Dictionary) -> void:
	_stage.billboards = sprites


func _on_dialogue_failed() -> void:
	if not interrogation_mode:
		interrupt()
		return
	_mode = "error"
	_reset_portrait()
	_clear_meta_feedback()
	_clear_choices()
	_typing = false
	_waiting_choice = false
	_manager = null
	_refresh_status()
	_log(tr("SCRIPT_ERROR"))


func interrupt() -> void:
	if _mode == "ended":
		return
	interrupted = true
	_mode = "ended"
	_typing = false
	_waiting_choice = false
	_clear_meta_feedback()
	_reset_portrait()
	hide()
	finished.emit()


func refresh() -> void:
	_update_hint()


func _next() -> void:
	if _queue.is_empty():
		_current = null
		_typing = false
		_waiting_choice = false
		_mode = "ended"
		_reset_portrait()
		_text_label.text = ""
		_nameplate.text = ""
		_clear_choices()
		finished.emit()
		return
	_current = _queue.pop_front()
	var tags := _current.direction.duplicate()
	tags.emotion = _current.portrait_emotion
	tags.cinematic = _current.cinematic
	if _current.internal_thought and _current.speaker != "anna":
		_current = _current.duplicate()
		_current.speaker = "anna"
	_present(DialogueLine.stage_state(_stage.state, _current.speaker, tags), tags)
	if _current.text.is_empty() and str(tags.get("beat", false)).to_lower() == "true":
		_silent_beat()
		return
	if _current.choices.size() > 0:
		_show_array_choices()
		return
	_display_line(_current)


func _display_line(line: DialogueLine) -> void:
	_mode = "line"
	_waiting_choice = false
	_typing = true
	_char_accum = 0.0
	_text_label.visible = true
	_clear_choices()
	_hide_back()
	_format_header(line.speaker, line.internal_thought)
	_line_source_text = ""
	_line_plain_text = ""
	_line_id = ""
	_line_meta_locked = false
	_line_parts.clear()
	if _clue_underlay != null:
		_clue_underlay.clear()
	_text_label.text = line.text
	_text_label.visible_characters = 0
	_hint.text = ""
	line_shown.emit(line)


func _on_manager_line(speaker: String, text: String, metadata: Dictionary) -> void:
	_mode = "line"
	_waiting_choice = false
	_typing = true
	_char_accum = 0.0
	_text_label.visible = true
	_clear_choices()
	_hide_back()
	if interrogation_mode:
		_update_chapter(String(metadata.get("chapter", "")))
	var internal := DialogueLine.is_thought(metadata)
	if internal:
		speaker = "anna"
	var emotion := String(metadata.get("emotion", metadata.get("portrait", "")))
	var cue := String(metadata.get("cinematic", ""))
	_present(metadata.stage if metadata.has("stage") else DialogueLine.stage_state(_stage.state, speaker, metadata), metadata)
	if text.strip_edges().is_empty() and str(metadata.get("beat", false)).to_lower() == "true":
		_silent_beat()
		return
	_format_header(speaker, internal)
	_line_source_text = text
	_line_id = String(metadata.get("id", ""))
	_line_meta_locked = GameManager.is_meta_line_locked(_line_id)
	_clear_meta_feedback()
	_text_label.text = _format_interactive_text(text)
	_text_label.visible_characters = 0
	_hint.text = ""
	var line := DialogueLine.new()
	line.speaker = speaker
	line.text = text
	line.internal_thought = internal
	line.portrait_emotion = emotion
	line.cinematic = cue
	line.required_url = String(metadata.get("required_url", ""))
	_current = line
	line_shown.emit(line)


func _on_manager_choices(available_choices: Array) -> void:
	_clear_meta_feedback()
	_line_source_text = ""
	_line_id = ""
	_line_meta_locked = false
	_mode = "choice"
	_typing = false
	_waiting_choice = true
	_text_label.text = ""
	_text_label.visible = false
	_nameplate.text = ""
	_indicator.text = ""
	if _manager != null and _manager.get_current_node().has("stage"):
		_present(_manager.get_current_node().stage)
	_clear_choices()
	_hint.text = ""
	if interrogation_mode and _manager != null:
		var node := _manager.get_current_node()
		var chapter := String(node.get("chapter", ""))
		if chapter == "" and node.has("chapter_key"):
			chapter = tr(String(node["chapter_key"]))
		_update_chapter(chapter)
	for choice in available_choices:
		var button := Button.new()
		button.text = String(choice.get("text", ""))
		button.theme_type_variation = UITheme.BUTTON
		button.focus_mode = Control.FOCUS_NONE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_select_manager.bind(String(choice.get("id", ""))))
		_choice_container.add_child(button)
	_refresh_back_button()


func _select_manager(choice_id: String) -> void:
	_waiting_choice = false
	_clear_choices()
	if _manager == null:
		return
	_manager.select_choice(choice_id)
	if interrogation_mode:
		_refresh_status()


func _show_array_choices() -> void:
	_mode = "choice"
	_typing = false
	_waiting_choice = true
	_text_label.text = ""
	_text_label.visible = false
	_nameplate.text = ""
	_indicator.text = ""
	_clear_choices()
	_hint.text = ""
	_hide_back()
	var available := _available_choices()
	if available.is_empty():
		_next()
		return
	var has_tactic := false
	for choice in available:
		var button := Button.new()
		button.text = choice.label
		button.theme_type_variation = UITheme.BUTTON
		button.focus_mode = Control.FOCUS_NONE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_select.bind(choice))
		if choice.kind == "TACTIC":
			_tactic_container.add_child(button)
			has_tactic = true
		else:
			_choice_container.add_child(button)
	_tactic_panel.visible = has_tactic
	_tactic_title.text = tr("TACTICS") if has_tactic else ""
	_update_hint()


func _available_choices() -> Array:
	var result: Array = []
	if _current == null:
		return result
	for choice in _current.choices:
		if choice.kind == "TACTIC":
			if GameManager.unlocked_tactics.has(choice.tactic_id):
				result.append(choice)
		else:
			result.append(choice)
	return result


func _select(choice: DialogueChoice) -> void:
	_waiting_choice = false
	_clear_choices()
	GameManager.apply_choice(choice)
	choice_selected.emit(choice)
	var response: Array = choice.response
	for i in range(response.size() - 1, -1, -1):
		_queue.insert(0, response[i])
	_next()


func _process(delta: float) -> void:
	if _typing:
		_char_accum += delta * CHARS_PER_SEC
		var total := _text_label.get_total_character_count()
		_text_label.visible_characters = int(_char_accum)
		if total > 0 and int(_char_accum) >= total:
			_complete_typing()
	_update_hold(delta)


func _build_meta_feedback() -> void:
	_cost_hint = CostHint.new()
	add_child(_cost_hint)
	_hold_ring = HoldProgressRing.new()
	add_child(_hold_ring)


func _setup_energy_meter() -> void:
	_energy_meter = null
	for node in get_tree().get_nodes_in_group("energy_meter"):
		if node is EnergyMeter and is_instance_valid(node):
			_energy_meter = node
			break
	if _energy_meter == null:
		_energy_meter = EnergyMeter.new()
		_energy_meter.position = Vector2(24, 20)
		ThemeManager.add_frame(self, ThemeManager.Layout.HUD).add_child(_energy_meter)
		_energy_meter.set_energy(GameManager.player_energy)
		GameManager.energy_changed.connect(_on_ui_energy_changed)


func _on_ui_energy_changed(value: int) -> void:
	if _energy_meter != null:
		_energy_meter.set_energy(value)


func _clear_meta_feedback() -> void:
	_hovered_meta = ""
	_line_plain_text = ""
	_line_parts.clear()
	_cancel_hold()
	if _cost_hint != null:
		_cost_hint.hide_hint()
	if _clue_underlay != null:
		_clue_underlay.clear()
	if _energy_meter != null:
		_energy_meter.clear_preview()


func _meta_is_used(meta_id: String) -> bool:
	if _line_meta_locked:
		return true
	if _manager == null:
		return false
	return _manager.is_meta_used(meta_id)


func _parse_interactive_parts(text: String) -> Dictionary:
	var regex := RegEx.new()
	if regex.compile("\\[url=([^\\]]+)\\](.*?)\\[/url\\]") != OK:
		return {"plain": text, "parts": []}
	var plain := ""
	var parts: Array = []
	var cursor := 0
	for found in regex.search_all(text):
		plain += text.substr(cursor, found.get_start() - cursor)
		var inner := found.get_string(2)
		var start := plain.length()
		plain += inner
		parts.append({
			"meta": found.get_string(1),
			"start": start,
			"end": plain.length() - 1,
			"text": inner,
		})
		cursor = found.get_end()
	plain += text.substr(cursor)
	return {"plain": plain, "parts": parts}


func _format_interactive_text(text: String) -> String:
	var parsed := _parse_interactive_parts(text)
	_line_plain_text = String(parsed.get("plain", text))
	_line_parts = parsed.get("parts", [])
	var output := ""
	var cursor := 0
	for part in _line_parts:
		var start := int(part.get("start", 0))
		var end := int(part.get("end", -1))
		var meta_id := String(part.get("meta", ""))
		output += _line_plain_text.substr(cursor, start - cursor)
		var inner := _line_plain_text.substr(start, end - start + 1)
		if _meta_is_used(meta_id):
			output += "[color=%s]%s[/color]" % [UIPalette.LINK_USED_COLOR, inner]
		else:
			var hovered := meta_id == _hovered_meta
			var color := UIPalette.LINK_HOVER_COLOR if hovered else UIPalette.LINK_DEFAULT_COLOR
			var outline := UIPalette.LINK_HOVER_OUTLINE if hovered else UIPalette.LINK_DEFAULT_OUTLINE
			var outline_size := 3 if hovered else 1
			output += "[url=%s][outline_color=%s][outline_size=%d][color=%s]%s[/color][/outline_size][/outline_color][/url]" % [meta_id, outline, outline_size, color, inner]
		cursor = end + 1
	output += _line_plain_text.substr(cursor)
	return output


func _refresh_interactive_text() -> void:
	if _line_source_text == "" or _updating_text:
		return
	_updating_text = true
	var visible := _text_label.visible_characters
	_text_label.text = _format_interactive_text(_line_source_text)
	if visible >= 0:
		_text_label.visible_characters = visible
	_updating_text = false
	_update_clue_underlay()


func _on_text_label_resized() -> void:
	if _typing or _updating_text or _line_source_text == "":
		return
	_update_clue_underlay.call_deferred()


func _update_clue_underlay() -> void:
	if _clue_underlay == null:
		return
	if _typing or _line_plain_text == "" or _line_parts.is_empty():
		_clue_underlay.clear()
		return
	var font := _text_label.get_theme_font("normal_font")
	if font == null:
		font = ThemeDB.fallback_font
	var font_size := _text_label.get_theme_font_size("normal_font_size")
	var font_height := font.get_height(font_size)
	var line_data: Array = []
	for line_index in _text_label.get_line_count():
		var line_range := _text_label.get_line_range(line_index)
		var line_start := int(line_range.x)
		var line_end := mini(int(line_range.y), _line_plain_text.length() - 1)
		if line_end < line_start:
			continue
		line_data.append({
			"index": line_index,
			"start": line_start,
			"end": line_end,
			"y": float(_text_label.get_line_offset(line_index)),
			"height": float(_text_label.get_line_height(line_index)),
			"width": float(_text_label.get_line_width(line_index)),
		})
	var fragments: Array = []
	for part in _line_parts:
		var meta_id := String(part.get("meta", ""))
		if _meta_is_used(meta_id):
			continue
		var part_start := int(part.get("start", 0))
		var part_end := int(part.get("end", -1))
		var rects: Array = []
		var anchor := Rect2()
		for line in line_data:
			var line_start := int(line.get("start", 0))
			var line_end := int(line.get("end", -1))
			var segment_start := maxi(part_start, line_start)
			var segment_end := mini(part_end, line_end)
			if segment_end < segment_start:
				continue
			var prefix := _line_plain_text.substr(line_start, segment_start - line_start)
			var segment := _line_plain_text.substr(segment_start, segment_end - segment_start + 1)
			var x := font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			x += _line_alignment_offset(float(line.get("width", 0.0)))
			var width := font.get_string_size(segment, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var y := float(line.get("y", 0.0)) + (float(line.get("height", 0.0)) - font_height) * 0.5
			var rect := Rect2(
				x - ClueUnderlay.PAD_X,
				y - ClueUnderlay.PAD_Y,
				width + ClueUnderlay.PAD_X * 2.0,
				font_height + ClueUnderlay.PAD_Y * 2.0
			)
			rects.append(rect)
			if anchor.size == Vector2.ZERO:
				anchor = rect
		if not rects.is_empty():
			fragments.append({"meta": meta_id, "rects": rects, "anchor": anchor})
	_clue_underlay.set_hovered(_hovered_meta)
	_clue_underlay.set_fragments(fragments)


func _line_alignment_offset(line_width: float) -> float:
	match _text_label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			return maxf((_text_label.size.x - line_width) * 0.5, 0.0)
		HORIZONTAL_ALIGNMENT_RIGHT:
			return maxf(_text_label.size.x - line_width, 0.0)
		_:
			return 0.0


func _meta_global_rect(meta_id: String) -> Rect2:
	if _clue_underlay == null:
		return Rect2()
	var local := _clue_underlay.get_fragment_rect(meta_id)
	if local.size == Vector2.ZERO:
		return Rect2()
	return _clue_underlay.get_global_transform() * local


func _on_meta_hover_started(meta) -> void:
	if _updating_text:
		return
	var meta_id := String(meta)
	_hovered_meta = meta_id
	_refresh_interactive_text()
	if _manager == null or _meta_is_used(meta_id):
		_hide_meta_hint()
		return
	var cost := _manager.get_meta_cost(meta_id)
	if cost <= 0:
		_hide_meta_hint()
		return
	if _cost_hint != null:
		var rect := _meta_global_rect(meta_id)
		if rect.size == Vector2.ZERO:
			_cost_hint.show_cost(cost, GameManager.player_energy < cost)
			_cost_hint.follow_mouse(get_global_mouse_position())
		else:
			_cost_hint.display_at(rect, cost, GameManager.player_energy < cost)
	if _energy_meter != null:
		_energy_meter.preview_cost(cost)


func _on_meta_hover_ended(meta) -> void:
	if _updating_text:
		return
	if _hovered_meta == String(meta):
		_hovered_meta = ""
		_refresh_interactive_text()
	if _hold_active:
		_cancel_hold()
	_hide_meta_hint()


func _hide_meta_hint() -> void:
	if _cost_hint != null:
		_cost_hint.hide_hint()
	if _energy_meter != null:
		_energy_meter.clear_preview()


func _input(event: InputEvent) -> void:
	if not _manager_mode or _manager == null or _waiting_choice:
		return
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		if _hovered_meta != "" and not _meta_is_used(_hovered_meta):
			_begin_hold()
			get_viewport().set_input_as_handled()
	elif _hold_active:
		_finish_hold()
		get_viewport().set_input_as_handled()


func _begin_hold() -> void:
	if _manager == null or _hovered_meta == "" or _meta_is_used(_hovered_meta):
		return
	var cost := _manager.get_meta_cost(_hovered_meta)
	if GameManager.player_energy < cost:
		if _cost_hint != null:
			var rect := _meta_global_rect(_hovered_meta)
			if rect.size == Vector2.ZERO:
				_cost_hint.show_cost(cost, true)
				_cost_hint.follow_mouse(get_global_mouse_position())
			else:
				_cost_hint.display_at(rect, cost, true)
		if _energy_meter != null:
			_energy_meter.preview_cost(cost)
		return
	_hold_active = true
	_hold_meta = _hovered_meta
	_hold_elapsed = 0.0
	_hold_duration = 1.0 if cost > 0 else 0.3
	if _hold_ring != null:
		_hold_ring.show_ring(get_global_mouse_position())
		_hold_ring.set_progress(0.0)
	if cost > 0 and _energy_meter != null:
		_energy_meter.preview_cost(cost)


func _update_hold(delta: float) -> void:
	if not _hold_active:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_finish_hold()
		return
	if _hovered_meta != _hold_meta:
		_cancel_hold()
		return
	_hold_elapsed += delta
	var progress := clampf(_hold_elapsed / _hold_duration, 0.0, 1.0)
	if _hold_ring != null:
		_hold_ring.set_progress(progress)
		_hold_ring.follow(get_global_mouse_position(), delta)
	if progress >= 1.0:
		_finish_hold()


func _finish_hold() -> void:
	if not _hold_active:
		return
	var meta_id := _hold_meta
	var completed := _hold_elapsed + 0.0001 >= _hold_duration
	_hold_active = false
	_hold_elapsed = 0.0
	if _hold_ring != null:
		_hold_ring.hide_ring()
	if _cost_hint != null:
		_cost_hint.hide_hint()
	if _energy_meter != null:
		_energy_meter.clear_preview()
	if not completed or _hovered_meta != meta_id:
		return
	var burst_rect := _meta_global_rect(meta_id)
	if _manager == null or _manager.click_meta(meta_id) == false:
		_refresh_status()
		return
	_line_meta_locked = true
	GameManager.lock_meta_line(_line_id)
	_last_meta_frame = Engine.get_process_frames()
	_hovered_meta = ""
	_refresh_interactive_text()
	_spawn_shards(burst_rect)
	_micro_impulse()
	meta_clicked.emit(meta_id)
	_update_hint()


func _cancel_hold() -> void:
	if not _hold_active:
		if _cost_hint != null:
			_cost_hint.hide_hint()
		if _energy_meter != null:
			_energy_meter.clear_preview()
		return
	_hold_active = false
	_hold_elapsed = 0.0
	if _hold_ring != null:
		_hold_ring.hide_ring()
	if _cost_hint != null:
		_cost_hint.hide_hint()
	if _energy_meter != null:
		_energy_meter.clear_preview()


func _spawn_shards(rect: Rect2) -> void:
	var center := rect.get_center() if rect.size != Vector2.ZERO else get_global_mouse_position()
	var burst := ClueShardBurst.new()
	add_child(burst)
	burst.spawn(center - global_position, UIPalette.CLUE_BURST)


func _micro_impulse() -> void:
	if _flash != null:
		_flash.color = UIPalette.CLUE_FLASH
		var tween := create_tween()
		tween.tween_property(_flash, "color:a", 0.0, 0.35)
	if _text_label != null:
		var original := _text_label.position
		var shake := create_tween()
		shake.tween_property(_text_label, "position", original + Vector2(1, 0), 0.04)
		shake.tween_property(_text_label, "position", original + Vector2(-1, 0), 0.04)
		shake.tween_property(_text_label, "position", original, 0.04)

func _complete_typing() -> void:
	_typing = false
	_text_label.visible_characters = -1
	_update_clue_underlay()
	_update_hint()


func _advance() -> void:
	if Engine.get_process_frames() == _last_meta_frame:
		return
	if _waiting_choice:
		return
	if _typing:
		_complete_typing()
		return
	if _manager_mode:
		if _manager == null:
			return
		if interrogation_mode:
			var node: Dictionary = _manager.get_current_node()
			var target := String(node.get("target_confession", ""))
			if target != "" and not _manager.is_meta_registered(target):
				_log(tr("PIN_CONFESSION"))
				return
		_manager.advance()
		return
	if _current != null and _current.required_url != "" and not _line_meta_locked and not GameManager.clicked_urls.has(_current.required_url):
		_update_hint()
		return
	_next()


func _update_hint() -> void:
	if _waiting_choice:
		_hint.text = ""
		return
	if _typing or _current == null:
		_hint.text = ""
		return
	if _current.required_url != "" and not _line_meta_locked and not GameManager.clicked_urls.has(_current.required_url):
		_hint.text = tr("PIN_HINT")
	else:
		_hint.text = tr("ADVANCE_HINT")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("advance"):
		_advance()
		get_viewport().set_input_as_handled()



func _on_manager_ended() -> void:
	_reset_portrait()
	_clear_meta_feedback()
	_mode = "ended"
	_typing = false
	_hint.text = ""
	_clear_choices()
	_hide_back()
	if interrogation_mode:
		set_process(false)
		GameManager.change_scene(GameManager.SCENE_EPILOGUE, 1.0)
	else:
		_manager_mode = false
		_manager = null
		finished.emit()


func _on_back_pressed() -> void:
	if _manager != null and _manager.go_back():
		if interrogation_mode:
			_refresh_status()


func _refresh_back_button() -> void:
	if _back_button == null or _manager == null:
		return
	_back_button.visible = interrogation_mode and _mode == "choice" and _manager.can_go_back()


func _hide_back() -> void:
	if _back_button != null:
		_back_button.visible = false


func _update_chapter(chapter: String) -> void:
	if _chapter_label != null and chapter != "":
		_chapter_label.text = chapter


func _clear_choices() -> void:
	_clear_container(_choice_container)
	_clear_container(_tactic_container)
	if _tactic_panel != null:
		_tactic_panel.visible = false


func _clear_container(container: Node) -> void:
	if container == null:
		return
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _reset_portrait() -> void:
	_stage.clear()
	_indicator.text = ""
	_portrait_panel.hide()


func _present(state: Dictionary, cues: Dictionary = {}) -> void:
	_stage.present(state, clampf(str(cues.get("npc_fade", 0)).to_float(), 0.0, 3.0))
	if state.anna.is_empty() or (state.anna.get("hidden", false) and not state.anna.has("shot")):
		_portrait_panel.hide()
	else:
		_portrait_panel.display("anna", state.anna.get("emotion", ""), state.anna.get("shot", ""))


func _silent_beat() -> void:
	_clear_meta_feedback()
	_mode = "beat"
	_waiting_choice = false
	_typing = false
	_line_source_text = ""
	_text_label.text = ""
	_nameplate.text = ""
	_indicator.text = ""
	_hint.text = tr("ADVANCE_HINT")


func _format_header(speaker: String, thought: bool) -> void:
	# An automatic portrait belongs to this spoken line, not the persistent stage.
	if _stage.state.anna.is_empty() and speaker == "anna" and not thought:
		_portrait_panel.display("anna", "neutral")
	_nameplate.text = CharacterDatabase.get_full_name("anna") if thought else _display_name(speaker)
	_nameplate.modulate = _speaker_color(speaker)
	_indicator.text = tr("DIALOGUE_THOUGHTS" if thought else "DIALOGUE_SPEAKING")
	_indicator.add_theme_color_override("font_color", UIPalette.THOUGHT_LABEL if thought else UIPalette.SPEECH_LABEL)
	_text_label.add_theme_color_override("default_color", UIPalette.THOUGHT if thought else UIPalette.SPEECH)


func _display_name(speaker: String) -> String:
	if speaker == "":
		return ""
	var character := CharacterDatabase.get_character(speaker)
	if character != null:
		return character.get_display_name()
	return speaker


func _speaker_color(speaker: String) -> Color:
	if speaker == "":
		return UIPalette.DIALOGUE_UNNAMED
	return CharacterDatabase.get_name_color(speaker)


func _connect_game() -> void:
	GameManager.energy_changed.connect(_on_int_changed)
	GameManager.pinned_slots_changed.connect(_on_int_changed)
	GameManager.resistance_changed.connect(_on_int_changed)
	GameManager.admissibility_changed.connect(_on_string_changed)
	GameManager.trait_unlocked.connect(_on_string_changed)
	GameManager.tactic_unlocked.connect(_on_string_changed)
	GameManager.clue_registered.connect(_on_string_changed)
	GameManager.flags_changed.connect(_on_string_changed)


func _on_int_changed(_value: int) -> void:
	_refresh_status()


func _on_string_changed(_value: String) -> void:
	_refresh_status()


func _refresh_status() -> void:
	if _energy_meter != null:
		_energy_meter.set_energy(GameManager.player_energy)
	if _status_label == null:
		return
	_status_label.text = tr("HUD_STATUS") % [
		GameManager.player_energy,
		GameManager.MAX_ENERGY,
		GameManager.registered_clues.size(),
		GameManager.unlocked_traits.size(),
		GameManager.unlocked_tactics.size(),
		GameManager.attorney_resistance,
		GameManager.flags.size(),
		GameManager.admissibility_status,
	]


func _on_clue_registered(clue_id: String, remaining_energy: int) -> void:
	if not interrogation_mode:
		return
	_log(tr("META_REGISTERED") % [clue_id, remaining_energy])
	_refresh_status()


func _on_energy_depleted() -> void:
	if not interrogation_mode:
		return
	_log(tr("NO_ENERGY"))


func _on_milestone_reached(milestone_index: int) -> void:
	if not interrogation_mode:
		return
	_log(tr("MILESTONE_TAKEN") % milestone_index)
	_golden_pulse()
	GameManager.play_cue(1046.5, 0.24, -4.0)
	_refresh_status()


func _on_locale_changed(_locale: String) -> void:
	if _manager != null and _mode not in ["ended", "error", "beat"]:
		_manager.reload_for_locale(_active_dialogue_path)
	elif _current != null and _mode == "line":
		_format_header(_current.speaker, _current.internal_thought)
	if _back_button != null:
		_back_button.text = tr("COMMON_BACK")
	_refresh_status()


func _golden_pulse() -> void:
	if _flash == null:
		return
	_flash.color = UIPalette.MILESTONE_FLASH
	var tween := create_tween()
	tween.tween_property(_flash, "color:a", 0.0, 0.6)


func _log(text: String) -> void:
	if text == "" or _log_label == null:
		return
	_log_label.text = text
	if _log_tween != null and _log_tween.is_valid():
		_log_tween.kill()
	_log_label.modulate.a = 1.0
	_log_tween = create_tween()
	_log_tween.tween_interval(2.2)
	_log_tween.tween_property(_log_label, "modulate:a", 0.0, 0.8)


func _build_ui() -> void:
	var frame := ThemeManager.add_frame(self)
	frame.add_child(_stage)
	if interrogation_mode:
		var background := ColorRect.new()
		background.color = UIPalette.INTERROGATION_BG
		background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(background)
		move_child(background, 0)

		var status_panel := PanelContainer.new()
		status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_set_rect(status_panel, 0, 0, 1, 0, 0, 0, 0, 54)
		var status_style := StyleBoxFlat.new()
		status_style.bg_color = UIPalette.STATUS_BG
		status_style.content_margin_left = 24
		status_style.content_margin_right = 24
		status_style.content_margin_top = 8
		status_style.content_margin_bottom = 8
		status_panel.add_theme_stylebox_override("panel", status_style)
		status_panel.visible = false
		frame.add_child(status_panel)

		_status_label = Label.new()
		_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_status_label.theme_type_variation = UITheme.STATUS
		status_panel.add_child(_status_label)

		_chapter_label = Label.new()
		_chapter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_chapter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_chapter_label.theme_type_variation = UITheme.CHAPTER
		_chapter_label.modulate = UIPalette.CHAPTER
		_chapter_label.visible = false
		_set_rect(_chapter_label, 0.5, 0, 1, 0, 0, 64, -24, 92)
		frame.add_child(_chapter_label)

		_back_button = Button.new()
		_back_button.text = tr("COMMON_BACK")
		_back_button.theme_type_variation = UITheme.BUTTON
		_back_button.focus_mode = Control.FOCUS_NONE
		_back_button.visible = false
		_set_rect(_back_button, 0, 0, 0, 0, 24, 64, 140, 100)
		_back_button.pressed.connect(_on_back_pressed)
		frame.add_child(_back_button)

		_log_label = Label.new()
		_log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_log_label.theme_type_variation = UITheme.LOG
		_log_label.modulate = UIPalette.LOG_FADED
		_log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_set_rect(_log_label, 0, 0, 1, 0, 0, 112, 0, 142)
		frame.add_child(_log_label)

	_set_rect(_portrait_panel, 0, 1, 0, 1, 80, -300 - UITheme.PORTRAIT_SIZE.y, 80 + UITheme.PORTRAIT_SIZE.x, -300)
	frame.add_child(_portrait_panel)

	var dialogue_panel := PanelContainer.new()
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_set_rect(dialogue_panel, 0, 1, 1, 1, UITheme.DIALOGUE_SIDE, -270, -UITheme.DIALOGUE_SIDE, -30)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = UIPalette.DIALOGUE_BG
	panel_style.border_color = UIPalette.DIALOGUE_EDGE
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(6)
	panel_style.set_content_margin_all(UITheme.DIALOGUE_PADDING)
	dialogue_panel.add_theme_stylebox_override("panel", panel_style)
	frame.add_child(dialogue_panel)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_theme_constant_override("separation", 8)
	dialogue_panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(header)
	_nameplate = Label.new()
	_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nameplate.theme_type_variation = UITheme.NAME
	_nameplate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nameplate.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(_nameplate)
	_indicator = Label.new()
	_indicator.theme_type_variation = UITheme.SMALL
	_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_indicator)

	_text_label = RichTextLabel.new()
	_text_label.bbcode_enabled = true
	_text_label.scroll_active = false
	_text_label.meta_underlined = false
	_text_label.clip_contents = false
	_text_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_text_label.custom_minimum_size = Vector2(0, UITheme.DIALOGUE_MIN_HEIGHT)
	_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_label.theme_type_variation = UITheme.BODY
	_text_label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_text_label.meta_hover_started.connect(_on_meta_hover_started)
	_text_label.meta_hover_ended.connect(_on_meta_hover_ended)
	_text_label.resized.connect(_on_text_label_resized)
	_clue_underlay = ClueUnderlay.new()
	_clue_underlay.show_behind_parent = true
	_text_label.add_child(_clue_underlay)
	vbox.add_child(_text_label)

	_choice_container = VBoxContainer.new()
	_choice_container.mouse_filter = Control.MOUSE_FILTER_PASS
	_choice_container.add_theme_constant_override("separation", 6)
	vbox.add_child(_choice_container)

	_hint = Label.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.modulate = UIPalette.DIALOGUE_HINT
	_hint.theme_type_variation = UITheme.HINT
	vbox.add_child(_hint)

	_tactic_panel = PanelContainer.new()
	_tactic_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_tactic_panel.visible = false
	_set_rect(_tactic_panel, 1, 0, 1, 0, -360, 120, -40, 120)
	var tactic_style := StyleBoxFlat.new()
	tactic_style.bg_color = UIPalette.TACTIC_BG
	tactic_style.border_color = UIPalette.TACTIC_EDGE
	tactic_style.set_border_width_all(2)
	tactic_style.set_corner_radius_all(6)
	tactic_style.set_content_margin_all(14)
	_tactic_panel.add_theme_stylebox_override("panel", tactic_style)
	frame.add_child(_tactic_panel)

	var tactic_vbox := VBoxContainer.new()
	tactic_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	tactic_vbox.add_theme_constant_override("separation", 8)
	_tactic_panel.add_child(tactic_vbox)

	_tactic_title = Label.new()
	_tactic_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tactic_title.theme_type_variation = UITheme.TACTIC_TITLE
	_tactic_title.modulate = UIPalette.TACTIC_TEXT
	tactic_vbox.add_child(_tactic_title)

	_tactic_container = VBoxContainer.new()
	_tactic_container.mouse_filter = Control.MOUSE_FILTER_PASS
	_tactic_container.add_theme_constant_override("separation", 6)
	tactic_vbox.add_child(_tactic_container)

	if interrogation_mode:
		_flash = ColorRect.new()
		_flash.color = UIPalette.with_alpha(UIPalette.MILESTONE_FLASH, 0.0)
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_flash)


func _set_rect(control: Control, left: float, top: float, right: float, bottom: float, offset_left: float, offset_top: float, offset_right: float, offset_bottom: float) -> void:
	control.anchor_left = left
	control.anchor_top = top
	control.anchor_right = right
	control.anchor_bottom = bottom
	control.offset_left = offset_left
	control.offset_top = offset_top
	control.offset_right = offset_right
	control.offset_bottom = offset_bottom
