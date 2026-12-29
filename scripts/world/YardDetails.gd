extends Node3D

var _bark := StandardMaterial3D.new()
var _dry := StandardMaterial3D.new()


func set_evening(evening: bool) -> void:
	_bark.albedo_color = WorldPalette.DARK_BROWN.lerp(WorldPalette.COAL, 0.68 if evening else 0.32)
	_dry.albedo_color = Color.WHITE.darkened(0.38) if evening else Color.WHITE


# Positions are relative to the pavement at the foot of the station.
func build(steel: Material) -> void:
	_bark.roughness = 1.0
	_tree(Vector3(23.95, 0.13, -5.7), 11.6, 24, _bark)
	_tree(Vector3(37.45, 0, 8.7), 10.8, 51, _bark)
	_tree(Vector3(23.95, 0.13, 14.4), 9.4, 73, _bark)
	_tree(Vector3(23.95, 0.13, -15.0), 9.8, 14, _bark)
	_tree(Vector3(23.95, 0.13, 24.8), 11.2, 86, _bark)

	var wires: Array[Transform3D] = []
	for i in 2:
		var start := Vector3(28.1 + i * 0.24, 9.35 - i * 0.14, 5.1)
		var end := Vector3(28.3 + i * 0.24, 9.6 - i * 0.14, 10.8)
		var last := start
		for j in range(1, 17):
			var t := j / 16.0
			var point := start.lerp(end, t) + Vector3.DOWN * (0.48 + i * 0.17) * 4.0 * t * (1.0 - t)
			wires.append(_segment(last, point, 0.022))
			last = point
	_batch(wires, steel, 1.0)
	_fence(steel)
	_autumn_ground()


func _fence(steel: Material) -> void:
	var rails: Array[Transform3D] = []
	for i in 4:
		var foot := Vector3(33.5, 0, 5.1 + i * 1.9)
		rails.append(_segment(foot, foot + Vector3.UP * 2.02, 0.046))
	for h: float in [0.1, 1.94]:
		rails.append(_segment(Vector3(33.5, h, 5.1), Vector3(33.5, h, 10.8), 0.032))
	_batch(rails, steel, 1.0)
	var net := MeshInstance3D.new()
	var panel := QuadMesh.new()
	panel.size = Vector2(5.7, 1.84)
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://shaders/yard_fence.gdshader")
	finish.set_shader_parameter("wire", WorldPalette.COAL)
	panel.material = finish
	net.mesh = panel
	net.rotation.y = -PI * 0.5
	net.position = Vector3(33.5, 1.02, 7.95)
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(net)


func _autumn_ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var stems: Array[Transform3D] = []
	var leaves: Array[Transform3D] = []
	for z: float in [-12.8, -8.4, -4.1, -1.8, 2.8, 4.6, 11.4, 15.3, 20.2]:
		var root := Vector3(25.38, 0.13, z)
		for i in 8:
			var axis := Vector3(rng.randf_range(-0.45, 0.35), 1, rng.randf_range(-1.0, 1.0))
			_branch(stems, root, axis.normalized(), rng.randf_range(0.23, 0.43), 3, rng)
		for i in 52:
			var gutter := i % 3 == 0
			var x := 23.08 - absf(rng.randfn(0, 0.31)) if gutter else 25.62 - absf(rng.randfn(0, 0.48))
			var along := z + rng.randfn(0, 0.84)
			var raised := x > 23.4 and (along < 5.1 or along > 10.8)
			var scale_factor := rng.randf_range(0.7, 1.35)
			var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled_local(Vector3(0.054, 0.009, 0.095) * scale_factor)
			leaves.append(Transform3D(basis, Vector3(x, (0.13 if raised else 0.0) + 0.009, along)))
	_batch(stems, _bark, 0.65)
	_leaf_batch(leaves,rng)


func add_autumn_tree(base: Vector3, height: float, tree_seed: int) -> void:
	_bark.albedo_color = WorldPalette.DARK_BROWN
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_seed
	var limbs := _tree(base,height,tree_seed,_bark)
	var leaves: Array[Transform3D] = []
	for limb in limbs:
		# Retain patches of foliage only at the ends of fine branches.
		if limb.basis.x.length() > .006 or rng.randf() < .35:
			continue
		for i in 4:
			var center := limb.origin + Vector3(rng.randf_range(-.18,.18),rng.randf_range(-.12,.12),rng.randf_range(-.14,.14))
			var turn := Basis.from_euler(Vector3(rng.randf_range(-1,1),rng.randf_range(0,TAU),rng.randf_range(-1,1)))
			leaves.append(Transform3D(turn.scaled_local(Vector3(.14,.044,.23)),center))
	for i in 90:
		var offset := Vector3(rng.randfn(0,1.16),.014,rng.randfn(0,.46))
		if absf(offset.z) < .56:
			var turn := Basis(Vector3.UP,rng.randf_range(0,TAU))
			leaves.append(Transform3D(turn.scaled_local(Vector3(.047,.008,.083)),base+offset))
	_leaf_batch(leaves,rng,true)


func _leaf_batch(leaves: Array[Transform3D], rng: RandomNumberGenerator, golden := false) -> void:
	var leaf := SphereMesh.new()
	leaf.radius = 1.0
	leaf.height = 2.0
	leaf.radial_segments = 5
	leaf.rings = 1

	_dry.vertex_color_use_as_albedo = true
	_dry.roughness = 0.95
	leaf.material = _dry
	var litter := MultiMesh.new()
	litter.transform_format = MultiMesh.TRANSFORM_3D
	litter.use_colors = true
	litter.mesh = leaf
	litter.instance_count = leaves.size()
	for i in leaves.size():
		litter.set_instance_transform(i, leaves[i])
		var color := WorldPalette.OLD_BRICK.lerp(WorldPalette.STAIR_BULB, rng.randf_range(0.05, 0.68))
		if golden:
			color = WorldPalette.OLD_BRICK.lerp(WorldPalette.SODIUM,rng.randf_range(.24,.98))
		litter.set_instance_color(i, color)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = litter
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _tree(base: Vector3, height: float, tree_seed: int, bark: Material) -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_seed
	var limbs: Array[Transform3D] = []
	var last := base
	for i in 10:
		var tip := last + Vector3(rng.randf_range(-0.1, 0.1), height * 0.1, rng.randf_range(-0.18, 0.18))
		limbs.append(_segment(last, tip, height * 0.016 * (1.0 - i * 0.095)))
		if i >= 2:
			for side: float in [-1.0, 1.0]:
				var axis := Vector3(rng.randf_range(-0.48, 0.48), rng.randf_range(0.32, 1.18), side)
				var length := height * (0.108 - 0.007 * i) * rng.randf_range(0.72, 1.15)
				_branch(limbs, last, axis.normalized(), length, 4, rng)
		last = tip
	_batch(limbs, bark, 0.72)
	return limbs


func _branch(limbs: Array[Transform3D], base: Vector3, axis: Vector3, length: float, depth: int, rng: RandomNumberGenerator) -> void:
	var tip := base + axis * length
	limbs.append(_segment(base, tip, length * (0.016 + depth * 0.009)))
	if depth == 0:
		return
	for side: float in [-1.0, 1.0]:
		var fork := axis.rotated(Vector3.RIGHT, side * rng.randf_range(0.25, 0.75))
		fork += Vector3(rng.randf_range(-0.42, 0.42), 0.32, 0)
		_branch(limbs, tip, fork.normalized(), length * rng.randf_range(0.57, 0.81), depth - 1, rng)


func _segment(a: Vector3, b: Vector3, radius: float) -> Transform3D:
	var axis := (b - a).normalized()
	var right := axis.cross(Vector3.RIGHT).normalized()
	var basis := Basis(right * radius, axis * a.distance_to(b), right.cross(axis) * radius)
	return Transform3D(basis, (a + b) * 0.5)


func _batch(parts: Array[Transform3D], finish: Material, taper: float) -> void:
	var tube := CylinderMesh.new()
	tube.radial_segments = 6
	tube.rings = 0
	tube.height = 1.0
	tube.bottom_radius = 1.0
	tube.top_radius = taper
	tube.material = finish
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = tube
	batch.instance_count = parts.size()
	for i in parts.size():
		batch.set_instance_transform(i, parts[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	add_child(instance)
