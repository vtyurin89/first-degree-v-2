extends Node3D

var _bark := StandardMaterial3D.new()
var _dry := StandardMaterial3D.new()
const AUTUMN := [Color("99451c"),Color("ac6718"),Color("81331d"),Color("826426"),Color("a45318")]
var _maple: ArrayMesh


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


# The walkable block uses a spreading crown and individual folded maple leaves.
func add_autumn_tree(base: Vector3, height: float, tree_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_seed
	if not _maple:
		_maple = _maple_leaf()
		var noise := FastNoiseLite.new()
		noise.seed = 273
		noise.frequency = .085
		var bark := noise.get_seamless_image(128,128)
		bark.adjust_bcs(1.35,.64,1)
		bark.generate_mipmaps()
		_bark.albedo_texture = ImageTexture.create_from_image(bark)
		_bark.uv1_scale = Vector3(1.8,.35,1)
		_bark.albedo_color = Color("5a4532")
		_bark.roughness = .94
	var limbs: Array[Transform3D] = []
	var leaves: Array[Transform3D] = []
	var trunk := base
	var phase := rng.randf_range(0,TAU)
	var fullness := rng.randf_range(.47,.79)
	for i in 11:
		var tip := trunk+Vector3(rng.randf_range(-.092,.092),height/11,rng.randf_range(-.054,.054))
		limbs.append(_segment(trunk,tip,lerpf(.145,.018,i/10.0)))
		if i>=3:
			for fork in 3:
				phase += 2.4
				var reach := height*.16*(1.0-.072*(i-3))*rng.randf_range(.78,1.08)
				var axis := Vector3(cos(phase),rng.randf_range(.49,1.12),sin(phase))
				var start := trunk.lerp(tip,fork/3.0)
				var density := fullness if rng.randf()>.22 else .08
				_maple_branch(limbs,leaves,start,axis.normalized(),reach,3,density,rng)
		trunk = tip
	for i in 6:
		var angle := i*TAU/6+phase
		var root := base+Vector3(cos(angle)*.29,.028,sin(angle)*.29)
		limbs.append(_segment(base+Vector3.UP*.23,root,.057))
	_batch(limbs,_bark,.68,false)
	# Ground litter rests on the pavement, outside the raised tree surround.
	for i in 155:
		var x := clampf(rng.randfn(0,1.12),-2.3,2.3)
		var z := rng.randf_range(-.51,.51)
		if absf(x)<.59:
			continue
		var size := rng.randf_range(.045,.084)
		var turn := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled_local(Vector3(size,.014,size))
		leaves.append(Transform3D(turn,base+Vector3(x,.008+rng.randf()*.005,z)))
	_leaf_batch(leaves,rng,_maple,AUTUMN[tree_seed%AUTUMN.size()])


func _maple_branch(limbs: Array[Transform3D], leaves: Array[Transform3D], start: Vector3, axis: Vector3, length: float, depth: int, density: float, rng: RandomNumberGenerator) -> void:
	var tip := start+axis*Vector3(1,.95,.61)*length
	limbs.append(_segment(start,tip,length*(.021+.01*depth)))
	if depth>0:
		for sign_value: float in [-1,1]:
			var fork := axis.rotated(Vector3.UP,sign_value*rng.randf_range(.4,1.09))
			fork.y = clampf(fork.y+rng.randf_range(-.34,.19),.06,.96)
			_maple_branch(limbs,leaves,tip,fork.normalized(),length*rng.randf_range(.59,.81),depth-1,density,rng)
	if depth>1 or rng.randf()>density:
		return
	for i in 6:
		var turn := Basis(Vector3.UP,rng.randf_range(0,TAU))*Basis(Vector3.RIGHT,rng.randf_range(.31,1.38))
		var size := rng.randf_range(.061,.105)
		var center := start.lerp(tip,rng.randf())+turn.z*size*.83
		leaves.append(Transform3D(turn.scaled_local(Vector3.ONE*size),center))


func _maple_leaf() -> ArrayMesh:
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := [Vector2(0,-.66),Vector2(.42,-.39),Vector2(.85,-.43),Vector2(.64,-.07),
		Vector2(1,.41),Vector2(.5,.34),Vector2(.32,.21),Vector2(.34,.68),Vector2(.19,.62),Vector2(0,1.1)]
	var far_indices := PackedInt32Array()
	for side: float in [-1,1]:
		var start := 0 if side>0 else outline.size()+1
		blade.set_normal(Vector3.UP)
		blade.add_vertex(Vector3(0,.11,-.21))
		for point: Vector2 in outline:
			blade.set_normal(Vector3(.28*side*point.x,1,-.07).normalized())
			blade.add_vertex(Vector3(side*point.x,-.14*point.x+.07*point.y,point.y))
		for i in outline.size()-1:
			blade.add_index(start)
			blade.add_index(start+i+(1 if side>0 else 2))
			blade.add_index(start+i+(2 if side>0 else 1))
		# Far silhouette keeps the main lobes but drops the fine serrations.
		var silhouette := [1,3,5,10] if side>0 else [10,5,3,1]
		for i in silhouette.size()-1:
			far_indices.append_array(PackedInt32Array([start,start+silhouette[i],start+silhouette[i+1]]))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,blade.commit_to_arrays(),[],{.016:far_indices})
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .98
	mesh.surface_set_material(0,mat)
	return mesh


func _leaf_batch(leaves: Array[Transform3D], rng: RandomNumberGenerator, maple: ArrayMesh = null, tone := Color.WHITE) -> void:
	var litter := MultiMesh.new()
	litter.transform_format = MultiMesh.TRANSFORM_3D
	litter.use_colors = true
	if maple:
		litter.mesh = maple
	else:
		var leaf := SphereMesh.new()
		leaf.radius = 1.0
		leaf.height = 2.0
		leaf.radial_segments = 5
		leaf.rings = 1
		_dry.vertex_color_use_as_albedo = true
		_dry.roughness = .95
		leaf.material = _dry
		litter.mesh = leaf
	litter.instance_count = leaves.size()
	for i in leaves.size():
		litter.set_instance_transform(i, leaves[i])
		var color: Color
		if maple:
			var shade := tone.lerp(AUTUMN[rng.randi_range(0,AUTUMN.size()-1)],rng.randf_range(.1,.58))
			# MultiMesh colors go straight to the linear lighting pass.
			color = shade.darkened(rng.randf_range(-.12,.29)).srgb_to_linear()
		else:
			color = WorldPalette.OLD_BRICK.lerp(WorldPalette.STAIR_BULB,rng.randf_range(.05,.68))
		litter.set_instance_color(i,color)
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


func _batch(parts: Array[Transform3D], finish: Material, taper: float, capped := true) -> void:
	var tube := CylinderMesh.new()
	tube.cap_top = capped
	tube.cap_bottom = capped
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
