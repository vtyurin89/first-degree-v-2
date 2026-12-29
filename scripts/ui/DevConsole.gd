extends CanvasLayer

const ALIASES := {"goto":"location goto", "give":"item give", "tp":"player teleport", "fps":"debug fps"}
var preview := PortraitAnimationPlayer.new()
var backdrop := ColorRect.new()
var console_panel := PanelContainer.new()

const COMMANDS := [
	"anim list", "anim play <animation>", "anim loop <animation>", "anim speed <number>",
	"anim frame <int>", "anim pause", "anim resume", "anim stop",
	"help [command] [action]", "history", "clear", "close",
	"time get", "time set <period>", "energy get", "energy set <int>", "energy add <int>",
	"item list", "item give <item> [count]", "item remove <item> [count]",
	"location list", "location get", "location goto <location>", "location reload",
	"flag list", "flag get <flag>", "flag set <flag> <bool>", "flag reset <flag>",
	"objective list", "objective start <objective>", "objective complete <objective>", "objective reset <objective>",
	"player position", "player teleport <number> <number> <number>", "camera fov <number>",
	"debug state", "debug memory", "debug objects", "debug fps [bool]"
]
var field := LineEdit.new()
var output := RichTextLabel.new()
var hint := Label.new()
var history: Array[String] = []
var index := 0
var mouse_mode: Input.MouseMode
var completions: Array[String] = []
var completion_index := 0


func _ready() -> void:
	name = "DevConsole"
	layer = 115
	process_mode = PROCESS_MODE_ALWAYS
	hide()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	backdrop.color = Color(0, 0, 0, .85)
	root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fit := AspectRatioContainer.new()
	fit.ratio = 5.0 / 6.0
	backdrop.add_child(fit)
	fit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fit.offset_top = 24
	fit.offset_bottom = -24
	fit.add_child(preview)
	backdrop.hide()
	var panel := console_panel
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.anchor_bottom = .48
	panel.add_theme_stylebox_override("panel", UIPalette.make_style(Color("0c1015f2"), UIPalette.GREY_LINE, 1, 0, 12))
	var box := VBoxContainer.new()
	panel.add_child(box)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "monospace"])
	output.add_theme_font_override("normal_font", font)
	output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	output.scroll_following = true
	output.selection_enabled = true
	box.add_child(output)
	for control in [hint, field]:
		control.add_theme_font_override("font", font)
		box.add_child(control)
	hint.clip_text = true
	hint.add_theme_color_override("font_color", Color("a8c7bf"))
	field.placeholder_text = "Enter command"
	field.text_submitted.connect(_submit)
	field.text_changed.connect(_suggest)
	GameSettings.dev_tools_changed.connect(func(enabled: bool):
		if not enabled: _close()
	)
	_print("FIRST DEGREE / DEV    Changes affect the current game and may be saved.")


func _input(event: InputEvent) -> void:
	if not GameSettings.dev_tools_enabled or not event is InputEventKey or not event.pressed:
		return
	if event.physical_keycode == KEY_QUOTELEFT or event.keycode == KEY_QUOTELEFT:
		if not event.echo:
			if visible and backdrop.visible:
				console_panel.visible = not console_panel.visible
				if console_panel.visible: field.grab_focus()
				else: field.release_focus()
			elif visible:
				_close()
			elif MenuController.can_open_dev_overlay() and not get_viewport().gui_get_focus_owner() is LineEdit:
				mouse_mode = Input.mouse_mode
				get_tree().paused = true
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				show()
				field.grab_focus()
				_fill("")
				index = history.size()
	elif not visible:
		return
	elif event.keycode == KEY_ESCAPE:
		_close()
	elif not console_panel.visible:
		if event.keycode == KEY_SPACE and not event.echo and preview.clip:
			preview.play(preview.clip, preview.looping)
	elif event.keycode in [KEY_UP, KEY_DOWN]:
		index = clampi(index + (1 if event.keycode == KEY_DOWN else -1), 0, history.size())
		_fill(history[index] if index < history.size() else "")
	elif event.keycode == KEY_TAB:
		if completions.is_empty():
			completions = _choices(field.text)
			completion_index = 0
		if not completions.is_empty():
			var options := completions
			_fill(options[completion_index] + " ")
			if options.size() > 1:
				completions = options
				completion_index = (completion_index + 1) % options.size()
	else:
		return
	get_viewport().set_input_as_handled()


func _close() -> void:
	if visible:
		field.release_focus()
		preview.stop()
		backdrop.hide()
		console_panel.show()
		hide()
		Input.mouse_mode = mouse_mode
		get_tree().paused = false


func _fill(value: String) -> void:
	field.text = value
	field.caret_column = value.length()
	_suggest(value)


func _values(kind: String) -> Array:
	match kind:
		"animation": return CharacterDatabase.portrait_animation_ids()
		"period": return ["morning", "day", "evening", "night"]
		"location": return GameManager.LOCATIONS.keys()
		"item": return ["cigarettes"]
		"flag": return GameManager.flags.keys()
		"objective": return ObjectiveManager.DEFINITIONS.keys()
		"bool": return ["true", "false"]
	return []


func _choices(value: String) -> Array[String]:
	var prefix := value.to_lower()
	var results: Array[String] = []
	var parts := prefix.split(" ")
	var head := prefix.left(prefix.length() - parts[-1].length())
	var canonical: String = ALIASES.get(parts[0], parts[0]) if parts.size() > 1 else parts[0]
	parts[0] = canonical
	var tokens := " ".join(parts).split(" ")
	for spec in COMMANDS + ALIASES.keys():
		var words: PackedStringArray = spec.split(" ")
		if tokens.size() > words.size(): continue
		var valid := true
		for i in range(tokens.size()-1):
			if words[i] != tokens[i] and not words[i].begins_with("<"):
				valid = false
		if not valid: continue
		var word := words[tokens.size()-1]
		var options := _values(word.substr(1,word.length()-2)) if word[0] in ["<","["] else [word]
		for option in options:
			if option.begins_with(tokens[-1]) and not results.has(head + option):
				results.append(head + option)
	return results


func _suggest(value: String) -> void:
	completions = []
	var choices := _choices(value)
	hint.text = "Tab complete   Up/Down history   Esc close   help" if value.is_empty() else "   ".join(choices.slice(0,6))


func _print(message: String) -> void:
	output.add_text(message + "\n")
	while output.get_paragraph_count() > 200:
		output.remove_paragraph(0)


func _submit(line: String) -> void:
	if not visible or not GameSettings.dev_tools_enabled: return
	line = line.strip_edges()
	if line.is_empty(): return
	history.append(line)
	if history.size() > 100: history.pop_front()
	index = history.size()
	_print("> " + line)
	_fill("")
	var result := _execute(line.to_lower())
	if not result.is_empty(): _print(result)


func _execute(line: String) -> String:
	var args := PackedStringArray()
	var quoted := false
	var token := ""
	for ch in line:
		if ch == '"':
			quoted = not quoted
		elif ch in [" ", "\t"] and not quoted:
			if token != "": args.append(token)
			token = ""
		else:
			token += ch
	if quoted: return "ERROR  Unclosed quote."
	if token != "": args.append(token)
	if args.is_empty(): return "ERROR  Missing command."
	if ALIASES.has(args[0]):
		args = ALIASES[args[0]].split(" ") + args.slice(1)
	if args.size() == 1 and args[0] not in COMMANDS and args[0] != "help":
		args.insert(0, "help")
	if args[0] == "help":
		var prefix := " ".join(args.slice(1))
		var lines := COMMANDS.filter(func(s): return s.begins_with(prefix))
		if lines.is_empty(): return "ERROR  Unknown command."
		return "\n".join(lines) + "\nAliases: goto, give, tp, fps"
	var cmd := args[0]
	if args.size() > 1: cmd += " " + args[1]
	for spec in COMMANDS:
		if spec != cmd and not spec.begins_with(cmd + " "): continue
		var words: PackedStringArray = spec.split(" ")
		var usage: String = "Usage: " + spec
		if args.size() > words.size(): return usage
		for i in range(cmd.count(" ")+1, words.size()):
			var kind := words[i].substr(1, words[i].length()-2)
			if i >= args.size():
				if words[i].begins_with("["): break
				return usage
			var value := args[i]
			match kind:
				"int", "count":
					if not value.is_valid_int() or value.length() > 9: return usage
				"number":
					if not value.is_valid_float() or not is_finite(float(value)) or absf(float(value)) > 100000: return usage
				"flag":
					if not value.is_valid_ascii_identifier(): return usage
				_:
					if not _values(kind).has(value): return usage + "  " + ", ".join(_values(kind))
		return _run(cmd, args.slice(2))
	return "ERROR  Unknown command. Try help."


func _run(cmd: String, args: PackedStringArray) -> String:
	var gm := GameManager
	var value := args[0] if args.size() else ""
	if cmd.begins_with("anim "): return _animation(cmd, value)
	match cmd:
		"clear": output.clear(); return ""
		"close": _close(); return ""
		"history": return "\n".join(history)
		"time get", "time set":
			if value != "": gm.time_of_day = gm.TimeOfDay[value.to_upper()]
			return gm.TimeOfDay.keys()[gm.time_of_day].to_lower()
		"energy get", "energy set", "energy add":
			if cmd == "energy set":
				if int(value) < 0 or int(value) > gm.MAX_ENERGY: return "ERROR  Energy range: 0..%d" % gm.MAX_ENERGY
				gm.set_energy(int(value))
			elif cmd == "energy add": gm.add_energy(int(value))
			return "Energy %d/%d" % [gm.player_energy, gm.MAX_ENERGY]
		"item list", "item give", "item remove":
			if cmd != "item list":
				var count := int(args[1]) if args.size() > 1 else 1
				var total := gm.cigarettes + (count if cmd == "item give" else -count)
				if count < 1 or total < 0 or total > gm.MAX_CIGARETTES: return "ERROR  Invalid quantity."
				gm.cigarettes = total
				gm.cigarettes_changed.emit(total)
			return "cigarettes %d/%d" % [gm.cigarettes, gm.MAX_CIGARETTES]
		"flag list": return str(gm.flags.keys())
		"flag get", "flag set", "flag reset":
			if cmd == "flag set" and args[1] == "true": gm.add_flag(value)
			elif cmd != "flag get" and gm.flags.erase(value): gm.flags_changed.emit(value)
			return value + " = " + str(gm.has_flag(value))
		"objective list":
			var rows := PackedStringArray()
			for id in ObjectiveManager.DEFINITIONS:
				rows.append(id + " " + ObjectiveManager.Status.keys()[ObjectiveManager.get_status(id)])
			return "\n".join(rows)
		"objective start", "objective complete", "objective reset":
			var om := ObjectiveManager
			if cmd == "objective start": om.activate_objective(value)
			elif cmd == "objective complete": om.complete_objective(value)
			else: om.set_status(value, om.DEFINITIONS[value].get("initial", om.Status.HIDDEN))
			return value + " " + om.Status.keys()[om.get_status(value)]
		"debug state": return gm.GameState.keys()[gm.current_state]
		"debug memory": return "Godot static %.1f MiB / video %.1f MiB" % [OS.get_static_memory_usage()/1048576., Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.]
		"debug objects": return "Nodes %d / objects %d" % [get_tree().get_node_count(), Performance.get_monitor(Performance.OBJECT_COUNT)]
		"debug fps":
			NotificationUI.fps_enabled = value == "true" if value != "" else not NotificationUI.fps_enabled
			return "FPS " + str(NotificationUI.fps_enabled)
		"location list": return ", ".join(gm.LOCATIONS.keys())
		"location get": return get_tree().current_scene.scene_file_path
	if gm.current_state != gm.GameState.EXPLORATION_3D: return "ERROR  Requires 3D exploration."
	var player := get_tree().get_first_node_in_group("player") as PlayerController3D
	match cmd:
		"location goto", "location reload":
			if cmd == "location reload": value = str(gm.LOCATIONS.find_key(get_tree().current_scene.scene_file_path))
			for id in gm.EXITS:
				if gm.EXITS[id][0] == value:
					_close()
					gm.travel(id)
					return "Loading " + value
			return "ERROR  No route."
		"player position", "player teleport", "camera fov":
			if not player: return "ERROR  No player."
			if cmd == "camera fov":
				if float(value) < 1 or float(value) > 179: return "ERROR  FOV range: 1..179"
				player.camera.fov = float(value)
				return "FOV " + value
			if cmd == "player teleport":
				player.global_position = Vector3(float(value), float(args[1]), float(args[2]))
				player.velocity = Vector3.ZERO
			return str(player.global_position)
	return "ERROR  Unknown command."


func _animation(cmd: String, value: String) -> String:
	match cmd:
		"anim list": return ", ".join(CharacterDatabase.portrait_animation_ids())
		"anim speed":
			if float(value) <= 0 or float(value) > 4: return "ERROR  Speed must be above 0 and at most 4."
			preview.speed = float(value)
			return "Speed " + value
		"anim stop":
			preview.stop()
			backdrop.hide()
			return "Stopped"
		"anim play", "anim loop":
			var subject := CharacterDatabase.get_character(value.get_slice(".", 0))
			var clip := load(subject.portrait_animations[value.get_slice(".", 1)]) as PortraitAnimation
			if not clip or clip.frames.is_empty(): return "ERROR  Missing animation."
			for cel in clip.frames:
				if not cel or not cel.texture: return "ERROR  Missing frame."
			backdrop.show()
			preview.play(clip, cmd == "anim loop")
		_:
			if not preview.clip: return "ERROR  Play an animation first."
			if cmd == "anim frame":
				if int(value) < 1 or int(value) > preview.clip.frames.size(): return "ERROR  Invalid frame."
				preview.seek(int(value) - 1)
			preview.paused = cmd != "anim resume"
			preview.set_process(true)
	field.release_focus()
	console_panel.hide()
	return "Space replay / ~ console / Esc exit"
