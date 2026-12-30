extends Node3D

# Keep shared geometry local to this station instance. Finishes are per instance.
var _boxes: Dictionary[Vector3, BoxMesh] = {}
var _door_frames: Dictionary[Vector2, ArrayMesh] = {}
var _cylinders: Dictionary[Vector2, CylinderMesh] = {}

const ROOM_H := 3.0
const T_INT := 0.2
const T_THICK := 0.4
const DOOR_W := 1.0
const DOOR_H := 2.2
const CARPET_102 := .03
const TABLE_102 := Vector3(6.9, CARPET_102 + .76, 3)
const FOOTPRINT_102 := Vector2(1.3, .8)
const ANNA_DESK := Vector3(-7.78, .8, 6.95)
const WELLER_DESK := Vector3(-12.7, .8, 6.62)
const WELLER_FEET := Vector3(-10.98, .03, 6.48)
const LOBBY_START := Vector3(-19.15, .04, 0)
const OFFICE_START := Vector3(-9.72, .06, 7.46)

@export var use_ssao := true
@export var use_volumetric_fog := false
@export var use_glow := true

var _yard_materials: Array[ShaderMaterial] = []
var _street_lights: Array[SpotLight3D] = []
var _street_lens: StandardMaterial3D
var _stairs_light: OmniLight3D
var _window_spot: SpotLight3D
var _window_fill: OmniLight3D
var _yard_details := preload("res://scripts/world/YardDetails.gd").new()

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
const PASSWORD_NOTE := RpdTerminal.ANNA_NOTE
var _computer: RpdTerminal
var _weller_computer: RpdTerminal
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
var _mat_one_way: ShaderMaterial
var _finishes: Dictionary


func _ready() -> void:
	if GameManager.arrival.is_empty():
		GameManager.set_state(GameManager.GameState.EXPLORATION_3D)
	player.position = LOBBY_START
	player.rotation.y = -PI * .5
	_build_materials()
	_bind_model_finishes()
	_build_environment()
	_build_shell()
	_build_props()
	_build_lights()
	GameManager.time_of_day_changed.connect(_apply_yard_time)
	_apply_yard_time(GameManager.time_of_day)
	if use_volumetric_fog:
		_build_atmosphere()
	_build_audio_zones()
	_build_interactables()
	_build_hud()
	if GameManager.arrival.is_empty():
		_build_hangover()
	LocalizationManager.locale_changed.connect(_on_locale_changed)
	SaveManager.load_completed.connect(_check_station_spawn)
	var interactor := player.get_node_or_null("Interactor")
	if interactor is PlayerInteractor:
		_interactor = interactor as PlayerInteractor
		_interactor.interaction_target_focused.connect(_on_interact_focused)
		_interactor.interaction_target_lost.connect(_on_interact_lost)


func _check_station_spawn(success: bool) -> void:
	# A pre-remodel save can place the capsule inside a new desk or chair.
	var pos := player.position
	if not success:
		return
	# Old lobby saves can be outside the new walls, even with no collision.
	if absf(pos.x) <= 3.1 and pos.z < -1.3 and (absf(pos.x) > 1.6 or pos.z < -5.3):
		player.position = LOBBY_START
		player.rotation.y = -PI * .5
		return
	var in_remodel := (pos.x < -14.8 and absf(pos.z) < 3.1) or (absf(pos.x) <= 1.6 and pos.z < -1.1)
	if not in_remodel and (pos.x < -11.8 or pos.x > -6.35 or pos.z < 1.6 or pos.z > 7.8):
		return
	var probe := player.global_transform
	probe.origin.y = .05
	if player.test_move(probe, Vector3.ZERO, null, .001, true):
		player.position = Vector3(-13, .04, 0) if in_remodel else OFFICE_START


func _handle_interact(_player: Node, id: String, prompt_key: String) -> void:
	match id:
		"anna_computer":
			_computer.open(player.camera)
		"weller_computer":
			_weller_computer.open(player.camera)
		"anna_password_note":
			MenuController.open_inventory(PASSWORD_NOTE)
		"anna_locker":
			_toggle_locker()
		"locker_brandy":
			if _locker_open and GameManager.drink_locker_brandy():
				_brandy_liquid.hide()
				_update_brandy_action()
				_play_brandy_effect()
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
			_read_document("email_weller")
		"equipment":
			_read_document("book_interrogation")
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
	_prompt.text = (tr("OS_MOUSE") if _interactor._focused.allow_primary_click else "[E]") + " " + prompt_text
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
	var tile_finish := Image.create(256, 256, false, Image.FORMAT_R8)
	var tile := _make_tile_texture(tile_finish)
	var finish := ImageTexture.create_from_image(tile_finish)
	_mat_floor = _make_world_material(WorldPalette.FLOOR_TILE, tile, 0.42, 0.94)
	_mat_floor_alt = _make_world_material(WorldPalette.FLOOR_TILE_ALT, tile, 0.42, 0.98)
	for surface in [_mat_floor, _mat_floor_alt]:
		surface.roughness_texture = finish
		surface.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	_mat_wall = _make_world_material(WorldPalette.WALL_MAIN, _make_plaster_texture(), 0.22, 0.96, 0.0)
	_mat_wall_dark = _make_world_material(WorldPalette.WALL_DARK, _make_plaster_texture(), 0.22, 0.98, 0.0)
	_mat_wall_lower = _make_world_material(WorldPalette.GRIME_GREEN, _mat_wall.albedo_texture, 0.22, 0.87)
	_mat_trim = _make_material(WorldPalette.WALL_TRIM, null, 1.0, 0.72, 0.05)
	_mat_ceiling = _make_world_material(WorldPalette.CEILING_TILE, _make_ceiling_texture(), 0.83, 1.0, 0.0)
	var grain := _make_wood_texture()
	_mat_wood = _make_world_material(WorldPalette.WOOD, grain, 0.9, 0.74, 0.0)
	_mat_wood_light = _make_world_material(WorldPalette.WOOD_LIGHT, grain, 0.9, 0.72, 0.0)
	_mat_wood_dark = _make_world_material(WorldPalette.WOOD_DARK, grain, 0.9, 0.8, 0.0)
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
	_mat_one_way = ShaderMaterial.new()
	_mat_one_way.shader = load("res://shaders/one_way_glass.gdshader")


func _apply_yard_time(period: GameManager.TimeOfDay) -> void:
	var yard_evening := period in [GameManager.TimeOfDay.EVENING, GameManager.TimeOfDay.NIGHT]
	var clouds := $WorldEnvironment.environment.sky.sky_material as ShaderMaterial
	clouds.set_shader_parameter("horizon", WorldPalette.NIGHT_HAZE if yard_evening else WorldPalette.OVERCAST_SKY.lightened(0.29))
	clouds.set_shader_parameter("zenith", WorldPalette.NIGHT_SKY if yard_evening else WorldPalette.OVERCAST_SKY)
	clouds.set_shader_parameter("cloud_light", WorldPalette.NIGHT_HAZE.lightened(0.12) if yard_evening else WorldPalette.COLD_WHITE)
	for material in _yard_materials:
		material.set_shader_parameter("evening", yard_evening)
	for light in _street_lights:
		light.visible = yard_evening
	_street_lens.emission_enabled = yard_evening
	_street_lens.albedo_color = WorldPalette.SODIUM if yard_evening else WorldPalette.METAL
	_stairs_light.light_energy = 0.48 if yard_evening else 3.2
	_window_spot.light_energy = 0.32 if yard_evening else 2.4
	_window_fill.light_energy = 0.09 if yard_evening else 0.6
	_yard_details.set_evening(yard_evening)


func _build_environment() -> void:
	var world_env := $WorldEnvironment as WorldEnvironment
	var env := world_env.environment
	var clouds := ShaderMaterial.new()
	clouds.shader = preload("res://shaders/yard_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = clouds
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ssao_enabled = use_ssao
	env.ssao_radius = .32
	env.ssao_intensity = .85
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
		{"a": -.5, "b": .5, "top": DOOR_H},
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
	# Interview 103: 3.2 x 3.6 m clear.
	_wall_x(-5.5, -1.8, 1.8, T_THICK, _mat_wall, [])
	for x in [-1.7, 1.7]:
		_wall_z(x, -5.3, -1.7, T_INT, _mat_wall, [])
	_wall_x(-6.65, 3.6, 10.8, T_THICK, _mat_wall, [])
	for x in [3.7, 10.7]:
		_wall_z(x, -6.45, -1.7, T_INT, _mat_wall, [])

	_add_door("door:office", Vector3(-9.0, 0.0, 1.5), 0.0, "DETECTIVES")
	_add_door("door:breakroom", Vector3(-5.0, 0.0, 1.5), 0.0, "BREAK ROOM")
	_add_door("door:observation", Vector3(3.0, 0.0, 1.5), 0.0, "OBSERVATION")
	_add_door("door:int1", Vector3(-0.25, 0.0, 4.5), 0.0, "INTERROGATION 101")
	_add_door("door:int2", Vector3(8.9, 0.0, 4.5), PI * 0.5, "INTERROGATION 102")
	_add_door("door:fire", Vector3(11.3, 0.0, 0.0), PI * 0.5, "FIRE EXIT")
	_add_door("door:outside_stairs", Vector3(14, 0, -0.15), PI * 0.5)
	_add_door("door:entrance", Vector3(-20.5, 0, 0), -PI * .5)
	_add_door("door:locker_room", Vector3(7.2, 0, -1.5), PI, "PERSONNEL")

	_add_one_way_glass(Vector3(2.9, 1.6, 4.5), Vector2(2.4, 1.4), PI)
	_add_one_way_glass(Vector3(6.0, 1.6, 3.0), Vector2(2.0, 1.4), -PI * 0.5)
	_add_plain_glass(Vector3(14.0, 1.4, 2.1), Vector2(2.6, 1.8), -PI * 0.5)
	_build_architecture_dressing()


func _build_west_shell() -> void:
	# Shared west wall with a two-metre opening to reception.
	_wall_z(-15, -4.2, 4.4, T_THICK, _mat_wall, [
		{"a": -1.0, "b": 1.0, "top": ROOM_H},
	])
	_wall_x(-4, -14.8, -12.6, T_THICK, _mat_wall, [])
	_wall_x(4.2, -14.8, -12.2, T_THICK, _mat_wall, [])
	_wall_x(-6.4, -12.6, -7.5, T_THICK, _mat_wall, [])
	for x in [-12.5, -7.6]:
		_wall_z(x, -6.2, -1.7, T_INT, _mat_wall, [])
	# Lobby: extend the existing slab west from x = -19.2.
	for y in [-.1, ROOM_H + .1]:
		_make_box(Vector3(1.5, .2, 6.6), Vector3(-19.95, y, 0), _mat_floor if y < 0 else _mat_ceiling)
	_wall_z(-20.5, -3.3, 3.3, T_THICK, _mat_wall, [
		{"a": -1.0, "b": 1.0, "top": DOOR_H},
	])
	for z in [-3.2, 3.2]:
		_wall_x(z, -20.3, -15.2, T_INT, _mat_wall, [])
	_add_door("door:personnel", Vector3(-13.7, 0, -1.5), PI, "PERSONNEL ONLY")
	_add_door("door:restroom", Vector3(-13.5, 0, 1.5), 0, "RESTROOM")
	_add_door("door:greenway", Vector3(-10.1, 0, -1.5), PI, "WALTER GREENWAY\nDIVISION COMMANDER")
	_add_door("door:int3", Vector3(0, 0, -1.5), PI, "INTERVIEW ROOM 103")
	_add_wall_sign(Vector3(0, 2.56, -1.29), 0, "INTERVIEW ROOM 103", Vector2(1.55, .2), 32, .0036)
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
	_add_detective_desk(ANNA_DESK, "A. CROWFORD", .86, -.14)
	_add_desk_lamp(ANNA_DESK + Vector3(.78, 0, -.18), -.56)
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

	var morrow := Vector3(-7.53, .8, 3.45)
	_add_detective_desk(morrow, "V. MORROW", .53, 0, false)
	for i in 3:
		_add_case_folder(morrow + Vector3(.68, i * .034, .12), 0, _mat_binders[i % 2])
	_add_calendar(morrow + Vector3(-.77, .115, -.18), 0, .24, .21)
	_make_box(Vector3(.28, .02, .12), morrow + Vector3(-.77, .01, -.18), _mat_dark, false)

	# Keep the middle of this surface clear for interchangeable paper exhibits.
	var shared := Vector3(-11.22, .8, 3.18)
	_add_office_table(shared, Vector2(.98, 2.56), _mat_wood, .03)
	_add_paper_stack(shared + Vector3(-.2, 0, -.97), 3, true, .09)
	_add_paper_stack(shared + Vector3(.08, 0, -.89), 1, false, -.17)
	_add_in_tray(shared + Vector3(-.21, 0, .98))
	for x in [-14.27, -13.65, -13.03]:
		_add_filing_cabinet(Vector3(x, .03, 4.73))
	_add_cardboard_box(Vector3(-14.27, 1.383, 4.74), Vector3(.48, .32, .4), .04)
	_add_cardboard_box(Vector3(-13.64, 1.383, 4.74), Vector3(.44, .29, .4), -.07)
	_make_box(Vector3(.82, .68, .62), Vector3(-12.25, .37, 4.75), _mat_metal_dark)
	_add_copier(Vector3(-12.25, .71, 4.75))
	var bookcase := _office_model(preload("res://assets/models/office/records_bookcase.glb"), Vector3(-13.83, .03, 9.17), PI)
	_add_collision_box(bookcase, Vector3(1.45, 1.75, .34), Vector3.UP * .875)
	_add_cork_board(Vector3(-10.45, 1.65, 9.4), PI, Vector2(3.6, 2), 16, 6)
	_add_poster(Vector3(-6.36, 1.73, 5.25), -PI * .5, Vector2(.55, .72), "STAFF NOTICE", "SHIFT ROSTER\nPOSTED WEEKLY\n\nCHECK WITH DUTY DESK", _mat_plate)
	_add_calendar(Vector3(-14.79, 1.7, 6.48), PI * .5)
	_add_wall_clock(Vector3(-11.79, 2.22, 3.24), PI * .5, .21)
	_add_calendar(Vector3(-11.79, 1.56, 2.55), PI * .5)
	_add_vent(Vector3(-6.36, 2.62, 2.85), -PI * .5, .65, .3)
	_add_coat_rack(Vector3(-6.87, .03, 2.06))


func _bind_model_finishes() -> void:
	# GLB material slots use the same names as the station's shared finishes.
	_finishes = {
		"wood": _mat_wood, "wood_light": _mat_wood_light, "wood_dark": _mat_wood_dark,
		"metal": _mat_metal, "metal_dark": _mat_metal_dark, "metal_light": _mat_metal_light,
		"plastic_dark": _mat_plastic_dark, "plastic_beige": _mat_plastic_beige,
		"plastic_beige_dark": _mat_plastic_beige_dark, "fabric_cushion": _mat_fabric_cushion,
		"paper_aged": _mat_paper_aged, "ceramic": _mat_ceramic, "black": _mat_black,
		"paper": _mat_paper, "paper_shade": _mat_paper_shade, "sheet": _mat_paper, "cover": _mat_paper_aged,
		"led_red": _mat_led_red, "led_green": _mat_led_green, "screen_on": _mat_screen_on,
		"bulb_warm": _mat_bulb_warm, "sofa": _mat_fabric_sofa,
		"red": _mat_red, "water": _mat_water_bottle,
		"vending": _mat_vending_body, "glass": _mat_glass,
		"cardboard": _mat_cardboard, "reflector": _mat_tube_off, "tube": _mat_tube_on,
		"door": _make_world_material(WorldPalette.DOOR_WOOD, _mat_wood.albedo_texture, .9, .78),
		"door_glass": _make_material(WorldPalette.DOOR_GLASS, null, 1, .32, .08),
		"cold_glass": _make_material(WorldPalette.COLD_GREY, null, 1, .32, .08),
		"chrome": _make_material(WorldPalette.CHROME, null, 1, .34, .65),
		"wine": _make_material(WorldPalette.BURGUNDY.darkened(.24)),
		"foil": _make_material(WorldPalette.PAPER_AGED.lightened(.25), null, 1, .36, .4),
		"flint": _make_material(WorldPalette.COLD_WHITE, null, 1, .21, .1, WorldPalette.EMISSION_NONE, 0, .22),
		"amber": _make_material(WorldPalette.BRANDY, null, 1, .38),
	}
	for i in _mat_binders.size():
		_finishes["binder%d" % i] = _mat_binders[i]


func _vending_machine() -> Node3D:
	var model := preload("res://assets/models/office/vending.glb").instantiate() as Node3D
	# The original GLB combines all slots into one mesh. Keep the shell, coils
	# and controls. The paper surface contains both old wrappers and shelf tags.
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D"):
		var shell := ArrayMesh.new()
		for i in part.mesh.get_surface_count():
			var slot := part.mesh.surface_get_material(i).resource_name
			if slot.begins_with("snack") or slot=="paper_aged":
				continue
			shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,part.mesh.surface_get_arrays(i))
			shell.surface_set_material(shell.get_surface_count()-1,_finishes[slot])
		part.mesh = shell
	var display := preload("res://scripts/products/ProductDisplay.gd").new()
	display.name = "VendingProducts"
	model.add_child(display)
	display.stock_vending()
	model.position = Vector3(-4.6,0,7.1)
	model.rotation.y = PI
	add_child(model)
	return model


func _office_model(scene: PackedScene, pos: Vector3, yaw := 0.0, overrides := {}, parent: Node3D = self) -> Node3D:
	var model := _furnished_model(scene, overrides)
	model.position = pos
	model.rotation.y = yaw
	parent.add_child(model)
	return model


func _furnished_model(scene: PackedScene, overrides := {}) -> Node3D:
	var model := scene.instantiate() as Node3D
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		for i in part.mesh.get_surface_count():
			var slot := part.mesh.surface_get_material(i).resource_name
			part.set_surface_override_material(i, overrides.get(slot, _finishes[slot]))
	return model


func _add_office_table(top: Vector3, footprint: Vector2, finish: Material = _mat_wood, floor_y := 0.0, leg_extension := 0.0) -> void:
	# Keep the collider independent of the visual scale and the top at the pickup plane.
	var root := _make_holder(top)
	var height := top.y - floor_y
	var along_z := footprint.y > footprint.x
	var table := _office_model(preload("res://assets/models/office/interview_table.glb"), top, PI * .5 if along_z else 0.0, {"wood": finish})
	var scale_y := (height - leg_extension) / .8
	table.scale = Vector3(maxf(footprint.x, footprint.y) / 1.8, scale_y, minf(footprint.x, footprint.y) / .9)
	if leg_extension <= 0:
		_add_collision_box(root, Vector3(footprint.x, height, footprint.y), Vector3(0, -height / 2, 0))
	else:
		# Room 102: use the GLB's top, apron and foot dimensions in model space.
		# Keep the collision bodies unscaled and leave the knee space open.
		root.rotation.y = table.rotation.y
		var top_depth := .054 * scale_y
		var apron_depth := .142 * scale_y
		_add_collision_box(root, Vector3(1.8, .054, .9) * table.scale, Vector3.DOWN * top_depth / 2)
		_add_collision_box(root, Vector3(1.76, .088, .86) * table.scale, Vector3.DOWN * (top_depth + apron_depth) / 2)
		for x: float in [-.78, .78]:
			for z: float in [-.35, .35]:
				var leg := Vector3(.068 * table.scale.x, height - top_depth, .068 * table.scale.z)
				_add_collision_box(root, leg, Vector3(x * table.scale.x, -height + leg.y / 2, z * table.scale.z))
		# The GLB origin is the work surface. Move only the lower ends of the
		# straight legs and their feet, preserving the apron, bevels and top.
		for part: MeshInstance3D in table.find_children("*", "MeshInstance3D"):
			var extended := ArrayMesh.new()
			for i in part.mesh.get_surface_count():
				var arrays := part.mesh.surface_get_arrays(i)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for j in vertices.size():
					if vertices[j].y < -.4:
						vertices[j].y -= leg_extension / scale_y
				arrays[Mesh.ARRAY_VERTEX] = vertices
				extended.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				extended.surface_set_material(i, part.get_surface_override_material(i))
			part.mesh = extended


func _add_detective_desk(top: Vector3, plaque: String, setback: float, angle: float, powered := true) -> void:
	# -Z is the corridor. Screen, phone keypad and drawers face the chair (+Z).
	var root := _office_model(preload("res://assets/models/office/pedestal_desk.glb"), top)
	if top == ANNA_DESK or top == WELLER_DESK:
		root.name = "AnnaDesk" if top == ANNA_DESK else "WellerDesk"
		var frame: MeshInstance3D = root.get_node("Frame")
		SlidingDrawer.block_ray(frame)
		for index in range(1, 4):
			var assembly := frame.get_node("Drawer%d" % index)
			var drawer := SlidingDrawer.new()
			drawer.name = "Slide"
			drawer.front = assembly.get_node("Front%d" % index)
			drawer.contents = assembly.get_node("Contents%d" % index)
			SlidingDrawer.block_ray(assembly.get_node("Tray%d" % index))
			assembly.add_child(drawer)
			if top == ANNA_DESK and index == 1:
				_add_password_note(drawer.contents)
	_add_collision_box(root, Vector3(2, .77, 1), Vector3(0, -.385, 0))
	_make_chair(top + Vector3(-.12, -.77, setback), angle)
	var crt_position := top + Vector3(-.12, 0, -.12)
	if top == ANNA_DESK:
		_computer = _add_terminal(crt_position, "anna_computer")
	elif top == WELLER_DESK:
		_weller_computer = _add_terminal(crt_position, "weller_computer")
	else:
		_add_crt_monitor(crt_position, 0, powered)
	_add_keyboard(top + Vector3(-.12, 0, .29))
	_office_model(preload("res://assets/models/office/mouse.glb"), top + Vector3(.19, 0, .29))
	_add_desk_phone(top + Vector3(-.47, 0, .17), angle)
	_add_mug(top + Vector3(.32, 0, -.19), powered)
	_add_desk_stationery(root, top, plaque)


func _add_desk_stationery(root: Node3D, top: Vector3, plaque: String) -> void:
	_add_open_cup(root, .04, .09, Vector3(-.47, 0, -.19), _mat_metal_dark)
	for i in 3:
		_add_box_to(root, Vector3(.009, .15 + .02 * i, .009), Vector3(-.49 + i * .02, .08 + .01 * i, -.19), _mat_binders[i % 2], false)
	_add_wall_sign(top + Vector3(.48, .065, -.46), PI, plaque, Vector2(.43, .1), 32, .002, _mat_plate)


func _build_breakroom() -> void:
	_make_box(Vector3(4.6, 0.03, 5.6), Vector3(-3.7, 0.015, 4.4), _mat_floor_alt)
	var sofa := _office_model(preload("res://assets/models/office/sofa.glb"), Vector3(-5.6, .03, 4.2), PI * .5)
	_add_collision_box(sofa, Vector3(2.6, .42, .95), Vector3(0, .21, 0))
	_add_office_table(Vector3(-4.4, .45, 4.2), Vector2(1.4, .8), _mat_wood_light, .03)
	_add_chair(Vector3(-4.75, 0.0, 3.45), PI)
	_add_chair(Vector3(-4.05, 0.0, 3.45), PI)
	_add_chair(Vector3(-4.75, 0.0, 4.95), 0.0)
	_add_chair(Vector3(-4.05, 0.0, 4.95), 0.0)
	_add_mug(Vector3(-4.55, 0.45, 4.12))
	_add_paper_stack(Vector3(-4.22, 0.45, 4.25), 1, true)

	# Coffee station against the east wall.
	_make_box(Vector3(0.55, 1.0, 1.2), Vector3(-1.45, 0.5, 4.0), _mat_wood_dark)
	_make_box(Vector3(0.58, 0.04, 1.24), Vector3(-1.45, 1.02, 4.0), _mat_wood_light, false)
	_office_model(preload("res://assets/models/office/coffee_brewer.glb"), Vector3(-1.45, 1.04, 4), -PI * .5)
	_add_mug(Vector3(-1.38, 1.04, 3.55))
	_add_paper_cup_stack(Vector3(-1.58, 1.04, 4.48))
	_add_wall_sign(Vector3(-1.09, 2.12, 4.0), -PI * 0.5, "COFFEE", Vector2(0.6, 0.14), 28, 0.0038, _mat_plate, WorldPalette.SIGN_TEXT)

	# Vending machine: cabinet with a lit product window, control panel and dispenser.
	var vending := _vending_machine()
	_add_collision_box(vending, Vector3(.9, 1.9, .6), Vector3(0, .95, 0))
	_add_wall_sign(Vector3(-4.69, 1.94, 6.765), PI, "SNACKS", Vector2(.5, .12), 24, .0036, _mat_plate, WorldPalette.SIGN_TEXT)

	# Kitchenette counter, sink and microwave on the north wall.
	var sink := _office_model(preload("res://assets/models/office/sink.glb"), Vector3(-3.55, 0, 7.05), PI)
	_add_collision_box(sink, Vector3(1.2, .93, .5), Vector3(0, .465, 0))
	_add_open_cup(self, .05, .035, Vector3(-4.03, .93, 7.08), _mat_ceramic)
	_add_open_cup(self, .03, .09, Vector3(-3.18, .93, 7.1), _mat_ceramic)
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
	_add_crt_monitor(Vector3(2.25, 0.79, 4.01), PI, true)
	_add_crt_monitor(Vector3(3.05, 0.79, 4.01), PI, true)
	_add_crt_monitor(Vector3(3.85, 0.79, 4.01), PI, false)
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

	_make_chair(Vector3(2.2, 0.0, 3.45), PI)
	_make_chair(Vector3(4.85, 0.0, 2.7), PI * 0.5)

	_add_wall_clock(Vector3(2.05, 2.35, 1.62), 0.0, 0.16)
	_add_wall_sign(Vector3(1.61, 2.3, 2.95), PI * 0.5, "OBSERVATION 201", Vector2(1.15, 0.18), 26, 0.0030, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_sign(Vector3(4.25, 2.32, 1.62), 0.0, "RECORDING", Vector2(0.85, 0.14), 22, 0.0038, _mat_plate, WorldPalette.ACCENT_RED_BRIGHT)
	_make_box(Vector3(0.045, 0.045, 0.03), Vector3(3.72, 2.32, 1.615), _mat_led_red, false)
	_add_vent(Vector3(1.61, 2.62, 2.0), PI * 0.5, 0.6, 0.28)
	_add_trash_bin(Vector3(1.84, 0.0, 1.9), 0.15, 0.4)


func _build_interrogation_one() -> void:
	_add_office_table(Vector3(2, .8075, 6.5), Vector2(1.8, .9))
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
	_make_box(Vector3(2.4, CARPET_102, 4.8), Vector3(7.5, CARPET_102 / 2, 4.5), _mat_carpet_dark, false)
	_add_office_table(TABLE_102, FOOTPRINT_102, _mat_wood, CARPET_102, TABLE_102.y - CARPET_102 - .53)
	_add_chair(Vector3(6.9, 0.0, 2.15), PI)
	_add_chair(Vector3(6.9, 0.0, 3.85), 0.0)
	_add_tape_recorder(TABLE_102 + Vector3(-.28, 0, 0))
	_add_case_folder(TABLE_102 + Vector3(.2, 0, .12), .16)
	_add_mug(TABLE_102 + Vector3(.28, 0, -.2))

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
	var executive := _office_model(preload("res://assets/models/office/pedestal_desk.glb"), desk + Vector3.UP * .8, PI, {"wood": _mat_wood_dark})
	executive.scale = Vector3(1.06, .8 / .77, .92)
	_add_collision_box(_make_holder(desk), Vector3(2.12, .08, .92), Vector3.UP * .76)
	for side: float in [-1, 1]:
		_add_chair(desk + Vector3(.94 * side, 0, 1.09), -.18 * side)
	var chair := desk + Vector3(0, 0, -.84)
	_make_chair(chair, PI)
	_add_crt_monitor(desk + Vector3(.65, .8, .108), PI + .32)
	_add_keyboard(desk + Vector3(.54, .8, -.235), PI + .32)
	_add_desk_phone(desk + Vector3(-.56, .8, -.22), PI - .18)
	_office_model(preload("res://assets/models/office/mouse.glb"), desk + Vector3(.26, .8, -.18), PI + .38)
	_add_case_folder(desk + Vector3(-.14, .8, -.08), PI - .1)
	_add_paper_stack(desk + Vector3(-.72, .8, .19), 3, false)
	_add_desk_lamp(desk + Vector3(-.86, .8, -.13), .6)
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
	var table := Vector3(-.73, 0, -3.85)
	_add_office_table(table + Vector3.UP * .78, Vector2(1.32, .8), _mat_plastic_beige)
	_add_tape_recorder(table + Vector3(-.39, .78, .08), 0)
	for side: float in [-1, 1]:
		var chair := table + Vector3(0, 0, side * .86)
		_add_chair(chair, PI if side < 0 else 0.0)
		_add_scene_marker("Interview103Suspect" if side < 0 else "Interview103Detective", chair + Vector3.UP * .49, PI if side < 0 else 0.0)
	_add_scene_marker("Interview103Dialogue", table + Vector3(0, 1.31, .86), 0)
	_add_vent(Vector3(.82, 2.41, -5.28), 0, .69, .26)
	# The camera was retrofitted, with a surface raceway up to the ceiling.
	_make_box(Vector3(.038, .045, 2.24), Vector3(1.578, 2.57, -3.19), _mat_plastic_beige, false)
	_make_box(Vector3(.038, .43, .045), Vector3(1.578, 2.785, -4.29), _mat_plastic_beige, false)
	_make_box(Vector3(.27, .14, .13), Vector3(1.46, 2.57, -2.1), _mat_metal, false)
	var camera := _make_holder(Vector3(1.3, 2.52, -2.1))
	camera.look_at(table + Vector3.UP * 1.08)
	_add_box_to(camera, Vector3(.19, .16, .34), Vector3.ZERO, _mat_plastic_beige, false)
	_add_box_to(camera, Vector3(.17, .14, .02), Vector3(0, 0, -.17), _mat_black, false)
	_add_cyl_to(camera, .052, .08, Vector3(0, 0, -.21), _mat_metal_dark, false, Vector3(PI * .5, 0, 0))
	_add_box_to(camera, Vector3(.014, .014, .008), Vector3(.063, .046, -.181), _mat_led_red, false)
	for z in [-4.67, -3.62]:
		for y in [1.42, 1.88]:
			_make_box(Vector3(.005, .036, .037), Vector3(1.596, y, z), _mat_wall_lower, false)


func _add_scene_marker(id: String, pos: Vector3, yaw: float) -> void:
	var marker := Marker3D.new()
	marker.name = id
	marker.position = pos
	marker.rotation.y = yaw
	add_child(marker)


func _build_corridor() -> void:
	for x: float in [-11.65, -2.65, 5.65]:
		_add_duplex_outlet(Vector3(x, .36, -1.3))
	_add_cork_board(Vector3(-8, 1.68, -1.29), 0, Vector2(2.4, .92), 7)
	for x in [-6.2, -5.5, -4.8]:
		_add_chair(Vector3(x, 0, -.96), PI)
	_add_poster(Vector3(4.55, 1.68, -1.29), 0, Vector2(.65, .83), "STAFF NOTICE", "SHIFT ROSTER\nPOSTED WEEKLY\n\nCHECK WITH DUTY DESK", _mat_plate)
	_add_wall_sign(Vector3(7.2, 2.53, -1.29), 0, "PERSONNEL LOCKER ROOM", Vector2(1.56,.21), 32, .0034)

	var cooler := _office_model(preload("res://assets/models/office/cooler.glb"), Vector3(-3.4, 0, -1.05))
	_add_collision_box(cooler, Vector3(.45, .9, .45), Vector3(0, .45, 0))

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
	_add_locker_bank(Vector3(7.2, 0, -5.93), 0, 9)
	_add_locker_bank(Vector3(5.28, 0, -2.22), PI, 3)
	_add_locker_bank(Vector3(8.76, 0, -2.22), PI, 2)
	_add_ceiling_vent(7.2, -2.85)
	_build_personal_locker()
	_make_interactable3d("lockers", "PROMPT_LOCKERS", Interactable3D.InteractionType.TRIGGER, Vector3(5.4, 1, -5.9), Vector3(2.8, 1.8, .12))


func _build_personal_locker() -> void:
	var shell := _make_holder(Vector3(9.84, 0, -2.22), PI)
	_add_collision_box(shell, Vector3(.72, 1.8, .5), Vector3(0,.9,-.25))
	_add_box_to(shell, Vector3(.72,1.8,.025), Vector3(0,.9,-.49), _mat_metal_dark, false)
	for x in [-.35, .35]:
		_add_box_to(shell, Vector3(.02,1.8,.5), Vector3(x,.9,-.25), _mat_metal, false)
	const SHELF_Y := 1.45
	for y in [.06, SHELF_Y, 1.79]:
		_add_box_to(shell, Vector3(.69,.022,.47), Vector3(0,y,-.25), _mat_metal, false)
	# Front-to-back rail through the hanger hook, suspended under the shelf.
	_add_cyl_to(shell, .014, .39, Vector3(0,1.362,-.255), _mat_metal_light, false, Vector3(PI * .5,0,0))
	for z in [-.43, -.08]:
		_add_box_to(shell, Vector3(.026,.078,.026), Vector3(0,1.401,z), _mat_metal_dark, false)
	_locker_hinge = _make_holder_child(shell, Vector3(-.36,0,.015), 0)
	var door := _office_model(preload("res://assets/models/office/locker_door.glb"), Vector3(.36, 0, 0), 0, {}, _locker_hinge)
	var tag := _add_wall_sign(shell.to_global(Vector3(0,1.68,.03)), PI, "A. CROWFORD", Vector2(.38,.072), 40,.0011, _mat_paper_aged, WorldPalette.INK)
	tag.reparent(_locker_hinge)
	_locker_action = _make_interactable3d("anna_locker", "PROMPT_LOCKER_OPEN", Interactable3D.InteractionType.TRIGGER, shell.to_global(Vector3(0,.9,.015)), Vector3(.71,1.78,.08))
	_locker_action.reparent(_locker_hinge)
	_locker_action.rotation = Vector3.ZERO
	_locker_action.highlight_root = door
	_locker_action.highlight_enabled = true
	_office_model(preload("res://assets/models/office/personal_kit.glb"), Vector3.ZERO, 0, {}, shell)
	var bottle := _office_model(preload("res://assets/models/office/lowmill.glb"), Vector3(.19,SHELF_Y + .012,-.073), -.1, {}, shell)
	_build_brandy_bottle(bottle)
	_brandy_action = _make_interactable3d("locker_brandy", "PROMPT_BRANDY", Interactable3D.InteractionType.TRIGGER, bottle.global_position + Vector3.UP * .08, Vector3(.13,.18,.105))
	_brandy_action.highlight_root = bottle
	_brandy_action.highlight_enabled = true
	_update_brandy_action()


func _build_brandy_bottle(root: Node3D) -> void:
	_brandy_liquid = _office_model(preload("res://assets/models/office/lowmill_fill.glb"), Vector3.ZERO, 0, {}, root)
	_brandy_liquid.visible = not GameManager.has_flag(GameManager.LOCKER_BRANDY_CONSUMED)
	for brand: bool in [true, false]:
		var label := Label3D.new()
		label.text = "LOWMILL" if brand else "B R A N D Y"
		label.pixel_size = .0002
		label.font_size = 52 if brand else 33
		label.outline_size = 0
		label.modulate = WorldPalette.INK if brand else WorldPalette.PAPER
		label.position = Vector3(0,.062 if brand else .04,.024)
		root.add_child(label)


func _toggle_locker() -> void:
	_locker_action.is_active = false
	_locker_open = not _locker_open
	_update_brandy_action()
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Stop short of the wall rail, then settle back slightly on the hinge.
	if _locker_open:
		tween.tween_property(_locker_hinge, "rotation:y", deg_to_rad(-109), .62)
		tween.tween_property(_locker_hinge, "rotation:y", deg_to_rad(-107), .14)
	else:
		tween.tween_property(_locker_hinge, "rotation:y", 0.0, .55)
	await tween.finished
	_locker_action.is_active = true
	_locker_action.prompt_key = "PROMPT_LOCKER_CLOSE" if _locker_open else "PROMPT_LOCKER_OPEN"
	_update_brandy_action()
	if _locker_open:
		_locker_thought("anna_locker")


func _update_brandy_action() -> void:
	_brandy_action.is_active = _locker_open and _locker_action.is_active and _brandy_liquid.visible
	_brandy_action._volume.collision_layer = InteractionVolume.INTERACTION_LAYER if _brandy_action.is_active else 0


func _locker_thought(id: String) -> void:
	var lines := _flavor_sequence(id)
	if not lines.is_empty():
		_start_dialogue(lines, Callable())


func _build_lobby() -> void:
	# Reception faces the waiting bench, leaving the entrance aisle clear.
	var desk := Vector3(-18.2, 0, 1.42)
	var counter := _office_model(preload("res://assets/models/office/reception.glb"), desk, PI)
	# The public panel is at +Z in the counter's local space. Leave the knee well open.
	_add_collision_box(counter, Vector3(2.5, .06, .68), Vector3.UP * 1.02)
	_add_collision_box(counter, Vector3(2.38, .99, .08), Vector3(0, .495, .27))
	for side in [-1, 1]:
		_add_collision_box(counter, Vector3(.748, .99, .55), Vector3(side * .826, .495, -.045))
	_add_collision_box(counter, Vector3(.824, .027, .41), Vector3(0, .839, -.244))
	_add_wall_sign(desk + Vector3(0, .76, -.31), PI, "INFORMATION", Vector2(1, .16), 28, .004, _mat_plate, WorldPalette.SIGN_TEXT)
	_make_chair(desk + Vector3(0, 0, .72), 0)
	var seat := Marker3D.new()
	seat.name = "SecretarySeat"
	seat.position = desk + Vector3(0, .49, .72)
	seat.rotation.y = 0
	add_child(seat)
	_add_crt_monitor(desk + Vector3(.12, 1.05, -.02), 0, true)
	_add_keyboard(desk + Vector3(.07, .853, .31), 0)
	_office_model(preload("res://assets/models/office/mouse.glb"), desk + Vector3(-.23, .853, .31), 0)
	_add_desk_phone(desk + Vector3(-.48, 1.05, .05), 0)
	_add_paper_stack(desk + Vector3(.61, 1.05, .08), 2, false, 0)
	_add_mug(desk + Vector3(.95, 1.05, .16))
	_add_in_tray(desk + Vector3(-.94, 1.05, -.02))

	_add_bench(Vector3(-17.25, 0, -2.72), PI, 1.8, true)
	_add_paper_stack(Vector3(-17.22, 0.47, -2.72), 1, true, PI)

	# Entrance mat, sickly plant, brochure rack and bin.
	_make_box(Vector3(.76, .006, 2.1), Vector3(-19.9, .003, 0), _mat_rubber_mat, false)
	_add_plant(Vector3(-15.62, 0, 2.65), .95)
	_add_brochure_rack(Vector3(-18.82, 0, -2.74), 0)
	_add_trash_bin(Vector3(-19.67, 0, -2.64), .15, .42)

	# Naming and public information.
	_add_wall_sign(Vector3(-20.29, 2.68, 0), PI * .5, "REDFORD POLICE DEPARTMENT", Vector2(2.3, .24), 40, .0032, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_wall_sign(Vector3(-20.29, 2.4, 0), PI * .5, "SPECIAL INTERROGATION DIVISION", Vector2(1.9, .17), 26, .0033, _mat_plate, WorldPalette.SIGN_WARM)
	_add_wall_clock(Vector3(-15.19, 2.25, 1.72), -PI * .5, 0.16)
	_add_wall_sign(Vector3(-15.19, 2.0, -1.72), -PI * .5, "ALL VISITORS MUST\nREPORT TO THE DESK", Vector2(1.15, 0.3), 26, 0.0030, _mat_paper_aged, WorldPalette.INK)
	_add_poster(Vector3(-18.3, 1.75, 3.1), PI, Vector2(0.68, 0.9), "PUBLIC INFORMATION", "REDFORD POLICE\nDEPARTMENT\n\nEMERGENCY: 911", _mat_plate)
	_add_poster(Vector3(-17.9, 1.75, -3.1), 0, Vector2(0.68, 0.9), "CRIME STOPPERS", "REPORT SUSPICIOUS\nACTIVITY\n\nANONYMOUS TIPS", _mat_red_bright)
	_add_fire_alarm(Vector3(-15.2, 1.35, -1.18), -PI * .5)


func _build_fire_escape() -> void:
	_make_box(Vector3(2.3, 0.012, 5.6), Vector3(12.65, 0.006, 1.5), _mat_concrete, false)
	# Utility locker along the west wall.
	var cabinet := _office_model(preload("res://assets/models/office/utility_cabinet.glb"), Vector3(11.65, .012, 2.2), PI * .5)
	_add_collision_box(cabinet, Vector3(1.6, .65, .3), Vector3.UP * .325)

	# Improvised ash can by the electrical panel.
	_add_cyl_to(self, 0.12, 0.35, Vector3(12.4, 0.175, 3.9), _mat_metal_dark, false)
	_add_cyl_to(self, 0.13, 0.03, Vector3(12.4, 0.36, 3.9), _mat_metal, false)
	_add_cyl_to(self, 0.1, 0.02, Vector3(12.4, 0.372, 3.9), _mat_paper_aged, false)
	_make_box(Vector3(0.03, 0.008, 0.007), Vector3(12.34, 0.386, 3.86), _mat_paper, false)
	_make_box(Vector3(0.03, 0.008, 0.007), Vector3(12.47, 0.386, 3.95), _mat_paper, false)

	_add_no_smoking_sign()

	_make_box(Vector3(0.5, 0.7, 0.14), Vector3(13.15, 1.45, 4.21), _mat_metal_dark, false)
	_make_box(Vector3(0.4, 0.58, 0.02), Vector3(13.15, 1.45, 4.13), _mat_metal, false)
	_make_box(Vector3(0.16, 0.12, 0.01), Vector3(13.15, 1.56, 4.115), _mat_paper_aged, false)
	_make_box(Vector3(0.035, 0.035, 0.015), Vector3(13.14, 1.28, 4.115), _mat_led_red, false)
	_add_fire_extinguisher(Vector3(11.5, 0.98, 3.15), PI * 0.5)
	var wall_light := _make_holder(Vector3(11.5, 2.8, 1.2), PI * 0.5)
	_add_surface_switch(wall_light)
	_add_box_to(wall_light, Vector3(0.22, 0.14, 0.08), Vector3(0, 0, 0.04), _mat_metal_dark, false)
	_add_box_to(wall_light, Vector3(0.15, 0.08, 0.02), Vector3(0, 0, 0.09), _mat_tube_on, false)

	# Window frame, blinds half raised and an overcast backdrop beyond the stairs.
	_add_window_frame(Vector3(13.8, 1.4, 2.1), -PI * 0.5, 2.6, 1.8)
	_add_blinds(Vector3(13.72, 2.27, 2.1), -PI * 0.5, 2.54, 0.29)
	_build_service_yard()

	_add_wall_sign(Vector3(12.55, 2.1, 4.28), PI, "FIRE ESCAPE\nAUTHORIZED PERSONNEL ONLY", Vector2(1.4, 0.34), 22, 0.0030, _mat_plate, WorldPalette.SIGN_TEXT)
	_add_exit_sign(Vector3(11.08, 2.45, 0.0), -PI * 0.5)
	_add_exit_sign(Vector3(13.8, 2.45, -0.15), -PI * 0.5)

	_build_exterior_stairs()


func _add_surface_switch(lamp: Node3D) -> void:
	# Local +X runs toward the corridor door. Both conduit ends enter a housing.
	var face := Vector3(PI * .5, 0, 0)
	_add_cyl_to(lamp, .012, .25, Vector3(.23, 0, .029), _mat_metal, false, Vector3(0, 0, PI * .5))
	_add_cyl_to(lamp, .012, 1.395, Vector3(.39, -.736, .029), _mat_metal)
	_add_box_to(lamp, Vector3(.092, .092, .055), Vector3(.39, 0, .028), _mat_metal_dark, false)
	_add_cyl_to(lamp, .04, .012, Vector3(.39, 0, .058), _mat_metal, false, face)
	for y: float in [-.17, -.75, -1.29]:
		_add_box_to(lamp, Vector3(.062, .019, .007), Vector3(.39, y, .004), _mat_metal, false)
		_add_cyl_to(lamp, .016, .02, Vector3(.39, y, .029), _mat_metal_light)
		for x: float in [.366, .414]:
			_add_cyl_to(lamp, .004, .006, Vector3(x, y, .01), _mat_metal_dark, false, face)
	var housing := _make_holder_child(lamp, Vector3(.39, -1.5, 0))
	_add_box_to(housing, Vector3(.095, .15, .057), Vector3(0, 0, .029), _mat_metal_dark, false)
	_add_cyl_to(housing, .018, .027, Vector3(0, .084, .029), _mat_metal)
	_add_box_to(housing, Vector3(.088, .143, .009), Vector3(0, 0, .061), _mat_plastic_beige, false)
	_add_box_to(housing, Vector3(.025, .05, .006), Vector3(0, 0, .068), _mat_plastic_dark, false)
	_add_box_to(housing, Vector3(.015, .021, .032), Vector3(0, .007, .079), _mat_paper, false).rotation.x = -.5
	for y: float in [-.053, .053]:
		_add_cyl_to(housing, .004, .003, Vector3(0, y, .066), _mat_metal, false, face)


func _add_no_smoking_sign() -> void:
	var sign_root := _add_wall_sign(Vector3(12.4, 1.49, 4.298), PI, "SIGN_NO_SMOKING", Vector2(.4, .49), 44, .00136, _mat_paper, WorldPalette.ACCENT_RED)
	var label := sign_root.get_child(-1) as Label3D
	label.position.y = -.168
	var symbol := _make_holder_child(sign_root, Vector3(0, .045, .034))
	var ring := MeshInstance3D.new()
	var circle := TorusMesh.new()
	circle.inner_radius = .128
	circle.outer_radius = .152
	circle.rings = 48
	circle.ring_segments = 8
	ring.mesh = circle
	ring.rotation.x = PI * .5
	ring.scale.y = .24
	ring.material_override = _mat_red_bright
	symbol.add_child(ring)
	_add_box_to(symbol, Vector3(.157, .021, .002), Vector3(-.014, -.031, 0), _mat_black, false)
	_add_box_to(symbol, Vector3(.018, .021, .002), Vector3(.082, -.031, 0), _mat_black, false)
	for x: float in [.066, .088]:
		_add_box_to(symbol, Vector3(.009, .043, .002), Vector3(x, .012, 0), _mat_black, false).rotation.z = .38
		_add_box_to(symbol, Vector3(.009, .042, .002), Vector3(x, .05, 0), _mat_black, false).rotation.z = -.38
	_add_box_to(symbol, Vector3(.28, .025, .003), Vector3(0, 0, .004), _mat_red_bright, false).rotation.z = -PI * .25
	for y: float in [-.228, .228]:
		_add_cyl_to(sign_root, .005, .004, Vector3(0, y, .032), _mat_metal, false, Vector3(PI * .5, 0, 0))


func _build_service_yard() -> void:
	# Continue the facade below and above the playable floor.
	for y: float in [-5.0, 8.0]:
		_make_box(Vector3(0.4, 10, 6), Vector3(14, y, 1.5), _mat_concrete, false)
	for z: float in [-6.5, 9.5]:
		_make_box(Vector3(0.4, 23, 10), Vector3(14, 1.5, z), _mat_concrete, false)
	var road := ShaderMaterial.new()
	road.shader = preload("res://shaders/yard_asphalt.gdshader")
	road.set_shader_parameter("grain", _mat_concrete.albedo_texture)
	road.set_shader_parameter("asphalt", WorldPalette.ASPHALT)
	_yard_materials.append(road)
	_make_box(Vector3(40, 0.2, 210), Vector3(22, -7, 0), road, false)
	# Stop both curbs at the driveway.
	for span in [Vector2(-97, 5.1), Vector2(10.8, 99)]:
		var middle: float = (span.x + span.y) * 0.5
		var length: float = span.y - span.x
		_make_box(Vector3(2.6, 0.13, length), Vector3(24.7, -6.835, middle), _mat_concrete, false)
		_make_box(Vector3(0.2, 0.15, length), Vector3(23.3, -6.825, middle), _mat_concrete, false)
	var details := _yard_details
	details.name = "YardDetails"
	details.position.y = -6.9
	add_child(details)
	details.build(_mat_metal_dark)
	var blue := Vector3(21.95, -6.9, -0.65)
	var maroon := Vector3(21.93, -6.9, 13.55)
	_add_parked_sedan(blue, WorldPalette.FLAG_NAVY, false)
	_add_parked_sedan(maroon, WorldPalette.BURGUNDY, true)
	road.set_shader_parameter("blue_car", Vector2(blue.x, blue.z))
	road.set_shader_parameter("maroon_car", Vector2(maroon.x, maroon.z))
	_add_yard_bins()
	_street_lens = _make_emissive(WorldPalette.SODIUM, 1.35)
	for z: float in [-19.5, -2.6, 12.2, 29.1]:
		var foot := Vector3(23.62, -6.77, z)
		_add_cyl_to(self, 0.075, 5.36, foot + Vector3.UP * 2.68, _mat_metal_dark)
		_add_cyl_to(self, 0.16, 0.52, foot + Vector3.UP * 0.26, _mat_metal_dark)
		_add_cyl_to(self, 0.055, 1.46, foot + Vector3(-0.68, 5.3, 0), _mat_metal, false, Vector3(0, 0, PI * 0.5))
		var lamp := foot + Vector3(-1.38, 5.22, 0)
		_make_box(Vector3(0.77, 0.16, 0.44), lamp, _mat_metal_dark, false)
		_make_box(Vector3(0.63, 0.055, 0.39), lamp + Vector3.DOWN * 0.1, _street_lens, false)
		_street_lights.append(_add_spot(lamp + Vector3.DOWN * 0.17, lamp + Vector3(-1, -5, 0), WorldPalette.SODIUM, 5.6, 10.6, 48, false))
	for i in 6:
		_make_box(Vector3(4.5, 0.012, 0.09), Vector3(17, -6.895, -6 + 2.5 * i), _mat_paper_shade, false)
	# Window looks along +X. Increasing Z moves a building to the right.
	var masonry := _yard_masonry_texture()
	var red := _yard_brick(WorldPalette.OLD_BRICK, masonry)
	var brown := _yard_brick(WorldPalette.DARK_BRICK, masonry)
	var distant := _yard_brick(WorldPalette.STEEL.lightened(0.22), masonry)
	var panes: Array[ShaderMaterial] = []
	for i in 15:
		var pane := ShaderMaterial.new()
		pane.shader = preload("res://shaders/yard_window.gdshader")
		pane.set_shader_parameter("style", i % 5)
		pane.set_shader_parameter("light_mode", floori(i / 5.0))
		_yard_materials.append(pane)
		pane.set_shader_parameter("glass", WorldPalette.OVERCAST_SKY if i % 5 else WorldPalette.STEEL)
		pane.set_shader_parameter("fabric", WorldPalette.FADED_BEIGE if i % 5 == 3 else WorldPalette.COLD_GREY)
		pane.set_shader_parameter("lamp", WorldPalette.SODIUM)
		panes.append(pane)
	# The right flank hides part of the alley when seen from the window.
	const FRONT := 26.0
	_add_yard_house(FRONT, -6.15, 10, 4, red, panes)
	_add_yard_house(FRONT, 19.8, 8, 4, brown, panes)
	_add_yard_house(40.0, 11.0, 10, 5, distant, panes)
	# Extend beyond the steepest sightline through the 0.4 m window recess.
	for i in 3:
		var offset := (i + 0.5) * 22.5
		_add_yard_house(FRONT, -17.4 - offset, 10, 5 if i == 1 else 4, red if i == 1 else brown, panes, true)
		_add_yard_house(FRONT, 28.8 + offset, 10, 4 if i == 1 else 5, brown if i == 1 else red, panes, true)


func _add_parked_sedan(pos: Vector3, color: Color, compact: bool) -> void:
	var car := preload("res://scripts/world/ParkedSedan.gd").new()
	car.name = "MaroonSedan" if compact else "BlueSedan"
	car.position = pos
	car.rotation.y = PI if compact else 0.0
	add_child(car)
	car.build(color, compact)


func _add_yard_bins() -> void:
	var paint := _make_world_material(WorldPalette.GRIME_GREEN, _mat_concrete.albedo_texture, 0.7, 0.86, 0.16)
	for z: float in [-10.4, 0.42]:
		var bin := _make_holder(Vector3(25.04, -6.77, z))
		_add_box_to(bin, Vector3(1.08, 1.04, 1.78), Vector3(0, 0.66, 0), paint, false)
		for side: float in [-1.0, 1.0]:
			_add_box_to(bin, Vector3(1.17, 0.09, 0.91), Vector3(0, 1.22, side * 0.46), _mat_plastic_dark, false)
			_add_box_to(bin, Vector3(0.065, 0.96, 0.075), Vector3(-0.55, 0.66, side * 0.64), paint, false)
			for x: float in [-0.4, 0.4]:
				_add_cyl_to(bin, 0.105, 0.085, Vector3(x, 0.105, side * 0.73), _mat_black, false, Vector3(0, 0, PI * 0.5))


# Filter brick tone and mortar coverage together as the facade recedes.
func _yard_masonry_texture() -> ImageTexture:
	var img := Image.create(512, 512, false, Image.FORMAT_RG8)
	img.fill(Color(0.5, 1, 0))
	for row in 32:
		for col in 16:
			var tone := (hash(Vector2i(col, row)) % 256) / 255.0
			var x := col * 32 + (row % 2) * 16
			img.fill_rect(Rect2i(x, row * 16, 31, 15), Color(tone, 0, 0))
			if x > 480:
				img.fill_rect(Rect2i(0, row * 16, 15, 15), Color(tone, 0, 0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _yard_brick(color: Color, masonry: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/yard_brick.gdshader")
	material.set_shader_parameter("brick", color)
	material.set_shader_parameter("masonry", masonry)
	material.set_shader_parameter("grain", _mat_concrete.albedo_texture)
	_yard_materials.append(material)
	return material


func _add_yard_house(front: float, center: float, bays: int, floors: int, finish: Material, panes: Array, outer := false) -> void:
	var house := _make_holder(Vector3(front, -6.9, center), -PI * 0.5)
	var width := bays * 2.25
	# Leave 1.1 m of brick above the top window frames before the cornice.
	var height := floors * 3.15 + 1.6
	var wall_height := height - 1.0 - 0.125
	_add_box_to(house, Vector3(width, wall_height, 9), Vector3(0, 1.0 + wall_height * 0.5, -4.5), finish, false)
	_add_box_to(house, Vector3(width, 1, 9.1), Vector3(0, 0.5, -4.5), _mat_concrete, false)
	var stepped := bays == 8 or (outer and floors == 5)
	_add_yard_roof(house, width, height, finish, stepped)
	_add_yard_lintels(house, bays, floors)
	if outer:
		# Repeated window details share one draw call per material on each facade.
		for part in 3:
			var windows := MultiMesh.new()
			windows.transform_format = MultiMesh.TRANSFORM_3D
			var box := BoxMesh.new()
			box.size = [Vector3(1.08, 1.95, 0.1), Vector3(0.92, 1.8, 0.03), Vector3(1.24, 0.14, 0.32)][part]
			box.material = [_mat_metal_dark, panes[1], _mat_concrete][part]
			windows.mesh = box
			windows.use_custom_data = part == 1
			windows.instance_count = bays * floors
			var offset: Vector3 = [Vector3(0, 0, 0.05), Vector3(0, 0, 0.12), Vector3(0, -0.98, 0.13)][part]
			for col in bays:
				for level in floors:
					var pos := Vector3((col - (bays - 1) * 0.5) * 2.25, 2.55 + level * 3.15, 0)
					var index := col * floors + level
					windows.set_instance_transform(index, Transform3D(Basis.IDENTITY, pos + offset))
					if part == 1:
						var key := hash(Vector3i(roundi(center * 10), col, level))
						var mode := _window_light_mode(key, key % 100 < 4)
						windows.set_instance_custom_data(index, Color(1.0, (key >> 8) % 5, float(mode), 0))
			var batch := MultiMeshInstance3D.new()
			batch.multimesh = windows
			house.add_child(batch)
		return
	if front < 40.0:
		for side: float in [-1.0, 1.0]:
			var x := side * (width * 0.5 - 0.24)
			_add_cyl_to(house, 0.077, height - 0.35, Vector3(x, (height + 0.35) * 0.5, 0.11), _mat_metal)
			for level in floors:
				_add_cyl_to(house, 0.095, 0.09, Vector3(x, 0.95 + level * 3.15, 0.11), _mat_metal_dark)
			_add_cyl_to(house, 0.077, 0.37, Vector3(x, 0.27, 0.23), _mat_metal, false, Vector3(-PI * 0.25, 0, 0))
			var vent := Vector3(side * 2.25, 1.48, 0.045)
			_add_box_to(house, Vector3(0.72, 0.52, 0.09), vent, _mat_metal_dark, false)
			for i in 5:
				_add_box_to(house, Vector3(0.62, 0.035, 0.075), vent + Vector3(0, (i - 2) * 0.085, 0.065), _mat_metal, false)
	_add_yard_windows(house, bays, floors, panes)
	if front < 40.0:
		var facing := 1.0 if center < 2.1 else -1.0
		var flank := _make_holder_child(house, Vector3(facing * width * 0.5, 0, -4.5), facing * PI * 0.5)
		_add_yard_windows(flank, 4, floors, panes)
		_add_yard_lintels(flank, 4, floors)


func _add_yard_roof(house: Node3D, width: float, height: float, brick: Material, stepped: bool) -> void:
	# Keep the coping at the same elevation on both sides of the alley.
	_add_box_to(house, Vector3(width, 0.1, 9.22), Vector3(0, height - 0.075, -4.5), _mat_metal_dark, false)
	_add_box_to(house, Vector3(width, 0.15, 9.36), Vector3(0, height + 0.05, -4.5), _mat_concrete, false)
	if stepped:
		# Raised brick piers at the corners and over the central pair of bays.
		for x: float in [-width * 0.5 + 0.38, 0.0, width * 0.5 - 0.38]:
			var span := 4.42 if x == 0.0 else 0.65
			_add_box_to(house, Vector3(span, 0.32, 0.48), Vector3(x, height + 0.285, -0.19), brick, false)
			_add_box_to(house, Vector3(span + 0.1, 0.11, 0.61), Vector3(x, height + 0.5, -0.19), _mat_concrete, false)
		_add_box_to(house, Vector3(width, 0.095, 0.13), Vector3(0, height - 0.61, 0.065), _mat_concrete, false)
	else:
		# A projecting cornice with a recessed shadow line under its lip.
		_add_box_to(house, Vector3(width, 0.105, 0.14), Vector3(0, height - 0.53, 0.07), _mat_metal_dark, false)
		_add_box_to(house, Vector3(width, 0.12, 0.24), Vector3(0, height - 0.4175, 0.12), _mat_concrete, false)
	for side: float in [-1.0, 1.0]:
		var stack := Vector3(side * width * 0.34, height + 0.29, -2)
		_add_box_to(house, Vector3(0.8, 0.33, 0.9), stack, brick, false)
		_add_box_to(house, Vector3(0.9, 0.095, 1.0), stack + Vector3.UP * 0.21, _mat_concrete, false)


func _add_yard_lintels(wall: Node3D, bays: int, floors: int) -> void:
	var stone := BoxMesh.new()
	stone.size = Vector3(1.34, 0.185, 0.15)
	stone.material = _mat_concrete
	var lintels := MultiMesh.new()
	lintels.transform_format = MultiMesh.TRANSFORM_3D
	lintels.mesh = stone
	lintels.instance_count = bays * floors
	for col in bays:
		for level in floors:
			var x := (col - (bays - 1) * 0.5) * 2.25
			var y := 2.55 + level * 3.15 + 0.975 + stone.size.y * 0.5
			lintels.set_instance_transform(col * floors + level, Transform3D(Basis.IDENTITY, Vector3(x, y, 0.075)))
	var batch := MultiMeshInstance3D.new()
	batch.name = "StoneLintels"
	batch.multimesh = lintels
	wall.add_child(batch)


# Matches yard_window.gdshader: off, always lit, evening only.
func _window_light_mode(key: int, day_light: bool) -> int:
	if day_light:
		return 1
	return 2 if key % 100 < 34 else 0


func _add_yard_windows(wall: Node3D, bays: int, floors: int, panes: Array) -> void:
	for col in bays:
		var x := (col - (bays - 1) * 0.5) * 2.25
		_add_box_to(wall, Vector3(0.95, 0.5, 0.08), Vector3(x, 0.42, 0.06), _mat_metal_dark, false)
		for level in floors:
			var y := 2.55 + level * 3.15
			var key := hash(Vector3i(roundi(wall.global_position.z * 10), col, level))
			var day_light := key % 100 < 4
			if wall.global_position.x == 26.0:
				day_light = (bays == 10 and col == 2 and level == 2) or (bays == 8 and col == 0 and level == 1)
			var mode := _window_light_mode(key, day_light)
			var style := (key >> 8) % 5
			var pane: Material = panes[style + 5 * mode]
			_add_box_to(wall, Vector3(1.08, 1.95, 0.1), Vector3(x, y, 0.05), _mat_metal_dark, false)
			_add_box_to(wall, Vector3(0.92, 1.8, 0.03), Vector3(x, y, 0.12), pane, false)
			_add_box_to(wall, Vector3(1, 0.065, 0.05), Vector3(x, y, 0.15), _mat_metal_dark, false)
			_add_box_to(wall, Vector3(1.24, 0.14, 0.32), Vector3(x, y - 0.98, 0.13), _mat_concrete, false)
			if (key >> 16) % 17 == 0:
				var unit := Vector3(x, y - 0.61, 0.32)
				_add_box_to(wall, Vector3(0.8, 0.56, 0.48), unit, _mat_metal, false)
				for slat in 5:
					_add_box_to(wall, Vector3(0.65, 0.045, 0.04), unit + Vector3(0, slat * 0.08 - 0.16, 0.25), _mat_metal_dark, false)


# Two alternating rows of raised steel lozenges. Filter the bevels at oblique angles.
func _make_tread_texture() -> ImageTexture:
	const CELL := 48
	var img := Image.create(CELL * 2, CELL * 2, false, Image.FORMAT_RGB8)
	for y in img.get_height():
		for x in img.get_width():
			var tilt := 1.0 if (x < CELL) == (y < CELL) else -1.0
			var u := (float(x % CELL) + 0.5) / CELL - 0.5
			var v := (float(y % CELL) + 0.5) / CELL - 0.5
			var along := (u + tilt * v) * 1.42
			var across := (u - tilt * v) * 5.1
			var d := sqrt(along * along + across * across)
			var height := 1.0 - smoothstep(0.52, 1.0, d)
			var bevel := across * (1.0 - smoothstep(0.76, 1.1, d))
			img.set_pixel(x, y, Color(height, 0.5 + bevel * 0.5, 0.5 - tilt * bevel * 0.5))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_exterior_stairs() -> void:
	# Two parallel runs behind the locked door. The outer one passes the window.
	var steel := ShaderMaterial.new()
	steel.shader = preload("res://shaders/fire_escape.gdshader")
	steel.set_shader_parameter("steel", WorldPalette.METAL)
	steel.set_shader_parameter("oxide", WorldPalette.DARK_BROWN.lerp(WorldPalette.OLD_BRICK, 0.55))
	steel.set_shader_parameter("grain", _mat_concrete.albedo_texture)
	_yard_materials.append(steel)
	var tread_plate := steel.duplicate() as ShaderMaterial
	_yard_materials.append(tread_plate)
	tread_plate.set_shader_parameter("checker_plate", true)
	tread_plate.set_shader_parameter("tread", _make_tread_texture())
	const DROP := 6.9 / 4.0
	for level in 4:
		var y := -DROP * level
		var turn := level % 2 == 1
		var z := 4.35 if turn else -0.15
		var edge := z + (0.75 if turn else -0.75)
		_make_box(Vector3(2.8, 0.16, 1.5), Vector3(15.6, y - 0.08, z), tread_plate, false)
		for x: float in [14.25, 15.6, 16.95]:
			_add_cyl_to(self, 0.029, 1.1, Vector3(x, y + 0.52, edge), steel)
		for h: float in [0.53, 1.06]:
			var radius := 0.034 if h > 1.0 else 0.021
			_add_cyl_to(self, radius, 2.75, Vector3(15.6, y + h, edge), steel, false, Vector3(0, 0, PI * 0.5))
			_add_cyl_to(self, radius, 1.5, Vector3(16.95, y + h, z), steel, false, Vector3(PI * 0.5, 0, 0))
			if level == 0:
				var guard_x := 14.9
				_add_cyl_to(self, radius, 1.3, Vector3(guard_x, y + h, 0.6), steel, false, Vector3(0, 0, PI * 0.5))
		for anchor: float in [z - 0.58, z + 0.58]:
			_make_box(Vector3(0.07, 0.45, 0.34), Vector3(14.23, y - 0.28, anchor), steel, false)
			_make_box(Vector3(2.65, 0.12, 0.1), Vector3(15.5, y - 0.22, anchor), steel, false)
			_make_box(Vector3(2.9, 0.1, 0.09), Vector3(15.45, y - 0.97, anchor), steel, false, Vector3(0, 0, 0.52))
		var start := Vector3(14.9 if turn else 16.3, y, 3.6 if turn else 0.6)
		_build_stair_flight(start, -1.0 if turn else 1.0, DROP, steel, tread_plate)
	_stairs_light = _add_omni(Vector3(16, 2.5, 2), WorldPalette.LIGHT_DAYLIGHT, 0.0, 7, false)


func _build_stair_flight(start: Vector3, direction: float, drop: float, steel: Material, tread_plate: Material) -> void:
	const COUNT := 10
	var span := Vector3(0, -drop, direction * 3.0)
	var angle := Vector3(atan2(drop * direction, 3.0), 0, 0)
	for i in COUNT:
		var tread := start + span * ((i + 0.5) / COUNT)
		_make_box(Vector3(1.28, 0.045, 0.28), tread, tread_plate, false)
		_make_box(Vector3(1.28, 0.08, 0.024), tread + Vector3(0, -0.02, direction * 0.14), steel, false)
		_make_box(Vector3(1.22, 0.009, 0.049), tread + Vector3(0, 0.026, direction * 0.104), _mat_rubber_mat, false)
	for side: float in [-0.65, 0.65]:
		var base := start + Vector3.RIGHT * side
		var mid := base + span * 0.5
		_make_box(Vector3(0.05, 0.2, span.length()), mid + Vector3.DOWN * 0.09, steel, false, angle)
		_make_box(Vector3(0.09, 0.018, span.length()), mid + Vector3.DOWN * 0.19, steel, false, angle)
		var rail_rotation := Vector3(atan2(span.z, span.y), 0, 0)
		for h: float in [0.53, 1.06]:
			_add_cyl_to(self, 0.034 if h > 1.0 else 0.021, span.length(), mid + Vector3.UP * h, steel, false, rail_rotation)
		for i in 4:
			var foot := base + span * (i / 3.0)
			_add_cyl_to(self, 0.026, 1.18, foot + Vector3.UP * 0.47, steel)
			_add_cyl_to(self, 0.037, 0.095, foot + Vector3.UP * 0.105, steel)
			_add_cyl_to(self, 0.042, 0.095, foot + Vector3.UP * 1.06, steel, false, rail_rotation)
			_make_box(Vector3(0.075, 0.22, 0.14), foot + Vector3.DOWN * 0.045, steel, false)
			for height: float in [-0.1, 0.01]:
				_add_cyl_to(self, 0.021, 0.1, foot + Vector3.UP * height, _mat_metal, false, Vector3(0, 0, PI * 0.5))


func _add_duplex_outlet(pos: Vector3) -> void:
	var plate := _make_holder(pos)
	_add_box_to(plate, Vector3(.073, .116, .007), Vector3(0, 0, .0035), _mat_plastic_beige_dark, false)
	for y: float in [-.024, .024]:
		_add_box_to(plate, Vector3(.034, .03, .004), Vector3(0, y, .009), _mat_plastic_beige, false)
		for x: float in [-.006, .006]:
			_add_box_to(plate, Vector3(.002, .008, .001), Vector3(x, y + .004, .0115), _mat_dark, false)
		_add_cyl_to(plate, .0025, .001, Vector3(0, y - .007, .0115), _mat_dark, false, Vector3(PI * .5, 0, 0))


func _build_lights() -> void:
	var cold := WorldPalette.LIGHT_FLUORESCENT
	var cold_dim := WorldPalette.LIGHT_FLUORESCENT_DIM
	var warm := WorldPalette.LIGHT_WARM
	var corridor_xs := [-13.25, -9.0, -4.5, 0.0, 4.5, 9.0]
	var corridor_energy := [.78, 1.0, 0.7, 1.05, 0.75, 1.0]
	for i in corridor_xs.size():
		var x: float = corridor_xs[i]
		# The housing adds 16 cm to each dimension (1.36 x 0.62 m overall).
		_add_troffer(Vector3(x, ROOM_H - 0.02, 0.0), Vector2(1.2, .46), 0.0)
		_add_omni(Vector3(x, ROOM_H - 0.28, 0.0), cold, corridor_energy[i], 4.0 if x < -12 else 7.0, x in [0.0, -9.0, -13.25])
	_add_troffer(Vector3(-10.05, 2.98, -3.95), Vector2(1.45, .55), 0, true)
	_add_omni(Vector3(-10.05, 2.7, -3.95), cold.lerp(WorldPalette.LIGHT_DESK, .32), 1.1, 5.3, true)
	_add_spot(Vector3(-10.88, 1.11, -4.64), Vector3(-10.7, .8, -4.45), WorldPalette.LIGHT_DESK, .65, 1.2, 55, false)
	_add_troffer(Vector3(0, 2.98, -3.5), Vector2(1.25, .47), 0, true)
	_add_omni(Vector3(0, 2.69, -3.5), cold, 1.15, 4.5, true)

	for tube: Vector3 in [Vector3(-9.35, 2.98, 3.24), Vector3(-8.55, 2.98, 6.95), Vector3(-12.45, 2.98, 6.95)]:
		_add_troffer(tube, Vector2(1.2, .6), 0, true)
		_add_omni(tube - Vector3.UP * .28, cold_dim, .86, 4.55, true)
	_add_spot(ANNA_DESK + Vector3(.7, .28, -.05), ANNA_DESK + Vector3(.5, 0, .15), WorldPalette.LIGHT_DESK, .47, 1.3, 54, false)
	for passage: Vector3 in [Vector3(0.3, 2.98, 3.1), Vector3(10.05, 2.98, 5.25)]:
		_add_troffer(passage, Vector2(1.05, 0.36), PI * 0.5)
		_add_spot(passage - Vector3.UP * 0.1, passage - Vector3.UP * 2.8, cold, 2.4, 4.2, 56, true)

	# Break room.
	_add_troffer(Vector3(-3.7, ROOM_H - 0.02, 4.6), Vector2(1.2, 0.6), 0.0, true)
	_add_omni(Vector3(-3.7, ROOM_H - 0.3, 4.6), cold.lerp(warm, .38), 0.85, 6.2, false)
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
	for z in [-1.45, 1.45]:
		_add_troffer(Vector3(-17.75, ROOM_H - .02, z), Vector2(1.1, .55), 0, true)
		_add_omni(Vector3(-17.75, ROOM_H - .3, z), cold, .83, 5.0, true)
	for x in [5.55, 8.85]:
		_add_troffer(Vector3(x, ROOM_H - .02, -4.25), Vector2(1.1, .55), PI * .5, true)
		_add_omni(Vector3(x, ROOM_H - .3, -4.25), cold, .83, 5.0, true)
	_add_omni(Vector3(7.2, 1.68, -5.37), cold_dim, .44, 1.9, false)
	_add_omni(Vector3(-18.5, 1.4, 0), cold_dim, 0.35, 2.4, false)

	# Fire escape: grey window daylight and a weak wall fixture.
	_window_spot = _add_spot(Vector3(13.6, 2.2, 2.0), Vector3(11.8, 0.8, 2.0), WorldPalette.LIGHT_DAYLIGHT, 0.0, 8.0, 55.0, true)
	_window_fill = _add_omni(Vector3(12.8, 2.0, 2.0), WorldPalette.LIGHT_DAYLIGHT, 0.0, 4.5, false)
	_add_omni(Vector3(11.85, 2.72, 1.2), cold_dim, 0.45, 3.6, false)


func _build_atmosphere() -> void:
	_add_fog_volume(Vector3(-1.75, 1.4, 0.0), Vector3(26, 2.8, 2.8), 0.02)
	_add_fog_volume(Vector3(12.6, 1.4, 1.8), Vector3(2.6, 2.8, 5.6), 0.05)


func _build_audio_zones() -> void:
	_add_audio_zone(Vector3(-1.75, 1.4, 0.0), Vector3(26.3, 2.8, 3.0), "corridor", 0.75, 0.3, 20000.0)
	_add_audio_zone(Vector3(-10.05, 1.4, -3.95), Vector3(4.7, 2.8, 4.5), "greenway", .35, .55, 9000)
	_add_audio_zone(Vector3(0, 1.4, -3.5), Vector3(3.2, 2.8, 3.6), "interrogation_three", .15, .8, 7000)
	_add_audio_zone(Vector3(-9.075, 1.4, 3), Vector3(5.45, 2.8, 2.8), "office", .35, .55, 9000)
	_add_audio_zone(Vector3(-10.575, 1.4, 6.9), Vector3(8.45, 2.8, 5), "office", .35, .55, 9000)
	_add_audio_zone(Vector3(-3.7, 1.4, 4.4), Vector3(5.0, 2.8, 5.8), "breakroom", 0.3, 0.6, 11000.0)
	_add_audio_zone(Vector3(3.7, 1.4, 3.0), Vector3(4.2, 2.8, 3.0), "observation", 0.25, 0.6, 12000.0)
	_add_audio_zone(Vector3(1.75, 1.4, 6.5), Vector3(5.4, 2.8, 4.0), "interrogation_one", 0.15, 0.8, 7000.0)
	_add_audio_zone(Vector3(7.5, 1.4, 4.5), Vector3(2.6, 2.8, 5.8), "interrogation_two", 0.2, 0.75, 8000.0)
	_add_audio_zone(Vector3(12.6, 1.4, 1.8), Vector3(2.6, 2.8, 5.6), "fire_escape", 0.9, 0.15, 20000.0)
	_add_audio_zone(Vector3(-17.75, 1.4, 0), Vector3(5.1, 2.8, 6.2), "lobby", .7, .3, 16000.0)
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
	_make_interactable3d("int2_table", "PROMPT_INT2_TABLE", Interactable3D.InteractionType.TRIGGER, TABLE_102, Vector3(FOOTPRINT_102.x, 1, FOOTPRINT_102.y))
	_make_interactable3d("water", "PROMPT_WATER", Interactable3D.InteractionType.TRIGGER, Vector3(-3.4, 0.8, -1.05), Vector3(0.8, 1.4, 0.8))
	_make_interactable3d("notice", "PROMPT_NOTICE", Interactable3D.InteractionType.TRIGGER, Vector3(-8.0, 1.8, -1.2), Vector3(2.4, 1.4, 0.6))
	_make_interactable3d("duty", "PROMPT_DUTY", Interactable3D.InteractionType.TRIGGER, Vector3(-1.42, 1, -4.7), Vector3(.75, 1.3, 2.4))
	_make_interactable3d("fire_escape", "PROMPT_FIRE", Interactable3D.InteractionType.TRIGGER, Vector3(12.6, 1.2, 2.0), Vector3(2.0, 1.8, 3.0))
	if not GameManager.has_case_file:
		var pickup := CaseFilePickup.new()
		pickup.name = "CaseFilePickup"
		pickup.position = WELLER_DESK + Vector3(.66, 0, .12)
		pickup.add_child(_furnished_model(preload("res://assets/models/office/manila_folder.glb")))
		add_child(pickup)
	if not GameManager.has_flag(GameManager.GUM_TAKEN):
		var gum := MentholGumPickup.new()
		gum.name = "MentholGumPickup"
		gum.position = ANNA_DESK + Vector3(-.73, 0, .32)
		add_child(gum)


func _read_document(id: String) -> void:
	var document := DocumentLibrary.load_document(id)
	if document == null:
		_show_toast(tr("DOCUMENT_MISSING"))
		return
	MenuController.open_inventory(DocumentData.from_world(document))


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


func _play_brandy_effect() -> void:
	var sip := AudioStreamPlayer.new()
	sip.stream = preload("res://assets/audio/sfx/brandy.wav")
	sip.volume_db = -9.0
	add_child(sip)
	sip.finished.connect(sip.queue_free)
	sip.play()
	_build_hangover(.38, .65, 2.9)


func _build_hangover(peak := 1.0, onset := 0.0, recovery := 5.0) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var overlay := ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/hangover.gdshader")
	material.set_shader_parameter("intensity", 0.0 if onset > 0 else peak)
	overlay.material = material
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tween := create_tween()
	var set_intensity := func(value: float): material.set_shader_parameter("intensity", value)
	if onset > 0:
		layer.layer = 0
		tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_method(set_intensity, 0.0, peak, onset)
	tween.tween_method(set_intensity, peak, 0.0, recovery)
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
	door.locked = interact_id in ["door:outside_stairs", "door:personnel", "door:restroom"]
	if interact_id == "door:entrance":
		door.interaction = GameManager.travel
	if interact_id == "door:int3":
		door.name = "Interview103Door"
	elif interact_id == "door:greenway":
		door.name = "GreenwayDoor"
	door.width = DOOR_W
	door.double_leaf = interact_id == "door:entrance"
	if interact_id == "door:outside_stairs":
		door.name = "ExteriorStairDoor"
		door.leaf_visual = _escape_door_leaf()
	else:
		var leaf := preload("res://assets/models/office/entrance_leaf.glb") if door.double_leaf else preload("res://assets/models/office/office_leaf.glb")
		door.leaf_visual = _furnished_model(leaf)
	door.height = 2.15
	door.sign_text = sign_text
	door.position = pos
	door.rotation.y = rotation_y
	add_child(door)
	if door.double_leaf:
		door._trigger.prompt_key = "PROMPT_LEAVE_STATION"
	var frame := _make_holder(pos, rotation_y)
	var depth := T_INT if is_equal_approx(pos.z, 1.5) or interact_id == "door:int2" else T_THICK
	var span := door.width * (2 if door.double_leaf else 1)
	var key := Vector2(span, depth)
	if not _door_frames.has(key):
		_door_frames[key] = _make_door_frame(span, depth)
	var casing := MeshInstance3D.new()
	casing.name = "SteelCasing"
	casing.mesh = _door_frames[key]
	frame.add_child(casing)
	if interact_id == "door:outside_stairs":
		_add_box_to(frame, Vector3(.984, .026, .43), Vector3(0, .013, 0), _mat_metal, false)
		for x: float in [-.485, .485]:
			_add_box_to(frame, Vector3(.027, 2.15, .055), Vector3(x, 1.075, -.061), _mat_metal, false)
		_add_box_to(frame, Vector3(.975, .036, .055), Vector3(0, 2.136, -.061), _mat_metal, false)


func _make_door_frame(span: float, depth: float) -> ArrayMesh:
	# Cross-section: distance from reveal, depth, light factor at the wall joint.
	var w := .105 if span > DOOR_W else .063
	var d := depth * .5
	var front: Array[Vector3] = [
		Vector3(0, d + .025, .88), Vector3(.005, d + .030, 1),
		Vector3(w - .021, d + .030, 1), Vector3(w - .018, d + .027, .94),
		Vector3(w - .018, d + .019, .68), Vector3(w - .015, d + .016, .84),
		Vector3(w - .003, d + .016, .9), Vector3(w, d + .013, .8),
		Vector3(w, d - .002, .35),
	]
	var profile: Array[Vector3] = []
	for i in range(front.size() - 1, -1, -1):
		profile.append(front[i] * Vector3(1, -1, 1))
	profile.append_array(front)
	# Sweep each strip around both mitres. Keep the original 8 mm wall overlap.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var previous: Array[Vector3] = []
	for i in profile.size():
		var p := profile[i]
		var x := span * .5 - .008 + p.x
		var y := DOOR_H - .045 + p.x
		var path: Array[Vector3] = [Vector3(-x, 0, p.y), Vector3(-x, y, p.y),
			Vector3(x, y, p.y), Vector3(x, 0, p.y)]
		if i > 0:
			var bevel := float(p.x != profile[i - 1].x and p.y != profile[i - 1].y)
			for j in 3:
				for k: int in [0, 1, 2, 2, 1, 3]:
					var end := j if k < 2 else j + 1
					var point := previous[end] if k % 2 == 0 else path[end]
					var shade := profile[i - 1 + k % 2].z
					surface.set_color(Color(shade, bevel, 0))
					surface.add_vertex(point)
		previous = path
	surface.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/door_frame.gdshader")
	paint.set_shader_parameter("grain", _mat_concrete.albedo_texture)
	paint.set_shader_parameter("enamel", WorldPalette.METAL_DARK)
	paint.set_shader_parameter("steel", WorldPalette.METAL_LIGHT)
	surface.set_material(paint)
	return surface.commit()


func _escape_door_leaf() -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "SteelLeaf"
	# Interior faces local -Z. Keep the pivot at the hinge for Door3D.
	var leaf := _make_holder_child(pivot, Vector3(.5, 0, 0))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/escape_door.gdshader")
	paint.set_shader_parameter("grain", _mat_concrete.albedo_texture)
	paint.set_shader_parameter("enamel", WorldPalette.GRIME_GREEN)
	paint.set_shader_parameter("oxide", WorldPalette.DARK_BRICK)
	paint.set_shader_parameter("exposed", WorldPalette.METAL_LIGHT)
	var plate := paint.duplicate() as ShaderMaterial
	plate.set_shader_parameter("kick_plate", true)
	_add_box_to(leaf, Vector3(1, 2.15, .06), Vector3(0, 1.075, 0), paint, false)
	_add_box_to(leaf, Vector3(.908, .25, .006), Vector3(0, .18, -.033), plate, false)
	var face := Vector3(PI * .5, 0, 0)
	for x: float in [-.43, 0, .43]:
		for y: float in [.078, .282]:
			_add_cyl_to(leaf, .006, .004, Vector3(x, y, -.037), _mat_metal_dark, false, face)

	# Rim panic device with a recessed rail, a satin push pad and latch case.
	_add_box_to(leaf, Vector3(.83, .108, .065), Vector3(0, 1.015, -.061), _mat_metal_dark, false)
	_add_box_to(leaf, Vector3(.78, .083, .045), Vector3(0, 1.015, -.094), _mat_metal, false)
	_add_box_to(leaf, Vector3(.55, .074, .043), Vector3(.08, 1.015, -.129), plate, false)
	_add_box_to(leaf, Vector3(.546, .009, .036), Vector3(.08, 1.054, -.128), _mat_metal_light, false)
	for x: float in [-.415, .412]:
		_add_box_to(leaf, Vector3(.092, .176, .102), Vector3(x, 1.015, -.081), _mat_metal, false)
		for y: float in [.951, 1.079]:
			_add_cyl_to(leaf, .006, .005, Vector3(x, y, -.134), _mat_metal_dark, false, face)

	_add_escape_closer(leaf)

	# Exterior lever, keyway and exposed hinge barrels.
	_add_box_to(leaf, Vector3(.092, .27, .018), Vector3(.39, 1.041, .039), _mat_metal, false)
	_add_cyl_to(leaf, .023, .017, Vector3(.39, 1.118, .055), _mat_metal_light, false, face)
	_add_box_to(leaf, Vector3(.005, .022, .004), Vector3(.39, 1.118, .064), _mat_black, false)
	_add_cyl_to(leaf, .024, .063, Vector3(.39, .99, .077), _mat_metal, false, face)
	_add_box_to(leaf, Vector3(.15, .027, .028), Vector3(.33, .99, .108), _mat_metal_light, false)
	for y: float in [.25, 1.075, 1.91]:
		_add_box_to(leaf, Vector3(.066, .136, .008), Vector3(-.456, y, .034), _mat_metal, false)
		_add_cyl_to(leaf, .014, .15, Vector3(-.483, y, .049), _mat_metal_light)
	return pivot


func _add_escape_closer(leaf: Node3D) -> void:
	var closer := _make_holder_child(leaf, Vector3(-.267, 2.004, -.09))
	closer.name = "HydraulicCloser"
	var cast := _make_world_material(WorldPalette.METAL, _mat_concrete.albedo_texture, 5.0, .52, .38)
	var horizontal := Vector3(0, 0, PI * .5)
	var face := Vector3(PI * .5, 0, 0)
	# Backplate and countersunk mounting screws.
	_add_box_to(closer, Vector3(.328, .091, .012), Vector3(0, 0, .054), _mat_metal_dark, false)
	_add_box_to(closer, Vector3(.284, .066, .041), Vector3(0, 0, .029), cast, false)
	for x: float in [-.151, .151]:
		for y: float in [-.031, .031]:
			_add_cyl_to(closer, .006, .004, Vector3(x, y, .047), _mat_metal_light, false, face)
			_add_box_to(closer, Vector3(.008, .0016, .001), Vector3(x, y, .0448), _mat_black, false).rotation.z = x * 5
	# Cast hydraulic barrel, stepped end plugs and exposed pinion boss.
	_add_cyl_to(closer, .036, .286, Vector3.ZERO, cast, false, horizontal)
	for side: float in [-1, 1]:
		_add_cyl_to(closer, .038, .01, Vector3(side * .138, 0, 0), _mat_metal, false, horizontal)
		_add_cyl_to(closer, .032, .006, Vector3(side * .146, 0, 0), _mat_metal_dark, false, horizontal)
		_add_cyl_to(closer, .026, .009, Vector3(side * .152, 0, 0), cast, false, horizontal)
	for x: float in [-.05, .109]:
		_add_cyl_to(closer, .039, .008, Vector3(x, 0, 0), cast, false, horizontal)
	_add_cyl_to(closer, .043, .092, Vector3(-.093, 0, 0), cast)
	_add_cyl_to(closer, .033, .007, Vector3(-.093, -.049, 0), _mat_metal_dark)
	_add_cyl_to(closer, .019, .006, Vector3(-.093, -.055, 0), _mat_metal)
	_add_cyl_to(closer, .024, .013, Vector3(-.093, .051, 0), _mat_metal_dark)
	_add_cyl_to(closer, .013, .024, Vector3(-.093, .066, 0), _mat_metal_light)
	# Recessed sweep and latch speed valves.
	for x: float in [.049, .081]:
		_add_cyl_to(closer, .011, .009, Vector3(x, 0, -.036), _mat_metal_dark, false, face)
		_add_cyl_to(closer, .007, .003, Vector3(x, 0, -.041), _mat_metal_light, false, face)
		_add_box_to(closer, Vector3(.01, .002, .001), Vector3(x, 0, -.043), _mat_black, false).rotation.z = x * 19

	# The flat main arm and adjustable return rod meet at a common pivot.
	var shaft := Vector3(-.093, .082, 0)
	var elbow := Vector3(.122, .082, -.11)
	var shoe := Vector3(.297, .105, -.032)
	var arm := _make_holder_child(closer, (shaft + elbow) * .5, atan2(.11, .215))
	_add_box_to(arm, Vector3(shaft.distance_to(elbow), .014, .027), Vector3.ZERO, _mat_metal, false)
	_add_box_to(arm, Vector3(.178, .004, .012), Vector3(0, -.008, 0), _mat_metal_dark, false)
	_add_cyl_to(closer, .02, .021, shaft, _mat_metal)
	_add_cyl_to(closer, .021, .02, elbow, _mat_metal)
	_add_cyl_to(closer, .017, .02, elbow + Vector3.UP * .023, _mat_metal_dark)
	_add_cyl_to(closer, .011, .006, elbow + Vector3.DOWN * .013, _mat_metal_light)
	var rod := _make_holder_child(closer, elbow + Vector3.UP * .023, -atan2(.078, .175))
	_add_cyl_to(rod, .008, .19, Vector3(.095, 0, 0), _mat_metal_light, false, horizontal)
	_add_cyl_to(rod, .012, .092, Vector3(.054, 0, 0), _mat_metal, false, horizontal)
	_add_cyl_to(rod, .015, .013, Vector3(.103, 0, 0), _mat_metal_dark, false, horizontal)
	_add_cyl_to(closer, .015, .035, shoe, _mat_metal)
	_add_box_to(closer, Vector3(.079, .036, .015), Vector3(.297, .129, -.004), _mat_metal_dark, false)
	_add_box_to(closer, Vector3(.037, .012, .046), Vector3(.297, .123, -.024), _mat_metal, false)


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
	var pane := ShaderMaterial.new()
	pane.shader = preload("res://shaders/yard_glass.gdshader")
	pane.set_shader_parameter("grain", _mat_concrete.albedo_texture)
	pane.set_shader_parameter("tint", WorldPalette.GLASS_TINT)
	pane.set_shader_parameter("dust", WorldPalette.COLD_GREY)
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
	_make_chair(pos, rotation_y, false)


func _make_chair(pos: Vector3, rotation_y: float, swivel := true) -> void:
	var scene := preload("res://assets/models/office/swivel_chair.glb") if swivel else preload("res://assets/models/office/visitor_chair.glb")
	var holder := _office_model(scene, pos, rotation_y)
	_add_collision_box(holder, Vector3(.46, .95, .5), Vector3(0, .475, .01))


func _add_omni(pos: Vector3, color: Color, energy: float, light_range: float, shadows: bool) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = shadows
	add_child(light)
	return light


func _add_spot(pos: Vector3, target: Vector3, color: Color, energy: float, light_range: float, angle: float, shadows: bool) -> SpotLight3D:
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
	return light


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
	if not _boxes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_boxes[size] = mesh
	mesh_instance.mesh = _boxes[size]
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
	var dimensions := Vector2(radius, height)
	if not _cylinders.has(dimensions):
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = 16
		_cylinders[dimensions] = mesh
	mesh_instance.mesh = _cylinders[dimensions]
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


func _make_tile_texture(finish: Image) -> ImageTexture:
	var size := finish.get_width()
	var pitch := size >> 2
	var shades := [.82, .98, .73, .91, .96, .78, .87, .69, .75, .89, .99, .84, .93, .71, .81, .95]
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 12
	noise.frequency = 0.025
	for y in size:
		for x in size:
			var tile_shade: float = shades[int(y / pitch) * 4 + int(x / pitch)]
			var color := WorldPalette.TEX_LOW.lerp(WorldPalette.TEX_HI, tile_shade)
			var wear := (noise.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			color = color.darkened(wear * .09)
			var roughness := .82 + wear * .13 - tile_shade * .16
			if x % pitch == 0 or y % pitch == 0:
				color = WorldPalette.TEX_DEEP.lerp(WorldPalette.TEX_LOW, wear)
				roughness = 1.0
			finish.set_pixel(x, y, Color(roughness, 0, 0))
			img.set_pixel(x, y, color)
	finish.generate_mipmaps()
	img.generate_mipmaps()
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
			var color := WorldPalette.TEX_MID.lerp(WorldPalette.TEX_HI, .17 + large * .82)
			var wash := blotch.get_noise_2d(x * 2.8, y * .75)
			color = color.lerp(WorldPalette.TEX_LOW, fine * .15 + maxf(0, wash) * .15)
			img.set_pixel(x, y, color)
	img.generate_mipmaps()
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
			var fibre := sin(TAU * (y * .25 + .45 * value + .16 * streak))
			var color := WorldPalette.TEX_LOW.lerp(WorldPalette.TEX_HI, .55 + (value - .5) * .79 + fibre * .065)
			color = color.lerp(WorldPalette.TEX_MID, streak * .16)
			img.set_pixel(x, y, color)
	img.generate_mipmaps()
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
	img.generate_mipmaps()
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
	for span: Vector2 in [Vector2(-14.8, -14.2), Vector2(-13.2, -10.6), Vector2(-9.6, -.5)]:
		_add_baseboard_x(-1.3, span.x, span.y, 1)
		_add_rail_x(-1.3, span.x, span.y, 1)
	for span: Vector2 in [Vector2(-14.8, -14), Vector2(-13, -9.5)]:
		_add_baseboard_x(1.4, span.x, span.y, -1)
		_add_rail_x(1.4, span.x, span.y, -1)
	for span: Vector2 in [Vector2(-1.3, -1), Vector2(1, 1.4)]:
		_add_baseboard_z(-14.8, span.x, span.y, 1)
		_add_rail_z(-14.8, span.x, span.y, 1)
	_add_baseboard_z(-12.4, -6.2, -1.7, 1)
	_add_baseboard_z(-7.7, -6.2, -1.7, -1)
	_add_baseboard_x(-6.2, -12.4, -7.7, 1)
	_add_baseboard_x(-1.7, -12.4, -10.6, -1)
	_add_baseboard_x(-1.7, -9.6, -7.7, -1)
	_add_baseboard_x(-5.3, -1.6, 1.6, 1)
	_add_baseboard_x(-1.7, -1.6, -.5, -1)
	_add_baseboard_x(-1.7, .5, 1.6, -1)
	for side: float in [-1, 1]:
		_add_baseboard_z(side * 1.6, -5.3, -1.7, -side)
	_add_baseboard_x(-1.3, .5, 6.7, 1.0)
	_add_baseboard_x(-1.3, 7.7, 11.3, 1.0)
	_add_baseboard_x(1.4, -8.5, -5.5, -1.0)
	_add_baseboard_x(1.4, -4.5, -0.775, -1.0)
	_add_baseboard_x(1.4, 1.375, 2.5, -1.0)
	_add_baseboard_x(1.4, 3.5, 9.025, -1.0)
	# Corridor chair rail.
	_add_rail_x(-1.3, .5, 6.7, 1.0)
	_add_rail_x(-1.3, 7.7, 11.3, 1.0)
	_add_rail_x(1.4, -8.5, -5.5, -1.0)
	_add_rail_x(1.4, -4.5, -0.8, -1.0)
	_add_rail_x(1.4, 1.4, 2.5, -1.0)
	_add_rail_x(1.4, 3.5, 9.0, -1.0)

	# Lobby.
	for side: float in [-1, 1]:
		_add_baseboard_x(side * 3.1, -20.3, -15.2, -side)
		_add_rail_x(side * 3.1, -20.3, -15.2, -side)
		_add_baseboard_x(side, -15.2, -14.8, -side)
		_add_rail_x(side, -15.2, -14.8, -side)
	for x in [-20.3, -15.2]:
		var face := 1.0 if x == -20.3 else -1.0
		_add_baseboard_z(x, -3.1, -1, face)
		_add_baseboard_z(x, 1, 3.1, face)
		_add_rail_z(x, -3.1, -1, face)
		_add_rail_z(x, 1, 3.1, face)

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
	var grille := _office_model(preload("res://assets/models/office/grille.glb"), Vector3(x, ROOM_H, z), rot_y)
	grille.rotate_object_local(Vector3.RIGHT, PI * .5)
	grille.scale = Vector3(.72 / .66, .42 / .36, 1)


func _add_troffer(pos: Vector3, size: Vector2, rot_y: float, on := true) -> void:
	var fixture := _office_model(preload("res://assets/models/office/troffer.glb"), pos, rot_y, {"tube": _mat_tube_on if on else _mat_tube_off})
	fixture.scale = Vector3((size.x + .16) / 1.36, 1, (size.y + .16) / .76)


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
	var clock := _office_model(preload("res://assets/models/office/clock.glb"), pos, rot_y)
	clock.scale = Vector3.ONE * (radius / .17)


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
	var grille := _office_model(preload("res://assets/models/office/grille.glb"), pos, rot_y)
	grille.scale = Vector3((width + .06) / .66, (height + .06) / .36, 1)


func _add_fire_extinguisher(pos: Vector3, rot_y: float) -> void:
	_office_model(preload("res://assets/models/office/extinguisher.glb"), pos, rot_y)


func _add_fire_alarm(pos: Vector3, rot_y: float) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, Vector3(0.14, 0.2, 0.05), Vector3(0, 0, 0.025), _mat_red, false)
	_add_box_to(root, Vector3(0.09, 0.06, 0.02), Vector3(0, 0.03, 0.06), _mat_paper, false)
	_add_box_to(root, Vector3(0.03, 0.03, 0.02), Vector3(0, -0.04, 0.06), _mat_metal_light, false)


func _add_trash_bin(pos: Vector3, radius := 0.16, height := 0.42) -> void:
	var bin := _office_model(preload("res://assets/models/office/waste_bin.glb"), pos)
	bin.scale = Vector3(radius / .16, height / .42, radius / .16)


func _add_open_cup(parent: Node3D, radius: float, height: float, base: Vector3, material: Material) -> void:
	const WALL := .003
	const SIDES := 16
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var profile := [Vector2(radius, WALL), Vector2(radius, height),
		Vector2(radius - WALL, height), Vector2(radius - WALL, WALL)]
	for i in SIDES:
		var a := Vector3(cos(TAU * i / SIDES), 0, sin(TAU * i / SIDES))
		var b := a.rotated(Vector3.UP, -TAU / SIDES)
		for j in profile.size() - 1:
			var start: Vector2 = profile[j]
			var end: Vector2 = profile[j + 1]
			var p := a * start.x + Vector3.UP * start.y
			var q := b * start.x + Vector3.UP * start.y
			var r := a * end.x + Vector3.UP * end.y
			var s := b * end.x + Vector3.UP * end.y
			for point in [p, q, r, r, q, s]:
				surface.add_vertex(point)
	surface.generate_normals()
	var cup := MeshInstance3D.new()
	cup.mesh = surface.commit()
	cup.material_override = material
	cup.position = base
	parent.add_child(cup)
	_add_cyl_to(cup, radius, WALL, Vector3.UP * WALL * .5, material)


func _add_mug(pos: Vector3, filled := true) -> void:
	var mug := _office_model(preload("res://assets/models/office/coffee_mug.glb"), pos)
	mug.get_node("Coffee").visible = filled


func _add_paper_cup_stack(pos: Vector3) -> void:
	_office_model(preload("res://assets/models/office/paper_cups.glb"), pos)


func _add_ashtray(pos: Vector3) -> void:
	_office_model(preload("res://assets/models/office/ashtray.glb"), pos)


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
		_add_box_to(note, Vector3(.216, .011, .294), Vector3(0, .0055, 0), mat if i % 2 == 0 else _mat_paper_shade, false)
		if i == sheets - 1:
			_office_model(preload("res://assets/models/office/memo.glb"), Vector3.UP * .011, 0, {"sheet": mat}, note)


func _add_case_folder(pos: Vector3, rot_y := 0.0, mat: Material = null) -> void:
	var overrides := {"cover": mat} if mat != null else {}
	_office_model(preload("res://assets/models/office/manila_folder.glb"), pos, rot_y, overrides)


func _add_keyboard(pos: Vector3, rot_y := 0.0) -> void:
	_office_model(preload("res://assets/models/office/keyboard.glb"), pos, rot_y)


func _add_desk_phone(pos: Vector3, rot_y := 0.0) -> void:
	_office_model(preload("res://assets/models/office/desk_phone.glb"), pos, rot_y)


func _add_password_note(contents: Node3D) -> void:
	var note := TriggerInteractable3D.new()
	note.name = "PasswordNote"
	note.prompt_key = "DOC_READ_NOTE"
	note.position = Vector3(-.025, .003, .045)
	note.rotation.y = -.13
	note.interaction_size = Vector3(.21, .014, .102)
	note.interaction_offset.y = .006
	note.allow_primary_click = true
	note.highlight_enabled = true
	note.on_trigger = _handle_interact.bind(PASSWORD_NOTE.document_id, note.prompt_key)
	var paper := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(.21, .21 * PASSWORD_NOTE.artwork.get_height() / PASSWORD_NOTE.artwork.get_width())
	paper.mesh = plane
	var ink := StandardMaterial3D.new()
	ink.albedo_texture = PASSWORD_NOTE.artwork
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	ink.roughness = .95
	paper.material_override = ink
	note.add_child(paper)
	contents.add_child(note)


func _add_terminal(pos: Vector3, account: String) -> RpdTerminal:
	var terminal := RpdTerminal.new()
	terminal.account = account
	var screen := ShaderMaterial.new()
	screen.shader = preload("res://shaders/rpd_crt.gdshader")
	terminal.monitor_screen = screen
	add_child(terminal)
	screen.set_shader_parameter("tint", UIPalette.OS_DESK)
	var monitor := _office_model(preload("res://assets/models/office/crt.glb"), pos, 0, {"screen_on": screen})
	# Match the front housing and narrower rear tube, excluding the cable and desk.
	var target := _make_interactable3d(account, "OS_USE", Interactable3D.InteractionType.TRIGGER, pos + Vector3(0,.243,.069), Vector3(.422,.348,.204))
	var rear := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.33,.26,.237)
	rear.shape = box
	rear.position.z = -.22
	target._volume.add_child(rear)
	target.highlight_enabled = true
	target.highlight_root = monitor
	target.allow_primary_click = true
	return terminal


func _add_crt_monitor(pos: Vector3, rot_y := 0.0, powered := true) -> void:
	var overrides := {} if powered else {"screen_on": _mat_screen_off, "led_green": _mat_screen_off}
	_office_model(preload("res://assets/models/office/crt.glb"), pos, rot_y, overrides)


func _add_tape_recorder(pos: Vector3, rot_y := 0.0) -> void:
	_office_model(preload("res://assets/models/office/cassette_recorder.glb"), pos, rot_y)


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
	_office_model(preload("res://assets/models/office/task_lamp.glb"), pos, rot_y)


func _add_floor_lamp(pos: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_cyl_to(root, 0.18, 0.04, Vector3(0, 0.02, 0), _mat_metal_dark, false)
	_add_cyl_to(root, 0.025, 1.5, Vector3(0, 0.79, 0), _mat_metal_dark, false)
	_add_cone_to(root, 0.1, 0.24, 0.22, Vector3(0, 1.62, 0), _mat_metal_dark, false)
	_add_cyl_to(root, 0.07, 0.06, Vector3(0, 1.51, 0), _mat_bulb_warm, false)


func _add_filing_cabinet(pos: Vector3, rot_y := 0.0, drawers := 4) -> void:
	var scene := preload("res://assets/models/office/files_2.glb") if drawers == 2 else preload("res://assets/models/office/files_4.glb")
	var root := _office_model(scene, pos, rot_y)
	_add_collision_box(root, Vector3(.55, 1.32, .55), Vector3(0, .66, 0))


func _add_cardboard_box(pos: Vector3, size: Vector3, rot_y := 0.0) -> void:
	var root := _make_holder(pos, rot_y)
	_add_box_to(root, size, Vector3(0, size.y * 0.5, 0), _mat_cardboard, false)
	_add_box_to(root, Vector3(size.x * 0.9, 0.012, size.z * 0.9), Vector3(0, size.y + 0.006, 0), _mat_cardboard, false)
	_add_box_to(root, Vector3(size.x * 0.06, 0.014, size.z + 0.01), Vector3(0, size.y + 0.008, 0), _mat_paper_aged, false)
	_add_box_to(root, Vector3(size.x * 0.34, size.y * 0.22, 0.006), Vector3(0, size.y * 0.55, size.z * 0.5 + 0.004), _mat_paper, false)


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
	var scene := preload("res://assets/models/office/waiting_bench.glb") if with_back else preload("res://assets/models/office/locker_bench.glb")
	var root := _office_model(scene, pos, rot_y)
	root.scale.x = width / 1.7
	_add_collision_box(_make_holder(pos, rot_y), Vector3(width, .45, .5), Vector3(0, .225, 0))


func _add_locker_bank(pos: Vector3, angle: float, count: int) -> void:
	const PITCH := .72
	var bank := _make_holder(pos, angle)
	_add_box_to(bank, Vector3(count * PITCH, 1.8, .5), Vector3(0, .9, -.25), _mat_metal)
	for i in count:
		var center := Vector3((i - (count - 1) * .5) * PITCH, 0, .013)
		_office_model(preload("res://assets/models/office/locker_door.glb"), center, 0, {}, bank)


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
	var root := _office_model(preload("res://assets/models/office/fridge.glb"), pos, rot_y)
	_add_collision_box(root, Vector3(.72, 1.85, .66), Vector3(0, .925, 0))


func _add_microwave(pos: Vector3, rot_y := 0.0) -> void:
	_office_model(preload("res://assets/models/office/microwave.glb"), pos, rot_y)


func _add_copier(pos: Vector3, rot_y := 0.0) -> void:
	_office_model(preload("res://assets/models/office/copier.glb"), pos, rot_y)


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
