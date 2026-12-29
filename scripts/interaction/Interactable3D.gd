extends Node3D
class_name Interactable3D

enum InteractionType { PICKUP, INSPECT, TRIGGER }

@export var prompt_text := ""
@export var prompt_key := ""
@export var interaction_type: InteractionType = InteractionType.TRIGGER
@export var is_active := true
@export var interaction_size := Vector3(1, 1, 1)
@export var interaction_offset := Vector3.ZERO
@export var highlight_root: Node3D
@export var highlight_enabled := false
@export var allow_primary_click := false

var is_focused := false

var _volume: InteractionVolume
var _outline_material: ShaderMaterial
var _cutouts: Dictionary[BaseMaterial3D, ShaderMaterial] = {}
var _fade: Tween
var _highlighted_meshes: Array[MeshInstance3D] = []
var _proxy: MeshInstance3D


func _ready() -> void:
	_build_volume()


func _build_volume() -> void:
	for child in get_children():
		if child is InteractionVolume:
			_volume = child as InteractionVolume
			break
	if _volume == null:
		_volume = InteractionVolume.new()
		_volume.name = "InteractionVolume"
		_volume.position = interaction_offset
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = interaction_size
		shape.shape = box
		_volume.add_child(shape)
		add_child(_volume)
	if _volume.owner_interactable == null:
		_volume.owner_interactable = self


func get_prompt_text() -> String:
	if prompt_key != "":
		return tr(prompt_key)
	return prompt_text


func set_highlight(enabled: bool) -> void:
	is_focused = enabled
	if not highlight_enabled or not enabled:
		_clear_highlight()
		return
	if _outline_material == null:
		_outline_material = _make_outline()
	var meshes := _find_highlight_meshes()
	if meshes.is_empty():
		_ensure_proxy()
		if _proxy != null:
			_proxy.visible = true
			_fade_in()
		return
	if _proxy != null:
		_proxy.visible = false
	_highlighted_meshes = meshes
	for mesh in _highlighted_meshes:
		var source := mesh.material_override as BaseMaterial3D
		if source and source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			if not _cutouts.has(source):
				_cutouts[source] = _make_outline(source)
			mesh.material_overlay = _cutouts[source]
		else:
			mesh.material_overlay = _outline_material
	_fade_in()


# Screen-space offsets preserve the silhouette of flat paper and hard-edged models.
# Only the focused object draws these passes. Priority groups all parts before edges.
func _make_outline(cutout: BaseMaterial3D = null) -> ShaderMaterial:
	const DIRECTIONS := 8
	var first: ShaderMaterial
	var previous: ShaderMaterial
	for i in range(-1, DIRECTIONS):
		var layer := ShaderMaterial.new()
		layer.shader = preload("res://shaders/interaction_outline.gdshader")
		layer.render_priority = 1 if i < 0 else 2
		if cutout:
			layer.set_shader_parameter("cutout", cutout.albedo_texture)
			layer.set_shader_parameter("threshold", cutout.alpha_scissor_threshold)
		if i < 0:
			first = layer
		else:
			layer.set_shader_parameter("direction", Vector2.from_angle(TAU * i / DIRECTIONS))
			previous.next_pass = layer
		previous = layer
	return first


func _fade_in() -> void:
	if _fade:
		_fade.kill()
	_set_opacity(0.0)
	_fade = create_tween()
	_fade.tween_method(_set_opacity, 0.0, 1.0, .12)


func _set_opacity(value: float) -> void:
	var materials := _cutouts.values()
	materials.append(_outline_material)
	for first in materials:
		var layer := first as ShaderMaterial
		while layer:
			layer.set_shader_parameter("fade", value)
			layer = layer.next_pass as ShaderMaterial


func _clear_highlight() -> void:
	if _fade:
		_fade.kill()
		_fade = null
	for mesh in _highlighted_meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = null
	_highlighted_meshes.clear()
	if _proxy != null:
		_proxy.visible = false


func _find_highlight_meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if highlight_root == null or highlight_root == self:
		for node in find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh == null or mesh == _proxy:
				continue
			if not mesh.is_visible_in_tree():
				continue
			result.append(mesh)
		return result
	if _volume == null:
		return result
	var margin := Vector3(0.4, 0.4, 0.4)
	var bounds := _volume.global_transform * AABB(-interaction_size * .5, interaction_size)
	var volume_min := bounds.position - margin
	var volume_max := bounds.end + margin
	for node in highlight_root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh == null or mesh == _proxy:
			continue
		if not mesh.is_visible_in_tree():
			continue
		var mesh_aabb := mesh.global_transform * mesh.get_aabb()
		if mesh_aabb.position.x < volume_min.x or mesh_aabb.end.x > volume_max.x:
			continue
		if mesh_aabb.position.y < volume_min.y or mesh_aabb.end.y > volume_max.y:
			continue
		if mesh_aabb.position.z < volume_min.z or mesh_aabb.end.z > volume_max.z:
			continue
		result.append(mesh)
	return result


func _ensure_proxy() -> void:
	if _proxy != null:
		return
	_proxy = MeshInstance3D.new()
	_proxy.name = "HighlightOutline"
	var box := BoxMesh.new()
	box.size = interaction_size + Vector3(0.03, 0.03, 0.03)
	_proxy.mesh = box
	_proxy.material_override = _outline_material
	_proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_proxy.position = interaction_offset
	_proxy.visible = false
	add_child(_proxy)


func execute_interaction(_player) -> void:
	pass


func animate_pickup_to_camera() -> void:
	is_active = false
	set_highlight(false)
	for node in find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		if shape != null:
			shape.set_deferred("disabled", true)
	if _volume != null:
		_volume.monitorable = false

	var camera := get_viewport().get_camera_3d()
	if camera == null:
		queue_free()
		return

	# Keep the pull relative to the player even when they turn mid-grab.
	reparent(camera, true)
	var start := transform
	var lift := start.origin + Vector3(.02, .14, -start.origin.z * .24)
	var pull := Vector3(.17, .02, -.52)
	var exit := Vector3(.34, -.78, -.35)
	var tilt := Basis.from_euler(Vector3(-.24, .1, -.32))
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		position = start.origin.bezier_interpolate(lift, pull, exit, t)
		basis = Basis.IDENTITY.slerp(tilt, t * t) * start.basis
	, 0.0, 1.0, .22)
	tween.tween_callback(queue_free)
