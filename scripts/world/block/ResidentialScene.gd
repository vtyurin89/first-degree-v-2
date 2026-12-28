extends "res://scripts/world/block/BlockKit.gd"

@onready var player: PlayerController3D = $Player3D
var _prompt: Label


func _unhandled_input(event: InputEvent) -> void:
	if GameSettings.dev_tools_enabled and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		get_viewport().set_input_as_handled()
		MenuController.open_dev_menu()


func _hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var hud := ThemeManager.add_frame(layer,ThemeManager.Layout.HUD)
	var energy := EnergyMeter.new()
	energy.position = Vector2(24,20)
	hud.add_child(energy)
	energy.set_energy(GameManager.player_energy)
	GameManager.energy_changed.connect(energy.set_energy)
	_prompt = Label.new()
	_prompt.theme_type_variation = UITheme.PROMPT
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(_prompt)
	_prompt.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt.offset_top = -110
	_prompt.offset_bottom = -78
	_prompt.hide()
	var interactor: PlayerInteractor = player.get_node("Interactor")
	interactor.interaction_target_focused.connect(func(text: String, _pos: Vector2):
		_prompt.text = tr("OS_MOUSE") + " " + text
		_prompt.show())
	interactor.interaction_target_lost.connect(_prompt.hide)
	LocalizationManager.locale_changed.connect(func(_locale): interactor.refresh_focus())


func _night() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = P.NIGHT_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = P.NIGHT_FILL
	env.ambient_light_energy = .31
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.ssao_enabled = true
	env.ssao_radius = .68
	env.fog_enabled = true
	env.fog_density = .007
	env.fog_light_color = P.NIGHT_HAZE
	env.fog_light_energy = .26
	env.fog_sky_affect = .14
	$WorldEnvironment.environment = env
