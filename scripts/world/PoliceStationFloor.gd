extends Node3D

const ROOM_H := 3.0
const T_INT := 0.2
const T_THICK := 0.4
const DOOR_W := 1.0
const DOOR_H := 2.2
const ANNA_DESK := Vector3(-7.78, .8, 6.95)
const WELLER_DESK := Vector3(-12.7, .8, 6.62)
const WELLER_FEET := Vector3(-10.98, .03, 6.48)
const OFFICE_START := Vector3(-9.72, .06, 7.46)

@export var use_ssao := false
@export var use_volumetric_fog := false
@export var use_glow := true

@onready var player: PlayerController3D = $Player3D

var _ui_layer: CanvasLayer
var _prompt: Label
var _toast: Label
var _energy_meter: EnergyMeter
var _toast_tween: Tween
var _prompt_tween: Tween
var _vnbox: VNBox
var _billboards := {}
var _interactor: PlayerInteractor
var _locker_hinge: Node3D
var _locker_open := false
var _locker_action: Interactable3D
var _brandy_action: Interactable3D
var _brandy_liquid: Node3D

var _mat_floor: StandardMaterial3D
var _mat_floor_alt: StandardMaterial3D
var _mat_wall: StandardMaterial3D
var _mat_wall_dark: StandardMaterial3D
var _mat_wall_lower: StandardMaterial3D
var _mat_trim: StandardMaterial3D
var _mat_ceiling: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_wood_light: StandardMaterial3D
var _mat_wood_dark: StandardMaterial3D
var _mat_dark: StandardMaterial3D
var _mat_metal: StandardMaterial3D
var _mat_metal_dark: StandardMaterial3D
var _mat_metal_light: StandardMaterial3D
var _mat_paper: StandardMaterial3D
var _mat_paper_aged: StandardMaterial3D
var _mat_paper_shade: StandardMaterial3D
var _mat_cardboard: StandardMaterial3D
var _mat_carpet: StandardMaterial3D
var _mat_carpet_dark: StandardMaterial3D
var _mat_concrete: StandardMaterial3D
var _mat_glass: StandardMaterial3D
var _mat_water_bottle: StandardMaterial3D
var _mat_cork: StandardMaterial3D
var _mat_plastic_dark: StandardMaterial3D
var _mat_plastic_beige: StandardMaterial3D
var _mat_plastic_beige_dark: StandardMaterial3D
var _mat_ceramic: StandardMaterial3D
var _mat_black: StandardMaterial3D
var _mat_red: StandardMaterial3D
var _mat_red_bright: StandardMaterial3D
var _mat_fabric_sofa: StandardMaterial3D
var _mat_fabric_cushion: StandardMaterial3D
var _mat_blind: StandardMaterial3D
var _mat_vending_body: StandardMaterial3D
var _mat_plant_pot: StandardMaterial3D
var _mat_plant_leaf: StandardMaterial3D
var _mat_plant_leaf_dry: StandardMaterial3D
var _mat_rubber_mat: StandardMaterial3D
var _mat_overcast: StandardMaterial3D
var _mat_screen_on: StandardMaterial3D
var _mat_screen_off: StandardMaterial3D
var _mat_tube_on: StandardMaterial3D
var _mat_tube_off: StandardMaterial3D
var _mat_bulb_warm: StandardMaterial3D
var _mat_exit_plate: StandardMaterial3D
var _mat_led_red: StandardMaterial3D
var _mat_led_green: StandardMaterial3D
var _mat_plate: StandardMaterial3D
var _mat_binders: Array[StandardMaterial3D] = []
var _mat_notes: Array[StandardMaterial3D] = []
var _mat_products: Array[StandardMaterial3D] = []
var _mat_one_way: ShaderMaterial


func _ready() -> void:
	GameManager.set_state(GameManager.GameState.EXPLORATION_3D)
	player.position = OFFICE_START
	player.rotation.y = atan2(OFFICE_START.x - WELLER_FEET.x, OFFICE_START.z - WELLER_FEET.z)
	_build_materials()
	_build_environment()
	_build_shell()
	_build_props()
	_build_lights()
	if use_volumetric_fog:
		_build_atmosphere()
	_build_audio_zones()
	_build_interactables()
	_build_hud()
	_build_hangover()
	LocalizationManager.locale_changed.connect(_on_locale_changed)
	SaveManager.load_completed.connect(_check_office_spawn)
	var interactor := player.get_node_or_null("Interactor")
	if interactor is PlayerInteractor:
		_interactor = interactor as PlayerInteractor
		_interactor.interaction_target_focused.connect(_on_interact_focused)
		_interactor.interaction_target_lost.connect(_on_interact_lost)


func _check_office_spawn(success: bool) -> void:
	# A pre-remodel save can place the capsule inside a new desk or chair.
	var pos := player.position
	if not success or pos.x < -11.8 or pos.x > -6.35 or pos.z < 1.6 or pos.z > 7.8:
		return
	var probe := player.global_transform
	probe.origin.y = .05
	if player.test_move(probe, Vector3.ZERO, null, .001, true):
		player.position = OFFICE_START


func _handle_interact(_player: Node, id: String, prompt_key: String) -> void:
	match id:
		"anna_locker":
			_toggle_locker()
		"locker_brandy":
			if _locker_open and GameManager.drink_locker_brandy():
				_brandy_liquid.hide()
				_update_brandy_action()
				_locker_thought("locker_brandy_after")
		"coffee":
			if not GameManager.can_drink_coffee():
				_show_toast(tr("COFFEE_LIMIT"))
			elif GameManager.player_energy >= GameManager.MAX_ENERGY:
				_show_toast(tr("COFFEE_FULL"))
			else:
				GameManager.drink_coffee()
				GameManager.play_cue(660.0, 0.14, -8.0)
				_show_toast(tr("COFFEE_DRANK"))
		"board":
			if ObjectiveManager.get_status("study_911_transcript") == ObjectiveManager.Status.HIDDEN:
				ObjectiveManager.activate_objective("study_911_transcript")
			if ObjectiveManager.is_active("study_911_transcript"):
				_show_toast(tr("OBJ_STUDY_911"))
		"office_cabinet":
			ObjectiveManager.complete_objective("study_evidence")
			ObjectiveManager.complete_objective("study_911_transcript")
			_start_dialogue(_document_sequence("email_weller"), Callable())
		"equipment":
			_start_dialogue(_document_sequence("book_interrogation"), Callable())
		"int1_table":
			ObjectiveManager.complete_objective("interrogate_box_1")
			_start_dialogue(_flavor_sequence("int1_table"), Callable())
		"int2_table":
			ObjectiveManager.complete_objective("interrogate_box_2")
			_start_dialogue(_flavor_sequence("int2_table"), Callable())
		"fire_escape":
			if GameManager.smoke_cigarette():
				_start_dialogue(_flavor_sequence("fire_escape"), Callable())
			else:
				_show_toast(tr("NO_CIGARETTES"))
		"weller":
			_start_ink_dialogue(LocalizationManager.weller_ink_path(), GameManager.finish_weller_briefing)
		_:
			var lines := _flavor_sequence(id)
			if not lines.is_empty():
				_start_dialogue(lines, Callable())
			else:
				_show_toast(tr(prompt_key))


func _on_interact_focused(prompt_text: String, _screen_position: Vector2) -> void:
	_prompt.text = "[E] " + prompt_text
	_prompt.visible = true
	if _prompt_tween != null and _prompt_tween.is_valid():
		_prompt_tween.kill()
	_prompt.modulate.a = 0.0
	_prompt_tween = create_tween()
	_prompt_tween.tween_property(_prompt, "modulate:a", 1.0, 0.12)


func _on_interact_lost() -> void:
	if _prompt_tween != null and _prompt_tween.is_valid():
		_prompt_tween.kill()
	_prompt_tween = create_tween()
	_prompt_tween.tween_property(_prompt, "modulate:a", 0.0, 0.12)
	_prompt_tween.tween_callback(func() -> void: _prompt.visible = false)


func _on_locale_changed(_locale: String) -> void:
	if _energy_meter != null:
		_energy_meter.set_energy(GameManager.player_energy)
	if _interactor != null:
		_interactor.refresh_focus()


func _build_materials() -> void:
	_mat_floor = _make_world_material(WorldPalette.FLOOR_TILE, _make_tile_texture(), 0.42, 0.82, 0.0)
	_mat_floor_alt = _make_world_material(WorldPalette.FLOOR_TILE_ALT, _make_tile_texture(), 0.42, 0.86, 0.0)
	_mat_wall = _make_world_material(WorldPalette.WALL_MAIN, _make_plaster_texture(), 0.22, 0.96, 0.0)
	_mat_wall_dark = _make_world_material(WorldPalette.WALL_DARK, _make_plaster_texture(), 0.22, 0.98, 0.0)
	_mat_wall_lower = _make_world_material(WorldPalette.GRIME_GREEN, _mat_wall.albedo_texture, 0.22, 0.87)
	_mat_trim = _make_material(WorldPalette.WALL_TRIM, null, 1.0, 0.72, 0.05)
	_mat_ceiling = _make_world_material(WorldPalette.CEILING_TILE, _make_ceiling_texture(), 0.83, 1.0, 0.0)
	_mat_wood = _make_world_material(WorldPalette.WOOD, _make_wood_texture(), 0.9, 0.74, 0.0)
	_mat_wood_light = _make_world_material(WorldPalette.WOOD_LIGHT, _make_wood_texture(), 0.9, 0.72, 0.0)
	_mat_wood_dark = _make_world_material(WorldPalette.WOOD_DARK, _make_wood_texture(), 0.9, 0.8, 0.0)
	_mat_dark = _make_material(WorldPalette.COAL, null, 1.0, 0.55, 0.1)
	_mat_metal = _make_material(WorldPalette.METAL, null, 1.0, 0.44, 0.55)
	_mat_metal_dark = _make_material(WorldPalette.METAL_DARK, null, 1.0, 0.48, 0.55)
	_mat_metal_light = _make_material(WorldPalette.METAL_LIGHT, null, 1.0, 0.36, 0.65)
	_mat_paper = _make_material(WorldPalette.PAPER, null, 1.0, 0.93, 0.0)
	_mat_paper_aged = _make_material(WorldPalette.PAPER_AGED, null, 1.0, 0.95, 0.0)
	_mat_paper_shade = _make_material(WorldPalette.PAPER_SHADE, null, 1.0, 0.95, 0.0)
	_mat_cardboard = _make_material(WorldPalette.CARDBOARD, null, 1.0, 0.96, 0.0)
	_mat_carpet = _make_world_material(WorldPalette.CARPET_OFFICE, _make_carpet_texture(), 1.4, 1.0, 0.0)
	_mat_carpet_dark = _make_world_material(WorldPalette.CARPET_DARK, _make_carpet_texture(), 1.4, 1.0, 0.0)
	_mat_concrete = _make_world_material(WorldPalette.CONCRETE, _make_concrete_texture(), 0.3, 0.97, 0.0)
	_mat_glass = _make_material(WorldPalette.GLASS_TINT, null, 1.0, 0.08, 0.0, WorldPalette.EMISSION_NONE, 0.0, WorldPalette.GLASS_TINT.a)
	_mat_water_bottle = _make_material(WorldPalette.WATER_BOTTLE, null, 1.0, 0.18, 0.0, WorldPalette.EMISSION_NONE, 0.0, WorldPalette.WATER_BOTTLE.a)
	_mat_cork = _make_material(WorldPalette.CORK, null, 1.0, 0.97, 0.0)
	_mat_plastic_dark = _make_material(WorldPalette.PLASTIC_DARK, null, 1.0, 0.58, 0.05)
	_mat_plastic_beige = _make_material(WorldPalette.PLASTIC_BEIGE, null, 1.0, 0.66, 0.0)
	_mat_plastic_beige_dark = _make_material(WorldPalette.PLASTIC_BEIGE_DARK, null, 1.0, 0.7, 0.0)
	_mat_ceramic = _make_material(WorldPalette.CERAMIC, null, 1.0, 0.32, 0.0)
	_mat_black = _make_material(WorldPalette.BLACK, null, 1.0, 0.5, 0.1)
	_mat_red = _make_material(WorldPalette.EXTINGUISHER_RED, null, 1.0, 0.42, 0.25)
	_mat_red_bright = _make_material(WorldPalette.ACCENT_RED_BRIGHT, null, 1.0, 0.55, 0.05)
	_mat_fabric_sofa = _make_material(WorldPalette.FABRIC_SOFA, null, 1.0, 0.98, 0.0)
	_mat_fabric_cushion = _make_material(WorldPalette.FABRIC_CUSHION, null, 1.0, 0.98, 0.0)
	_mat_blind = _make_material(WorldPalette.CURTAIN_BLIND, null, 1.0, 0.78, 0.05)
	_mat_vending_body = _make_material(WorldPalette.VENDING_BODY, null, 1.0, 0.55, 0.25)
	_mat_plant_pot = _make_material(WorldPalette.PLANT_POT, null, 1.0, 0.9, 0.0)
	_mat_plant_leaf = _make_material(WorldPalette.PLANT_LEAF, null, 1.0, 0.9, 0.0)
	_mat_plant_leaf_dry = _make_material(WorldPalette.PLANT_LEAF_DRY, null, 1.0, 0.92, 0.0)
	_mat_rubber_mat = _make_material(WorldPalette.RUBBER_MAT, null, 1.0, 0.95, 0.0)
	_mat_overcast = _make_emissive(WorldPalette.OVERCAST_SKY, 0.45)
	_mat_screen_on = _make_emissive(WorldPalette.SCREEN_ON, 0.85)
	_mat_screen_off = _make_material(WorldPalette.SCREEN_OFF, null, 1.0, 0.25, 0.0)
	_mat_tube_on = _make_emissive(WorldPalette.EMISSION_FLUORESCENT, 1.6)
	_mat_tube_off = _make_material(WorldPalette.EMISSION_TUBE_OFF, null, 1.0, 0.5, 0.0)
	_mat_bulb_warm = _make_emissive(WorldPalette.EMISSION_WARM, 2.0)
	_mat_exit_plate = _make_emissive(WorldPalette.EMISSION_EXIT, 1.1)
	_mat_led_red = _make_emissive(WorldPalette.EMISSION_LED_RED, 1.4)
	_mat_led_green = _make_emissive(WorldPalette.EMISSION_LED_GREEN, 1.2)
	_mat_plate = _make_material(WorldPalette.PLATE_BG, null, 1.0, 0.55, 0.2)
	_mat_binders.clear()
	for color in WorldPalette.BINDER_COLORS:
		_mat_binders.append(_make_material(color, null, 1.0, 0.9, 0.0))
	_mat_notes.clear()
	for color in WorldPalette.NOTE_COLORS:
		_mat_notes.append(_make_material(color, null, 1.0, 0.95, 0.0))
	_mat_products.clear()
	for color in WorldPalette.VENDING_PRODUCTS:
		_mat_products.append(_make_material(color, null, 1.0, 0.78, 0.0))
	_mat_one_way = ShaderMaterial.new()
	_mat_one_way.shader = load("res://shaders/one_way_glass.gdshader")


func _build_environment() -> void:
	var world_env := $WorldEnvironment as WorldEnvironment
	var env := world_env.environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = WorldPalette.OVERCAST_SKY
	env.ssao_enabled = use_ssao
	env.ssao_radius = 0.55
	env.ssao_intensity = 1.25
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = WorldPalette.ENV_AMBIENT
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.glow_enabled = use_glow
	env.glow_intensity = 0.35
	env.glow_bloom = 0.12
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 0.82
	env.fog_enabled = true
	env.fog_light_color = WorldPalette.ENV_FOG
	env.fog_light_energy = 0.5
	env.fog_density = 0.007
	env.volumetric_fog_enabled = use_volumetric_fog
	env.volumetric_fog_density = 0.009
	env.volumetric_fog_length = 40.0


func _build_shell() -> void:
	_make_box(Vector3(33.2, 0.2, 16.0), Vector3(-2.6, -0.1, 1.0), _mat_floor)
	_make_box(Vector3(33.2, 0.2, 16.0), Vector3(-2.6, ROOM_H + 0.1, 1.0), _mat_ceiling)

	_wall_x(-1.5, -14.8, 11.3, T_THICK, _mat_wall, [
		{"a": -14.2, "b": -13.2, "top": DOOR_H},
		{"a": -10.6, "b": -9.6, "top": DOOR_H},
		{"a": -1.0, "b": 1.0, "bottom": 0.0, "top": ROOM_H},
		{"a": 6.7, "b": 7.7, "bottom": 0.0, "top": DOOR_H},
	])
	_wall_x(1.5, -14.8, 11.3, T_INT, _mat_wall, [
		{"a": -14.0, "b": -13.0, "top": DOOR_H},
		{"a": -9.5, "b": -8.5, "bottom": 0.0, "top": DOOR_H},
		{"a": -5.5, "b": -4.5, "bottom": 0.0, "top": DOOR_H},
		{"a": -0.8, "b": 1.4, "bottom": 0.0, "top": ROOM_H},
		{"a": 2.5, "b": 3.5, "bottom": 0.0, "top": DOOR_H},
		{"a": 9.0, "b": 11.3, "bottom": 0.0, "top": ROOM_H},
	])
	# Wrap the detectives' room around the existing restroom, beyond the slab at z=9.
	_wall_z(-12, 1.6, 4.4, T_THICK, _mat_wall, [])
	_build_west_shell()
	for y in [-.1, ROOM_H + .1]:
		_make_box(Vector3(9.05, .2, .8), Vector3(-10.675, y, 9.4), _mat_floor if y < 0 else _mat_ceiling)
	_wall_z(-15, 4.4, 9.4, T_THICK, _mat_wall, [])
	_wall_x(9.6, -15.2, -6.15, T_THICK, _mat_wall, [])
	_wall_z(-6.25, 1.6, 9.4, T_INT, _mat_wall, [])
	_wall_x(7.5, -6.25, -1.0, T_THICK, _mat_wall, [])
	_wall_z(-1.0, 1.6, 8.5, T_THICK, _mat_wall, [])
	_wall_x(8.5, -1.0, 4.5, T_THICK, _mat_wall_dark, [])
	_wall_z(4.5, 4.5, 8.5, T_THICK, _mat_wall_dark, [])
	_wall_x(4.5, -1.0, 6.0, T_THICK, _mat_wall_dark, [
		{"a": -0.75, "b": 0.25, "bottom": 0.0, "top": DOOR_H},
		{"a": 1.7, "b": 4.1, "bottom": 0.9, "top": 2.3},
	])
	_wall_z(1.5, 1.6, 4.5, T_INT, _mat_wall, [])
	_wall_z(6.0, 1.5, 7.5, T_THICK, _mat_wall_dark, [
		{"a": 2.0, "b": 4.0, "bottom": 0.9, "top": 2.3},
	])
	_wall_x(7.5, 4.5, 6.0, T_THICK, _mat_wall_dark, [])
	_wall_z(8.9, 1.6, 7.5, T_INT, _mat_wall, [
		{"a": 4.0, "b": 5.0, "bottom": 0.0, "top": DOOR_H},
	])
	_wall_x(7.5, 6.0, 8.9, T_THICK, _mat_wall_dark, [])
	_wall_x(7.5, 8.9, 11.3, T_THICK, _mat_wall, [])
	_wall_z(11.3, -1.5, 7.5, T_THICK, _mat_wall, [
		{"a": -0.5, "b": 0.5, "bottom": 0.0, "top": DOOR_H},
	])
	_wall_x(-1.5, 11.3, 14.0, T_THICK, _mat_concrete, [])
	_wall_z(14.0, -1.5, 4.5, T_THICK, _mat_concrete, [
		{"a": -0.65, "b": 0.35, "bottom": 0.0, "top": DOOR_H},
		{"a": 0.8, "b": 3.4, "bottom": 0.5, "top": 2.3},
	])
	_wall_x(4.5, 11.3, 14.0, T_THICK, _mat_concrete, [])
	_wall_x(-7.0, -3.2, 3.2, T_THICK, _mat_wall, [
		{"a": -1.0, "b": 1.0, "bottom": 0.0, "top": DOOR_H},
	])
	for x in [-3.2, 3.2]:
		_wall_z(x, -6.8, -1.7, T_INT, _mat_wall, [])
	_wall_x(-6.65, 3.6, 10.8, T_THICK, _mat_wall, [])
	for x in [3.7, 10.7]:
		_wall_z(x, -6.45, -1.7, T_INT, _mat_wall, [])

	_add_door("door:office", Vector3(-9.0, 0.0, 1.5), 0.0, "DETECTIVES")
	_add_door("door:breakroom", Vector3(-5.0, 0.0, 1.5), 0.0, "BREAK ROOM")
	_add_door("door:observation", Vector3(3.0, 0.0, 1.5), 0.0, "OBSERVATION")
	_add_door("door:int1", Vector3(-0.25, 0.0, 4.5), 0.0, "INTERROGATION 101")
	_add_door("door:int2", Vector3(8.9, 0.0, 4.5), PI * 0.5, "INTERROGATION 102")
	_add_door("door:fire", Vector3(11.3, 0.0, 0.0), PI * 0.5, "FIRE EXIT")
	_add_door("door:outside_stairs", Vector3(14, 0, -0.15), PI * 0.5, "FIRE ESCAPE")
	_add_door("door:entrance", Vector3(0, 0, -7), PI)
	_add_door("door:locker_room", Vector3(7.2, 0, -1.5), PI, "PERSONNEL")

	_add_one_way_glass(Vector3(2.9, 1.6, 4.5), Vector2(2.4, 1.4), PI)
	_add_one_way_glass(Vector3(6.0, 1.6, 3.0), Vector2(2.0, 1.4), -PI * 0.5)
	_add_plain_glass(Vector3(14.0, 1.4, 2.1), Vector2(2.6, 1.8), -PI * 0.5)
	_build_architecture_dressing()


func _build_west_shell() -> void:
	# Shared end wall for both service rooms and the converted interview room.
	_wall_z(-15, -4.2, 4.4, T_THICK, _mat_wall, [
		{"a": -.5, "b": .5, "top": DOOR_H},
	])
	_wall_x(-4, -14.8, -12.6, T_THICK, _mat_wall, [])
	_wall_x(4.2, -14.8, -12.2, T_THICK, _mat_wall, [])
	_wall_x(-6.4, -12.6, -7.5, T_THICK, _mat_wall, [])
	for x in [-12.5, -7.6]:
		_wall_z(x, -6.2, -1.7, T_INT, _mat_wall, [])
	_wall_z(-19, -2, 2, T_THICK, _mat_wall, [])
	for z in [-1.8, 1.8]:
		_wall_x(z, -18.8, -15.2, T_THICK, _mat_wall, [])
	_add_door("door:personnel", Vector3(-13.7, 0, -1.5), PI, "PERSONNEL ONLY")
	_add_door("door:restroom", Vector3(-13.5, 0, 1.5), 0, "RESTROOM")
	_add_door("door:greenway", Vector3(-10.1, 0, -1.5), PI, "WALTER GREENWAY\nDIVISION COMMANDER")
	_add_door("door:int3", Vector3(-15, 0, 0), -PI * .5, "INTERVIEW ROOM 103")
	_add_wall_sign(Vector3(-14.79, 2.56, 0), PI * .5, "INTERVIEW ROOM 103", Vector2(1.55, .2), 32, .0036)
	_add_wall_sign(Vector3(-10.1, 2.55, -1.29), 0, "WALTER GREENWAY\nDIVISION COMMANDER", Vector2(1.4, .29), 30, .0033)


func _build_props() -> void:
	_build_anna_office()
	_build_breakroom()
	_build_observation()
	_build_interrogation_one()
	_build_interrogation_two()
	_build_corridor()
	_build_greenway_office()
	_build_interview_103()
	_build_locker_room()
	_build_lobby()
	_build_fire_escape()


func _build_anna_office() -> void:
	_make_box(Vector3(5.45, .03, 2.8), Vector3(-9.075, .015, 3), _mat_carpet)
	_make_box(Vector3(8.45, .03, 5), Vector3(-10.575, .015, 6.9), _mat_carpet)
	_add_anna_workstation()
	_add_paper_stack(ANNA_DESK + Vector3(.54, 0, .12), 3, false, -.28)
	_add_case_folder(ANNA_DESK + Vector3(-.75, 0, -.12), .15, _mat_binders[1])
	_add_case_folder(ANNA_DESK + Vector3(-.71, .034, -.1), -.12)
	_add_ashtray(ANNA_DESK + Vector3(.84, 0, .29))
	_add_trash_bin(Vector3(-6.7, .03, 7.8))

	_add_detective_desk(WELLER_DESK, "M. WELLER", .78, .06)
	_add_case_folder(WELLER_DESK + Vector3(-.78, 0, -.11), 0, _mat_binders[0])
	_add_case_folder(WELLER_DESK + Vector3(-.78, .034, -.11), .04)
	_add_paper_stack(WELLER_DESK + Vector3(.55, 0, -.26), 2, false)
	_add_character_sprite("weller", WELLER_FEET)
	_add_trash_bin(Vector3(-13.51, .03, 7.36))

	var morrow := Vector3(-7.68, .8, 3.45)
	_add_detective_desk(morrow, "V. MORROW", .53, 0, false)
	for i in 3:
		_add_case_folder(morrow + Vector3(.68, i * .034, .12), 0, _mat_binders[i % 2])
	_add_calendar(morrow + Vector3(-.77, .115, -.18), 0, .24, .21)
	_make_box(Vector3(.28, .02, .12), morrow + Vector3(-.77, .01, -.18), _mat_dark, false)

	# Keep the middle of this surface clear for interchangeable paper exhibits.
	var shared := Vector3(-11.22, .8, 3.18)
	_add_office_table(shared, Vector2(.98, 2.56))
	_add_paper_stack(shared + Vector3(-.2, 0, -.97), 3, true, .09)
	_add_paper_stack(shared + Vector3(.08, 0, -.89), 1, false, -.17)
	_add_in_tray(shared + Vector3(-.21, 0, .98))
	for x in [-14.27, -13.65, -13.03]:
		_add_filing_cabinet(Vector3(x, .03, 4.73))
	_add_cardboard_box(Vector3(-14.27, 1.383, 4.74), Vector3(.48, .32, .4), .04)
	_add_cardboard_box(Vector3(-13.64, 1.383, 4.74), Vector3(.44, .29, .4), -.07)
	_make_box(Vector3(.82, .68, .62), Vector3(-12.25, .37, 4.75), _mat_metal_dark)
	_add_copier(Vector3(-12.25, .71, 4.75))
	_add_bookcase(Vector3(-13.83, .03, 9.17), PI, 1.45, 1.75)
	_add_cork_board(Vector3(-10.45, 1.65, 9.4), PI, Vector2(3.6, 2), 16, 6)
	_add_poster(Vector3(-6.36, 1.73, 5.25), -PI * .5, Vector2(.55, .72), "STAFF NOTICE", "SHIFT ROSTER\nPOSTED WEEKLY\n\nCHECK WITH DUTY DESK", _mat_plate)
	_add_calendar(Vector3(-14.79, 1.7, 6.48), PI * .5)
	_add_wall_clock(Vector3(-11.79, 2.22, 3.24), PI * .5, .21)
	_add_calendar(Vector3(-11.79, 1.56, 2.55), PI * .5)
	_add_vent(Vector3(-6.36, 2.62, 2.85), -PI * .5, .65, .3)
	_add_coat_rack(Vector3(-6.87, .03, 2.06))


func _add_anna_workstation() -> void:
	# GLB material slots use the same names as the station's shared finishes.
	var finishes := {
		"wood": _mat_wood, "wood_light": _mat_wood_light, "wood_dark": _mat_wood_dark,
		"metal": _mat_metal, "metal_dark": _mat_metal_dark, "metal_light": _mat_metal_light,
		"plastic_dark": _mat_plastic_dark, "plastic_beige": _mat_plastic_beige,
		"plastic_beige_dark": _mat_plastic_beige_dark, "fabric_cushion": _mat_fabric_cushion,
		"paper_aged": _mat_paper_aged, "ceramic": _mat_ceramic, "black": _mat_black,
		"led_red": _mat_led_red, "led_green": _mat_led_green, "screen_on": _mat_screen_on,
		"bulb_warm": _mat_bulb_warm,
	}
	var root := _make_holder(ANNA_DESK)
	root.name = "AnnaWorkstation"
	var desk := _office_model(root, preload("res://assets/models/office/pedestal_desk.glb"), finishes, Vector3.ZERO)
	_add_collision_box(desk, Vector3(2, .77, 1), Vector3(0, -.385, 0))
	var chair := _office_model(root, preload("res://assets/models/office/swivel_chair.glb"), finishes, Vector3(-.12, -.77, .86), -.14)
	_add_collision_box(chair, Vector3(.46, .95, .5), Vector3(0, .475, .01))
	_office_model(root, preload("res://assets/models/office/crt.glb"), finishes, Vector3(-.12, 0, -.12))
	_office_model(root, preload("res://assets/models/office/keyboard.glb"), finishes, Vector3(-.12, 0, .29))
	_office_model(root, preload("res://assets/models/office/mouse.glb"), finishes, Vector3(.19, 0, .29))
	_office_model(root, preload("res://assets/models/office/desk_phone.glb"), finishes, Vector3(-.47, 0, .17), -.14)
	_office_model(root, preload("res://assets/models/office/coffee_mug.glb"), finishes, Vector3(.32, 0, -.19))
	_office_model(root, preload("res://assets/models/office/task_lamp.glb"), finishes, Vector3(.78, 0, -.18), -.56)
	_add_desk_stationery(root, ANNA_DESK, "A. CROWFORD")


func _office_model(parent: Node3D, scene: PackedScene, finishes: Dictionary, pos: Vector3, yaw := 0.0) -> Node3D:
	var model := scene.instantiate() as Node3D
	model.position = pos
	model.rotation.y = yaw
	parent.add_child(model)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		for i in part.mesh.get_surface_count():
			var slot := part.mesh.surface_get_material(i).resource_name
			part.set_surface_override_material(i, finishes[slot])
	return model


func _add_office_table(top: Vector3, footprint: Vector2) -> void:
	var root := _make_holder(top)
	_add_collision_box(root, Vector3(footprint.x, .77, footprint.y), Vector3(0, -.385, 0))
	_add_box_to(root, Vector3(footprint.x, .08, footprint.y), Vector3(0, -.04, 0), _mat_wood, false)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var leg := Vector3(sx * (footprint.x * .5 - .09), -.425, sz * (footprint.y * .5 - .09))
			_add_box_to(root, Vector3(.07, .69, .07), leg, _mat_metal_dark, false)


func _add_detective_desk(top: Vector3, plaque: String, setback: float, angle: float, powered := true) -> void:
	# -Z is the corridor. Screen, phone keypad and drawers face the chair (+Z).
	_add_office_table(top, Vector2(2, 1))
	var root := _make_holder(top)
	_add_box_to(root, Vector3(1.8, .43, .045), Vector3(0, -.295, -.41), _mat_wood_dark, false)
	_add_box_to(root, Vector3(.42, .67, .76), Vector3(.66, -.415, .02), _mat_wood_dark, false)
	for i in 3:
		var y := -.2 - i * .21
		_add_box_to(root, Vector3(.38, .18, .02), Vector3(.66, y, .41), _mat_wood, false)
		_add_box_to(root, Vector3(.14, .02, .03), Vector3(.66, y, .435), _mat_metal_light, false)
	_make_chair(top + Vector3(-.12, -.77, setback), angle)
	_add_crt_monitor(top + Vector3(-.12, 0, -.12), 0, powered)
	_add_keyboard(top + Vector3(-.12, 0, .29))
	_add_box_to(root, Vector3(.069, .032, .105), Vector3(.18, .016, .29), _mat_plastic_beige, false)
	for x in [-.12, .18]:
		_add_box_to(root, Vector3(.006, .006, .39), Vector3(x, .003, .045), _mat_dark, false)
	_add_box_to(root, Vector3(.3, .006, .006), Vector3(.03, .003, -.15), _mat_dark, false)
	_add_desk_phone(top + Vector3(-.46, 0, .15), angle)
	_add_mug(top + Vector3(.32, 0, -.19))
	if powered:
		_add_cyl_to(root, .033, .002, Vector3(.32, .091, -.19), _mat_wood_dark, false)
	_add_desk_stationery(root, top, plaque)


func _add_desk_stationery(root: Node3D, top: Vector3, plaque: String) -> void:
	_add_cyl_to(root, .04, .09, Vector3(-.47, .045, -.19), _mat_metal_dark, false)
	for i in 3:
		_add_box_to(root, Vector3(.009, .15 + .02 * i, .009), Vector3(-.49 + i * .02, .08 + .01 * i, -.19), _mat_binders[i % 2], false)
	_add_wall_sign(top + Vector3(.48, .065, -.46), PI, plaque, Vector2(.43, .1), 32, .002, _mat_plate)


func _build_breakroom() -> void:
	_make_box(Vector3(4.6, 0.03, 5.6), Vector3(-3.7, 0.015, 4.4), _mat_floor_alt)
	# Worn sofa along the west wall.
	_make_box(Vector3(0.95, 0.42, 2.6), Vector3(-5.6, 0.24, 4.2), _mat_fabric_sofa)
	_make_box(Vector3(0.2, 0.62, 2.6), Vector3(-6.02, 0.72, 4.2), _mat_fabric_sofa, false)
	for i in 2:
		var sz := 3.56 + i * 1.28
		_make_box(Vector3(0.62, 0.12, 1.12), Vector3(-5.48, 0.5, sz), _mat_fabric_cushion, false)
		_make_box(Vector3(0.14, 0.48, 1.12), Vector3(-5.82, 0.78, sz), _mat_fabric_cushion, false)

	# Break table and chairs.
	_make_box(Vector3(1.4, 0.06, 0.8), Vector3(-4.4, 0.42, 4.2), _mat_wood_light)
	for sx in [-0.62, 0.62]:
		for sz in [-0.31, 0.31]:
			_make_box(Vector3(0.05, 0.39, 0.05), Vector3(-4.4 + sx, 0.195, 4.2 + sz), _mat_metal_dark)
	_add_chair(Vector3(-4.75, 0.0, 3.45), PI)
	_add_chair(Vector3(-4.05, 0.0, 3.45), PI)
	_add_chair(Vector3(-4.75, 0.0, 4.95), 0.0)
	_add_chair(Vector3(-4.05, 0.0, 4.95), 0.0)
	_add_mug(Vector3(-4.55, 0.45, 4.12))
	_add_paper_stack(Vector3(-4.22, 0.45, 4.25), 1, true)

	# Coffee station against the east wall.
	_make_box(Vector3(0.55, 1.0, 1.2), Vector3(-1.45, 0.5, 4.0), _mat_wood_dark)
	_make_box(Vector3(0.58, 0.04, 1.24), Vector3(-1.45, 1.02, 4.0), _mat_wood_light, false)
	_make_box(Vector3(0.28, 0.74, 0.26), Vector3(-1.24, 1.43, 4.0), _mat_plastic_dark)
	_make_box(Vector3(0.4, 0.12, 0.36), Vector3(-1.32, 1.83, 4.0), _mat_plastic_dark, false)
	_make_box(Vector3(0.36, 0.025, 0.36), Vector3(-1.56, 1.055, 4.0), _mat_metal_dark, false)
	_add_cyl_to(self, 0.1, 0.26, Vector3(-1.58, 1.21, 4.0), _mat_glass, false)
	_add_cyl_to(self, 0.095, 0.05, Vector3(-1.58, 1.37, 4.0), _mat_plastic_dark, false)
	_make_box(Vector3(0.3, 0.03, 0.3), Vector3(-1.42, 1.785, 4.0), _mat_metal_light, false)
	_add_mug(Vector3(-1.38, 1.04, 3.55))
	_add_paper_cup_stack(Vector3(-1.58, 1.04, 4.48))
	_add_wall_sign(Vector3(-1.09, 2.12, 4.0), -PI * 0.5, "COFFEE", Vector2(0.6, 0.14), 28, 0.0038, _mat_plate, WorldPalette.SIGN_TEXT)

	# Vending machine: cabinet with a lit product window, control panel and dispenser.
	_make_box(Vector3(0.9, 1.9, 0.6), Vector3(-4.6, 0.95, 7.15), _mat_vending_body)
	_make_box(Vector3(0.66, 1.3, 0.02), Vector3(-4.72, 1.14, 6.845), _mat_dark, false)
	for row in 4:
		var shelf_y := 0.585 + row * 0.3
		_make_box(Vector3(0.66, 0.02, 0.08), Vector3(-4.72, shelf_y, 6.82), _mat_metal, false)
		for col in 4:
			var product_mat: Material = _mat_products[(row * 4 + col) % _mat_products.size()]
			_make_box(Vector3(0.11, 0.16, 0.06), Vector3(-4.94 + col * 0.15, shelf_y + 0.09, 6.83), product_mat, false)
	_make_box(Vector3(0.68, 1.32, 0.012), Vector3(-4.72, 1.14, 6.795), _mat_glass, false)
	_make_box(Vector3(0.72, 0.04, 0.03), Vector3(-4.72, 1.82, 6.79), _mat_metal, false)
	_make_box(Vector3(0.72, 0.04, 0.03), Vector3(-4.72, 0.46, 6.79), _mat_metal, false)
	_make_box(Vector3(0.04, 1.4, 0.03), Vector3(-5.06, 1.14, 6.79), _mat_metal, false)
	_make_box(Vector3(0.04, 1.4, 0.03), Vector3(-4.38, 1.14, 6.79), _mat_metal, false)
	_make_box(Vector3(0.16, 0.46, 0.02), Vector3(-4.24, 1.36, 6.83), _mat_metal, false)
	for row in 3:
		for col in 2:
			_make_box(Vector3(0.03, 0.03, 0.01), Vector3(-4.28 + col * 0.08, 1.24 + row * 0.08, 6.815), _mat_led_green, false)
	_make_box(Vector3(0.09, 0.015, 0.01), Vector3(-4.24, 1.08, 6.815), _mat_dark, false)
	_make_box(Vector3(0.52, 0.16, 0.03), Vector3(-4.72, 0.28, 6.83), _mat_dark, false)
	_make_box(Vector3(0.54, 0.03, 0.05), Vector3(-4.72, 0.37, 6.815), _mat_metal, false)
	_add_wall_sign(Vector3(-4.72, 1.94, 6.84), PI, "SNACKS", Vector2(0.5, 0.12), 24, 0.0036, _mat_plate, WorldPalette.SIGN_TEXT)

	# Kitchenette counter, sink and microwave on the north wall.
	_make_box(Vector3(1.2, 0.9, 0.44), Vector3(-3.6, 0.45, 7.1), _mat_wood_dark)
	_make_box(Vector3(1.2, 0.06, 0.5), Vector3(-3.6, 0.9, 7.05), _mat_metal_light)
	_make_box(Vector3(0.5, 0.016, 0.3), Vector3(-3.6, 0.934, 7.05), _mat_metal_dark, false)
	_add_cyl_to(self, 0.018, 0.18, Vector3(-3.6, 1.02, 7.21), _mat_metal_light, false)
	_make_box(Vector3(0.03, 0.03, 0.18), Vector3(-3.6, 1.1, 7.13), _mat_metal_light, false)
	_add_cyl_to(self, 0.05, 0.035, Vector3(-4.03, 0.95, 7.08), _mat_ceramic, false)
	_add_cyl_to(self, 0.03, 0.09, Vector3(-3.18, 0.975, 7.1), _mat_ceramic, false)
	_make_box(Vector3(0.9, 0.8, 0.03), Vector3(-3.6, 1.45, 7.38), _mat_floor_alt, false)
	_add_vent(Vector3(-5.5, 2.55, 7.39), PI, 0.65, 0.3)
	_make_box(Vector3(0.26, 0.3, 0.12), Vector3(-4.02, 2.02, 7.33), _mat_metal_light, false)
	_make_box(Vector3(0.18, 0.24, 0.02), Vector3(-4.02, 1.82, 7.32), _mat_paper, false)

	_make_box(Vector3(0.6, 1.0, 0.35), Vector3(-2.6, 0.5, 7.05), _mat_metal)
	_add_microwave(Vector3(-2.6, 1.0, 7.05), PI)

	_add_fridge(Vector3(-1.66, 0.0, 7.07), PI)
	_add_cork_board(Vector3(-6.14, 1.68, 4.2), PI * 0.5, Vector2(1.6, 0.95), 4)
	_add_wall_clock(Vector3(-1.09, 2.28, 2.55), -PI * 0.5, 0.17)
	_add_calendar(Vector3(-1.09, 1.56, 2.55), -PI * 0.5, 0.42, 0.56)
	_add_poster(Vector3(-6.14, 1.66, 6.35), PI * 0.5, Vector2(0.62, 0.82), "EMPLOYEE NOTICE", "CLEAN UP AFTER\nYOURSELF.\n\nMANAGEMENT", _mat_red_bright)
	_add_wall_sign(Vector3(-3.3, 2.45, 7.39), PI, "STAFF BREAK ROOM", Vector2(1.25, 0.18), 28, 0.0034, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_trash_bin(Vector3(-5.88, 0.0, 1.86))


func _build_observation() -> void:
	# Monitoring console along the one-way mirror into Interrogation 101.
	_make_box(Vector3(3.0, 0.75, 0.5), Vector3(3.2, 0.375, 4.05), _mat_metal_dark)
	_make_box(Vector3(3.02, 0.04, 0.54), Vector3(3.2, 0.77, 4.03), _mat_wood_light, false)
	_add_crt_monitor(Vector3(2.25, 0.79, 4.05), PI, true)
	_add_crt_monitor(Vector3(3.05, 0.79, 4.05), PI, true)
	_add_crt_monitor(Vector3(3.85, 0.79, 4.05), PI, false)
	_add_keyboard(Vector3(2.65, 0.79, 3.86), PI)
	_add_paper_stack(Vector3(3.48, 0.79, 4.06), 2, true)
	_add_mug(Vector3(4.48, 0.79, 4.05))
	_add_desk_fan(Vector3(1.86, 0.79, 4.05), PI * 0.5)

	# Recording desk against the mirror into Interrogation 102.
	_make_box(Vector3(0.48, 0.75, 2.0), Vector3(5.52, 0.375, 3.0), _mat_metal_dark)
	_make_box(Vector3(0.52, 0.04, 2.02), Vector3(5.5, 0.77, 3.0), _mat_wood_light, false)
	_add_crt_monitor(Vector3(5.48, 0.79, 2.35), -PI * 0.5, true)
	_add_tape_recorder(Vector3(5.48, 0.79, 3.35), -PI * 0.5)
	_add_paper_stack(Vector3(5.5, 0.79, 2.85), 1, false)

	_add_chair(Vector3(2.2, 0.0, 3.45), PI)
	_add_chair(Vector3(4.85, 0.0, 2.7), -PI * 0.5)

	_add_wall_clock(Vector3(2.05, 2.35, 1.62), 0.0, 0.16)
	_add_wall_sign(Vector3(1.61, 2.3, 2.95), PI * 0.5, "OBSERVATION 201", Vector2(1.15, 0.18), 26, 0.0030, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_sign(Vector3(4.25, 2.32, 1.62), 0.0, "RECORDING", Vector2(0.85, 0.14), 22, 0.0038, _mat_plate, WorldPalette.ACCENT_RED_BRIGHT)
	_make_box(Vector3(0.045, 0.045, 0.03), Vector3(3.72, 2.32, 1.615), _mat_led_red, false)
	_add_vent(Vector3(1.61, 2.62, 2.0), PI * 0.5, 0.6, 0.28)
	_add_trash_bin(Vector3(1.84, 0.0, 1.9), 0.15, 0.4)


func _build_interrogation_one() -> void:
	_make_box(Vector3(1.8, 0.08, 0.9), Vector3(2.0, 0.75, 6.5), _mat_wood)
	_make_box(Vector3(1.86, 0.025, 0.96), Vector3(2.0, 0.795, 6.5), _mat_wood_light, false)
	for sx in [-0.75, 0.75]:
		for sz in [-0.35, 0.35]:
			_make_box(Vector3(0.07, 0.72, 0.07), Vector3(2.0 + sx, 0.36, 6.5 + sz), _mat_metal_dark)
	_add_chair(Vector3(2.0, 0.0, 5.5), PI)
	_add_chair(Vector3(2.0, 0.0, 7.5), 0.0)
	_add_character_sprite("scolfield", Vector3(.42, 0, 7.12))
	_add_tape_recorder(Vector3(1.65, 0.8075, 6.5), 0.0)
	_add_case_folder(Vector3(2.36, 0.8075, 6.36), 0.12)
	_add_mug(Vector3(2.42, 0.8075, 6.72))

	# Hanging interrogation lamp.
	_add_cyl_to(self, 0.012, 0.42, Vector3(2.0, 2.83, 6.5), _mat_black, false)
	_add_cone_to(self, 0.07, 0.27, 0.2, Vector3(2.0, 2.56, 6.5), _mat_metal_dark, false)
	_add_cyl_to(self, 0.11, 0.03, Vector3(2.0, 2.47, 6.5), _mat_metal_dark, false)
	_add_cyl_to(self, 0.05, 0.1, Vector3(2.0, 2.51, 6.5), _mat_bulb_warm, false)

	_add_wall_sign(Vector3(1.4, 2.55, 8.28), PI, "SPECIAL INTERROGATION DIVISION", Vector2(2.0, 0.2), 26, 0.0030, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_clock(Vector3(3.75, 2.35, 8.28), PI, 0.16)
	_add_wall_sign(Vector3(4.28, 2.35, 5.5), -PI * 0.5, "RECORDING", Vector2(0.85, 0.14), 22, 0.0038, _mat_plate, WorldPalette.ACCENT_RED_BRIGHT)
	_make_box(Vector3(0.03, 0.045, 0.045), Vector3(4.27, 2.35, 4.98), _mat_led_red, false)
	_add_vent(Vector3(-0.88, 2.62, 7.3), PI * 0.5, 0.65, 0.3)
	_add_trash_bin(Vector3(4.0, 0.0, 8.02), 0.15, 0.38)


func _build_interrogation_two() -> void:
	_make_box(Vector3(2.4, 0.03, 4.8), Vector3(7.5, 0.015, 4.5), _mat_carpet_dark, false)
	_make_box(Vector3(1.3, 0.06, 0.8), Vector3(6.9, 0.5, 3.0), _mat_wood)
	for sx in [-0.55, 0.55]:
		for sz in [-0.3, 0.3]:
			_make_box(Vector3(0.05, 0.47, 0.05), Vector3(6.9 + sx, 0.235, 3.0 + sz), _mat_metal_dark)
	_add_chair(Vector3(6.9, 0.0, 2.15), PI)
	_add_chair(Vector3(6.9, 0.0, 3.85), 0.0)
	_add_tape_recorder(Vector3(6.62, 0.53, 3.0), 0.0)
	_add_case_folder(Vector3(7.1, 0.53, 3.12), 0.16)
	_add_mug(Vector3(7.18, 0.53, 2.8))

	_add_floor_lamp(Vector3(8.45, 0.0, 6.55), 0.0)
	_add_filing_cabinet(Vector3(8.50, 0.0, 5.65), -PI * 0.5, 4)
	_add_cardboard_box(Vector3(8.50, 1.35, 5.65), Vector3(0.42, 0.24, 0.36), 0.0)

	_add_wall_sign(Vector3(7.75, 2.55, 7.28), PI, "INTERROGATION 102", Vector2(1.5, 0.18), 28, 0.0032, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_clock(Vector3(8.36, 1.98, 7.28), PI, 0.16)
	_add_wall_sign(Vector3(6.22, 2.35, 5.5), PI * 0.5, "RECORDING", Vector2(0.85, 0.14), 22, 0.0038, _mat_plate, WorldPalette.ACCENT_RED_BRIGHT)
	_make_box(Vector3(0.03, 0.045, 0.045), Vector3(6.225, 2.35, 4.98), _mat_led_red, false)
	_add_vent(Vector3(6.6, 2.62, 7.29), PI, 0.65, 0.3)
	_add_wall_sign(Vector3(8.35, 1.95, 1.71), 0.0, "INTERVIEW ROOM 102\nNO SMOKING\nNO PERSONAL ITEMS", Vector2(0.9, 0.34), 20, 0.0026, _mat_paper_aged, WorldPalette.INK)
	_add_vent(Vector3(8.35, 2.65, 1.71), 0.0, 0.65, 0.28)
	_add_trash_bin(Vector3(8.55, 0.0, 1.95), 0.15, 0.38)


func _build_greenway_office() -> void:
	var desk := Vector3(-10.05, 0, -4.47)
	_make_box(Vector3(2.12, .08, .92), desk + Vector3.UP * .76, _mat_wood_dark)
	_make_box(Vector3(1.96, .62, .06), desk + Vector3(0, .41, .35), _mat_wood_dark, false)
	for side: float in [-1, 1]:
		_make_box(Vector3(.44, .72, .81), desk + Vector3(.76 * side, .36, 0), _mat_wood_dark, false)
		_add_chair(desk + Vector3(.94 * side, 0, 1.09), -.18 * side)
	var chair := desk + Vector3(0, 0, -.84)
	_add_chair(chair, PI)
	_make_box(Vector3(.46, .49, .08), chair + Vector3(0, 1.01, -.22), _mat_plastic_dark, false)
	_make_box(Vector3(.41, .42, .07), chair + Vector3(0, 1.01, -.18), _mat_fabric_cushion, false)
	_add_crt_monitor(desk + Vector3(.73, .8, .13), PI + .38)
	_add_keyboard(desk + Vector3(.56, .8, -.21), PI + .38)
	_add_desk_phone(desk + Vector3(-.56, .8, -.22), PI - .18)
	_make_box(Vector3(.19, .012, .012), desk + Vector3(-.73, .808, -.23), _mat_black, false)
	_make_box(Vector3(.012, .012, .23), desk + Vector3(-.82, .808, -.345), _mat_black, false)
	_add_case_folder(desk + Vector3(-.14, .8, -.08), PI - .1)
	_add_paper_stack(desk + Vector3(-.72, .8, .19), 3, false)
	_add_desk_lamp(desk + Vector3(-.86, .8, -.19), .6)
	_add_trash_bin(desk + Vector3(-1.37, 0, -.44))
	for x in [-8.1, -8.71]:
		_add_filing_cabinet(Vector3(x, 0, -5.86))
	_add_wall_clock(Vector3(-7.72, 2.2, -3.95), -PI * .5, .21)
	for x in [-10.45, -9.65]:
		var frame := _make_holder(Vector3(x, 1.97, -6.19))
		_add_box_to(frame, Vector3(.64, .51, .04), Vector3.ZERO, _mat_wood_dark, false)
		_add_box_to(frame, Vector3(.56, .43, .012), Vector3(0, 0, .025), _mat_paper, false)
		for i in 4:
			_add_box_to(frame, Vector3(.28 if i == 0 else .39, .018 if i == 0 else .006, .003), Vector3(0, .12 - i * .05, .033), _mat_paper_shade, false)
		_add_cyl_to(frame, .042, .01, Vector3(.15, -.12, .035), _mat_cardboard, false, Vector3(PI * .5, 0, 0))
	_add_office_flag(Vector3(-11.57, 1.97, -6.185))
	_add_scene_marker("GreenwaySeat", chair + Vector3.UP * .49, PI)
	_add_scene_marker("GreenwayDialogue", Vector3(-10.05, 1.48, -2.79), 0)


func _add_office_flag(pos: Vector3) -> void:
	# A single small texture keeps the stripes and star field on one mesh.
	var cloth := Image.create(247, 130, false, Image.FORMAT_RGB8)
	cloth.fill(WorldPalette.COLD_WHITE)
	for i in 7:
		cloth.fill_rect(Rect2i(0, i * 20, 247, 10), WorldPalette.BURGUNDY)
	cloth.fill_rect(Rect2i(0, 0, 99, 70), WorldPalette.FLAG_NAVY)
	for row in 9:
		for col in (6 - row % 2):
			cloth.fill_rect(Rect2i(7 + 16 * col + 8 * (row % 2), 5 + 7 * row, 4, 4), WorldPalette.COLD_WHITE)
	cloth.generate_mipmaps()
	var flag := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.14, .6)
	flag.mesh = quad
	var fabric := _make_material(WorldPalette.WHITE, ImageTexture.create_from_image(cloth))
	flag.material_override = fabric
	flag.position = pos
	add_child(flag)


func _build_interview_103() -> void:
	# Keep the aisle clear past the open leaf and the detective's chair.
	var table := Vector3(-17.35, 0, .73)
	_make_box(Vector3(.8, .055, 1.32), table + Vector3.UP * .7525, _mat_plastic_beige)
	_make_box(Vector3(.78, .05, 1.3), table + Vector3.UP * .7, _mat_metal_dark, false)
	for x in [-.33, .33]:
		for z in [-.59, .59]:
			_make_box(Vector3(.05, .69, .05), table + Vector3(x, .345, z), _mat_metal, false)
	_add_tape_recorder(table + Vector3(.08, .78, .39), PI * .5)
	for side: float in [-1, 1]:
		var chair := table + Vector3(side * .86, 0, 0)
		_add_chair(chair, side * PI * .5)
		_add_scene_marker("Interview103Suspect" if side < 0 else "Interview103Detective", chair + Vector3.UP * .49, side * PI * .5)
	_add_scene_marker("Interview103Dialogue", table + Vector3(.86, 1.31, 0), PI * .5)
	_add_vent(Vector3(-18.78, 2.41, -.82), PI * .5, .69, .26)
	# The camera was retrofitted, with a surface raceway up to the ceiling.
	_make_box(Vector3(2.24, .045, .038), Vector3(-16.69, 2.57, -1.578), _mat_plastic_beige, false)
	_make_box(Vector3(.045, .43, .038), Vector3(-17.79, 2.785, -1.578), _mat_plastic_beige, false)
	_make_box(Vector3(.13, .14, .27), Vector3(-15.6, 2.57, -1.46), _mat_metal, false)
	var camera := _make_holder(Vector3(-15.6, 2.52, -1.3))
	camera.look_at(table + Vector3.UP * 1.08)
	_add_box_to(camera, Vector3(.19, .16, .34), Vector3.ZERO, _mat_plastic_beige, false)
	_add_box_to(camera, Vector3(.17, .14, .02), Vector3(0, 0, -.17), _mat_black, false)
	_add_cyl_to(camera, .052, .08, Vector3(0, 0, -.21), _mat_metal_dark, false, Vector3(PI * .5, 0, 0))
	_add_box_to(camera, Vector3(.014, .014, .008), Vector3(.063, .046, -.181), _mat_led_red, false)
	for x in [-18.17, -17.12]:
		for y in [1.42, 1.88]:
			_make_box(Vector3(.037, .036, .005), Vector3(x, y, -1.596), _mat_wall_lower, false)


func _add_scene_marker(id: String, pos: Vector3, yaw: float) -> void:
	var marker := Marker3D.new()
	marker.name = id
	marker.position = pos
	marker.rotation.y = yaw
	add_child(marker)


func _build_corridor() -> void:
	_add_cork_board(Vector3(-8, 1.68, -1.29), 0, Vector2(2.4, .92), 7)
	for x in [-6.2, -5.5, -4.8]:
		_add_chair(Vector3(x, 0, -.96), PI)
	_add_poster(Vector3(4.55, 1.68, -1.29), 0, Vector2(.65, .83), "STAFF NOTICE", "SHIFT ROSTER\nPOSTED WEEKLY\n\nCHECK WITH DUTY DESK", _mat_plate)
	_add_wall_sign(Vector3(7.2, 2.53, -1.29), 0, "PERSONNEL LOCKER ROOM", Vector2(1.56,.21), 32, .0034)

	# Water cooler and cup dispenser.
	_make_box(Vector3(0.45, 0.9, 0.45), Vector3(-3.4, 0.45, -1.05), _mat_metal_light)
	_add_cyl_to(self, 0.18, 0.6, Vector3(-3.4, 1.2, -1.05), _mat_water_bottle, false)
	_add_cyl_to(self, 0.08, 0.06, Vector3(-3.4, 1.53, -1.05), _mat_water_bottle, false)
	_make_box(Vector3(0.32, 0.03, 0.12), Vector3(-3.4, 0.79, -0.84), _mat_plastic_dark, false)
	_make_box(Vector3(0.06, 0.05, 0.08), Vector3(-3.47, 0.85, -0.82), _mat_metal_light, false)
	_make_box(Vector3(0.06, 0.05, 0.08), Vector3(-3.33, 0.85, -0.82), _mat_red_bright, false)
	_make_box(Vector3(0.08, 0.24, 0.08), Vector3(-3.14, 1.22, -1.05), _mat_metal_dark, false)
	_add_cyl_to(self, 0.026, 0.07, Vector3(-3.14, 1.07, -1.02), _mat_ceramic, false)

	# Copy corner: console table with an old copier and paper stacks.
	_make_box(Vector3(1.8, 0.42, 0.55), Vector3(5.0, 0.21, 0.95), _mat_wood_dark)
	_make_box(Vector3(1.86, 0.04, 0.6), Vector3(5.0, 0.44, 0.95), _mat_wood_light, false)
	_add_copier(Vector3(4.72, 0.46, 0.95), PI)
	_add_paper_stack(Vector3(5.6, 0.46, 0.95), 2, false)
	_add_wall_sign(Vector3(5.0, 1.67, 1.39), PI, "CONFIDENTIAL RECORDS\nCOLLECT ALL COPIES", Vector2(0.7, 0.24), 22, 0.0022, _mat_paper_aged, WorldPalette.INK)
	_add_filing_cabinet(Vector3(8.35, 0.0, 1.1), PI, 2)

	_add_fire_extinguisher(Vector3(2.55, 0.98, -1.29), 0.0)
	_add_trash_bin(Vector3(1.25, 0.0, -1.04), 0.15, 0.4)

	# Signage and wayfinding along the corridor.
	_add_wall_clock(Vector3(-3.2, 2.35, 1.38), PI, 0.17)
	_add_poster(Vector3(-7.65, 1.72, 1.39), PI, Vector2(0.62, 0.82), "CRIME STOPPERS", "REPORT SUSPICIOUS\nACTIVITY\n\nREDFORD P.D.", _mat_red_bright)
	_add_wall_sign(Vector3(-2.15, 2.25, 1.38), PI, "REDFORD POLICE DEPARTMENT\nSPECIAL INTERROGATION DIVISION", Vector2(1.45, 0.36), 22, 0.0028, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_sign(Vector3(7.1, 2.25, 1.38), PI, "INTERROGATION 101\nOBSERVATION 201", Vector2(1.25, 0.32), 22, 0.0028, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_vent(Vector3(8.5, 2.62, 1.39), PI, 0.65, 0.3)


func _build_locker_room() -> void:
	for side: float in [-1, 1]:
		var x := 7.2 + side * 3.4
		_add_baseboard_z(x, -6.45, -1.7, -side)
		_add_rail_z(x, -6.45, -1.7, -side)
		_add_bench(Vector3(7.2 + side * 1.55, 0, -4.05), 0.0, 1.7, false)
		_add_locker_bank(Vector3(7.2 + side * 1.8, 0, -5.93), 0)
		_add_locker_bank(Vector3(7.2 + side * 2, 0, -2.22), PI, .67)
	_add_ceiling_vent(7.2, -2.85)
	_build_personal_locker()
	_make_interactable3d("lockers", "PROMPT_LOCKERS", Interactable3D.InteractionType.TRIGGER, Vector3(5.4, 1, -5.9), Vector3(2.8, 1.8, .12))


func _build_personal_locker() -> void:
	var origin := Vector3(7.2, 0, -5.93)
	var shell := _make_holder(origin, 0)
	_add_collision_box(shell, Vector3(.72, 1.8, .5), Vector3(0,.9,-.25))
	_add_box_to(shell, Vector3(.72,1.8,.025), Vector3(0,.9,-.49), _mat_metal_dark, false)
	for x in [-.35, .35]:
		_add_box_to(shell, Vector3(.02,1.8,.5), Vector3(x,.9,-.25), _mat_metal, false)
	for y in [.06, .76, 1.18, 1.79]:
		_add_box_to(shell, Vector3(.69,.022,.47), Vector3(0,y,-.25), _mat_metal, false)
	_locker_hinge = _make_holder(origin + Vector3(-.36,0,.015), 0)
	_add_box_to(_locker_hinge, Vector3(.706,1.79,.025), Vector3(.36,.9,0), _mat_metal, false)
	_add_box_to(_locker_hinge, Vector3(.03,.13,.04), Vector3(.6,1.05,.025), _mat_metal_light, false)
	for j in 3:
		_add_box_to(_locker_hinge, Vector3(.32,.018,.034), Vector3(.36,1.42+j*.055,0), _mat_dark, false)
	var tag := _add_wall_sign(origin + Vector3(0,1.68,.03), 0, "A. CROWFORD", Vector2(.38,.072), 40,.0011, _mat_paper_aged, WorldPalette.INK)
	tag.reparent(_locker_hinge)
	_locker_action = _make_interactable3d("anna_locker", "PROMPT_LOCKER_OPEN", Interactable3D.InteractionType.TRIGGER, origin + Vector3(0,1,.015), Vector3(.71,1.68,.09))
	_locker_action.reparent(_locker_hinge)
	_add_locker_clothes(shell)
	var bottle := origin + Vector3(.19,1.192,-.085)
	_build_brandy_bottle(bottle)
	_brandy_action = _make_interactable3d("locker_brandy", "PROMPT_BRANDY", Interactable3D.InteractionType.TRIGGER, bottle + Vector3.UP * .105, Vector3(.185,.245,.15))
	_update_brandy_action()


func _add_locker_clothes(root: Node3D) -> void:
	# Folded shirt, loose collar and tie over the shelf edge.
	for i in 3:
		_add_box_to(root, Vector3(.38,.047,.32), Vector3(-.06,.796+i*.044,-.21), _mat_paper, false).rotation.y = .09 - i*.085
	for side: float in [-1, 1]:
		_add_box_to(root, Vector3(.09,.045,.08), Vector3(-.06+side*.052,.926,-.29), _mat_ceramic, false).rotation.z = side*.32
	var tie := _make_material(WorldPalette.BURGUNDY.darkened(.34))
	_add_box_to(root, Vector3(.063,.014,.31), Vector3(.046,.917,-.16), tie, false).rotation.y = .25
	_add_box_to(root, Vector3(.066,.28,.013), Vector3(.1,.78,-.009), tie, false).rotation.z = .1
	_add_box_to(root, Vector3(.047,.047,.013), Vector3(.114,.64,-.009), tie, false).rotation.z = .785
	# Plastic hanger on the rear hook.
	_add_box_to(root, Vector3(.018,.09,.018), Vector3(0,1.656,-.418), _mat_plastic_beige, false)
	_add_box_to(root, Vector3(.04,.014,.07), Vector3(.01,1.70,-.446), _mat_plastic_beige, false)
	for side: float in [-1,1]:
		_add_box_to(root, Vector3(.252,.018,.018), Vector3(.115*side,1.57,-.418), _mat_plastic_beige, false).rotation.z = -.39*side
	_add_box_to(root, Vector3(.47,.015,.016), Vector3(0,1.52,-.418), _mat_plastic_beige, false)
	for i in 2:
		_add_box_to(root, Vector3(.19,.046,.24), Vector3(-.18,1.215+i*.046,-.29), _mat_fabric_cushion, false).rotation.y = -.11*i
	_add_cyl_to(root,.031,.145,Vector3(-.275,1.264,-.1),_mat_plastic_beige)
	_add_cyl_to(root,.032,.043,Vector3(-.275,1.358,-.1),_mat_plastic_dark)
	for i in 4:
		_add_box_to(root, Vector3(.034,.04,.076), Vector3(-.174+i*.029,1.212,-.093), _mat_ceramic, false).rotation.z = .21 if i%2 else -.16
		_add_box_to(root, Vector3(.067,.002,.145), Vector3(.016+i*.015,1.193+i*.002,-.14), _mat_paper_aged if i%2 else _mat_paper, false).rotation.y = i*.66


func _build_brandy_bottle(pos: Vector3) -> void:
	var root := _make_holder(pos, 0)
	var glass := _make_material(WorldPalette.COLD_WHITE, null, 1, .21, .1, WorldPalette.EMISSION_NONE, 0, .17)
	glass.cull_mode = BaseMaterial3D.CULL_BACK
	_add_box_to(root, Vector3(.103,.129,.047), Vector3(0,.065,0), glass, false)
	_add_cone_to(root,.018,.051,.032,Vector3(0,.145,0),glass).scale.z = .48
	_add_cyl_to(root,.016,.035,Vector3(0,.173,0),glass)
	_add_cyl_to(root,.018,.022,Vector3(0,.194,0),_mat_metal_dark)
	_add_cyl_to(root,.0185,.004,Vector3(0,.187,0),_mat_cardboard)
	_brandy_liquid = _add_box_to(root, Vector3(.097,.071,.041), Vector3(0,.04,0), _make_material(WorldPalette.BRANDY, null, 1, .38), false)
	_brandy_liquid.visible = not GameManager.has_flag(GameManager.LOCKER_BRANDY_CONSUMED)
	_add_box_to(root, Vector3(.081,.054,.002), Vector3(0,.095,.024), _mat_paper_aged, false)
	var label := Label3D.new()
	label.text = "LOWMILL\nBRANDY\n200 ml"
	label.pixel_size = .00032
	label.font_size = 39
	label.outline_size = 0
	label.modulate = WorldPalette.INK
	label.position = Vector3(0,.095,.026)
	root.add_child(label)


func _toggle_locker() -> void:
	_locker_open = not _locker_open
	_locker_hinge.rotation.y = -2.25 if _locker_open else 0.0
	_locker_action.prompt_key = "PROMPT_LOCKER_CLOSE" if _locker_open else "PROMPT_LOCKER_OPEN"
	_update_brandy_action()
	if _locker_open:
		_locker_thought("anna_locker")


func _update_brandy_action() -> void:
	_brandy_action.is_active = _locker_open and _brandy_liquid.visible
	_brandy_action._volume.collision_layer = InteractionVolume.INTERACTION_LAYER if _brandy_action.is_active else 0


func _locker_thought(id: String) -> void:
	var lines := _flavor_sequence(id)
	if not lines.is_empty():
		_start_dialogue(lines, Callable())


func _build_lobby() -> void:
	# Reception faces the waiting bench, leaving the entrance aisle clear.
	var desk := Vector3(-1.42, 0, -4.7)
	_make_box(Vector3(0.6, 1.0, 2.4), desk + Vector3.UP * 0.5, _mat_wood)
	_make_box(Vector3(0.68, 0.05, 2.5), desk + Vector3.UP * 1.025, _mat_wood_light, false)
	_add_wall_sign(desk + Vector3(0.3, 0.76, 0), PI * 0.5, "INFORMATION", Vector2(1.0, 0.16), 28, 0.0040, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_chair(desk + Vector3(-0.72, 0, 0), -PI * 0.5)
	var seat := Marker3D.new()
	seat.name = "SecretarySeat"
	seat.position = desk + Vector3(-.72, .49, 0)
	seat.rotation.y = -PI * .5
	add_child(seat)
	_add_crt_monitor(desk + Vector3(0.02, 1.05, 0.45), -PI * 0.5, true)
	_add_desk_phone(desk + Vector3(-0.05, 1.05, -0.48), -PI * 0.5)
	_add_paper_stack(desk + Vector3(-0.08, 1.05, -0.05), 2, false, -PI * 0.5)
	_add_mug(desk + Vector3(-0.16, 1.05, 0.95))
	_add_in_tray(desk + Vector3(0.02, 1.05, -0.94))

	_add_bench(Vector3(2.72, 0, -3.75), PI * 0.5, 1.8, true)
	_add_paper_stack(Vector3(2.72, 0.47, -3.72), 1, true, PI * 0.5)

	# Entrance mat, sickly plant, brochure rack and bin.
	_make_box(Vector3(2.1, .006, .76), Vector3(0, .003, -6.4), _mat_rubber_mat, false)
	_add_plant(Vector3(-2.65, 0, -2.12), .95)
	_add_brochure_rack(Vector3(2.74, 0, -5.32), -PI * .5)
	_add_trash_bin(Vector3(2.64, 0, -6.17), .15, .42)

	# Naming and public information.
	_add_wall_sign(Vector3(0, 2.68, -6.79), 0, "REDFORD POLICE DEPARTMENT", Vector2(2.3, .24), 40, .0032, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_sign(Vector3(0, 2.4, -6.79), 0, "SPECIAL INTERROGATION DIVISION", Vector2(1.9, .17), 26, .0033, _mat_plate, WorldPalette.SIGN_WARM)
	_add_wall_clock(Vector3(-1.72, 2.25, -1.69), PI, 0.16)
	_add_wall_sign(Vector3(1.72, 2.0, -1.69), PI, "ALL VISITORS MUST\nREPORT TO THE DESK", Vector2(1.15, 0.3), 26, 0.0030, _mat_paper_aged, WorldPalette.INK)
	_add_poster(Vector3(-3.1, 1.75, -4.8), PI * 0.5, Vector2(0.68, 0.9), "PUBLIC INFORMATION", "REDFORD POLICE\nDEPARTMENT\n\nEMERGENCY: 911", _mat_plate)
	_add_poster(Vector3(3.1, 1.75, -4.4), -PI * 0.5, Vector2(0.68, 0.9), "CRIME STOPPERS", "REPORT SUSPICIOUS\nACTIVITY\n\nANONYMOUS TIPS", _mat_red_bright)
	_add_fire_alarm(Vector3(1.18, 1.35, -1.7), PI)
	_add_wall_sign(Vector3(1.48, 2.2, -1.28), 0.0, "LOBBY", Vector2(0.55, 0.15), 26, 0.0034, _mat_plate, WorldPalette.SIGN_TEXT)


func _build_fire_escape() -> void:
	_make_box(Vector3(2.3, 0.012, 5.6), Vector3(12.65, 0.006, 1.5), _mat_concrete, false)
	# Utility locker along the west wall.
	_make_box(Vector3(0.3, 0.65, 1.6), Vector3(11.65, 0.325, 2.2), _mat_metal)
	_make_box(Vector3(0.02, 0.52, 0.025), Vector3(11.81, 0.325, 2.2), _mat_dark, false)
	for i in 4:
		_make_box(Vector3(0.02, 0.028, 0.9), Vector3(11.81, 0.28 + i * 0.065, 2.2), _mat_metal_dark, false)
	_make_box(Vector3(0.06, 0.03, 0.12), Vector3(11.82, 0.36, 2.62), _mat_metal_light, false)

	# Improvised ash can by the electrical panel.
	_add_cyl_to(self, 0.12, 0.35, Vector3(12.4, 0.175, 3.9), _mat_metal_dark, false)
	_add_cyl_to(self, 0.13, 0.03, Vector3(12.4, 0.36, 3.9), _mat_metal, false)
	_add_cyl_to(self, 0.1, 0.02, Vector3(12.4, 0.372, 3.9), _mat_paper_aged, false)
	_make_box(Vector3(0.03, 0.008, 0.007), Vector3(12.34, 0.386, 3.86), _mat_paper, false)
	_make_box(Vector3(0.03, 0.008, 0.007), Vector3(12.47, 0.386, 3.95), _mat_paper, false)

	# Pipes, electrical box, extinguisher and caged wall lamp.
	_add_cyl_to(self, 0.045, 2.4, Vector3(11.57, 1.2, 3.55), _mat_metal_dark, false)
	_add_cyl_to(self, 0.035, 2.2, Vector3(11.54, 2.55, 2.1), _mat_metal_dark, false, Vector3(PI * 0.5, 0, 0))
	_make_box(Vector3(0.5, 0.7, 0.14), Vector3(13.15, 1.45, 4.21), _mat_metal_dark, false)
	_make_box(Vector3(0.4, 0.58, 0.02), Vector3(13.15, 1.45, 4.13), _mat_metal, false)
	_make_box(Vector3(0.16, 0.12, 0.01), Vector3(13.15, 1.56, 4.115), _mat_paper_aged, false)
	_make_box(Vector3(0.035, 0.035, 0.015), Vector3(13.14, 1.28, 4.115), _mat_led_red, false)
	_add_fire_extinguisher(Vector3(11.5, 0.98, 3.15), PI * 0.5)
	var wall_light := _make_holder(Vector3(11.53, 2.8, 1.2), PI * 0.5)
	_add_box_to(wall_light, Vector3(0.22, 0.14, 0.08), Vector3(0, 0, 0.04), _mat_metal_dark, false)
	_add_box_to(wall_light, Vector3(0.15, 0.08, 0.02), Vector3(0, 0, 0.09), _mat_tube_on, false)

	# Window frame, blinds half raised and an overcast backdrop beyond the stairs.
	_add_window_frame(Vector3(13.8, 1.4, 2.1), -PI * 0.5, 2.6, 1.8)
	_add_blinds(Vector3(13.72, 2.27, 2.1), -PI * 0.5, 2.54, 0.29)
	_build_service_yard()

	_add_wall_sign(Vector3(12.55, 2.1, 4.28), PI, "FIRE ESCAPE\nAUTHORIZED PERSONNEL ONLY", Vector2(1.4, 0.34), 22, 0.0030, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_exit_sign(Vector3(11.08, 2.45, 0.0), -PI * 0.5)
	_add_exit_sign(Vector3(11.52, 2.45, 0.0), PI * 0.5)

	_build_exterior_stairs()


func _build_service_yard() -> void:
	# Continue the facade below and above the playable floor.
	for y: float in [-5.0, 8.0]:
		_make_box(Vector3(0.4, 10, 6), Vector3(14, y, 1.5), _mat_concrete, false)
	for z: float in [-6.5, 9.5]:
		_make_box(Vector3(0.4, 23, 10), Vector3(14, 1.5, z), _mat_concrete, false)
	_make_box(Vector3(40, 0.2, 60), Vector3(22, -7, 0), _mat_concrete, false)
	for i in 6:
		_make_box(Vector3(4.5, 0.012, 0.09), Vector3(17, -6.895, -6 + 2.5 * i), _mat_paper_shade, false)
	# Low factory rooflines, steel sash windows and distant stacks.
	for i in 5:
		var z := -16.0 + i * 8.0
		var roof := 1.6 + (i * 3 % 5) * 0.85
		var x := 28.0 + (i % 2) * 2.5
		_make_box(Vector3(6, roof + 7, 8), Vector3(x, (roof - 7) * 0.5, z), _mat_concrete, false)
		_make_box(Vector3(6.2, 0.22, 8), Vector3(x, roof, z), _mat_metal_dark, false)
		for level in 2:
			var y := roof - 1.6 - level * 3.1
			_make_box(Vector3(0.1, 1.4, 6.8), Vector3(x - 3, y, z), _mat_metal_dark, false)
			for pane in 4:
				_make_box(Vector3(0.03, 1.15, 1.5), Vector3(x - 3.06, y, z - 2.55 + pane * 1.7), _mat_overcast if (pane + i + level) % 4 == 0 else _mat_metal, false)
	for z: float in [-5.0, -2.7, 9.0]:
		_add_cyl_to(self, 0.64, 15, Vector3(33, 5, z), _mat_metal)
	for z: float in [-19.0, 19.0]:
		_make_box(Vector3(14, 12, 4), Vector3(20, -1, z), _mat_concrete, false)
		_make_box(Vector3(14, 0.28, 4.2), Vector3(20, 5, z), _mat_metal_dark, false)


func _build_exterior_stairs() -> void:
	# Two parallel runs behind the locked door. The outer one passes the window.
	var painted_steel := _make_world_material(WorldPalette.STEEL, _mat_concrete.albedo_texture, 0.6, 0.88, 0.12)
	for level in 3:
		var y := -1.6 * level
		var turn := level == 1
		var z := 4.35 if turn else -0.15
		var edge := z + (0.75 if turn else -0.75)
		_make_box(Vector3(2.8, 0.16, 1.5), Vector3(15.6, y - 0.08, z), painted_steel, false)
		for x: float in [14.25, 15.6, 16.95]:
			_make_box(Vector3(0.05, 1.1, 0.05), Vector3(x, y + 0.52, edge), _mat_metal_dark, false)
		for h: float in [0.53, 1.06]:
			_make_box(Vector3(2.75, 0.045, 0.045), Vector3(15.6, y + h, edge), _mat_metal_dark, false)
			_make_box(Vector3(0.045, 0.045, 1.5), Vector3(16.95, y + h, z), _mat_metal_dark, false)
			if not turn:
				var guard_x := 14.9 if level == 0 else 16.3
				_make_box(Vector3(1.3, 0.045, 0.045), Vector3(guard_x, y + h, 0.6), _mat_metal_dark, false)
		for anchor: float in [z - 0.58, z + 0.58]:
			_make_box(Vector3(2.65, 0.12, 0.1), Vector3(15.5, y - 0.22, anchor), _mat_metal_dark, false)
			_make_box(Vector3(2.9, 0.1, 0.09), Vector3(15.45, y - 0.97, anchor), _mat_metal_dark, false, Vector3(0, 0, 0.52))
	_build_stair_flight(Vector3(16.3, 0, 0.6), 1.0, painted_steel)
	_build_stair_flight(Vector3(14.9, -1.6, 3.6), -1.0, painted_steel)
	_add_omni(Vector3(16, 2.5, 2), WorldPalette.LIGHT_DAYLIGHT, 3.2, 7, false)


func _build_stair_flight(start: Vector3, direction: float, steel: Material) -> void:
	const COUNT := 10
	var span := Vector3(0, -1.6, direction * 3.0)
	var angle := Vector3(atan2(1.6 * direction, 3.0), 0, 0)
	for i in COUNT:
		var tread := start + span * ((i + 0.5) / COUNT)
		_make_box(Vector3(1.28, 0.055, 0.29), tread, steel, false)
	for side: float in [-0.65, 0.65]:
		var base := start + Vector3.RIGHT * side
		for h: float in [-0.09, 0.53, 1.06]:
			var thickness := 0.2 if h < 0 else 0.045
			_make_box(Vector3(0.05, thickness, span.length()), base + span * 0.5 + Vector3.UP * h, _mat_metal_dark, false, angle)
		for i in 4:
			_make_box(Vector3(0.05, 1.2, 0.05), base + span * (i / 3.0) + Vector3.UP * 0.48, _mat_metal_dark, false)


func _build_lights() -> void:
	var cold := WorldPalette.LIGHT_FLUORESCENT
	var cold_dim := WorldPalette.LIGHT_FLUORESCENT_DIM
	var warm := WorldPalette.LIGHT_WARM
	var corridor_xs := [-13.25, -9.0, -4.5, 0.0, 4.5, 9.0]
	var corridor_energy := [.78, 1.0, 0.7, 1.05, 0.75, 1.0]
	for i in corridor_xs.size():
		var x: float = corridor_xs[i]
		_add_troffer(Vector3(x, ROOM_H - 0.02, 0.0), Vector2(2.2, 0.5), 0.0, true)
		_add_omni(Vector3(x, ROOM_H - 0.28, 0.0), cold, corridor_energy[i], 4.0 if x < -12 else 7.0, x in [0.0, -9.0, -13.25])
	_add_troffer(Vector3(-10.05, 2.98, -3.95), Vector2(1.45, .55), 0, true)
	_add_omni(Vector3(-10.05, 2.7, -3.95), cold, 1.1, 5.3, true)
	_add_spot(Vector3(-10.88, 1.11, -4.64), Vector3(-10.7, .8, -4.45), WorldPalette.LIGHT_DESK, .65, 1.2, 55, false)
	_add_troffer(Vector3(-17, 2.98, 0), Vector2(1.25, .47), PI * .5, true)
	_add_omni(Vector3(-17, 2.69, 0), cold, 1.15, 4.5, true)

	for tube: Vector3 in [Vector3(-9.35, 2.98, 3.24), Vector3(-8.55, 2.98, 6.95), Vector3(-12.45, 2.98, 6.95)]:
		_add_troffer(tube, Vector2(1.2, .6), 0, true)
		_add_omni(tube - Vector3.UP * .28, cold_dim, .86, 4.55, true)
	_add_spot(ANNA_DESK + Vector3(.7, .28, -.05), ANNA_DESK + Vector3(.5, 0, .15), WorldPalette.LIGHT_DESK, .47, 1.3, 54, false)
	for passage: Vector3 in [Vector3(0.3, 2.98, 3.1), Vector3(10.05, 2.98, 5.25)]:
		_add_troffer(passage, Vector2(1.05, 0.36), PI * 0.5)
		_add_spot(passage - Vector3.UP * 0.1, passage - Vector3.UP * 2.8, cold, 2.4, 4.2, 56, true)

	# Break room.
	_add_troffer(Vector3(-3.7, ROOM_H - 0.02, 4.6), Vector2(1.2, 0.6), 0.0, true)
	_add_omni(Vector3(-3.7, ROOM_H - 0.3, 4.6), cold, 0.85, 6.2, false)
	_add_omni(Vector3(-1.55, 1.65, 4.0), warm, 0.65, 2.4, false)
	_add_omni(Vector3(-4.72, 1.25, 6.5), WorldPalette.VENDING_GLOW, 0.45, 1.9, false)

	# Observation: dim ambient and CRT glow on the console.
	_add_troffer(Vector3(3.3, ROOM_H - 0.02, 2.9), Vector2(1.0, 0.5), 0.0, true)
	_add_omni(Vector3(3.3, ROOM_H - 0.3, 2.9), cold_dim, 0.55, 5.2, false)
	_add_omni(Vector3(2.5, 1.2, 3.5), WorldPalette.LIGHT_CRT, 0.65, 2.5, false)
	_add_omni(Vector3(5.3, 1.1, 2.9), WorldPalette.LIGHT_CRT, 0.4, 1.9, false)

	# Interrogation 101: harsh pendant pool with a weak cold fill for readability.
	_add_spot(Vector3(2.0, 2.43, 6.5), Vector3(2.0, 0.78, 6.5), WorldPalette.LIGHT_INTERROGATION, 4.6, 6.5, 46.0, true)
	_add_omni(Vector3(0.1, 2.6, 7.8), cold_dim, 1.0, 5.5, false)
	_add_omni(Vector3(3.9, 2.5, 5.1), cold_dim, 0.55, 4.5, false)

	# Interrogation 102: dim ceiling tube and a floor lamp in the corner.
	_add_troffer(Vector3(7.75, ROOM_H - 0.02, 4.6), Vector2(1.0, 0.5), 0.0, true)
	_add_omni(Vector3(7.75, ROOM_H - 0.3, 4.6), cold_dim, 0.6, 5.2, false)
	_add_omni(Vector3(8.35, 1.45, 6.45), warm, 1.4, 5.2, true)

	# Lobby.
	for x in [-1.45, 1.45, 5.55, 8.85]:
		_add_troffer(Vector3(x, ROOM_H - .02, -4.25), Vector2(1.1, .55), PI * .5, true)
		_add_omni(Vector3(x, ROOM_H - .3, -4.25), cold, .83, 5.0, true)
	_add_omni(Vector3(7.2, 1.68, -5.37), cold_dim, .44, 1.9, false)
	_add_omni(Vector3(0.0, 1.4, -5.0), cold_dim, 0.35, 2.4, false)

	# Fire escape: grey window daylight and a weak wall fixture.
	_add_spot(Vector3(13.6, 2.2, 2.0), Vector3(11.8, 0.8, 2.0), WorldPalette.LIGHT_DAYLIGHT, 2.4, 8.0, 55.0, true)
	_add_omni(Vector3(12.8, 2.0, 2.0), WorldPalette.LIGHT_DAYLIGHT, 0.6, 4.5, false)
	_add_omni(Vector3(11.85, 2.72, 1.2), cold_dim, 0.45, 3.6, false)


func _build_atmosphere() -> void:
	_add_fog_volume(Vector3(-1.75, 1.4, 0.0), Vector3(26, 2.8, 2.8), 0.02)
	_add_fog_volume(Vector3(12.6, 1.4, 1.8), Vector3(2.6, 2.8, 5.6), 0.05)


func _build_audio_zones() -> void:
	_add_audio_zone(Vector3(-1.75, 1.4, 0.0), Vector3(26.3, 2.8, 3.0), "corridor", 0.75, 0.3, 20000.0)
	_add_audio_zone(Vector3(-10.05, 1.4, -3.95), Vector3(4.7, 2.8, 4.5), "greenway", .35, .55, 9000)
	_add_audio_zone(Vector3(-17, 1.4, 0), Vector3(3.6, 2.8, 3.2), "interrogation_three", .15, .8, 7000)
	_add_audio_zone(Vector3(-9.075, 1.4, 3), Vector3(5.45, 2.8, 2.8), "office", .35, .55, 9000)
	_add_audio_zone(Vector3(-10.575, 1.4, 6.9), Vector3(8.45, 2.8, 5), "office", .35, .55, 9000)
	_add_audio_zone(Vector3(-3.7, 1.4, 4.4), Vector3(5.0, 2.8, 5.8), "breakroom", 0.3, 0.6, 11000.0)
	_add_audio_zone(Vector3(3.7, 1.4, 3.0), Vector3(4.2, 2.8, 3.0), "observation", 0.25, 0.6, 12000.0)
	_add_audio_zone(Vector3(1.75, 1.4, 6.5), Vector3(5.4, 2.8, 4.0), "interrogation_one", 0.15, 0.8, 7000.0)
	_add_audio_zone(Vector3(7.5, 1.4, 4.5), Vector3(2.6, 2.8, 5.8), "interrogation_two", 0.2, 0.75, 8000.0)
	_add_audio_zone(Vector3(12.6, 1.4, 1.8), Vector3(2.6, 2.8, 5.6), "fire_escape", 0.9, 0.15, 20000.0)
	_add_audio_zone(Vector3(0, 1.4, -4.25), Vector3(6.2, 2.8, 5.1), "lobby", .7, .3, 16000.0)
	_add_audio_zone(Vector3(7.2, 1.4, -4.08), Vector3(6.8, 2.8, 4.75), "locker_room", .45, .45, 13000.0)


func _build_interactables() -> void:
	_make_interactable3d("board", "PROMPT_BOARD", Interactable3D.InteractionType.INSPECT, Vector3(-10.45, 1.65, 9.31), Vector3(3.6, 2, .17))
	_make_interactable3d("office_cabinet", "PROMPT_CABINET", Interactable3D.InteractionType.INSPECT, Vector3(-13.95, .76, 4.77), Vector3(1.25, 1.4, .69))
	_make_interactable3d("coffee", "PROMPT_COFFEE", Interactable3D.InteractionType.TRIGGER, Vector3(-1.5, 1.0, 4.0), Vector3(0.9, 1.6, 1.2))
	_make_interactable3d("vending", "PROMPT_VENDING", Interactable3D.InteractionType.TRIGGER, Vector3(-4.6, 1.0, 7.0), Vector3(1.0, 1.8, 0.8))
	_make_interactable3d("sink", "PROMPT_SINK", Interactable3D.InteractionType.TRIGGER, Vector3(-3.6, 1.0, 7.0), Vector3(1.2, 1.4, 0.8))
	_make_interactable3d("sofa", "PROMPT_SOFA", Interactable3D.InteractionType.TRIGGER, Vector3(-5.5, 0.8, 4.2), Vector3(0.9, 1.2, 2.6))
	_make_interactable3d("equipment", "PROMPT_EQUIPMENT", Interactable3D.InteractionType.INSPECT, Vector3(3.2, 0.9, 4.1), Vector3(3.0, 1.0, 0.8))
	var weller := _make_interactable3d("weller", "PROMPT_WELLER", Interactable3D.InteractionType.INSPECT, WELLER_FEET + Vector3.UP, Vector3(1, 2, .76))
	weller.highlight_root = null
	_make_interactable3d("int1_table", "PROMPT_INT1_TABLE", Interactable3D.InteractionType.TRIGGER, Vector3(2.0, 0.9, 6.5), Vector3(1.8, 1.0, 0.9))
	_make_interactable3d("int2_table", "PROMPT_INT2_TABLE", Interactable3D.InteractionType.TRIGGER, Vector3(6.9, 0.8, 3.0), Vector3(1.3, 1.0, 0.8))
	_make_interactable3d("water", "PROMPT_WATER", Interactable3D.InteractionType.TRIGGER, Vector3(-3.4, 0.8, -1.05), Vector3(0.8, 1.4, 0.8))
	_make_interactable3d("notice", "PROMPT_NOTICE", Interactable3D.InteractionType.TRIGGER, Vector3(-8.0, 1.8, -1.2), Vector3(2.4, 1.4, 0.6))
	_make_interactable3d("duty", "PROMPT_DUTY", Interactable3D.InteractionType.TRIGGER, Vector3(-1.42, 1, -4.7), Vector3(.75, 1.3, 2.4))
	_make_interactable3d("fire_escape", "PROMPT_FIRE", Interactable3D.InteractionType.TRIGGER, Vector3(12.6, 1.2, 2.0), Vector3(2.0, 1.8, 3.0))
	if not GameManager.has_case_file:
		var pickup := CaseFilePickup.new()
		pickup.name = "CaseFilePickup"
		pickup.position = WELLER_DESK + Vector3(.66, 0, .12)
		add_child(pickup)
	if not GameManager.has_flag(MentholGumPickup.FLAG_TAKEN):
		var gum := MentholGumPickup.new()
		gum.name = "MentholGumPickup"
		gum.position = ANNA_DESK + Vector3(-.73, 0, .32)
		add_child(gum)


func _document_sequence(id: String, chapter: String = "chapter1") -> Array:
	var lines: Array[DialogueLine] = []
	var document := DocumentLibrary.load_document(id, chapter)
	if document == null:
		lines.append(_flavor_line({"speaker": "", "text": tr("DOCUMENT_MISSING"), "internal": false}))
		return lines
	var title := document.get_title()
	var body := document.get_body()
	var paragraphs := body.split("\n\n", false)
	if paragraphs.is_empty():
		lines.append(_flavor_line({"speaker": title, "text": body}))
	else:
		for paragraph in paragraphs:
			lines.append(_flavor_line({"speaker": title, "text": String(paragraph)}))
	return lines


func _flavor_sequence(interact_id: String) -> Array:
	var lines: Array[DialogueLine] = []
	for entry in LocalizationManager.get_office_flavor(interact_id):
		if entry is Dictionary:
			lines.append(_flavor_line(entry))
	return lines


func _flavor_line(entry: Dictionary) -> DialogueLine:
	return DialogueLine.from_entry(entry)


func _start_dialogue(lines: Array, on_finish: Callable, restore_control := true) -> void:
	_open_dialogue(on_finish, restore_control).play(lines)


func _open_dialogue(on_finish: Callable, restore_control: bool) -> VNBox:
	if is_instance_valid(_vnbox):
		_vnbox.interrupt()
	if _prompt_tween != null and _prompt_tween.is_valid():
		_prompt_tween.kill()
	_prompt.visible = false
	_vnbox = VNBox.new()
	_vnbox.theme = ThemeManager.get_theme()
	_ui_layer.add_child(_vnbox)
	_vnbox.enter_world_dialogue(player, _billboards, restore_control, func(): _vnbox = null, on_finish)
	return _vnbox


func _start_ink_dialogue(path: String, on_finish: Callable, restore_control := true) -> void:
	var manager := InkStorySession.new()
	if not manager.load_script(path):
		_show_toast(tr("DOCUMENT_MISSING"))
		return
	_open_dialogue(on_finish.bind(manager), restore_control).play_session(manager)


func _build_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 50
	add_child(_ui_layer)

	var energy := EnergyMeter.new()
	energy.position = Vector2(24, 20)
	var hud := ThemeManager.add_frame(_ui_layer, ThemeManager.Layout.HUD)
	hud.add_child(energy)
	energy.set_energy(GameManager.player_energy)
	_energy_meter = energy
	GameManager.energy_changed.connect(_on_energy_changed)

	_prompt = Label.new()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.theme = ThemeManager.get_theme()
	_prompt.theme_type_variation = UITheme.PROMPT
	_prompt.anchor_left = 0.0
	_prompt.anchor_right = 1.0
	_prompt.anchor_top = 1.0
	_prompt.anchor_bottom = 1.0
	_prompt.offset_top = -110
	_prompt.offset_bottom = -78
	_prompt.visible = false
	hud.add_child(_prompt)

	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.theme = ThemeManager.get_theme()
	_toast.theme_type_variation = UITheme.HUD
	_toast.modulate = UIPalette.with_alpha(UIPalette.DISCOVERY_ACCENT, 0.0)
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.anchor_top = 0.0
	_toast.anchor_bottom = 0.0
	_toast.offset_top = 56
	_toast.offset_bottom = 84
	hud.add_child(_toast)



func _on_energy_changed(value: int) -> void:
	if _energy_meter != null:
		_energy_meter.set_energy(value)


func _show_toast(text: String) -> void:
	_toast.text = text
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.8)


func _build_hangover() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var overlay := ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/hangover.gdshader")
	material.set_shader_parameter("intensity", 1.0)
	overlay.material = material
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tween := create_tween()
	tween.tween_method(func(value: float): material.set_shader_parameter("intensity", value), 1.0, 0.0, 5.0)
	# A zero-intensity screen shader still copies and samples the entire frame.
	tween.tween_callback(layer.queue_free)


func _wall_x(z: float, x1: float, x2: float, thickness: float, material: Material, openings: Array) -> void:
	var opens := openings.duplicate()
	opens.sort_custom(func(a, b): return float(a.get("a", 0.0)) < float(b.get("a", 0.0)))
	var cursor := x1
	for opening in opens:
		var a := float(opening.get("a", x1))
		var b := float(opening.get("b", x2))
		var bottom := float(opening.get("bottom", 0.0))
		var top := float(opening.get("top", ROOM_H))
		if a > cursor:
			_wall_box(Vector3(a - cursor, ROOM_H, thickness), Vector3((cursor + a) * 0.5, ROOM_H * 0.5, z), material)
		if bottom > 0.0:
			_wall_box(Vector3(b - a, bottom, thickness), Vector3((a + b) * 0.5, bottom * 0.5, z), material)
		if top < ROOM_H:
			_wall_box(Vector3(b - a, ROOM_H - top, thickness), Vector3((a + b) * 0.5, (top + ROOM_H) * 0.5, z), material)
		cursor = b
	if cursor < x2:
		_wall_box(Vector3(x2 - cursor, ROOM_H, thickness), Vector3((cursor + x2) * 0.5, ROOM_H * 0.5, z), material)


func _wall_z(x: float, z1: float, z2: float, thickness: float, material: Material, openings: Array) -> void:
	var opens := openings.duplicate()
	opens.sort_custom(func(a, b): return float(a.get("a", 0.0)) < float(b.get("a", 0.0)))
	var cursor := z1
	for opening in opens:
		var a := float(opening.get("a", z1))
		var b := float(opening.get("b", z2))
		var bottom := float(opening.get("bottom", 0.0))
		var top := float(opening.get("top", ROOM_H))
		if a > cursor:
			_wall_box(Vector3(thickness, ROOM_H, a - cursor), Vector3(x, ROOM_H * 0.5, (cursor + a) * 0.5), material)
		if bottom > 0.0:
			_wall_box(Vector3(thickness, bottom, b - a), Vector3(x, bottom * 0.5, (a + b) * 0.5), material)
		if top < ROOM_H:
			_wall_box(Vector3(thickness, ROOM_H - top, b - a), Vector3(x, (top + ROOM_H) * 0.5, (a + b) * 0.5), material)
		cursor = b
	if cursor < z2:
		_wall_box(Vector3(thickness, ROOM_H, z2 - cursor), Vector3(x, ROOM_H * 0.5, (cursor + z2) * 0.5), material)


func _wall_box(size: Vector3, pos: Vector3, material: Material) -> void:
	var holder := _make_holder(pos)
	_add_collision_box(holder, size, Vector3.ZERO)
	# Split the visible wall at the paint line, including the exposed ends.
	var bottom := pos.y - size.y * 0.5
	var lower := clampf(1.04 - bottom, 0.0, size.y) if material != _mat_concrete else 0.0
	var upper := size.y - lower
	if lower > 0.0:
		_add_box_to(holder, Vector3(size.x, lower, size.z), Vector3.DOWN * upper * 0.5, _mat_wall_lower, false)
	if upper > 0.0:
		_add_box_to(holder, Vector3(size.x, upper, size.z), Vector3.UP * lower * 0.5, material, false)
	var occluder := OccluderInstance3D.new()
	var box_occluder := BoxOccluder3D.new()
	box_occluder.size = size
	occluder.occluder = box_occluder
	holder.add_child(occluder)


func _add_door(interact_id: String, pos: Vector3, rotation_y: float, sign_text := "") -> void:
	var door := Door3D.new()
	door.interact_id = interact_id
	door.locked = interact_id in ["door:entrance", "door:outside_stairs", "door:personnel", "door:restroom"]
	if interact_id == "door:int3":
		door.name = "Interview103Door"
	elif interact_id == "door:greenway":
		door.name = "GreenwayDoor"
	door.width = DOOR_W
	door.double_leaf = interact_id == "door:entrance"
	door.height = 2.15
	door.sign_text = sign_text
	door.position = pos
	door.rotation.y = rotation_y
	add_child(door)
	var frame := _make_holder(pos, rotation_y)
	var depth := T_INT if is_equal_approx(pos.z, 1.5) or interact_id == "door:int2" else T_THICK
	# The inner lip covers the wall ends; the posts stop below the lintel.
	var post_height := DOOR_H - 0.045
	var frame_depth := depth + 0.06
	var span := door.width * (2 if door.double_leaf else 1)
	var post := .105 if door.double_leaf else .063
	for side: float in [-1, 1]:
		_add_box_to(frame, Vector3(post, post_height, frame_depth), Vector3(side * ((span + post) * .5 - .008), post_height * .5, 0), _mat_metal_dark, false)
	_add_box_to(frame, Vector3(span + 2 * post - .016, .06, frame_depth), Vector3(0, post_height + .03, 0), _mat_metal_dark, false)


func _add_one_way_glass(pos: Vector3, size: Vector2, rotation_y: float) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = quad
	mesh_instance.material_override = _mat_one_way
	mesh_instance.position = pos
	mesh_instance.rotation.y = rotation_y
	add_child(mesh_instance)
	_add_glass_collision(pos, size, rotation_y)


func _add_plain_glass(pos: Vector3, size: Vector2, rotation_y: float) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = quad
	var pane := _mat_glass.duplicate() as StandardMaterial3D
	pane.albedo_color.a = 0.09
	pane.metallic_specular = 0.05
	pane.roughness = 0.45
	mesh_instance.material_override = pane
	mesh_instance.position = pos
	mesh_instance.rotation.y = rotation_y
	add_child(mesh_instance)
	_add_glass_collision(pos, size, rotation_y)


func _add_glass_collision(pos: Vector3, size: Vector2, rotation_y: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y, 0.06)
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	body.rotation.y = rotation_y
	add_child(body)


func _add_chair(pos: Vector3, rotation_y: float) -> void:
	_make_chair(pos, rotation_y)


func _make_chair(pos: Vector3, rotation_y: float) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rotation_y
	add_child(holder)
	_add_box_to(holder, Vector3(0.46, 0.055, 0.46), Vector3(0, 0.45, 0), _mat_plastic_dark, false)
	_add_box_to(holder, Vector3(0.44, 0.012, 0.4), Vector3(0, 0.485, 0), _mat_fabric_cushion, false)
	_add_box_to(holder, Vector3(0.44, 0.5, 0.055), Vector3(0, 0.76, 0.225), _mat_plastic_dark, false)
	_add_box_to(holder, Vector3(0.38, 0.04, 0.05), Vector3(0, 0.99, 0.24), _mat_metal_dark, false)
	for sx in [-0.215, 0.215]:
		_add_box_to(holder, Vector3(0.035, 0.5, 0.035), Vector3(sx, 0.7, 0.23), _mat_metal_dark, false)
		_add_box_to(holder, Vector3(0.04, 0.04, 0.36), Vector3(sx, 0.68, 0.06), _mat_metal_dark, false)
	_add_cyl_to(holder, 0.04, 0.36, Vector3(0, 0.25, 0), _mat_metal, false)
	_add_box_to(holder, Vector3(0.46, 0.035, 0.05), Vector3(0, 0.045, 0), _mat_metal_dark, false)
	_add_box_to(holder, Vector3(0.05, 0.035, 0.46), Vector3(0, 0.045, 0), _mat_metal_dark, false)
	_add_collision_box(holder, Vector3(0.46, 0.95, 0.5), Vector3(0, 0.475, 0.01))


func _add_omni(pos: Vector3, color: Color, energy: float, light_range: float, shadows: bool) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = shadows
	add_child(light)


func _add_spot(pos: Vector3, target: Vector3, color: Color, energy: float, light_range: float, angle: float, shadows: bool) -> void:
	var light := SpotLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.spot_range = light_range
	light.spot_angle = angle
	light.shadow_enabled = shadows
	add_child(light)
	var direction := (target - pos).normalized()
	var up := Vector3.UP
	if absf(direction.dot(Vector3.UP)) > 0.99:
		up = Vector3.FORWARD
	light.look_at_from_position(pos, target, up)


func _add_fog_volume(pos: Vector3, size: Vector3, density: float) -> void:
	var volume := FogVolume.new()
	volume.position = pos
	volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	volume.size = size
	var fog := FogMaterial.new()
	fog.density = density
	fog.albedo = WorldPalette.FOG_VOLUME
	volume.material = fog
	add_child(volume)


func _add_audio_zone(pos: Vector3, size: Vector3, zone: String, room_size: float, damping: float, cutoff: float) -> void:
	var area := AudioZone3D.new()
	area.zone_name = zone
	area.reverb_room_size = room_size
	area.reverb_damping = damping
	area.lowpass_cutoff = cutoff
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	area.add_child(shape)
	area.position = pos
	add_child(area)


func _make_box(size: Vector3, pos: Vector3, material: Material, collide := true, rot := Vector3.ZERO) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation = rot
	add_child(holder)
	_add_box_to(holder, size, Vector3.ZERO, material, collide)
	return holder


func _add_box_to(parent: Node3D, size: Vector3, pos: Vector3, material: Material, collide := true) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	holder.add_child(mesh_instance)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		holder.add_child(body)
	return holder


func _add_cyl_to(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, collide := false, rot := Vector3.ZERO) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation = rot
	parent.add_child(holder)
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	holder.add_child(mesh_instance)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = radius
		cyl.height = height
		shape.shape = cyl
		body.add_child(shape)
		holder.add_child(body)
	return holder


func _make_interactable3d(id: String, prompt_key: String, kind: int, pos: Vector3, size: Vector3) -> Interactable3D:
	var area: Interactable3D
	if kind == Interactable3D.InteractionType.INSPECT:
		var inspect := InspectInteractable3D.new()
		inspect.on_inspect = Callable(self, "_handle_interact").bind(id, prompt_key)
		area = inspect
	else:
		var trigger := TriggerInteractable3D.new()
		trigger.on_trigger = Callable(self, "_handle_interact").bind(id, prompt_key)
		area = trigger
	area.name = "Interact_" + id
	area.prompt_key = prompt_key
	area.position = pos
	area.interaction_size = size
	area.highlight_root = self
	add_child(area)
	return area


func _make_material(color: Color, tex: Texture2D = null, uv_scale: float = 1.0, roughness: float = 0.9, metallic: float = 0.0, emission: Color = WorldPalette.EMISSION_NONE, emission_energy: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if tex != null:
		material.albedo_texture = tex
		material.texture_repeat = true
		material.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	if emission_energy > 0.0:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = emission_energy
	if alpha < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.albedo_color.a = alpha
	return material


func _make_world_material(color: Color, tex: Texture2D, scale_per_meter: float, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if tex != null:
		material.albedo_texture = tex
		material.texture_repeat = true
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3(scale_per_meter, scale_per_meter, scale_per_meter)
	return material


func _make_emissive(color: Color, energy: float) -> StandardMaterial3D:
	return _make_material(color, null, 1.0, 0.4, 0.0, color, energy)


func _make_tile_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 12
	noise.frequency = 0.05
	for y in size:
		for x in size:
			var tile_x := int(x / 32)
			var tile_y := int(y / 32)
			var tile_shade := 0.78 + 0.055 * float((tile_x * 3 + tile_y * 5) % 4)
			var color := WorldPalette.TEX_LOW.lerp(WorldPalette.TEX_HI, tile_shade)
			var wear := (noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			color = color.darkened(wear * 0.12)
			if x % 32 == 0 or y % 32 == 0:
				color = WorldPalette.TEX_DEEP
			elif (x % 32 == 1 or y % 32 == 1) and wear < 0.35:
				color = color.darkened(0.2)
			img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)


func _make_plaster_texture() -> ImageTexture:
	var size := 128
	var blotch := FastNoiseLite.new()
	blotch.seed = 21
	blotch.frequency = 0.045
	var grain := FastNoiseLite.new()
	grain.seed = 5
	grain.frequency = 0.4
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var large := (blotch.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var fine := (grain.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var color := WorldPalette.TEX_MID.lerp(WorldPalette.TEX_HI, 0.35 + large * 0.5)
			color = color.lerp(WorldPalette.TEX_LOW, fine * 0.12)
			img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)


func _make_wood_texture() -> ImageTexture:
	var size := 128
	var grain := FastNoiseLite.new()
	grain.seed = 7
	grain.frequency = 0.06
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var value := (grain.get_noise_2d(float(x) * 0.35, float(y) * 2.2) + 1.0) * 0.5
			var streak := (grain.get_noise_2d(float(x) * 1.4, float(y) * 0.15 + 40.0) + 1.0) * 0.5
			var color := WorldPalette.TEX_LOW.lerp(WorldPalette.TEX_HI, 0.3 + value * 0.55)
			color = color.lerp(WorldPalette.TEX_MID, streak * 0.25)
			img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)


func _make_concrete_texture() -> ImageTexture:
	var size := 128
	var noise := FastNoiseLite.new()
	noise.seed = 33
	noise.frequency = 0.07
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var value := (noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var speck := (noise.get_noise_2d(float(x) * 3.1, float(y) * 3.1) + 1.0) * 0.5
			var color := WorldPalette.TEX_MID.lerp(WorldPalette.TEX_HI, 0.25 + value * 0.6)
			color = color.lerp(WorldPalette.TEX_LOW, speck * 0.25)
			img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)


func _make_carpet_texture() -> ImageTexture:
	var size := 128
	var noise := FastNoiseLite.new()
	noise.seed = 44
	noise.frequency = 0.35
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var value := (noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			var color := WorldPalette.TEX_LOW.lerp(WorldPalette.TEX_HI, 0.3 + value * 0.5)
			img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)


func _make_ceiling_texture() -> ImageTexture:
	var size := 128
	var noise := FastNoiseLite.new()
	noise.seed = 61
	noise.frequency = 0.25
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var tile_x := int(x / 64)
			var tile_y := int(y / 64)
			var tile_shade := 0.66 + 0.09 * float((tile_x + tile_y * 2) % 2)
			var color := WorldPalette.TEX_LOW.lerp(WorldPalette.TEX_HI, tile_shade)
			var speck := (noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			color = color.darkened(speck * 0.05)
			if x % 64 == 0 or y % 64 == 0:
				color = WorldPalette.TEX_DEEP
			img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)


func _add_character_sprite(character_id: String, ground_position: Vector3) -> void:
	var character := CharacterDatabase.get_character(character_id)
	if character == null:
		return
	var sprite := Sprite3D.new()
	_billboards[character_id] = sprite
	sprite.texture = character.sprite_texture if character.sprite_texture != null else _make_char_texture(character.sprite_color)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.pixel_size = character.sprite_pixel_size
	sprite.position = ground_position + Vector3(0, character.sprite_ground_offset, 0)
	add_child(sprite)


func _make_char_texture(base: Color) -> ImageTexture:
	var img := Image.create(64, 96, false, Image.FORMAT_RGBA8)
	img.fill(WorldPalette.CLEAR)
	for y in range(6, 38):
		for x in range(16, 48):
			var dx := x - 32
			var dy := y - 22
			if dx * dx + dy * dy <= 196:
				img.set_pixel(x, y, base.lightened(0.25))
	for y in range(38, 94):
		for x in range(12, 52):
			img.set_pixel(x, y, base)
	return ImageTexture.create_from_image(img)


func _build_architecture_dressing() -> void:
	# Baseboards along the corridor.
	for span: Vector2 in [Vector2(-14.8, -14.2), Vector2(-13.2, -10.6), Vector2(-9.6, -1)]:
		_add_baseboard_x(-1.3, span.x, span.y, 1)
		_add_rail_x(-1.3, span.x, span.y, 1)
	for span: Vector2 in [Vector2(-14.8, -14), Vector2(-13, -9.5)]:
		_add_baseboard_x(1.4, span.x, span.y, -1)
		_add_rail_x(1.4, span.x, span.y, -1)
	for span: Vector2 in [Vector2(-1.3, -.5), Vector2(.5, 1.4)]:
		_add_baseboard_z(-14.8, span.x, span.y, 1)
		_add_rail_z(-14.8, span.x, span.y, 1)
	_add_baseboard_z(-12.4, -6.2, -1.7, 1)
	_add_baseboard_z(-7.7, -6.2, -1.7, -1)
	_add_baseboard_x(-6.2, -12.4, -7.7, 1)
	_add_baseboard_x(-1.7, -12.4, -10.6, -1)
	_add_baseboard_x(-1.7, -9.6, -7.7, -1)
	_add_baseboard_z(-18.8, -1.6, 1.6, 1)
	_add_baseboard_z(-15.2, -1.6, -.5, -1)
	_add_baseboard_z(-15.2, .5, 1.6, -1)
	_add_baseboard_x(-1.6, -18.8, -15.2, 1)
	_add_baseboard_x(1.6, -18.8, -15.2, -1)
	_add_baseboard_x(-1.3, 1.0, 6.7, 1.0)
	_add_baseboard_x(-1.3, 7.7, 11.3, 1.0)
	_add_baseboard_x(1.4, -8.5, -5.5, -1.0)
	_add_baseboard_x(1.4, -4.5, -0.775, -1.0)
	_add_baseboard_x(1.4, 1.375, 2.5, -1.0)
	_add_baseboard_x(1.4, 3.5, 9.025, -1.0)
	# Corridor chair rail.
	_add_rail_x(-1.3, 1.0, 6.7, 1.0)
	_add_rail_x(-1.3, 7.7, 11.3, 1.0)
	_add_rail_x(1.4, -8.5, -5.5, -1.0)
	_add_rail_x(1.4, -4.5, -0.8, -1.0)
	_add_rail_x(1.4, 1.4, 2.5, -1.0)
	_add_rail_x(1.4, 3.5, 9.0, -1.0)

	# Lobby.
	for side: float in [-1, 1]:
		_add_baseboard_z(side * 3.1, -6.8, -1.7, -side)
		_add_rail_z(side * 3.1, -6.8, -1.7, -side)
		_add_baseboard_z(side, -1.7, -1.3, -side)
		_add_rail_z(side, -1.7, -1.3, -side)
	for z in [-6.8, -1.7]:
		var face := 1.0 if z == -6.8 else -1.0
		_add_baseboard_x(z, -3.1, -1, face)
		_add_baseboard_x(z, 1, 3.1, face)
		_add_rail_x(z, -3.1, -1, face)
		_add_rail_x(z, 1, 3.1, face)

	# Office.
	_add_baseboard_x(1.6, -11.8, -9.5, 1.0)
	_add_baseboard_x(1.6, -8.5, -6.35, 1.0)
	_add_baseboard_z(-11.8, 1.6, 4.4, 1)
	_add_baseboard_x(4.4, -14.8, -11.8, 1)
	_add_baseboard_z(-14.8, 4.4, 9.4, 1)
	_add_baseboard_x(9.4, -14.8, -6.35, -1)
	_add_baseboard_z(-6.35, 1.6, 9.4, -1)

	# Break room.
	_add_baseboard_x(1.6, -6.15, -5.5, 1.0)
	_add_baseboard_x(1.6, -4.5, -1.1, 1.0)
	_add_baseboard_z(-6.15, 1.6, 7.4, 1.0)
	_add_baseboard_x(7.4, -6.15, -1.1, -1.0)
	_add_baseboard_z(-1.1, 1.6, 7.4, -1.0)

	# Alcove, observation and interrogation rooms.
	_add_baseboard_z(-0.8, 1.4, 4.3, 1.0)
	_add_baseboard_z(1.4, 1.4, 4.3, -1.0)
	_add_baseboard_x(4.3, -0.8, -0.75, -1.0)
	_add_baseboard_x(4.3, 0.25, 1.4, -1.0)
	_add_baseboard_x(1.6, 1.6, 2.5, 1.0)
	_add_baseboard_x(1.6, 3.5, 5.8, 1.0)
	_add_baseboard_x(4.3, 1.6, 5.8, -1.0)
	_add_baseboard_z(1.6, 1.6, 4.3, 1.0)
	_add_baseboard_z(5.8, 1.6, 4.3, -1.0)
	_add_baseboard_x(4.7, -0.9, -0.75, 1.0)
	_add_baseboard_x(4.7, 0.25, 4.3, 1.0)
	_add_baseboard_x(8.3, -0.9, 4.3, -1.0)
	_add_baseboard_z(-0.9, 4.7, 8.3, 1.0)
	_add_baseboard_z(4.3, 4.7, 8.3, -1.0)
	_add_baseboard_x(1.6, 6.2, 8.8, 1.0)
	_add_baseboard_x(7.3, 6.2, 8.8, -1.0)
	_add_baseboard_z(6.2, 1.6, 7.3, 1.0)
	_add_baseboard_z(8.8, 1.6, 4.0, -1.0)
	_add_baseboard_z(8.8, 5.0, 7.3, -1.0)

	# Vestibule and fire escape.
	_add_baseboard_z(9.0, 1.4, 4.0, 1.0)
	_add_baseboard_z(9.0, 5.0, 7.3, 1.0)
	_add_baseboard_z(11.1, 1.6, 7.3, -1.0)
	_add_baseboard_x(7.3, 9.0, 11.1, -1.0)
	_add_baseboard_x(-1.3, 11.5, 13.8, 1.0)
	_add_baseboard_x(4.3, 11.5, 13.8, -1.0)
	_add_baseboard_z(11.5, -1.3, -0.5, 1.0)
	_add_baseboard_z(11.5, 0.5, 4.3, 1.0)
	_add_baseboard_z(13.8, -1.3, -0.65, -1.0)
	_add_baseboard_z(13.8, 0.35, 4.3, -1.0)

	# Ceiling vents.
	_add_ceiling_vent(-7.3, 2.6)
	_add_ceiling_vent(-2.2, 6.15)
	_add_ceiling_vent(4.6, 2.3)
	_add_ceiling_vent(3.6, 5.2)
	_add_ceiling_vent(7.2, 6.6)
	_add_ceiling_vent(1.6, -2.5)
	_add_ceiling_vent(2.4, 0.95)
	_add_ceiling_vent(13.2, 3.55)
	_add_ceiling_vent(10.4, 4.2)

	# Signs above the doors.
	_add_wall_sign(Vector3(-9.0, 2.6, 1.38), PI, "SPECIAL INTERROGATION DIVISION", Vector2(1.5, 0.18), 26, 0.0030, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_sign(Vector3(-5.0, 2.6, 1.38), PI, "BREAK ROOM", Vector2(0.9, 0.16), 26, 0.0034, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_sign(Vector3(3.0, 2.6, 1.38), PI, "OBSERVATION 201", Vector2(1.1, 0.16), 26, 0.0032, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_sign(Vector3(-0.25, 2.6, 4.28), PI, "INTERROGATION 101", Vector2(1.15, 0.16), 26, 0.0032, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_sign(Vector3(9.01, 2.6, 4.5), PI * 0.5, "INTERROGATION 102", Vector2(1.2, 0.16), 26, 0.0032, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_sign(Vector3(10.05, 2.3, 7.28), PI, "SPECIAL INTERROGATION DIVISION\nAUTHORIZED PERSONNEL ONLY", Vector2(1.3, 0.32), 20, 0.0030, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_poster(Vector3(11.09, 1.67, 4.65), -PI * 0.5, Vector2(0.74, 0.86), "INTERVIEW LOG", "ENTER ROOM NUMBER\nAND START TIME\n\nLOG ALL BREAKS\nAND TAPE CHANGES", _mat_plate)


func _add_baseboard_x(z: float, x1: float, x2: float, face_dir: float, height := 0.15) -> void:
	if x2 <= x1:
		return
	var thickness := 0.025
	_make_box(Vector3(x2 - x1, height, thickness), Vector3((x1 + x2) * 0.5, height * 0.5, z + face_dir * thickness * 0.5), _mat_trim, false)


func _add_baseboard_z(x: float, z1: float, z2: float, face_dir: float, height := 0.15) -> void:
	if z2 <= z1:
		return
	var thickness := 0.025
	_make_box(Vector3(thickness, height, z2 - z1), Vector3(x + face_dir * thickness * 0.5, height * 0.5, (z1 + z2) * 0.5), _mat_trim, false)


func _add_rail_x(z: float, x1: float, x2: float, face_dir: float) -> void:
	if x2 <= x1:
		return
	var thickness := 0.022
	_make_box(Vector3(x2 - x1, 0.045, thickness), Vector3((x1 + x2) * 0.5, 1.04, z + face_dir * thickness * 0.5), _mat_wood_dark, false)


func _add_rail_z(x: float, z1: float, z2: float, face_dir: float) -> void:
	if z2 <= z1:
		return
	var thickness := 0.022
	_make_box(Vector3(thickness, 0.045, z2 - z1), Vector3(x + face_dir * thickness * 0.5, 1.04, (z1 + z2) * 0.5), _mat_wood_dark, false)


func _add_ceiling_vent(x: float, z: float, rot_y := 0.0) -> void:
	var root := _make_holder(Vector3(x, ROOM_H - 0.02, z), rot_y)
	_add_box_to(root, Vector3(0.72, 0.025, 0.42), Vector3.ZERO, _mat_metal_dark, false)
	_add_box_to(root, Vector3(0.62, 0.015, 0.32), Vector3(0, -0.02, 0), _mat_black, false)
	for i in 4:
		_add_box_to(root, Vector3(0.58, 0.012, 0.035), Vector3(0, -0.031, -0.105 + i * 0.07), _mat_metal, false)


func _add_troffer(pos: Vector3, size: Vector2, rot_y: float, on := true) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(size.x + 0.16, 0.04, size.y + 0.16), Vector3.ZERO, _mat_metal_dark, false)
	_add_box_to(root, Vector3(size.x, 0.018, size.y), Vector3(0, -0.028, 0), _mat_tube_on if on else _mat_tube_off, false)


func _make_holder(pos: Vector3, rot_y := 0.0) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	add_child(holder)
	return holder


func _make_holder_child(parent: Node3D, pos: Vector3, rot_y := 0.0) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	parent.add_child(holder)
	return holder


func _add_collision_box(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	parent.add_child(body)


func _add_cone_to(parent: Node3D, top_radius: float, bottom_radius: float, height: float, pos: Vector3, material: Material, collide := false, rot := Vector3.ZERO) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation = rot
	parent.add_child(holder)
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.cap_top = false
	mesh.cap_bottom = false
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	holder.add_child(mesh_instance)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(top_radius, bottom_radius)
		cyl.height = height
		shape.shape = cyl
		body.add_child(shape)
		holder.add_child(body)
	return holder


func _add_wall_sign(pos: Vector3, rot_y: float, text: String, plate_size: Vector2, font_size: int, pixel_size: float = 0.0018, plate_mat: Material = null, text_color: Color = WorldPalette.SIGN_TEXT) -> Node3D:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(plate_size.x + 0.03, plate_size.y + 0.03, 0.022), Vector3(0, 0, 0.006), _mat_metal_dark, false)
	_add_box_to(root, Vector3(plate_size.x, plate_size.y, 0.03), Vector3(0, 0, 0.015), plate_mat if plate_mat != null else _mat_plate, false)
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = text_color
	label.outline_size = 0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.position = Vector3(0, 0, 0.034)
	root.add_child(label)
	return root


func _add_poster(pos: Vector3, rot_y: float, size: Vector2, title: String, body_text: String, header_mat: Material = null) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(size.x + 0.04, size.y + 0.04, 0.014), Vector3(0, 0, 0.007), _mat_metal_dark, false)
	_add_box_to(root, Vector3(size.x, size.y, 0.01), Vector3(0, 0, 0.018), _mat_paper_aged, false)
	_add_box_to(root, Vector3(size.x * 0.9, size.y * 0.16, 0.006), Vector3(0, size.y * 0.36, 0.026), header_mat if header_mat != null else _mat_plate, false)
	var title_label := Label3D.new()
	title_label.text = title
	title_label.font_size = 30
	title_label.pixel_size = 0.0019
	title_label.modulate = WorldPalette.SIGN_TEXT
	title_label.outline_size = 0
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	title_label.position = Vector3(0, size.y * 0.36, 0.032)
	root.add_child(title_label)
	var body_label := Label3D.new()
	body_label.text = body_text
	body_label.font_size = 20
	body_label.pixel_size = 0.0022
	body_label.modulate = WorldPalette.INK
	body_label.outline_size = 0
	body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_label.position = Vector3(0, -size.y * 0.12, 0.028)
	root.add_child(body_label)


func _add_wall_clock(pos: Vector3, rot_y: float, radius := 0.17) -> void:
	var root := _make_holder(pos, rot_y)
	_add_cyl_to(root, radius, 0.05, Vector3(0, 0, 0.025), _mat_metal_dark, false, Vector3(PI * 0.5, 0, 0))
	_add_cyl_to(root, radius * 0.86, 0.015, Vector3(0, 0, 0.056), _mat_paper_aged, false, Vector3(PI * 0.5, 0, 0))
	var hour := _make_holder_child(root, Vector3(0, 0, 0.068), 0.0)
	hour.rotation.z = deg_to_rad(55.0)
	_add_box_to(hour, Vector3(0.022, radius * 0.5, 0.008), Vector3(0, radius * 0.23, 0), _mat_black, false)
	var minute := _make_holder_child(root, Vector3(0, 0, 0.072), 0.0)
	minute.rotation.z = deg_to_rad(-125.0)
	_add_box_to(minute, Vector3(0.016, radius * 0.72, 0.008), Vector3(0, radius * 0.33, 0), _mat_black, false)
	_add_cyl_to(root, 0.018, 0.02, Vector3(0, 0, 0.078), _mat_black, false, Vector3(PI * 0.5, 0, 0))


func _add_calendar(pos: Vector3, rot_y: float, width := 0.42, height := 0.56) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(width + 0.02, height + 0.02, 0.01), Vector3(0, 0, 0.005), _mat_paper_shade, false)
	_add_box_to(root, Vector3(width, height, 0.006), Vector3(0, 0, 0.012), _mat_paper, false)
	_add_box_to(root, Vector3(width, height * 0.22, 0.008), Vector3(0, height * 0.39, 0.016), _mat_red_bright, false)
	var month_label := Label3D.new()
	month_label.text = "REDFORD\nMUNICIPAL"
	month_label.font_size = 20
	month_label.pixel_size = .0022 * minf(1, height / .56)
	month_label.modulate = WorldPalette.SIGN_TEXT
	month_label.outline_size = 0
	month_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	month_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	month_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	month_label.position = Vector3(0, height * 0.39, 0.022)
	root.add_child(month_label)
	for row in 4:
		for col in 4:
			_add_box_to(root, Vector3(width * 0.16, height * 0.09, 0.004), Vector3(-width * 0.3 + col * width * 0.2, height * 0.18 - row * height * 0.12, 0.017), _mat_paper_shade, false)


func _add_vent(pos: Vector3, rot_y: float, width := 0.6, height := 0.3) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(width + 0.06, height + 0.06, 0.035), Vector3(0, 0, 0.0175), _mat_metal_dark, false)
	_add_box_to(root, Vector3(width, height, 0.02), Vector3(0, 0, 0.04), _mat_black, false)
	for i in 5:
		var sy := -height * 0.5 + height * (float(i) + 0.5) / 5.0
		_add_box_to(root, Vector3(width - 0.06, 0.022, 0.02), Vector3(0, sy, 0.052), _mat_metal, false)


func _add_fire_extinguisher(pos: Vector3, rot_y: float) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.12, 0.16, 0.03), Vector3(0, 0.05, 0.015), _mat_metal_dark, false)
	_add_cyl_to(root, 0.085, 0.42, Vector3(0, -0.04, 0.15), _mat_red, false)
	_add_cyl_to(root, 0.03, 0.08, Vector3(0, 0.2, 0.15), _mat_metal_dark, false)
	_add_box_to(root, Vector3(0.16, 0.025, 0.03), Vector3(0.03, 0.19, 0.15), _mat_black, false)
	_add_cyl_to(root, 0.018, 0.24, Vector3(0.06, 0.28, 0.15), _mat_black, false, Vector3(0.0, 0.0, -0.25))
	_add_box_to(root, Vector3(0.11, 0.15, 0.008), Vector3(0, -0.03, 0.238), _mat_paper, false)


func _add_fire_alarm(pos: Vector3, rot_y: float) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.14, 0.2, 0.05), Vector3(0, 0, 0.025), _mat_red, false)
	_add_box_to(root, Vector3(0.09, 0.06, 0.02), Vector3(0, 0.03, 0.06), _mat_paper, false)
	_add_box_to(root, Vector3(0.03, 0.03, 0.02), Vector3(0, -0.04, 0.06), _mat_metal_light, false)


func _add_trash_bin(pos: Vector3, radius := 0.16, height := 0.42) -> void:
	_add_cyl_to(self, radius, height, pos + Vector3(0, height * 0.5, 0), _mat_plastic_dark, false)
	_add_cyl_to(self, radius + 0.012, 0.03, pos + Vector3(0, height, 0), _mat_metal_dark, false)
	_add_cyl_to(self, radius * 0.84, 0.01, pos + Vector3(0, height - 0.025, 0), _mat_black, false)


func _add_mug(pos: Vector3, mat: Material = null) -> void:
	var mug_mat: Material = mat if mat != null else _mat_ceramic
	_add_cyl_to(self, 0.038, 0.09, pos + Vector3(0, 0.045, 0), mug_mat, false)
	_add_box_to(self, Vector3(0.026, 0.055, 0.018), pos + Vector3(0.05, 0.048, 0), mug_mat, false)


func _add_paper_cup_stack(pos: Vector3) -> void:
	_add_cyl_to(self, 0.035, 0.035, pos + Vector3(0, 0.018, 0), _mat_paper, false)
	_add_cyl_to(self, 0.032, 0.035, pos + Vector3(0, 0.05, 0), _mat_paper, false)
	_add_cyl_to(self, 0.029, 0.035, pos + Vector3(0, 0.082, 0), _mat_paper, false)


func _add_ashtray(pos: Vector3) -> void:
	_add_cyl_to(self, 0.07, 0.025, pos + Vector3(0, 0.0125, 0), _mat_metal_dark, false)
	_add_cyl_to(self, 0.052, 0.006, pos + Vector3(0, 0.027, 0), _mat_black, false)
	_add_box_to(self, Vector3(0.045, 0.01, 0.012), pos + Vector3(0.025, 0.04, 0.02), _mat_paper, false)


func _add_in_tray(pos: Vector3) -> void:
	_make_box(Vector3(0.28, 0.018, 0.38), pos + Vector3.UP * 0.009, _mat_metal_dark, false)
	for side: float in [-0.136, 0.136]:
		_make_box(Vector3(0.008, 0.08, 0.38), pos + Vector3(side, 0.04, 0), _mat_metal, false)
	_add_paper_stack(pos + Vector3.UP * 0.018, 4, true)
	_make_box(Vector3(0.16, 0.009, 0.01), pos + Vector3(0, 0.066, 0.04), _mat_wood_dark, false, Vector3(0, 0.35, 0))


func _add_paper_stack(pos: Vector3, sheets: int, aged: bool, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	var mat: Material = _mat_paper_aged if aged else _mat_paper
	for i in sheets:
		var note := _make_holder_child(root, Vector3(sin(float(i) * 1.9) * 0.012, float(i) * 0.011, cos(float(i) * 1.3) * 0.012), 0.0)
		note.rotation.y = sin(float(i) * 2.7) * 0.12
		_add_box_to(note, Vector3(0.22, 0.01, 0.30), Vector3(0, 0.005, 0), mat if i % 2 == 0 else _mat_paper_shade, false)


func _add_case_folder(pos: Vector3, rot_y := 0.0, mat: Material = null) -> void:
	var root := _make_holder(pos, rot_y)
	var folder_mat: Material = mat if mat != null else _mat_paper_aged
	_add_box_to(root, Vector3(0.26, 0.028, 0.34), Vector3(0, 0.014, 0), folder_mat, false)
	_add_box_to(root, Vector3(0.11, 0.006, 0.07), Vector3(0.04, 0.031, -0.08), _mat_paper, false)
	_add_box_to(root, Vector3(0.05, 0.01, 0.09), Vector3(-0.08, 0.013, 0.17), folder_mat, false)


func _add_keyboard(pos: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.36, 0.022, 0.13), Vector3(0, 0.011, 0), _mat_plastic_beige, false)
	_add_box_to(root, Vector3(0.32, 0.006, 0.10), Vector3(0, 0.025, 0), _mat_plastic_dark, false)
	for row in 3:
		for col in 8:
			_add_box_to(root, Vector3(0.028, 0.006, 0.022), Vector3(-0.14 + col * 0.04, 0.03, -0.034 + row * 0.034), _mat_plastic_beige_dark, false)


func _add_desk_phone(pos: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.16, 0.055, 0.2), Vector3(0, 0.028, 0), _mat_plastic_dark, false)
	_add_box_to(root, Vector3(0.18, 0.035, 0.05), Vector3(0, 0.07, -0.05), _mat_plastic_dark, false)
	_add_box_to(root, Vector3(0.065, 0.008, 0.065), Vector3(0.025, 0.06, 0.045), _mat_plastic_beige_dark, false)
	_add_box_to(root, Vector3(0.02, 0.012, 0.02), Vector3(-0.035, 0.062, 0.05), _mat_led_red, false)
	_add_box_to(root, Vector3(0.03, 0.012, 0.015), Vector3(-0.035, 0.062, 0.0), _mat_metal_light, false)


func _add_crt_monitor(pos: Vector3, rot_y := 0.0, powered := true) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.3, 0.05, 0.24), Vector3(0, 0.025, 0.02), _mat_plastic_beige_dark, false)
	_add_box_to(root, Vector3(0.16, 0.06, 0.16), Vector3(0, 0.07, -0.02), _mat_plastic_beige_dark, false)
	_add_box_to(root, Vector3(0.42, 0.34, 0.16), Vector3(0, 0.25, 0.04), _mat_plastic_beige, false)
	_add_box_to(root, Vector3(0.3, 0.24, 0.14), Vector3(0, 0.26, -0.11), _mat_plastic_beige_dark, false)
	_add_box_to(root, Vector3(0.36, 0.29, 0.012), Vector3(0, 0.25, 0.124), _mat_black, false)
	_add_box_to(root, Vector3(0.31, 0.235, 0.008), Vector3(0, 0.25, 0.132), _mat_screen_on if powered else _mat_screen_off, false)
	_add_box_to(root, Vector3(0.022, 0.016, 0.01), Vector3(0.16, 0.11, 0.124), _mat_led_green if powered else _mat_screen_off, false)
	_add_box_to(root, Vector3(0.36, 0.03, 0.2), Vector3(0, 0.43, 0.02), _mat_plastic_beige_dark, false)


func _add_tape_recorder(pos: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.36, 0.09, 0.26), Vector3(0, 0.045, 0), _mat_metal_dark, false)
	_add_box_to(root, Vector3(0.32, 0.02, 0.22), Vector3(0, 0.095, 0), _mat_metal, false)
	for sx in [-0.075, 0.075]:
		_add_cyl_to(root, 0.055, 0.018, Vector3(sx, 0.108, -0.015), _mat_metal_light, false)
		_add_cyl_to(root, 0.018, 0.024, Vector3(sx, 0.112, -0.015), _mat_black, false)
	_add_box_to(root, Vector3(0.07, 0.02, 0.035), Vector3(0.11, 0.095, 0.09), _mat_plastic_dark, false)
	_add_box_to(root, Vector3(0.03, 0.02, 0.02), Vector3(-0.13, 0.1, 0.09), _mat_led_red, false)


func _add_desk_fan(pos: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_cyl_to(root, 0.07, 0.03, Vector3(0, 0.015, 0), _mat_metal_dark, false)
	_add_cyl_to(root, 0.015, 0.2, Vector3(0, 0.12, 0), _mat_metal_dark, false)
	_add_cyl_to(root, 0.105, 0.02, Vector3(0, 0.25, 0), _mat_metal_dark, false, Vector3(PI * 0.5, 0, 0))
	_add_cyl_to(root, 0.085, 0.02, Vector3(0, 0.25, 0), _mat_metal_light, false, Vector3(PI * 0.5, 0, 0))
	for i in 3:
		var blade := _make_holder_child(root, Vector3(0, 0.25, 0.012), 0.0)
		blade.rotation.z = float(i) * PI * 2.0 / 3.0
		_add_box_to(blade, Vector3(0.05, 0.14, 0.008), Vector3(0, 0.06, 0), _mat_metal, false)


func _add_desk_lamp(pos: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_cyl_to(root, 0.09, 0.025, Vector3(0, 0.0125, 0), _mat_metal_dark, false)
	_add_cyl_to(root, 0.014, 0.32, Vector3(0, 0.18, -0.03), _mat_metal_dark, false)
	_add_box_to(root, Vector3(0.28, 0.055, 0.15), Vector3(0.03, 0.36, 0.02), _mat_metal_dark, false)
	_add_box_to(root, Vector3(0.24, 0.015, 0.12), Vector3(0.03, 0.328, 0.02), _mat_bulb_warm, false)


func _add_floor_lamp(pos: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_cyl_to(root, 0.18, 0.04, Vector3(0, 0.02, 0), _mat_metal_dark, false)
	_add_cyl_to(root, 0.025, 1.5, Vector3(0, 0.79, 0), _mat_metal_dark, false)
	_add_cone_to(root, 0.1, 0.24, 0.22, Vector3(0, 1.62, 0), _mat_metal_dark, false)
	_add_cyl_to(root, 0.07, 0.06, Vector3(0, 1.51, 0), _mat_bulb_warm, false)


func _add_filing_cabinet(pos: Vector3, rot_y := 0.0, drawers := 4) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.55, 1.32, 0.55), Vector3(0, 0.66, 0), _mat_metal, false)
	_add_collision_box(root, Vector3(0.55, 1.32, 0.55), Vector3(0, 0.66, 0))
	_add_box_to(root, Vector3(0.58, 0.035, 0.58), Vector3(0, 1.335, 0), _mat_metal_dark, false)
	var cell := 1.2 / float(drawers)
	for i in drawers:
		var y := 0.12 + cell * (float(i) + 0.5) - 0.06
		_add_box_to(root, Vector3(0.48, cell - 0.06, 0.022), Vector3(0, y, 0.283), _mat_metal_dark, false)
		_add_box_to(root, Vector3(0.16, 0.025, 0.035), Vector3(0, y + 0.04, 0.305), _mat_metal_light, false)
		_add_box_to(root, Vector3(0.1, 0.04, 0.01), Vector3(0, y - 0.03, 0.298), _mat_paper_aged, false)


func _add_cardboard_box(pos: Vector3, size: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, size, Vector3(0, size.y * 0.5, 0), _mat_cardboard, false)
	_add_box_to(root, Vector3(size.x * 0.9, 0.012, size.z * 0.9), Vector3(0, size.y + 0.006, 0), _mat_cardboard, false)
	_add_box_to(root, Vector3(size.x * 0.06, 0.014, size.z + 0.01), Vector3(0, size.y + 0.008, 0), _mat_paper_aged, false)
	_add_box_to(root, Vector3(size.x * 0.34, size.y * 0.22, 0.006), Vector3(0, size.y * 0.55, size.z * 0.5 + 0.004), _mat_paper, false)


func _add_bookcase(pos: Vector3, rot_y: float, width := 1.1, height := 1.75) -> void:
	var root := _make_holder(pos, rot_y)
	var depth := 0.34
	_add_box_to(root, Vector3(width, height, 0.04), Vector3(0, height * 0.5, -depth * 0.5 + 0.02), _mat_wood_dark, false)
	_add_box_to(root, Vector3(width, 0.05, depth), Vector3(0, height - 0.025, 0), _mat_wood, false)
	_add_box_to(root, Vector3(width, 0.06, depth), Vector3(0, 0.03, 0), _mat_wood_dark, false)
	for sx in [-width * 0.5 + 0.025, width * 0.5 - 0.025]:
		_add_box_to(root, Vector3(0.05, height, depth), Vector3(sx, height * 0.5, 0), _mat_wood, false)
	_add_collision_box(root, Vector3(width, height, depth), Vector3(0, height * 0.5, 0))
	var shelf_ys := [0.06, 0.48, 0.9, 1.32]
	for i in shelf_ys.size():
		var sy: float = shelf_ys[i]
		if sy > height - 0.15:
			continue
		_add_box_to(root, Vector3(width - 0.1, 0.03, depth - 0.04), Vector3(0, sy, 0.01), _mat_wood, false)
		if i == 3:
			continue
		for b in 7:
			var bx := -width * 0.5 + 0.11 + b * ((width - 0.22) / 7.0)
			var bh := 0.26 + 0.04 * float((b + i) % 3)
			var bw := 0.045 + 0.012 * float((b * 2 + i) % 3)
			var mat: Material = _mat_binders[(b + i * 2) % _mat_binders.size()]
			_add_box_to(root, Vector3(bw, bh, 0.2), Vector3(bx + sin(float(b * 3 + i)) * 0.01, sy + 0.015 + bh * 0.5, 0.02), mat, false)


func _add_cork_board(pos: Vector3, rot_y: float, board_size: Vector2, papers := 6, cols := 3) -> void:
	var root := _make_holder(pos, rot_y)
	var thickness := 0.05
	_add_box_to(root, Vector3(board_size.x, board_size.y, thickness), Vector3(0, 0, thickness * 0.5), _mat_cork, false)
	var frame := 0.06
	_add_box_to(root, Vector3(board_size.x + frame, frame, 0.065), Vector3(0, board_size.y * 0.5 + frame * 0.5, 0.0325), _mat_wood, false)
	_add_box_to(root, Vector3(board_size.x + frame, frame, 0.065), Vector3(0, -board_size.y * 0.5 - frame * 0.5, 0.0325), _mat_wood, false)
	_add_box_to(root, Vector3(frame, board_size.y, 0.065), Vector3(-board_size.x * 0.5 - frame * 0.5, 0, 0.0325), _mat_wood, false)
	_add_box_to(root, Vector3(frame, board_size.y, 0.065), Vector3(board_size.x * 0.5 + frame * 0.5, 0, 0.0325), _mat_wood, false)
	if papers <= 0:
		return
	var rows := int(ceil(float(papers) / float(cols)))
	for i in papers:
		var col := i % cols
		var row := int(i / cols)
		var px := -board_size.x * 0.5 + (float(col) + 0.5) * board_size.x / float(cols)
		var py := board_size.y * 0.5 - (float(row) + 0.5) * board_size.y / float(rows)
		px += sin(float(i) * 2.3) * board_size.x * 0.035
		py += cos(float(i) * 1.7) * board_size.y * 0.04
		var paper_w := minf(0.24, board_size.x / float(cols) * 0.62) + 0.04 * float(i % 2)
		var paper_h := minf(0.32, board_size.y / float(rows) * 0.55) + 0.03 * float((i + 1) % 2)
		var note := _make_holder_child(root, Vector3(px, py, thickness + 0.006), 0.0)
		note.rotation.z = sin(float(i) * 3.1) * 0.06
		if cols > 3:
			note.rotation.z = sin(float(i) * 2.1) * .11
			if i % 3 == 0:
				_add_box_to(note, Vector3(.23, .31, .005), Vector3(.11, -.06, -.005), _mat_paper_shade, false)
			_add_box_to(note, Vector3(.15, .018, .003), Vector3(0, .08, .005), _mat_paper_shade, false)
		var mat: Material = _mat_notes[i % _mat_notes.size()]
		_add_box_to(note, Vector3(paper_w, paper_h, 0.008), Vector3.ZERO, mat, false)
		_add_box_to(note, Vector3(0.025, 0.025, 0.012), Vector3(0, paper_h * 0.5 - 0.02, 0.008), _mat_red_bright, false)


func _add_bench(pos: Vector3, rot_y := 0.0, width := 2.0, with_back := true) -> void:
	var root := _make_holder(pos, rot_y)
	for i in 3:
		_add_box_to(root, Vector3(width, 0.04, 0.1), Vector3(0, 0.45, -0.13 + i * 0.13), _mat_wood_light, false)
	for sx in [-width * 0.5 + 0.12, width * 0.5 - 0.12]:
		_add_box_to(root, Vector3(0.06, 0.45, 0.46), Vector3(sx, 0.225, 0), _mat_metal_dark, false)
		_add_box_to(root, Vector3(0.06, 0.04, 0.5), Vector3(sx, 0.02, 0), _mat_metal_dark, false)
		if with_back:
			_add_box_to(root, Vector3(0.05, 0.5, 0.05), Vector3(sx, 0.7, 0.22), _mat_metal_dark, false)
	if with_back:
		for i in 2:
			_add_box_to(root, Vector3(width, 0.07, 0.035), Vector3(0, 0.68 + i * 0.13, 0.22), _mat_wood_light, false)
	_add_collision_box(root, Vector3(width, 0.45, 0.5), Vector3(0, 0.225, 0))


func _add_locker_bank(pos: Vector3, angle: float, pitch := .72) -> void:
	var bank := _make_holder(pos, angle)
	_add_box_to(bank, Vector3(4 * pitch,1.8,.5), Vector3(0,.9,-.25), _mat_metal)
	for i in 5:
		_add_box_to(bank, Vector3(.014,1.77,.014), Vector3((i-2)*pitch,.9,.007), _mat_dark, false)
	for i in 4:
		var cx := (i-1.5)*pitch
		if i == 1 or i == 3:
			_add_box_to(bank, Vector3(.04*i,.004,.003), Vector3(cx-.19,.17*i,.002), _mat_metal_light, false).rotation.z = -.08*i
		_add_box_to(bank, Vector3(.03,.13,.035), Vector3(cx+.22,1.05,.022), _mat_metal_light, false)
		for j in 3:
			_add_box_to(bank, Vector3(.32,.018,.012), Vector3(cx,1.42+j*.055,.008), _mat_dark, false)
		_add_box_to(bank, Vector3(.18,.055,.01), Vector3(cx,1.68,.008), _mat_paper_aged, false).rotation.z = .025*(i-2)


func _add_coat_rack(pos: Vector3) -> void:
	var root := _make_holder(pos, 0.0)
	_add_cyl_to(root, 0.2, 0.035, Vector3(0, 0.0175, 0), _mat_metal_dark, false)
	_add_cyl_to(root, 0.022, 1.75, Vector3(0, 0.9, 0), _mat_metal_dark, false)
	for i in 4:
		var hook := _make_holder_child(root, Vector3(0, 1.72, 0), float(i) * PI * 0.5)
		_add_box_to(hook, Vector3(0.16, 0.025, 0.025), Vector3(0.09, 0, 0), _mat_metal, false)
		_add_box_to(hook, Vector3(0.025, 0.025, 0.025), Vector3(0.17, -0.03, 0), _mat_metal, false)
	_add_box_to(root, Vector3(0.3, 0.85, 0.14), Vector3(0.14, 1.18, 0.02), _mat_fabric_sofa, false)


func _add_plant(pos: Vector3, height := 1.0) -> void:
	var root := _make_holder(pos, 0.0)
	_add_cone_to(root, 0.15, 0.11, 0.32, Vector3(0, 0.16, 0), _mat_plant_pot, false)
	_add_cyl_to(root, 0.12, 0.03, Vector3(0, 0.3, 0), _mat_black, false)
	_add_cyl_to(root, 0.018, height * 0.5, Vector3(0, 0.3 + height * 0.25, 0), _mat_wood_dark, false)
	for i in 7:
		var leaf := _make_holder_child(root, Vector3(0, 0.3 + height * 0.5 + sin(float(i)) * 0.06, 0), float(i) * 2.4)
		leaf.rotation.z = 0.5 + 0.25 * sin(float(i) * 3.0)
		_add_box_to(leaf, Vector3(0.045, height * 0.32, 0.012), Vector3(0, height * 0.14, 0), _mat_plant_leaf if i % 3 != 0 else _mat_plant_leaf_dry, false)


func _add_brochure_rack(pos: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.34, 0.04, 0.28), Vector3(0, 0.02, 0), _mat_metal_dark, false)
	_add_cyl_to(root, 0.02, 1.0, Vector3(0, 0.52, -0.08), _mat_metal_dark, false)
	for i in 3:
		var ty := 0.42 + i * 0.24
		_add_box_to(root, Vector3(0.34, 0.025, 0.22), Vector3(0, ty, 0.02), _mat_metal, false)
		_add_box_to(root, Vector3(0.26, 0.2, 0.02), Vector3(-0.02, ty + 0.13, 0.045), _mat_paper_aged if i % 2 == 0 else _mat_paper, false)
		_add_box_to(root, Vector3(0.012, 0.2, 0.02), Vector3(0.11, ty + 0.13, 0.045), _mat_metal_dark, false)


func _add_fridge(pos: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.72, 1.85, 0.66), Vector3(0, 0.925, 0), _mat_plastic_beige, false)
	_add_collision_box(root, Vector3(0.72, 1.85, 0.66), Vector3(0, 0.925, 0))
	_add_box_to(root, Vector3(0.7, 0.012, 0.02), Vector3(0, 1.28, 0.334), _mat_metal_dark, false)
	_add_box_to(root, Vector3(0.04, 0.32, 0.045), Vector3(-0.27, 1.55, 0.355), _mat_metal_dark, false)
	_add_box_to(root, Vector3(0.04, 0.45, 0.045), Vector3(-0.27, 0.78, 0.355), _mat_metal_dark, false)
	_add_box_to(root, Vector3(0.14, 0.12, 0.008), Vector3(0.16, 1.55, 0.338), _mat_paper, false)
	_add_box_to(root, Vector3(0.1, 0.1, 0.008), Vector3(0.1, 1.35, 0.338), _mat_paper_aged, false)


func _add_microwave(pos: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.5, 0.28, 0.34), Vector3(0, 0.14, 0), _mat_plastic_beige, false)
	_add_box_to(root, Vector3(0.34, 0.22, 0.012), Vector3(-0.06, 0.15, 0.172), _mat_plastic_dark, false)
	_add_box_to(root, Vector3(0.26, 0.16, 0.008), Vector3(-0.06, 0.15, 0.18), _mat_black, false)
	_add_box_to(root, Vector3(0.1, 0.22, 0.014), Vector3(0.18, 0.15, 0.176), _mat_plastic_dark, false)
	_add_box_to(root, Vector3(0.055, 0.025, 0.01), Vector3(0.18, 0.21, 0.186), _mat_led_green, false)


func _add_copier(pos: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.7, 0.42, 0.48), Vector3(0, 0.21, 0), _mat_plastic_beige, false)
	_add_box_to(root, Vector3(0.72, 0.055, 0.5), Vector3(0, 0.45, 0), _mat_plastic_beige_dark, false)
	_add_box_to(root, Vector3(0.24, 0.045, 0.17), Vector3(0.17, 0.5, 0.14), _mat_plastic_dark, false)
	_add_box_to(root, Vector3(0.06, 0.03, 0.06), Vector3(-0.27, 0.49, 0.17), _mat_led_green, false)
	_add_box_to(root, Vector3(0.44, 0.045, 0.2), Vector3(0.02, 0.29, 0.27), _mat_plastic_dark, false)
	_add_box_to(root, Vector3(0.3, 0.02, 0.16), Vector3(0.02, 0.32, 0.29), _mat_paper, false)
	_add_box_to(root, Vector3(0.52, 0.06, 0.02), Vector3(0, 0.1, 0.245), _mat_plastic_dark, false)


func _add_window_frame(pos: Vector3, rot_y: float, width: float, height: float) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(width + 0.16, 0.075, 0.09), Vector3(0, height * 0.5 + 0.037, 0), _mat_wood_dark, false)
	_add_box_to(root, Vector3(width + 0.16, 0.075, 0.09), Vector3(0, -height * 0.5 - 0.037, 0), _mat_wood_dark, false)
	_add_box_to(root, Vector3(0.075, height, 0.09), Vector3(-width * 0.5 - 0.037, 0, 0), _mat_wood_dark, false)
	_add_box_to(root, Vector3(0.075, height, 0.09), Vector3(width * 0.5 + 0.037, 0, 0), _mat_wood_dark, false)
	_add_box_to(root, Vector3(width + 0.34, 0.055, 0.22), Vector3(0, -height * 0.5 - 0.1, 0.07), _mat_wood_dark, false)
	_add_box_to(root, Vector3(0.045, height, 0.05), Vector3(0, 0, 0.0), _mat_wood_dark, false)


func _add_blinds(pos: Vector3, rot_y: float, width: float, drop_height: float) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(width, 0.055, 0.06), Vector3(0, 0, 0), _mat_blind, false)
	for i in 9:
		var sy := -0.045 - drop_height * (float(i) + 0.4) / 9.0
		var slat := _make_holder_child(root, Vector3(0, sy, 0.0), 0.0)
		slat.rotation.x = deg_to_rad(24.0)
		_add_box_to(slat, Vector3(width - 0.02, 0.014, 0.055), Vector3.ZERO, _mat_blind, false)
	_add_cyl_to(root, 0.006, drop_height, Vector3(width * 0.32, -drop_height * 0.5, 0.05), _mat_paper_aged, false)
	_add_cyl_to(root, 0.006, drop_height * 0.8, Vector3(-width * 0.32, -drop_height * 0.42, 0.05), _mat_paper_aged, false)


func _add_exit_sign(pos: Vector3, rot_y: float) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.56, 0.24, 0.03), Vector3(0, 0, 0.015), _mat_metal_dark, false)
	_add_box_to(root, Vector3(0.5, 0.19, 0.03), Vector3(0, 0, 0.036), _mat_exit_plate, false)
	var label := Label3D.new()
	label.text = "EXIT"
	label.font_size = 64
	label.pixel_size = 0.0024
	label.modulate = WorldPalette.SIGN_TEXT
	label.outline_size = 0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.position = Vector3(0, 0, 0.056)
	root.add_child(label)
