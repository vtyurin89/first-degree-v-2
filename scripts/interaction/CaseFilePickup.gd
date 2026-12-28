extends Interactable3D
class_name CaseFilePickup


func _init() -> void:
	interaction_type = InteractionType.PICKUP
	interaction_size = Vector3(0.62, 0.36, 0.52)
	interaction_offset = Vector3(0, 0.15, 0)
	highlight_enabled = true


func _ready() -> void:
	super._ready()
	prompt_key = "PROMPT_TAKE_CASE_FILE"
	# Match the paper label and brass clip on the station's manila folder.
	_mark("4417-C", Vector3(.024, .033, -.092), .00036, WorldPalette.INK)
	_mark("RPD", Vector3(-.045, .0314, .093), .0006, WorldPalette.BURGUNDY, -.14)


func _mark(value: String, pos: Vector3, pixel: float, color: Color, yaw := 0.0) -> void:
	var stamp := Label3D.new()
	stamp.font = preload("res://assets/fonts/PTSans-Bold.ttf")
	stamp.font_size = 64
	stamp.pixel_size = pixel
	stamp.outline_size = 0
	stamp.modulate = color
	stamp.text = value
	stamp.position = pos
	stamp.rotation = Vector3(-PI * .5, yaw, 0)
	add_child(stamp)


func execute_interaction(_player) -> void:
	if not is_active:
		return
	GameManager.has_case_file = true
	ObjectiveManager.complete_objective("take_case")
	animate_pickup_to_camera()
