extends Node3D

const P := preload("res://scripts/world/WorldPalette.gd")
const HALF := PI * .5
const DOOR_W := 1.18
const DOOR_H := 2.15
var _materials := {}
var _batches := {}
var _cube := BoxMesh.new()
var _tube := CylinderMesh.new()
var _round := SphereMesh.new()


func _init() -> void:
	_tube.top_radius = .5
	_tube.bottom_radius = .5
	_tube.height = 1
	_tube.radial_segments = 16
	_round.radius = .5
	_round.height = 1
	_round.radial_segments = 16
	_round.rings = 8


func _rod(root: StaticBody3D, a: Vector3, b: Vector3, diameter: float, color: Color) -> void:
	var axis := b-a
	var turn := Quaternion(Vector3.UP,axis.normalized()).get_euler()
	_batch(root,_tube,material(color),(a+b)*.5,Vector3(diameter,axis.length(),diameter),turn)


# A module owns a compound collider and its own batches, so it can be moved as a unit.
func zone(id: String, origin := Vector3.ZERO, yaw := 0.0, parent: Node3D = self) -> StaticBody3D:
	var root := StaticBody3D.new()
	root.name = id
	root.position = origin
	root.rotation.y = yaw
	parent.add_child(root)
	return root


func material(color: Color, glow := false) -> StandardMaterial3D:
	var key := color.to_html() + str(glow)
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = .86
		if glow:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = 1.4
		if color.a < 1:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[key] = mat
	return _materials[key]


func surface_grain(seed_value: int, frequency: float, grit: float) -> Image:
	var plaster := FastNoiseLite.new()
	plaster.seed = seed_value
	plaster.frequency = frequency
	plaster.fractal_gain = .68
	var grain := plaster.get_seamless_image(256,256)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for y in 256:
		for x in 256:
			var tone := .92 + (grain.get_pixel(x,y).r-.5)*.24 + rng.randf_range(-grit,grit)
			grain.set_pixel(x,y,Color(tone,tone,tone))
	grain.generate_mipmaps()
	return grain


func _occluder(root: Node3D, center: Vector3, size: Vector3) -> void:
	var shape := BoxOccluder3D.new()
	shape.size = size-Vector3.ONE*.01
	var blocker := OccluderInstance3D.new()
	blocker.occluder = shape
	blocker.position = center
	root.add_child(blocker)


func solid(root: StaticBody3D, pos: Vector3, size: Vector3, rotation := Vector3.ZERO) -> void:
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	shape.shape = bounds
	shape.position = pos
	shape.rotation = rotation
	root.add_child(shape)


func box(root: StaticBody3D, pos: Vector3, size: Vector3, color: Color, collide := false, rotation := Vector3.ZERO, glow := false) -> void:
	if collide:
		solid(root, pos, size, rotation)
	_batch(root,_cube,material(color,glow),pos,size,rotation)


func _batch(root: StaticBody3D, shape: Mesh, mat: Material, pos: Vector3, size: Vector3, rotation: Vector3) -> void:
	if not _batches.has(root):
		_batches[root] = {}
	var key := [shape,mat]
	if not _batches[root].has(key):
		_batches[root][key] = []
	_batches[root][key].append(Transform3D(Basis.from_euler(rotation) * Basis.from_scale(size), pos))


func bake() -> void:
	for root in _batches:
		for key in _batches[root]:
			var instances: Array = _batches[root][key]
			var mat: StandardMaterial3D = key[1]
			var mesh := MultiMesh.new()
			mesh.mesh = key[0]
			mesh.transform_format = MultiMesh.TRANSFORM_3D
			mesh.instance_count = instances.size()
			for i in instances.size():
				mesh.set_instance_transform(i, instances[i])
			var group := MultiMeshInstance3D.new()
			group.multimesh = mesh
			group.material_override = mat
			if mat.emission_enabled or mat.albedo_color.a < 1:
				group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(group)
	_batches.clear()


func lamp(root: Node3D, pos: Vector3, color: Color, energy: float, reach: float, shadows := false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.25
	light.shadow_enabled = shadows
	light.distance_fade_enabled = true
	light.distance_fade_begin = 42
	light.distance_fade_length = 18
	root.add_child(light)
	return light


func spot(root: Node3D, source: Vector3, target: Vector3, tint: Color, energy: float, reach: float, angle: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	var direction := source.direction_to(target)
	light.transform = Transform3D(Basis.looking_at(direction,Vector3.BACK if absf(direction.y)>.99 else Vector3.UP),source)
	light.light_color = tint
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_attenuation = 1.15
	light.spot_angle_attenuation = .65
	light.distance_fade_enabled = true
	light.distance_fade_begin = 39
	light.distance_fade_length = 12
	root.add_child(light)
	return light


func sign_label(root: Node3D, pos: Vector3, title: String, height: float, color := P.COLD_WHITE, yaw := 0.0) -> void:
	var label := Label3D.new()
	label.position = pos
	label.rotation.y = yaw
	label.text = title
	label.font = preload("res://assets/fonts/PTSans-Bold.ttf")
	label.font_size = 96
	label.pixel_size = height / 96
	label.modulate = color
	label.outline_size = 0
	label.double_sided = false
	root.add_child(label)


func closed_door(root: StaticBody3D, pos: Vector3, yaw := 0.0, color := P.DOOR_WOOD, with_handle := true) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var rot := Vector3.UP * yaw
	box(root, pos + basis * Vector3(0,1.08,.035), Vector3(1.12,2.16,.08), P.COAL, false, rot)
	box(root, pos + basis * Vector3(0,1.04,.08), Vector3(.99,2.08,.04), color, false, rot)
	if with_handle:
		box(root, pos + basis * Vector3(.37,1,.13), Vector3(.08,.12,.07), P.METAL_LIGHT, false, rot)


func leaf_part(leaf: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = _cube
	piece.position = pos
	piece.scale = size
	piece.material_override = material(color)
	leaf.add_child(piece)


func doorway(root: StaticBody3D, id: String, pos: Vector3, callback := Callable(), visual: Node3D = null, frame_depth := .26) -> Door3D:
	var door := Door3D.new()
	door.interact_id = id
	door.name = id.get_slice(":", 1).to_pascal_case()
	door.position = pos
	door.width = DOOR_W
	door.follow_leaf = true
	door.interaction = callback
	door.leaf_visual = visual
	if not callback.is_valid():
		door.state_key = id
		door.rotation.y = PI
	elif visual == null:
		# Solid residential leaf rather than an office vision panel.
		door.leaf_visual = Node3D.new()
		for part in [[Vector3(.5,1.075,0),Vector3(1,2.15,.06),P.WOOD], [Vector3(.87,1,.07),Vector3(.09,.16,.08),P.CHROME], [Vector3(.5,1.5,.04),Vector3(.032,.032,.025),P.METAL_LIGHT]]:
			leaf_part(door.leaf_visual,part[0],part[1],part[2])
	root.add_child(door)
	for side in [-1,1]:
		box(root, pos + Vector3(side * (DOOR_W / 2 + .04),1.1,0), Vector3(.08,2.2,frame_depth), P.METAL_DARK)
	box(root, pos + Vector3(0,2.19,0), Vector3(DOOR_W,.08,frame_depth), P.METAL_DARK)
	return door
