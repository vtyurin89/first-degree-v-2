extends Node

signal state_changed(new_state: int)
signal time_of_day_changed(period: TimeOfDay)
signal energy_changed(value: int)
signal trait_unlocked(trait_name: String)
signal tactic_unlocked(tactic_id: String)
signal clue_registered(clue_id: String)
signal milestone_completed(phase_index: int, milestone_name: String)
signal admissibility_changed(status: String)
signal pinned_slots_changed(remaining: int)
signal coping_style_changed(style: String)
signal trust_changed(value: int)
signal resistance_changed(value: int)
signal flags_changed(flag: String)
signal cigarettes_changed(value: int)

enum TimeOfDay { MORNING, DAY, EVENING, NIGHT }
enum GameState { MAIN_MENU, EXPLORATION_3D, DIALOGUE_VN, INTERROGATION, INVENTORY, PAUSED, COMPUTER, TRAVEL }

const MAX_ENERGY := 10
const DEFAULT_ENERGY := 4
const DEFAULT_SLOTS := 6
const MAX_CIGARETTES := 20
const DEFAULT_CIGARETTES := 3
const COFFEE_USES_PER_CHAPTER := 1

const SCENE_PROLOGUE := "res://scenes/Prologue.tscn"
const SCENE_OFFICE := "res://scenes/Office3D.tscn"
const SCENE_STATION := "res://scenes/world/PoliceStationFloor.tscn"
const SCENE_BLOCK := "res://scenes/world/ResidentialBlock.tscn"
const SCENE_APARTMENT := "res://scenes/world/AnnaApartment.tscn"
const LOCATIONS := {"station": SCENE_STATION, "anna_block": SCENE_BLOCK, "apartment": SCENE_APARTMENT}
const EXITS := {
	"block:anna_apartment": ["apartment", "entry"],
	"apartment:exit": ["anna_block", "apartment"],
	"door:entrance": ["anna_block", "bus_stop"],
	"dev:station": ["station", "reception"],
}
var arrival := ""
var world_state: Dictionary = {}
const SCENE_INTERROGATION := "res://scenes/Interrogation.tscn"
const SCENE_EPILOGUE := "res://scenes/Epilogue.tscn"
const SCENE_MAIN_MENU := "res://scenes/MainMenu.tscn"

var current_state: int = GameState.EXPLORATION_3D
var time_of_day: TimeOfDay = TimeOfDay.DAY:
	set(value):
		if value == time_of_day or not TimeOfDay.values().has(value):
			return
		time_of_day = value
		time_of_day_changed.emit(value)
var player_energy: int = DEFAULT_ENERGY
var coping_style: String = ""
var weller_trust: int = 50
var alex_monologue_index: int = 0
var cigarettes: int = DEFAULT_CIGARETTES
var cigarettes_smoked_today: int = 0
var coffee_uses_this_chapter: int = 0
var has_case_file := false

var admissibility_status: String = "CLEAN"
var attorney_resistance: int = 0
var pinned_slots_remaining: int = DEFAULT_SLOTS

var unlocked_traits: Array[String] = []
var unlocked_tactics: Array[String] = []
var registered_clues: Array[String] = []
var completed_milestones: Array[int] = []
var clicked_urls: Dictionary = {}
var locked_meta_lines: Dictionary = {}
var flags: Dictionary = {}

var _fade: ColorRect
var _cassette: Control
var _transitioning := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_actions()
	_create_fade()


func reset_run() -> void:
	time_of_day = TimeOfDay.DAY
	set_state(GameState.EXPLORATION_3D)
	player_energy = DEFAULT_ENERGY
	coping_style = ""
	weller_trust = 50
	alex_monologue_index = 0
	cigarettes = DEFAULT_CIGARETTES
	cigarettes_smoked_today = 0
	coffee_uses_this_chapter = 0
	has_case_file = false
	admissibility_status = "CLEAN"
	attorney_resistance = 0
	pinned_slots_remaining = DEFAULT_SLOTS
	unlocked_traits.clear()
	unlocked_tactics.clear()
	registered_clues.clear()
	completed_milestones.clear()
	clicked_urls.clear()
	locked_meta_lines.clear()
	flags.clear()
	world_state.clear()
	arrival = ""
	SuspectProfileManager.reset_all()
	NotebookManager.reset_all()
	DiscoveryEventManager.reset_all()
	DialogueStateManager.reset_all()
	ObjectiveManager.reset_to_defaults()
	cigarettes_changed.emit(cigarettes)


func capture_state() -> Dictionary:
	return {
		"time_of_day": time_of_day,
		"current_state": current_state,
		"player_energy": player_energy,
		"coping_style": coping_style,
		"weller_trust": weller_trust,
		"alex_monologue_index": alex_monologue_index,
		"cigarettes": cigarettes,
		"cigarettes_smoked_today": cigarettes_smoked_today,
		"coffee_uses_this_chapter": coffee_uses_this_chapter,
		"has_case_file": has_case_file,
		"admissibility_status": admissibility_status,
		"attorney_resistance": attorney_resistance,
		"pinned_slots_remaining": pinned_slots_remaining,
		"unlocked_traits": unlocked_traits.duplicate(),
		"unlocked_tactics": unlocked_tactics.duplicate(),
		"registered_clues": registered_clues.duplicate(),
		"completed_milestones": completed_milestones.duplicate(),
		"clicked_urls": clicked_urls.duplicate(true),
		"locked_meta_lines": locked_meta_lines.duplicate(true),
		"flags": flags.duplicate(true),
		"world_state": world_state.duplicate(true),
		"suspect_profiles": SuspectProfileManager.snapshot(),
		"notebook_entries": NotebookManager.snapshot(),
		"triggered_discoveries": DiscoveryEventManager.snapshot(),
	}


func restore_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	time_of_day = int(data.get("time_of_day", TimeOfDay.DAY)) as TimeOfDay
	player_energy = clampi(int(data.get("player_energy", DEFAULT_ENERGY)), 0, MAX_ENERGY)
	coping_style = String(data.get("coping_style", ""))
	weller_trust = clampi(int(data.get("weller_trust", 50)), 0, 100)
	alex_monologue_index = int(data.get("alex_monologue_index", 0))
	cigarettes = clampi(int(data.get("cigarettes", DEFAULT_CIGARETTES)), 0, MAX_CIGARETTES)
	cigarettes_smoked_today = maxi(int(data.get("cigarettes_smoked_today", 0)), 0)
	coffee_uses_this_chapter = maxi(int(data.get("coffee_uses_this_chapter", 0)), 0)
	has_case_file = bool(data.get("has_case_file", false))
	admissibility_status = String(data.get("admissibility_status", "CLEAN"))
	attorney_resistance = clampi(int(data.get("attorney_resistance", 0)), 0, 100)
	pinned_slots_remaining = int(data.get("pinned_slots_remaining", DEFAULT_SLOTS))
	_fill_string_array(unlocked_traits, data.get("unlocked_traits", []))
	_fill_string_array(unlocked_tactics, data.get("unlocked_tactics", []))
	_fill_string_array(registered_clues, data.get("registered_clues", []))
	completed_milestones.clear()
	var milestones = data.get("completed_milestones", [])
	if milestones is Array:
		for value in milestones:
			completed_milestones.append(int(value))
	var clicked = data.get("clicked_urls", {})
	if clicked is Dictionary:
		clicked_urls = clicked.duplicate(true)
	else:
		clicked_urls = {}
	var locked_lines = data.get("locked_meta_lines", {})
	if locked_lines is Dictionary:
		locked_meta_lines = locked_lines.duplicate(true)
	else:
		locked_meta_lines = {}
	var flags_data = data.get("flags", {})
	world_state = data.get("world_state", {}).duplicate(true)
	arrival = ""
	if flags_data is Dictionary:
		flags = flags_data.duplicate(true)
	else:
		flags = {}
	var profiles = data.get("suspect_profiles", {})
	if profiles is Dictionary:
		SuspectProfileManager.restore(profiles)
	else:
		SuspectProfileManager.restore({})
	for flag in flags.keys():
		SuspectProfileManager.register_flag(String(flag))
	var entries = data.get("notebook_entries", [])
	NotebookManager.restore(entries if entries is Array else [])
	var triggered = data.get("triggered_discoveries", {})
	DiscoveryEventManager.restore(triggered if triggered is Dictionary else {})
	var restored_state := int(data.get("current_state", GameState.EXPLORATION_3D))
	if restored_state in [GameState.PAUSED, GameState.MAIN_MENU, GameState.INVENTORY, GameState.COMPUTER, GameState.TRAVEL]:
		restored_state = GameState.EXPLORATION_3D
	set_state(restored_state)
	energy_changed.emit(player_energy)
	trust_changed.emit(weller_trust)
	resistance_changed.emit(attorney_resistance)
	admissibility_changed.emit(admissibility_status)
	cigarettes_changed.emit(cigarettes)


func _fill_string_array(target: Array[String], values) -> void:
	target.clear()
	if values is Array:
		for value in values:
			target.append(String(value))


func set_state(new_state: int) -> void:
	if current_state == new_state:
		return
	current_state = new_state
	state_changed.emit(current_state)


func is_gameplay_state() -> bool:
	return current_state == GameState.EXPLORATION_3D or current_state == GameState.DIALOGUE_VN or current_state == GameState.INTERROGATION


func start_new_game() -> void:
	get_tree().paused = false
	reset_run()
	set_state(GameState.EXPLORATION_3D)
	if GameSettings.skip_prologue:
		change_scene(SCENE_STATION, 1.0)
	else:
		change_scene(SCENE_PROLOGUE, 1.0)


func open_main_menu() -> void:
	get_tree().paused = false
	set_state(GameState.MAIN_MENU)
	change_scene(SCENE_MAIN_MENU, 1.0)


func finish_weller_briefing(session: InkStorySession) -> void:
	add_flag("weller_briefing_done")
	if has_case_file and session.get_current_node().get("outcome", "") == "start_interrogation":
		change_scene(SCENE_INTERROGATION, 1.0)


func start_interrogation_one() -> void:
	get_tree().paused = false
	reset_run()
	has_case_file = true
	ObjectiveManager.complete_objective("take_case")
	add_flag("weller_briefing_done")
	set_state(GameState.INTERROGATION)
	change_scene(SCENE_INTERROGATION, 0.5)


func add_energy(amount: int) -> int:
	player_energy = clampi(player_energy + amount, 0, MAX_ENERGY)
	energy_changed.emit(player_energy)
	return player_energy


func consume_energy(amount: int = 1) -> bool:
	if player_energy < amount:
		return false
	player_energy -= amount
	energy_changed.emit(player_energy)
	return true


func set_energy(value: int) -> void:
	player_energy = clampi(value, 0, MAX_ENERGY)
	energy_changed.emit(player_energy)


func smoke_cigarette() -> bool:
	if cigarettes <= 0:
		return false
	cigarettes -= 1
	cigarettes_smoked_today += 1
	cigarettes_changed.emit(cigarettes)
	return true


const LOCKER_BRANDY_CONSUMED := "anna_locker_brandy_consumed"
const ALCOHOL_BREATH := "anna_alcohol_breath"
const GUM_TAKEN := "menthol_gum_taken"
const GUM_IN_INVENTORY := "menthol_gum_in_inventory"


func drink_locker_brandy() -> bool:
	if has_flag(LOCKER_BRANDY_CONSUMED):
		return false
	add_flag(LOCKER_BRANDY_CONSUMED)
	add_flag(ALCOHOL_BREATH)
	add_energy(1)
	return true


func take_menthol_gum() -> bool:
	# Older saves have only the taken flag because pickup used to consume it.
	if has_flag(GUM_TAKEN):
		return false
	add_flag(GUM_TAKEN)
	add_flag(GUM_IN_INVENTORY)
	return true


func chew_menthol_gum() -> bool:
	if not flags.erase(GUM_IN_INVENTORY):
		return false
	flags_changed.emit(GUM_IN_INVENTORY)
	if flags.erase(ALCOHOL_BREATH):
		flags_changed.emit(ALCOHOL_BREATH)
	add_energy(1)
	return true


func can_drink_coffee() -> bool:
	return coffee_uses_this_chapter < COFFEE_USES_PER_CHAPTER


func drink_coffee() -> bool:
	if not can_drink_coffee():
		return false
	coffee_uses_this_chapter += 1
	add_energy(1)
	return true


func reset_coffee_limit() -> void:
	coffee_uses_this_chapter = 0


func modify_energy(delta: int) -> int:
	player_energy = clampi(player_energy + delta, 0, MAX_ENERGY)
	energy_changed.emit(player_energy)
	return player_energy


func modify_attorney_risk(delta: int) -> void:
	adjust_resistance(delta)


func register_clicked_meta(meta_id: String) -> bool:
	if meta_id == "" or clicked_urls.has(meta_id):
		return false
	clicked_urls[meta_id] = true
	return true


func lock_meta_line(line_id: String) -> void:
	if line_id == "":
		return
	locked_meta_lines[line_id] = true


func is_meta_line_locked(line_id: String) -> bool:
	return line_id != "" and locked_meta_lines.has(line_id)


func add_flag(flag: String) -> void:
	if flag == "" or flags.has(flag):
		return
	flags[flag] = true
	flags_changed.emit(flag)


func has_flag(flag: String) -> bool:
	return flags.has(flag)


func set_coping_style(style: String) -> void:
	coping_style = style
	coping_style_changed.emit(coping_style)


func adjust_trust(delta: int) -> void:
	weller_trust = clampi(weller_trust + delta, 0, 100)
	trust_changed.emit(weller_trust)


func adjust_resistance(delta: int) -> void:
	attorney_resistance = clampi(attorney_resistance + delta, 0, 100)
	resistance_changed.emit(attorney_resistance)


func unlock_trait(trait_name: String) -> void:
	if trait_name == "" or unlocked_traits.has(trait_name):
		return
	unlocked_traits.append(trait_name)
	trait_unlocked.emit(trait_name)


func unlock_tactic(tactic_id: String) -> void:
	if tactic_id == "" or unlocked_tactics.has(tactic_id):
		return
	unlocked_tactics.append(tactic_id)
	tactic_unlocked.emit(tactic_id)


func register_clue(clue_id: String) -> void:
	if clue_id == "" or registered_clues.has(clue_id):
		return
	registered_clues.append(clue_id)
	clue_registered.emit(clue_id)


func set_admissibility(status: String) -> void:
	admissibility_status = status
	admissibility_changed.emit(status)


func mark_milestone(phase_index: int, milestone_name: String) -> void:
	if not completed_milestones.has(phase_index):
		completed_milestones.append(phase_index)
	milestone_completed.emit(phase_index, milestone_name)


func reset_phase_slots() -> void:
	pinned_slots_remaining = DEFAULT_SLOTS
	pinned_slots_changed.emit(pinned_slots_remaining)


func consume_pinned_slot() -> bool:
	if pinned_slots_remaining <= 0:
		return false
	pinned_slots_remaining -= 1
	pinned_slots_changed.emit(pinned_slots_remaining)
	return true


func apply_choice(choice) -> void:
	if choice.set_coping_style != "":
		set_coping_style(choice.set_coping_style)
	if choice.weller_trust_delta != 0:
		adjust_trust(choice.weller_trust_delta)
	if choice.unlock_trait != "":
		unlock_trait(choice.unlock_trait)


func travel(exit_id: String) -> void:
	if _transitioning or get_tree().paused or current_state != GameState.EXPLORATION_3D or not EXITS.has(exit_id):
		return
	var route: Array = EXITS[exit_id]
	arrival = route[1]
	set_state(GameState.TRAVEL)
	# Hold both controllers through the fade, including any held movement key.
	get_tree().paused = true
	await change_scene(LOCATIONS[route[0]], .45)
	get_tree().paused = false
	arrival = ""
	set_state(GameState.EXPLORATION_3D)


func change_scene(path: String, fade_time: float = 0.6, before_reveal := Callable()) -> bool:
	if _transitioning:
		return false
	_transitioning = true
	var tree := get_tree()
	var requested := ResourceLoader.load_threaded_request(path, "PackedScene") == OK
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	# The station builds its rooms and street even when the resource is cached.
	_cassette.visible = path == SCENE_STATION
	await create_tween().tween_property(_fade, "modulate:a", 1.0, fade_time).finished

	var scene: PackedScene
	if requested:
		var show_at := Time.get_ticks_msec() + 500
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if Time.get_ticks_msec() >= show_at:
				_cassette.show()
			await tree.process_frame
		scene = ResourceLoader.load_threaded_get(path) as PackedScene
	var was_paused := tree.paused
	if path == SCENE_STATION:
		tree.paused = true
	var success := scene != null and tree.change_scene_to_packed(scene) == OK
	if success:
		await tree.scene_changed
		if tree.current_scene.has_method("wait_for_location_ready"):
			await tree.current_scene.wait_for_location_ready()
		await tree.process_frame
		if before_reveal.is_valid():
			before_reveal.call()
	else:
		push_error("Cannot load scene " + path)
	if path == SCENE_STATION:
		tree.paused = was_paused
	await create_tween().tween_property(_fade, "modulate:a", 0.0, fade_time).finished
	_cassette.hide()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transitioning = false
	return success


func loading_step() -> void:
	if _transitioning and _cassette.visible:
		await get_tree().process_frame


func play_cue(freq: float = 880.0, duration: float = 0.22, volume_db: float = -6.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = make_tone(freq, duration)
	player.volume_db = volume_db
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func make_tone(freq: float, duration: float, sample_rate: int = 44100) -> AudioStreamWAV:
	var count := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(sample_rate)
		var envelope := exp(-t * 9.0)
		var sample := sin(TAU * freq * t) * envelope
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav


func play_paper_sound() -> void:
	var player := AudioStreamPlayer.new()
	player.stream = make_paper_sound()
	player.volume_db = -7.0
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func make_paper_sound(sample_rate: int = 22050) -> AudioStreamWAV:
	var duration := 0.3
	var count := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	for i in count:
		var t := float(i) / float(sample_rate)
		var envelope := exp(-t * 16.0)
		var rustle := rng.randf_range(-1.0, 1.0)
		var flap := sin(TAU * 95.0 * t) * exp(-t * 12.0)
		var sample := (rustle * 0.55 + flap * 0.45) * envelope
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav


func _register_actions() -> void:
	_add_action("move_forward", [KEY_W, KEY_UP])
	_add_action("move_back", [KEY_S, KEY_DOWN])
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("sprint", [KEY_SHIFT])
	_add_action("interact", [KEY_E])
	_add_action("advance", [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER])
	_add_action("inventory", [KEY_TAB])
	_add_action("read", [KEY_F])


func _add_action(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for keycode in keys:
		var event := InputEventKey.new()
		event.physical_keycode = keycode
		InputMap.action_add_event(action, event)


func _create_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color("0d0f10")
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cassette = preload("res://scenes/CassetteLoadingIcon.tscn").instantiate()
	_cassette.hide()
	_fade.add_child(_cassette)
