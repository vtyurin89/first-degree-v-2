extends Node3D
class_name Door3D

@export var width := 1.0
@export var height := 2.15
@export var thickness := 0.06
@export var interact_id := "door:unnamed"
@export var locked := false:
	set(value):
		locked = value
		if _trigger != null:
			_trigger.is_active = not locked
			if locked and _is_open:
				close()
@export var sign_text := ""
@export var double_leaf := false

var leaf_visual: Node3D
var interaction: Callable
var follow_leaf := false
var state_key := ""

var _hinge: Node3D
var _trigger: TriggerInteractable3D
var _anim: AnimationPlayer
var _is_open := false


func _ready() -> void:
	_build_panel()
	if double_leaf:
		var opposite := _hinge.duplicate() as Node3D
		opposite.name = "Opposite"
		opposite.position.x = width
		opposite.rotation.y = PI
		add_child(opposite)
	_build_animation()
	_build_interactable()
	if state_key != "" and GameManager.world_state.get(state_key, false) and not locked:
		_is_open = true
		_anim.play("swing")
		_anim.seek(.45, true)
		_anim.pause()


func toggle() -> void:
	if _is_open:
		close()
	else:
		open()


func open() -> void:
	if locked or _is_open:
		return
	_is_open = true
	if state_key != "":
		GameManager.world_state[state_key] = true
	_anim.play("swing")


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	if state_key != "":
		GameManager.world_state.erase(state_key)
	_anim.play_backwards("swing")


func is_open() -> bool:
	return _is_open


func _build_panel() -> void:
	_hinge = Node3D.new()
	_hinge.name = "Hinge"
	_hinge.position = Vector3(-width if double_leaf else -width * 0.5, 0, 0)
	add_child(_hinge)

	if leaf_visual != null:
		# The model pivots around its hinge at floor level.
		leaf_visual.scale = Vector3(width, height / 2.15, thickness / .06)
		_hinge.add_child(leaf_visual)
	else:
		_build_default_leaf()
	if sign_text != "":
		_build_sign_plate(1.0)
		_build_sign_plate(-1.0)

	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, thickness)
	shape.shape = box
	shape.position = Vector3(width * 0.5, height * 0.5, 0)
	body.add_child(shape)
	_hinge.add_child(body)


func _build_default_leaf() -> void:
	var panel := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, height, thickness)
	panel.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = WorldPalette.DOOR_WOOD
	material.roughness = 0.78
	material.metallic = 0.05
	panel.material_override = material
	panel.position = Vector3(width * 0.5, height * 0.5, 0)
	_hinge.add_child(panel)

	var insert := MeshInstance3D.new()
	var insert_mesh := BoxMesh.new()
	var pane_width := width * (0.23 if double_leaf else 0.46)
	insert_mesh.size = Vector3(pane_width, height * 0.32, thickness + 0.014)
	insert.mesh = insert_mesh
	var insert_material := StandardMaterial3D.new()
	insert_material.albedo_color = WorldPalette.COLD_GREY if double_leaf else WorldPalette.DOOR_GLASS
	insert_material.roughness = 0.32
	insert_material.metallic = 0.08
	insert.material_override = insert_material
	insert.position = Vector3(width * 0.5, height * 0.72, 0)
	_hinge.add_child(insert)

	var insert_frame_top := _make_trim(Vector3(pane_width + 0.06, 0.035, thickness + 0.02))
	insert_frame_top.position = Vector3(width * 0.5, height * 0.72 + height * 0.16 + 0.018, 0)
	_hinge.add_child(insert_frame_top)

	var insert_frame_bottom := _make_trim(Vector3(pane_width + 0.06, 0.035, thickness + 0.02))
	insert_frame_bottom.position = Vector3(width * 0.5, height * 0.72 - height * 0.16 - 0.018, 0)
	_hinge.add_child(insert_frame_bottom)
	if double_leaf:
		for side in [-1.0, 1.0]:
			var trim := _make_trim(Vector3(0.03, height * 0.32, thickness + 0.02))
			trim.position = Vector3(width * .5 + side * (pane_width * .5 + .015), height * .72, 0)
			_hinge.add_child(trim)
		var seam := _make_metal_plate(Vector3(.012, height, thickness + .01))
		seam.position = Vector3(width - .006, height * .5, 0)
		_hinge.add_child(seam)
		var plate := _make_metal_plate(Vector3(.09, .29, thickness + .015))
		plate.position = Vector3(width * .9, height * .5, 0)
		_hinge.add_child(plate)

	var kickplate := _make_metal_plate(Vector3(width * 0.94, 0.16, thickness + 0.012))
	kickplate.position = Vector3(width * 0.5, 0.16, 0)
	_hinge.add_child(kickplate)

	var handle := MeshInstance3D.new()
	var handle_mesh := SphereMesh.new()
	handle_mesh.radius = 0.035
	handle_mesh.height = 0.07
	handle.mesh = handle_mesh
	var handle_material := StandardMaterial3D.new()
	handle_material.albedo_color = WorldPalette.CHROME
	handle_material.metallic = 0.65
	handle_material.roughness = 0.34
	handle.material_override = handle_material
	handle.position = Vector3(width * 0.9, height * 0.5, thickness * 0.6)
	_hinge.add_child(handle)

	var handle_back := MeshInstance3D.new()
	handle_back.mesh = handle_mesh
	handle_back.material_override = handle_material
	handle_back.position = Vector3(width * 0.9, height * 0.5, -thickness * 0.6)
	_hinge.add_child(handle_back)


func _make_trim(size: Vector3) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = WorldPalette.WOOD_DARK
	material.roughness = 0.78
	mesh_instance.material_override = material
	return mesh_instance


func _make_metal_plate(size: Vector3) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = WorldPalette.METAL_DARK
	material.roughness = 0.55
	material.metallic = 0.4
	mesh_instance.material_override = material
	return mesh_instance


func _build_sign_plate(side: float) -> void:
	var plate := MeshInstance3D.new()
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(width * 0.68, 0.16 if sign_text.contains("\n") else 0.105, 0.008)
	plate.mesh = plate_mesh
	var plate_material := StandardMaterial3D.new()
	plate_material.albedo_color = WorldPalette.PLATE_BG
	plate_material.roughness = 0.55
	plate_material.metallic = 0.2
	plate.material_override = plate_material
	plate.position = Vector3(width * 0.5, height * 0.5, side * (thickness * 0.5 + 0.004))
	plate.rotation.y = PI if side < 0.0 else 0.0
	_hinge.add_child(plate)

	var label := Label3D.new()
	label.text = sign_text
	label.font_size = 64
	var font := ThemeDB.fallback_font
	label.font = font
	var text_width := font.get_multiline_string_size(sign_text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
	label.pixel_size = minf(0.001, (plate_mesh.size.x - 0.06) / maxf(text_width, 1.0))
	label.double_sided = false
	label.modulate = WorldPalette.SIGN_TEXT
	label.outline_size = 0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.position = Vector3(0, -0.003, 0.006)
	plate.add_child(label)


func _build_animation() -> void:
	_anim = AnimationPlayer.new()
	add_child(_anim)
	_anim.root_node = NodePath("..")
	var animation := Animation.new()
	animation.length = 0.45
	var track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath("Hinge:rotation:y"))
	animation.track_insert_key(track, 0.0, 0.0)
	animation.track_insert_key(track, 0.45, -PI * 0.5)
	if double_leaf:
		var other := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(other, NodePath("Opposite:rotation:y"))
		animation.track_insert_key(other, 0.0, PI)
		animation.track_insert_key(other, 0.45, PI * 1.5)
	var library := AnimationLibrary.new()
	library.add_animation("swing", animation)
	_anim.add_animation_library("", library)


func _build_interactable() -> void:
	var area := TriggerInteractable3D.new()
	_trigger = area
	area.name = "DoorInteractable"
	area.prompt_key = "PROMPT_DOOR"
	area.is_active = not locked
	area.on_trigger = _on_triggered
	area.interaction_size = Vector3(width * 2.0 if double_leaf else maxf(width, 1.0), 2.2, 0.9)
	area.highlight_root = self
	area.position = Vector3(0, 1.1, 0)
	if follow_leaf:
		area.interaction_size = Vector3(width, height, thickness + .055)
		area.position = Vector3(width * .5, height * .5, 0)
		area.highlight_root = _hinge
		_hinge.add_child(area)
	else:
		add_child(area)
	if interaction.is_valid() or follow_leaf:
		area.highlight_enabled = true
		area.allow_primary_click = true


func _on_triggered(_player) -> void:
	if locked:
		return
	if interaction.is_valid():
		interaction.call(interact_id)
		return
	toggle()
