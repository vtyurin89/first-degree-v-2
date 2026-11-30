extends Interactable3D
class_name PickupInteractable3D

var on_pickup: Callable


func _init() -> void:
	interaction_type = InteractionType.PICKUP


func _ready() -> void:
	super._ready()


func execute_interaction(player) -> void:
	if not is_active:
		return
	if on_pickup.is_valid():
		on_pickup.call(player)
	animate_pickup_to_camera()
