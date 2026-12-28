extends Interactable3D
class_name MentholGumPickup

func _init() -> void:
	interaction_type = InteractionType.PICKUP
	interaction_size = Vector3(0.36, 0.18, 0.30)
	interaction_offset = Vector3(0, 0.05, 0)
	highlight_enabled = true
	allow_primary_click = true


func _ready() -> void:
	super._ready()
	prompt_key = "PROMPT_TAKE_MENTHOL_GUM"
	_build_visual()


func _build_visual() -> void:
	var wrapper := StandardMaterial3D.new()
	wrapper.albedo_color = WorldPalette.GUM_WRAPPER
	wrapper.roughness = .65
	var pack := MeshInstance3D.new()
	var carton := BoxMesh.new()
	carton.size = Vector3(.145, .015, .059)
	pack.mesh = carton
	pack.material_override = wrapper
	pack.position.y = .008
	pack.rotation.y = -.12
	add_child(pack)

	# Sample the printed front only. The inventory uses the complete cutout.
	var print_material := StandardMaterial3D.new()
	print_material.albedo_texture = load("res://assets/icons/items/ic_northmint.png")
	print_material.uv1_offset = Vector3(.036, .187, 0)
	print_material.uv1_scale = Vector3(.928, .684, 1)
	print_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	print_material.roughness = .55
	var face := MeshInstance3D.new()
	var panel := PlaneMesh.new()
	panel.size = Vector2(carton.size.x, carton.size.z)
	face.mesh = panel
	face.material_override = print_material
	face.position.y = carton.size.y * .5 + .0002
	pack.add_child(face)


func execute_interaction(_player) -> void:
	if is_active and GameManager.take_menthol_gum():
		animate_pickup_to_camera()
