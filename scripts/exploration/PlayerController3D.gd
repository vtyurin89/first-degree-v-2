extends CharacterBody3D
class_name PlayerController3D

const FOOTSTEP_STREAMS := [
	preload("res://assets/audio/footsteps/step_1.wav"),
	preload("res://assets/audio/footsteps/step_2.wav"),
	preload("res://assets/audio/footsteps/step_3.wav"),
	preload("res://assets/audio/footsteps/step_4.wav"),
]

const Tuning := preload("res://scripts/exploration/ControllerSettings.gd")
var speed: float:
	get: return GameSettings.controller.current.z
var sprint_speed: float:
	get: return GameSettings.controller.current.w
# Radians per unscaled mouse unit, calibrated to the original Full HD turn rate.
@export var mouse_sensitivity := 0.0015
@export var gravity := 18.0
@export var interact_range := 3.2
@export var step_distance := 1.55
@export var footstep_volume_db := -12.0

var _look_enabled := true
var crouched := false
var _footstep_audio: AudioStreamPlayer
var _step_distance_walked := 0.0
var _footstep_moving := false
var _last_step_index := -1
var _step_rng := RandomNumberGenerator.new()

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var collision: CollisionShape3D = $Collision


func _ready() -> void:
	var settings := GameSettings.controller
	if not OS.is_debug_build() or not GameSettings.dev_tools_enabled:
		settings.current = Tuning.ORIGINAL
		settings.preset = "CTRL_ORIGINAL"
	collision.position.y = Tuning.HEIGHT / 2
	collision.shape = _capsule(settings.current.x)
	head.position.y = Tuning.EYES
	camera.fov = settings.current.y
	add_to_group("player")
	capture_mouse()
	_step_rng.randomize()
	_setup_footsteps()


func _capsule(diameter_cm: float, height := Tuning.HEIGHT) -> CapsuleShape3D:
	var shape := CapsuleShape3D.new()
	shape.radius = diameter_cm / 200.0
	shape.height = height
	return shape


func _fits(diameter_cm: float, height: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	# Ignore resting contact at the floor, retaining the full lateral radius.
	query.shape = _capsule(diameter_cm, height - .002)
	query.transform = global_transform
	query.transform.origin.y += height * .5 + .001
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func restore_crouch() -> void:
	crouched = true
	head.position.y = Tuning.CROUCH_EYES
	collision.shape.height = Tuning.CROUCH_HEIGHT
	collision.position.y = Tuning.CROUCH_HEIGHT * .5


func _update_crouch(delta: float) -> void:
	if _look_enabled and GameManager.current_state == GameManager.GameState.EXPLORATION_3D and Input.is_action_just_pressed("crouch"):
		if not crouched or _fits(GameSettings.controller.current.x, Tuning.HEIGHT):
			crouched = not crouched
	var target := Tuning.CROUCH_EYES if crouched else Tuning.EYES
	if is_equal_approx(head.position.y, target):
		return
	var travel := (Tuning.EYES - Tuning.CROUCH_EYES) * delta / Tuning.CROUCH_DURATION
	head.position.y = move_toward(head.position.y, target, travel)
	# Reserve standing clearance before raising the camera; shrink with it on descent.
	var height := Tuning.HEIGHT
	if crouched:
		height = Tuning.CROUCH_HEIGHT + (head.position.y - Tuning.CROUCH_EYES)
	collision.shape.height = height
	collision.position.y = height * .5


# Called on a physics tick, including from the paused DEV panel. Commit all or none.
func apply_controller(value: Vector4, preset := "CTRL_CUSTOM") -> bool:
	var settings := GameSettings.controller
	if not Engine.is_in_physics_frame() or not settings.valid(value):
		return false
	if value != Tuning.ORIGINAL and (not OS.is_debug_build() or not GameSettings.dev_tools_enabled):
		return false
	if value.x > settings.current.x and not _fits(value.x, collision.shape.height):
		return false
	if value.x != settings.current.x:
		collision.shape = _capsule(value.x, collision.shape.height)
	settings.current = value
	settings.preset = preset
	camera.fov = value.y
	return true


func _setup_footsteps() -> void:
	_footstep_audio = get_node_or_null("FootstepAudio") as AudioStreamPlayer
	if _footstep_audio == null:
		_footstep_audio = AudioStreamPlayer.new()
		_footstep_audio.name = "FootstepAudio"
		add_child(_footstep_audio)
	_footstep_audio.volume_db = footstep_volume_db


func capture_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_look_enabled = true


func release_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_look_enabled = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _look_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.screen_relative.x * mouse_sensitivity)
		head.rotate_x(-event.screen_relative.y * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x, -1.4, 1.4)


func _physics_process(delta: float) -> void:
	if not GameSettings.dev_tools_enabled and GameSettings.controller.current != Tuning.ORIGINAL:
		apply_controller(Tuning.ORIGINAL, "CTRL_ORIGINAL")
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	_update_crouch(delta)
	var start_position := global_position
	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_vector.x, 0.0, input_vector.y)).normalized()
	var sprinting := not crouched and Input.is_action_pressed("sprint") and not direction.is_zero_approx()
	var movement_speed := sprint_speed if sprinting else speed
	if crouched:
		movement_speed *= Tuning.CROUCH_SPEED_FACTOR
	velocity.x = direction.x * movement_speed
	velocity.z = direction.z * movement_speed
	move_and_slide()
	_update_footsteps(start_position, sprinting)


func _update_footsteps(start_position: Vector3, sprinting := false) -> void:
	if GameManager.current_state != GameManager.GameState.EXPLORATION_3D:
		_footstep_moving = false
		_step_distance_walked = 0.0
		return
	var offset := global_position - start_position
	var moved := Vector2(offset.x, offset.z).length()
	var moving := is_on_floor() and moved > 0.0001
	if not moving:
		_footstep_moving = false
		_step_distance_walked = 0.0
		return
	var stride := step_distance * (1.16 if sprinting else 1.0)
	if not _footstep_moving:
		# Start the first step after half a stride so it lands naturally.
		_step_distance_walked = stride * 0.45
		_footstep_moving = true
	_step_distance_walked += moved
	while _step_distance_walked >= stride:
		_step_distance_walked -= stride
		_play_footstep()


func _play_footstep() -> void:
	if _footstep_audio == null or FOOTSTEP_STREAMS.is_empty():
		return
	var index := _step_rng.randi_range(0, FOOTSTEP_STREAMS.size() - 1)
	if index == _last_step_index:
		index = (index + 1) % FOOTSTEP_STREAMS.size()
	_last_step_index = index
	_footstep_audio.stream = FOOTSTEP_STREAMS[index]
	_footstep_audio.pitch_scale = _step_rng.randf_range(0.95, 1.05)
	_footstep_audio.volume_db = footstep_volume_db + _step_rng.randf_range(-1.0, 0.5)
	_footstep_audio.play()


func get_interactable() -> Interactable:
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * interact_range
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.collision_mask = 1
	var exclude: Array[RID] = [get_rid()]
	query.exclude = exclude
	var result := space.intersect_ray(query)
	if result.is_empty():
		return null
	var collider = result.get("collider")
	if collider is Interactable:
		return collider
	return null
